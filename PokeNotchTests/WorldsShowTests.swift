//
//  WorldsShowTests.swift
//  PokeNotchTests
//
//  The World Championship as a show: the host city of each month, the moments on
//  the notch, what the announcer says, upsets, and the battles you watch.
//

import Foundation
import Testing
@testable import PokeNotch

private nonisolated func day(_ day: Int, hour: Int = 12) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
}

private nonisolated func field(you: Int?, name: (Int) -> String = { "T\($0)" }) -> [WorldsEntrant] {
    let rows: [WorldRanking.Row] = (1...16).map { i in
        var r = WorldRanking.Row(id: i == you ? "you" : "npc-\(i)", name: name(i), sprite: "x", region: .kanto,
                                 rank: i <= 8 ? .champion : .eliteFour, score: 9_000 - i * 100, isPlayer: i == you,
                                 title: "Kanto Champion")
        r.position = i
        return r
    }
    return WorldsRules.field(rows, rivals: [])
}

private nonisolated func edition(you: Int? = nil, name: (Int) -> String = { "T\($0)" }) -> WorldsEdition {
    WorldsEdition(id: "2026-12", seed: 7, entrants: field(you: you, name: name))
}

/// Everyone up to (not including) `round` decided: the better seed wins.
private nonisolated func played(_ e: WorldsEdition, until round: WorldsRound) -> WorldsEdition {
    var e = e
    for r in WorldsRound.allCases where r < round {
        for m in e.matches(r) {
            let win = m.hasYou ? WorldsEntrant.you : (e.seedNumber(m.a.id) < e.seedNumber(m.b.id) ? m.a.id : m.b.id)
            e.decide(m, winner: win)
        }
    }
    return e
}

struct WorldsShowRulesTests {
    @Test func aDifferentCityEveryMonth() {
        let months = ["2026-12", "2027-01", "2027-02", "2027-03", "2027-04", "2027-05", "2027-06"]
        let venues = months.map { WorldsShow.venue($0).id }
        #expect(Set(venues.prefix(6)).count == 6)
        #expect(venues[0] == venues[6])
        for (a, b) in zip(venues, venues.dropFirst()) { #expect(a != b) }
        #expect(WorldsShow.venue("bad").id == WorldsShow.venues[0].id)
        for venue in WorldsShow.venues { #expect(GymBackdropArt.isValidArt(venue.art), "\(venue.art)") }
    }

    @Test func theMomentsComeInOrderOnce() {
        var e = edition()
        #expect(WorldsShow.moment(e, now: day(21), yourMatch: nil) == .opening)
        // Next month it's not news anymore.
        #expect(WorldsShow.moment(e, now: Calendar.current.date(byAdding: .month, value: 1, to: day(21))!, yourMatch: nil) == nil)
        e.seen.insert("opening")
        #expect(WorldsShow.moment(e, now: day(23), yourMatch: nil) == nil)
        e = played(e, until: .final)
        e.seen.insert("opening")
        #expect(WorldsShow.moment(e, now: day(26), yourMatch: nil) == nil)
        let final = e.matches(.final)[0]
        #expect(WorldsShow.moment(e, now: day(27), yourMatch: nil) == .final(final))
        e.seen.insert("final")
        #expect(WorldsShow.moment(e, now: day(27), yourMatch: nil) == nil)
        e.decide(final, winner: final.a.id)
        #expect(WorldsShow.moment(e, now: day(28), yourMatch: nil) == .crowned)
        e.seen.insert("crowned")
        #expect(WorldsShow.moment(e, now: day(28), yourMatch: nil) == nil)
    }

    @Test func yourBattleOpensOnTheNotch() {
        var e = edition(you: 9)
        e.seen.insert("opening")
        let match = e.yourMatch!
        #expect(WorldsShow.moment(e, now: day(21), yourMatch: match) == .yourMatch(match))
        e.seen.insert(WorldsMoment.yourMatch(match).key)
        #expect(WorldsShow.moment(e, now: day(21), yourMatch: match) == nil)
        // A final you play in is your battle, not one to watch.
        var f = played(edition(you: 1), until: .final)
        f.seen.insert("opening")
        #expect(WorldsShow.moment(f, now: day(27), yourMatch: nil) == nil)
    }

    @Test func upsets() {
        let e = edition()
        let first = e.matches(.sixteen)[0]                                  // #1 vs #16
        #expect(WorldsShow.isUpset(first, winner: first.b.id, in: e))
        #expect(!WorldsShow.isUpset(first, winner: first.a.id, in: e))
        let close = e.matches(.sixteen)[1]                                  // #8 vs #9
        #expect(!WorldsShow.isUpset(close, winner: close.b.id, in: e))
        #expect(WorldsShow.upsetNews(first, winner: first.b, loser: first.a, edition: e)
                == "Upset at Worlds! #16 T16 beat #1 T1 in the round of 16.")
        #expect(["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "21st", "22nd"]
                == [1, 2, 3, 4, 11, 12, 13, 21, 22].map(WorldsShow.ordinal))
    }

    /// Everything the announcer says fits the DS text box, even with long names.
    @Test func everyLineFitsTheTextBox() {
        // Names are people: the same name twice is someone with two seats (WorldsRules.field).
        let long = { (i: Int) in "Maximilian" + String(UnicodeScalar(UInt8(64 + i))) }
        let venue = WorldsShow.venues.max { $0.name.count < $1.name.count }!
        var pages: [String] = []
        for you in [nil, 16] {
            let e = edition(you: you, name: long)
            pages += WorldsShow.openingPages(e, venue: venue, yourPosition: 1_234, yourFirst: e.entrants[0])
            // Last month's champion, here to defend it or not.
            let here = e.entrants.first { !$0.isYou }!
            let holder = WorldsChampion(id: "2026-11", name: here.name, sprite: here.sprite, title: here.title, isYou: false)
            let defending = WorldsShow.openingPages(e, venue: venue, yourPosition: 1_234, yourFirst: nil, holder: holder, titles: 12)
            #expect(defending.contains("\(here.name), a 12-time World Champion, is here to defend the title!"))
            let away = WorldsChampion(id: "2026-11", name: "Maximiliana", sprite: "", title: "", isYou: false)
            let missing = WorldsShow.openingPages(e, venue: venue, yourPosition: 1_234, yourFirst: nil, holder: away)
            #expect(missing.contains { $0.hasPrefix("Last month's champion, Maximiliana, didn't make it") })
            pages += defending + missing
            pages += WorldsShow.crownedPages(e, venue: venue, raceStart: day(29), raceOn: day(14))
            for match in e.matches(.sixteen) {
                pages += WorldsShow.matchPages(match, edition: e, venue: venue, foeLine: nil)
                pages += WorldsShow.watchIntro(match, venue: venue) + WorldsShow.watchedPages(match, winner: match.a)
                pages.append(WorldsShow.battleIntro(match, edition: e, venue: venue))
            }
            var done = played(e, until: .final)
            let final = done.matches(.final)[0]
            pages += WorldsShow.finalPages(final, edition: done, venue: venue)
            pages += WorldsShow.matchPages(final, edition: done, venue: venue, foeLine: nil)
            pages += WorldsShow.watchedPages(final, winner: final.a)
            done.decide(final, winner: final.hasYou ? WorldsEntrant.you : final.a.id)
            pages += WorldsShow.crownedPages(done, venue: venue, raceStart: day(29))
            var lost = played(e, until: .quarter)
            if let mine = lost.yourMatch, let foe = mine.foe { lost.decide(mine, winner: foe.id) }
            lost = played(lost, until: .final)
            lost.decide(lost.matches(.final)[0], winner: lost.matches(.final)[0].a.id)
            pages += WorldsShow.crownedPages(lost, venue: venue, raceStart: day(29))
        }
        #expect(!pages.isEmpty)
        for page in pages { #expect(page.count <= 110, "\(page.count): \(page)") }
    }

    @Test func seenMomentsAreSaved() throws {
        var e = edition()
        e.seen = ["opening", "match-1"]
        let back = try JSONDecoder().decode(WorldsEdition.self, from: JSONEncoder().encode(e))
        #expect(back.seen == ["opening", "match-1"])
        // Saved before there were moments: none seen.
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(e)) as! [String: Any]
        json["seen"] = nil
        let old = try JSONDecoder().decode(WorldsEdition.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(old.seen.isEmpty)
    }

    @Test func theNotchShowsAMomentAfterACall() {
        let card = NotchCard.showing(fighting: false, challenge: true, evolution: false, hatch: false, mythical: false,
                                     sos: false, worlds: true, encounter: true, eventDetail: false, music: false)
        #expect(card == .worlds && card.isGameMoment)
        #expect(NotchCard.showing(fighting: false, challenge: false, evolution: false, hatch: false, mythical: false,
                                  sos: true, worlds: true, encounter: false, eventDetail: false, music: false) == .sos)
    }
}

@MainActor
struct WorldsShowStoreTests {
    private func makeLeader() throws -> GameStore {
        let (store, ctx) = try makeStore()
        let mon = addMon(ctx, level: 50, speciesID: 94, types: ["ghost", "poison"], active: true)
        store.extras.update { $0.champions = ["kanto"] }
        store.foundGym(region: .kanto, name: "Haunt", type: "ghost", badgeName: "", badgeArt: 1, look: 0, now: day(1))
        _ = store.setInTeam(mon, true)
        return store
    }

    @Test func watchingFromTheStands() throws {
        let store = try makeLeader()
        store.updateWorlds { $0.current = edition() }
        #expect(store.pendingWorldsMoment(now: day(21)) == .opening)
        #expect(store.worldsMomentInfo(.opening, now: day(21))?.pages.first?.contains("Mesagoza") == true)
        store.markWorldsMoment(.opening)
        #expect(store.pendingWorldsMoment(now: day(21)) == nil)

        // The round of 16 is on: eight battles to watch, the best seeds first.
        #expect(store.watchableWorlds(now: day(20)).isEmpty)
        #expect(store.watchableWorlds(now: day(21)).count == 8)
        let featured = try #require(store.featuredWorlds(now: day(21)))
        #expect(featured.a.id == "npc-1" || featured.b.id == "npc-1")
        #expect(store.watchBlockReason(featured, now: day(21)) == nil)

        // Whoever wins in front of you goes through; an upset makes the news.
        let outcome = store.finishWatching(featured, winner: featured.b, now: day(21))
        #expect(outcome.pages == ["Announcer: T16 wins and goes through to the quarterfinals!"])
        #expect(store.worlds?.matches(.sixteen)[0].winner == featured.b.id)
        #expect(store.regionLeague(.kanto).news.contains { $0.text.hasPrefix("Upset at Worlds! #16 T16 beat #1 T1") })
        #expect(store.watchableWorlds(now: day(21)).count == 7)
        #expect(store.watchBlockReason(featured, now: day(21)) == "This battle is over")
        // Once is enough.
        #expect(store.finishWatching(featured, winner: featured.a, now: day(21)).pages.isEmpty)
        #expect(store.worlds?.matches(.sixteen)[0].winner == featured.b.id)
    }

    @Test func theFinalAndTheNewChampion() throws {
        let store = try makeLeader()
        var e = played(edition(), until: .final)
        e.seen.insert("opening")
        store.updateWorlds { $0.current = e }
        let final = try #require(store.worlds?.matches(.final).first)
        #expect(store.pendingWorldsMoment(now: day(27)) == .final(final))
        let info = try #require(store.worldsMomentInfo(.final(final), now: day(27)))
        #expect(info.left?.id == final.a.id && info.right?.id == final.b.id)
        _ = store.finishWatching(final, winner: final.a, now: day(27))
        #expect(store.worlds?.champion?.id == final.a.id)
        #expect(store.pendingWorldsMoment(now: day(27)) == .crowned)
        let crowned = try #require(store.worldsMomentInfo(.crowned, now: day(27)))
        #expect(crowned.left?.id == final.a.id && crowned.right?.id == final.b.id)
        #expect(crowned.pages.last?.hasPrefix("The race to the next World Championship starts on December 29") == true)
        #expect(crowned.pages.contains { $0.hasPrefix("Professor Sada of Paldea hands over the trophy") })
        store.markWorldsMoment(.crowned)
        #expect(store.pendingWorldsMoment(now: day(28)) == nil)
    }
}
