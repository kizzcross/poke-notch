//
//  WorldsCircuitTests.swift
//  PokeNotchTests
//
//  The road to each World Championship: the race that starts from zero after every
//  championship, the World Qualifier's Swiss rounds, your picks, and the announcer.
//

import Foundation
import Testing
@testable import PokeNotch

private nonisolated func date(_ day: Int, _ month: Int = 1, _ year: Int = 2027, hour: Int = 12) -> Date {
    Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

/// A world ranking: champions, Elite Four and Gym Leaders, someone in two seats, and you.
private nonisolated func rows(count: Int = 40, you: Int? = 20) -> [WorldRanking.Row] {
    (1...count).map { i in
        let rank: LeagueRank = i <= 8 ? .champion : (i <= 24 ? .eliteFour : .gymLeader)
        // #31 has a seat in another region too.
        let name = i == 31 ? "T30" : "T\(i)"
        var r = WorldRanking.Row(id: i == you ? "you" : "npc-\(i)", name: name, sprite: "x", region: .kanto,
                                 rank: rank, score: 9_000 - i * 100, isPlayer: i == you, title: "Kanto \(rank.title)")
        r.position = i
        return r
    }
}

struct WorldsCircuitRulesTests {
    @Test func theRaceRunsBetweenChampionships() {
        #expect(WorldsCircuit.next("2026-12") == "2027-01" && WorldsCircuit.previous("2027-01") == "2026-12")
        // This month's championship is on: no race.
        #expect(WorldsCircuit.raceID(date(15, 12, 2026)) == nil)
        #expect(WorldsCircuit.raceID(date(28, 12, 2026, hour: 23)) == nil)
        // The day after it ends, the race to the next one starts.
        #expect(WorldsCircuit.raceID(date(29, 12, 2026, hour: 0)) == "2027-01")
        #expect(WorldsCircuit.raceID(date(13, hour: 23)) == "2027-01")
        // The qualifier and the championship: closed.
        #expect(WorldsCircuit.raceID(date(14, hour: 0)) == nil)
        #expect(WorldsCircuit.raceID(date(25)) == nil)
        #expect(WorldsCircuit.raceID(date(29)) == "2027-02")
        #expect(WorldsCircuit.raceOpens("2027-01") == date(29, 12, 2026, hour: 0))
        #expect(WorldsCircuit.raceCloses("2027-01") == date(14, hour: 0))
        #expect(WorldsCircuit.days("2027-01", now: date(8)) == 10)
        #expect(WorldsCircuit.days("2027-01", now: date(20)) == 16)
        // The first race on a save opens right away; between the 14th and the 29th
        // that's next month's, counting from the last opening.
        #expect(WorldsCircuit.firstRace(date(5)) == ("2027-01", date(29, 12, 2026, hour: 0)))
        #expect(WorldsCircuit.firstRace(date(15, 12, 2026)) == ("2027-01", date(29, 11, 2026, hour: 0)))
        #expect(WorldsCircuit.firstRace(date(30, 12, 2026)) == ("2027-01", date(29, 12, 2026, hour: 0)))
        var early = WorldsRace(id: "2027-01", seed: 1)
        early.opened = date(29, 11, 2026, hour: 0)
        #expect(WorldsCircuit.days(early, now: date(15, 12, 2026)) == 16)
        #expect(WorldsCircuit.isOn(early, now: date(24, 12, 2026)) && !WorldsCircuit.isOn(early, now: date(14, hour: 0)))
        #expect(WorldsCircuit.qualifierOpens("2027-01", round: 4) == date(18, hour: 0))
        #expect(WorldsCircuit.qualifierCloses("2027-01", round: 4) == date(19, hour: 0))
    }

    @Test func leagueWinsArePoints() {
        #expect(WorldsCircuit.points(.regular) == 5)
        #expect(WorldsCircuit.points(.tough) == 15 && WorldsCircuit.points(.defense) == 15)
        #expect(WorldsCircuit.points(.promotion) == 25 && WorldsCircuit.points(.permanence) == 20)
        #expect(WorldsCircuit.points(.worlds) == 0)
        #expect(WorldsCircuit.zone(8) == .direct && WorldsCircuit.zone(9) == .qualifier)
        #expect(WorldsCircuit.zone(24) == .qualifier && WorldsCircuit.zone(25) == .out)
    }

    @Test func theStandingsAreTheSameOnEveryLaunch() {
        var race = WorldsRace(id: "2027-01", seed: 99)
        race.points = 333
        let a = WorldsCircuit.standings(rows(), race: race, now: date(8))
        let b = WorldsCircuit.standings(rows(), race: race, now: date(8))
        #expect(a == b)
        // Someone with two seats runs once.
        #expect(a.count == 39 && a.filter { $0.entrant.name == "T30" }.count == 1)
        #expect(a.map(\.position) == Array(1...39))
        #expect(zip(a, a.dropFirst()).allSatisfy { $0.points >= $1.points })
        #expect(a.first(where: \.entrant.isYou)?.points == 333)
        // Points come in day by day, everyone from zero.
        let start = WorldsCircuit.standings(rows(), race: WorldsRace(id: "2027-01", seed: 99), now: date(29, 12, 2026))
        #expect(start.allSatisfy { $0.points == 0 })
        let champ = WorldsEntrant(rows()[0]), leader = WorldsEntrant(rows()[30])
        #expect(WorldsCircuit.points(champ, seed: 1, days: 10) > WorldsCircuit.points(champ, seed: 1, days: 5))
        #expect(WorldsCircuit.dailyRate(champ) > WorldsCircuit.dailyRate(leader))
        // An active player (about 37 points a day) is in the fight for the top 8.
        let rate = WorldsCircuit.dailyRate(champ)
        #expect(rate > 30 && rate < 47)
    }

    @Test func theQualifierPutsEightThrough() throws {
        var race = WorldsRace(id: "2027-01", seed: 5)
        race.points = 0
        let standings = WorldsCircuit.standings(rows(you: nil), race: race, now: date(14))
        var q = try #require(WorldsCircuit.qualifier(standings))
        #expect(q.direct.map(\.id) == standings.prefix(8).map(\.id))
        #expect(q.entrants.map(\.id) == standings.dropFirst(8).prefix(16).map(\.id))
        #expect(q.rounds.count == 1 && q.rounds[0].count == 8)
        // The best seed meets the lowest.
        #expect(q.rounds[0][0].a == q.entrants[0].id && q.rounds[0][0].b == q.entrants[15].id)
        var played = 0
        while let r = q.current {
            for (i, b) in q.rounds[r].enumerated() {
                q.decide(round: r, index: i, winner: WorldsCircuit.winner(b, round: r, index: i, in: q, seed: race.seed))
            }
            q.pairNext()
            played += 1
        }
        #expect(played == WorldsCircuit.rounds && q.isDone)
        #expect(q.qualified.count == 8)
        #expect(q.entrants.filter { q.isOut($0.id) }.count == 8)
        // Nobody meets the same trainer twice.
        let pairs = q.rounds.joined().map { Set([$0.a, $0.b]) }
        #expect(Set(pairs).count == pairs.count)
        // Everyone at the same record meets each round.
        for (r, round) in q.rounds.enumerated() {
            var before = q
            before.rounds = Array(q.rounds.prefix(r))
            #expect(round.allSatisfy { before.record($0.a) == before.record($0.b) })
        }
        let field = q.field
        #expect(field.count == 16 && Array(field.prefix(8)) == q.direct)
        #expect(Set(field.dropFirst(8).map(\.id)) == Set(q.qualified.map(\.id)))
        // A result can't be changed.
        let first = q.rounds[0][0]
        q.decide(round: 0, index: 0, winner: first.other(first.winner))
        #expect(q.rounds[0][0].winner == first.winner)
    }

    @Test func anOldSaveStillLoads() throws {
        let race = try JSONDecoder().decode(WorldsRace.self, from: Data(#"{"id":"2027-01"}"#.utf8))
        #expect(race.points == 0 && race.qualifier == nil)
        let state = try JSONDecoder().decode(WorldsState.self, from: Data("{}".utf8))
        #expect(state.race == nil && state.perfect.isEmpty && !state.crystalHidden)
    }
}

// MARK: - Stats, MVP and profiles

struct WorldsStatsRulesTests {
    private func fullEdition() -> WorldsEdition {
        var e = WorldsEdition(id: "2026-12", seed: 7, entrants: rows(you: nil).prefix(16).map(WorldsEntrant.init))
        for round in WorldsRound.allCases {
            for m in e.matches(round) { e.decide(m, winner: m.a.id) }
        }
        for m in WorldsRound.allCases.flatMap(e.matches) {
            let key = WorldsEdition.key(m)
            e.boxes[key] = WorldsStats.simulated(winner: m.winner ?? m.a.id, a: (m.a.id, [1, 2, 3, 4, 5, 6]),
                                                 b: (m.b.id, [7, 8, 9, 10, 11, 12]), seed: e.seed, key: key)
        }
        return e
    }

    @Test func aBoxScoreFitsTheResult() {
        let box = WorldsStats.simulated(winner: "b", a: ("a", [1, 2, 3]), b: ("b", [4, 5, 6, 7]), seed: 3, key: "0-0")
        #expect(box == WorldsStats.simulated(winner: "b", a: ("a", [1, 2, 3]), b: ("b", [4, 5, 6, 7]), seed: 3, key: "0-0"))
        #expect(box.winner == "b" && (1...4).contains(box.left) && box.team == 4)
        // The winner knocked out the whole other team; the loser got the rest.
        #expect(box.lines.filter { $0.trainer == "b" }.reduce(0) { $0 + $1.kos } == 3)
        #expect(box.lines.filter { $0.trainer == "a" }.reduce(0) { $0 + $1.kos } == 4 - box.left)
        #expect(box.lines.count == 7 && !box.live)
    }

    @Test func theMVPIsTheChampionsBestPokemon() throws {
        let e = fullEdition()
        let champion = try #require(e.champion)
        let mvp = try #require(WorldsStats.mvp(e))
        #expect(mvp.trainer == champion.id && mvp.kos > 0)
        let leaders = WorldsStats.leaders(e)
        #expect(zip(leaders, leaders.dropFirst()).allSatisfy { $0.kos >= $1.kos })
        #expect(leaders.filter { $0.trainer == champion.id }.allSatisfy { $0.kos <= mvp.kos })
        #expect(WorldsStats.form(champion.id, in: e) == [true, true, true, true])
        #expect(WorldsStats.finish(champion.id, in: e) == .champion)
        let results = WorldsStats.results(e, qualifier: nil, mvp: mvp)
        #expect(results.count == 16)
        #expect(results.filter { $0.finish == WorldsStats.Finish.champion.rawValue }.count == 1)
        #expect(results.filter { $0.finish == WorldsStats.Finish.sixteen.rawValue }.count == 8)
        #expect(results.first { $0.trainer == champion.id }?.mvp == true)
        // Two championships later.
        var next = results.map { r -> WorldsResult in var r = r; r.edition = "2027-01"; return r }
        next.removeAll { $0.trainer == champion.id }
        let career = WorldsStats.career(champion.id, history: results + next)
        #expect(career.played == 1 && career.titles == 1 && career.finals == 1 && career.mvps == 1)
        #expect(career.wins == 4 && career.losses == 0 && career.winRate == 100 && career.best == .champion)
        let other = WorldsStats.career(results.last!.trainer, history: results + next)
        #expect(other.played == 2 && other.events.first?.edition == "2027-01")
    }

    @Test func profilesSayWhatTheyreUpTo() {
        var f = WorldsStats.Facts()
        f.racePosition = 1
        #expect(WorldsStats.headline(f) == "Leading the race to Worlds.")
        f.racePosition = 12
        f.move = -2
        #expect(WorldsStats.headline(f) == "#12 in the race: in the qualifier zone. Down 2 today.")
        f.reigning = true
        #expect(WorldsStats.headline(f).hasPrefix("The reigning World Champion, #12"))
        f.qualifier = (2, 1)
        #expect(WorldsStats.headline(f) == "World Qualifier: 2–1. One more win and they're in.")
        f.thisMonth = [true]
        f.stillIn = true
        #expect(WorldsStats.headline(f) == "Still in the World Championship, 1–0 so far.")
        #expect(!WorldsStats.quote(f, name: "Cynthia").isEmpty)
        #expect(WorldsStats.rating(score: 100, among: [100, 200]) == 0.72)
        #expect(WorldsStats.rating(score: 200, among: [100, 200]) == 1.32)
    }

    @Test func yourRacePointsDayByDay() {
        var race = WorldsRace(id: "2027-01", seed: 1)
        race.add(10, day: 0)
        race.add(5, day: 0)
        race.add(20, day: 3)
        #expect(race.points == 35 && race.log == [15, 15, 15, 35])
        #expect(race.curve(days: 5) == [0, 15, 15, 15, 35, 35])
        // Points for a day before the last one move every day after it.
        race.add(5, day: 1)
        #expect(race.points == 40 && race.log == [15, 20, 20, 40])
        #expect(WorldsCircuit.battlePoints(won: 2) == 6 && WorldsCircuit.battlePoints(won: 40) == 45)

        let e = WorldsEntrant(rows()[0])
        let curve = WorldsCircuit.curve(e, seed: 4, days: 6)
        #expect(curve.count == 7 && curve.first == 0 && curve.last == WorldsCircuit.points(e, seed: 4, days: 6))
    }
}

// MARK: - Picks and the announcer

struct WorldsPicksRulesTests {
    private func edition() -> WorldsEdition {
        WorldsEdition(id: "2026-12", seed: 7, entrants: rows(you: 3).prefix(16).map(WorldsEntrant.init))
    }

    @Test func youPickTheOthersBattles() throws {
        var e = edition()
        let matches = e.matches(.sixteen)
        let yours = try #require(matches.first { $0.hasYou })
        let other = try #require(matches.first { !$0.hasYou })
        #expect(!WorldsRules.canPick(yours) && WorldsRules.canPick(other))
        e.picks[WorldsEdition.key(other)] = other.a.id
        #expect(e.pick(other) == other.a.id)
        #expect(e.pickRecord == (right: 0, wrong: 0, open: 1))
        e.decide(other, winner: other.a.id)
        #expect(e.pickRecord == (right: 1, wrong: 0, open: 0))
        #expect(!e.perfectBracket)
        #expect(WorldsRules.pickPrize(.sixteen) < WorldsRules.pickPrize(.final))
    }
}

struct WorldsCommentaryTests {
    private func mon(_ id: String, hp: Int = 100) -> Combatant {
        var c = Combatant(id: id, name: id, types: ["normal"], level: 50,
                          stats: BattleStats.compute(base: .fallback, level: 50), spritePath: nil,
                          moves: [MoveCatalog.move("strength")!])
        c.hp = hp
        return c
    }

    @Test func theAnnouncerSpeaksUpOnBigMoments() {
        var commentary = WorldsCommentary()
        let you = [mon("a"), mon("b"), mon("c")]
        // One of theirs down: three against two, nothing to shout about yet.
        var them = [mon("x", hp: 0), mon("y"), mon("z")]
        #expect(commentary.line(after: [.faint(side: .opponent, index: 0)], player: you, opponent: them,
                                left: nil, right: "Leon") == nil)
        // Their second one down: they're on their last.
        them[1].hp = 0
        let line = commentary.line(after: [.faint(side: .opponent, index: 1)], player: you, opponent: them,
                                   left: nil, right: "Leon")
        #expect(line == "Leon is down to their last Pokémon!")
        // Never twice.
        #expect(commentary.line(after: [.faint(side: .opponent, index: 1)], player: you, opponent: them,
                                left: nil, right: "Leon") == nil)
        // Yours too, said to you.
        let yours = [mon("a", hp: 0), mon("b", hp: 0), mon("c")]
        #expect(commentary.line(after: [.faint(side: .player, index: 1)], player: yours, opponent: them,
                                left: nil, right: "Leon") == "You're down to your last Pokémon! Can you turn it around?")
        // Over: the result says it all.
        them[2].hp = 0
        #expect(commentary.line(after: [.faint(side: .opponent, index: 2)], player: yours, opponent: them,
                                left: nil, right: "Leon") == nil)
    }

    @Test func evenAndWatchedBattles() {
        var commentary = WorldsCommentary()
        let left = [mon("a", hp: 0), mon("b"), mon("c")]
        let right = [mon("x", hp: 0), mon("y"), mon("z")]
        let events: [BattleEvent] = [.faint(side: .player, index: 0), .faint(side: .opponent, index: 0)]
        #expect(commentary.line(after: events, player: left, opponent: right, left: "Cynthia", right: "Lance")
                == "It's 2 against 2! Anyone could win this!")
        let mega: [BattleEvent] = [.megaEvolve(side: .opponent, index: 1, from: "a", into: "b")]
        #expect(commentary.line(after: mega, player: left, opponent: right, left: "Cynthia", right: "Lance")?
            .hasPrefix("A Mega Evolution") == true)
        // The small lines wait a turn after another line.
        let strong = BattleMove.struggle
        let hit: [BattleEvent] = [.attack(side: .player, attacker: 1, target: 1, move: strong, damage: 90,
                                          effectiveness: 2, critical: true, hp: 0.5)]
        #expect(commentary.line(after: hit, player: left, opponent: right, left: "Cynthia", right: "Lance") == nil)
        #expect(commentary.line(after: hit, player: left, opponent: right, left: "Cynthia", right: "Lance") != nil)
    }
}

// MARK: - The game side

@MainActor
@Suite(.serialized)
struct WorldsCircuitStoreTests {
    private func makeCareer() throws -> GameStore {
        let (store, ctx) = try makeStore()
        let mon = addMon(ctx, level: 70, speciesID: 94, types: ["ghost", "poison"], active: true)
        _ = store.setInTeam(mon, true)
        store.extras.update { $0.champions = ["kanto"]; $0.baseStats[94] = .fallback }
        store.foundGym(region: .kanto, name: "", type: "ghost", badgeName: "", badgeArt: 1, look: 0, now: date(1, 12, 2026))
        store.updateRegion(.kanto) { s in
            s.build.settled = true
            s.pending = []
        }
        store.leagueTickInFlight = true     // no challengers while testing this
        return store
    }

    private func foe(_ name: String = "Rick") -> LeagueFoe {
        LeagueFoe(name: name, title: "Ace Trainer", sprite: "acetrainer-gen4dp", archetype: .balanced,
                  team: [FoeMon(species: 128, level: 50)], training: 0, stars: 1, line: "")
    }

    /// The race is over and you finished in the qualifier zone (#13).
    private func drawQualifier(_ store: GameStore) throws {
        var race = WorldsRace(id: "2027-01", seed: 3)
        var standings = WorldsCircuit.standings(store.worldRows(), race: race, now: date(14))
        let you = try #require(standings.firstIndex { $0.entrant.isYou })
        standings.insert(standings.remove(at: you), at: 12)
        race.qualifier = WorldsCircuit.qualifier(standings)
        store.updateWorlds { $0.race = race }
    }

    @Test func leagueWinsMoveYouUpTheRace() throws {
        let store = try makeCareer()
        // The first race doesn't wait for the calendar: on the 20th, next month's is on.
        store.recordFight(.kanto, foe: foe(), kind: .regular, won: true, manual: true, lp: 10, rank: .gymLeader,
                          now: date(20, 12, 2026))
        #expect(store.worldsRace?.id == "2027-01" && store.worldsRace?.points == 5)
        #expect(store.worldsRace?.opened == date(29, 11, 2026, hour: 0))
        store.recordFight(.kanto, foe: foe(), kind: .regular, won: true, manual: true, lp: 10, rank: .gymLeader,
                          now: date(30, 12, 2026))
        store.recordFight(.kanto, foe: foe(), kind: .regular, won: false, manual: true, lp: -10, rank: .gymLeader,
                          now: date(30, 12, 2026))
        store.recordFight(.kanto, foe: foe(), kind: .promotion, won: true, manual: true, lp: 30, rank: .gymLeader,
                          now: date(31, 12, 2026))
        #expect(store.worldsRace?.id == "2027-01" && store.worldsRace?.points == 35)
        #expect(store.worldsRace?.zone != nil)
        // From then on, the calendar: no race while this month's championship is on.
        store.recordFight(.kanto, foe: foe(), kind: .regular, won: true, manual: true, lp: 10, rank: .gymLeader,
                          now: date(20))
        #expect(store.worldsRace?.id == "2027-01" && store.worldsRace?.points == 35)
        #expect(store.liveRaceID(date(20)) == nil)
        // The next race starts from zero, on the calendar's day.
        store.recordFight(.kanto, foe: foe(), kind: .regular, won: true, manual: true, lp: 10, rank: .gymLeader,
                          now: date(30))
        #expect(store.worldsRace?.id == "2027-02" && store.worldsRace?.points == 5 && store.worldsRace?.opened == nil)
    }

    @Test func theFirstRaceCountsWhatAlreadyHappened() throws {
        let store = try makeCareer()
        func fight(_ day: Int, _ month: Int, _ kind: LeagueChallengeKind, won: Bool = true) -> LeagueFight {
            LeagueFight(date: date(day, month, 2026), region: "kanto", foe: "Rick", sprite: "acetrainer-gen4dp", kind: kind,
                        won: won, manual: true, lp: 10, rank: .gymLeader)
        }
        // Before the last opening, a loss and a World Championship battle: none count.
        store.fightLog.append([fight(20, 11, .regular), fight(3, 12, .regular), fight(10, 12, .promotion),
                               fight(12, 12, .tough, won: false), fight(13, 12, .worlds)])
        // Battles outside the League: 3 points each, the first 15 of the day.
        battles(store, 18, on: date(2, 12, 2026))
        battles(store, 6, on: date(15, 12, 2026))
        // You update on the 15th: the qualifier is over, January's race opens now.
        store.worldsTick(now: date(15, 12, 2026))
        let race = try #require(store.worldsRace)
        #expect(race.id == "2027-01" && race.opened == date(29, 11, 2026, hour: 0) && race.battlesCounted)
        #expect(race.points == 5 + 25 + 45 + 18)
        #expect(race.log.count == 17 && race.log[3] == 45 && race.log[4] == 50 && race.log[11] == 75 && race.log[16] == 93)
        #expect(store.liveRaceID(date(15, 12, 2026)) == "2027-01")
        // Everyone else has the same days behind them.
        let standings = store.raceStandings(now: date(15, 12, 2026))
        #expect(WorldsCircuit.days(race, now: date(15, 12, 2026)) == 16)
        #expect(standings.filter { !$0.entrant.isYou }.allSatisfy { $0.points > 0 })
        #expect(store.regionLeague(.kanto).news.contains { $0.text.contains("Your wins since November 29 count") })
        // Only once: the next check changes nothing.
        store.worldsTick(now: date(16, 12, 2026))
        #expect(store.worldsRace == race)
        // It runs through December's championship and closes on the calendar's day.
        #expect(store.liveRaceID(date(24, 12, 2026)) == "2027-01")
        #expect(store.liveRaceID(date(14, 1, 2027, hour: 0)) == nil)
        store.worldsTick(now: date(14, 1, 2027))
        #expect(store.worldsRace?.id == "2027-01" && store.worldsRace?.qualifier != nil)
    }

    private func battles(_ store: GameStore, _ won: Int, on day: Date) {
        store.extras.update { $0.dayLogs[DayKey.string(for: day), default: DayLog()].battlesWon = won }
    }

    @Test func yourOtherBattlesCountToo() throws {
        let store = try makeCareer()
        var race = WorldsRace(id: "2027-01", seed: 3)
        race.add(100, day: 5)
        store.updateWorlds { $0.race = race }
        let now = date(5, 1, 2027)
        battles(store, 1, on: now)
        store.addRaceBattle(now: now)
        #expect(store.worldsRace?.points == 103 && store.worldsRace?.log.last == 103)
        // Past the 15th of the day, they still pay their own prizes, but not points.
        battles(store, 16, on: now)
        store.addRaceBattle(now: now)
        #expect(store.worldsRace?.points == 103)
        // Not while there's no race on (this month's championship).
        battles(store, 1, on: date(22, 1, 2027))
        store.addRaceBattle(now: date(22, 1, 2027))
        #expect(store.worldsRace?.points == 103)
    }

    @Test func aRaceFromBeforeCatchesUpOnYourBattles() throws {
        let store = try makeCareer()
        // A race from before other battles counted (as saved by the last version).
        var race = WorldsRace(id: "2027-01", seed: 3)
        race.opened = date(29, 11, 2026, hour: 0)
        race.add(225, day: 16)
        let data = try JSONEncoder().encode(race)
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        json["battlesCounted"] = nil
        let old = try JSONDecoder().decode(WorldsRace.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(!old.battlesCounted && old.opened == race.opened)
        store.updateWorlds { $0.race = old }
        battles(store, 26, on: date(9, 12, 2026))
        battles(store, 2, on: date(14, 12, 2026))
        store.worldsTick(now: date(15, 12, 2026))
        #expect(store.worldsRace?.points == 225 + 45 + 6 && store.worldsRace?.battlesCounted == true)
        #expect(store.worldsRace?.log[10] == 45 && store.worldsRace?.log[15] == 51 && store.worldsRace?.log[16] == 276)
        #expect(store.regionLeague(.kanto).news.contains { $0.text.contains("+51 points") })
        // Only once.
        store.worldsTick(now: date(15, 12, 2026, hour: 18))
        #expect(store.worldsRace?.points == 276)
    }

    @Test func theOthersHaveAPast() throws {
        let store = try makeCareer()
        store.worldsTick(now: date(15, 12, 2026))
        let info = try #require(store.network.worlds.past)
        #expect(info.until == "2026-12")
        let past = try #require(store.worldsPast)
        #expect(past.editions.count == 24 && past.editions.first?.id == "2024-12" && past.editions.last?.id == "2026-11")
        #expect(past.results.count == 24 * 16 && past.champions.count == 24 && past.mvps.count == 24)
        // The same seed plays the same championships.
        #expect(WorldsPast.make(info).champions == past.champions)
        // Nobody from this save was there: not you, not your rivals.
        #expect(past.results.allSatisfy { $0.trainer != WorldsEntrant.you })
        #expect(past.editions.allSatisfy { $0.entrants.allSatisfy { !$0.isRival } })
        // Some have won it before, and someone is defending it.
        let last = try #require(store.worldsChampions.first)
        #expect(last.id == "2026-11" && !last.isYou)
        let champion = try #require(past.editions.last?.champion)
        let profile = try #require(store.worldsProfile(champion.id, now: date(15, 12, 2026)))
        #expect(profile.career.titles >= 1 && profile.career.played >= 1 && profile.reigning)
        #expect(profile.career.events.first?.edition == "2026-11")
        #expect(store.lastWorlds?.id == "2026-11")
        // The months differ: not the same 16 every time.
        #expect(Set(past.editions.map { Set($0.entrants.map(\.id)) }).count > 1)
        // You have no past.
        let you = try #require(store.worldsProfile(WorldsEntrant.you, now: date(15, 12, 2026)))
        #expect(you.career.played == 0 && store.yourWorldsMVPs.isEmpty)
        // Once a save plays its own, it comes first.
        store.worldsTick(now: date(21, 12, 2026))
        store.worldsTick(now: date(28, 12, 2026))
        #expect(store.worldsChampions.first?.id == "2026-12" && store.lastWorlds?.id == "2026-12")
        #expect(store.network.worlds.past == info)
    }

    @Test func aSaveThatMissedThisMonthsHasItInThePast() throws {
        let store = try makeCareer()
        store.ensureWorldsPast(now: date(30, 12, 2026))
        #expect(store.network.worlds.past?.until == "2027-01")
        #expect(store.worldsPast?.editions.last?.id == "2026-12")
    }

    @Test func theCrowningSaysTheRaceIsAlreadyOn() throws {
        let store = try makeCareer()
        store.worldsTick(now: date(21, 12, 2026))
        #expect(store.worldsRace?.opened != nil)
        store.worldsTick(now: date(28, 12, 2026))
        let info = try #require(store.worldsMomentInfo(.crowned, now: date(28, 12, 2026)))
        #expect(info.pages.last == "The race to the next World Championship is already on, until January 14. Keep winning!")
    }

    @Test func theRaceClosesIntoTheQualifier() throws {
        let store = try makeCareer()
        store.worldsTick(now: date(2))
        #expect(store.worldsRace?.id == "2027-01" && store.worldsRace?.qualifier == nil)
        store.worldsTick(now: date(14))
        let q = try #require(store.worldsRace?.qualifier)
        #expect(q.direct.count == 8 && q.entrants.count == 16)
        // A Gym Leader with no points watches it.
        #expect(!q.youPlay && !q.youGoDirect)
        #expect(store.regionLeague(.kanto).news.contains { $0.text.contains("you watch from the stands") })
        // The others play their rounds day by day, and the championship takes the eight who made it.
        store.worldsTick(now: date(16))
        #expect(store.worldsRace?.qualifier?.rounds.count == 3)
        store.worldsTick(now: date(21))
        let done = try #require(store.worldsRace?.qualifier)
        #expect(done.isDone && done.told)
        let edition = try #require(store.worlds)
        #expect(edition.id == "2027-01" && edition.entrants.map(\.id) == done.field.map(\.id))
    }

    @Test func threeWinsTakeYouToWorlds() throws {
        let store = try makeCareer()
        try drawQualifier(store)
        let funds = store.regionLeague(.kanto).build.funds
        store.worldsTick(now: date(14))
        #expect(store.regionLeague(.kanto).news.contains { $0.text.hasPrefix("World Qualifier, round 1: you face") })
        for round in 0..<3 {
            let today = date(14 + round)
            store.worldsTick(now: today)
            let mine = try #require(store.qualifierBattle(now: today))
            #expect(mine.round == round)
            let card = try #require(store.qualifierFoe(mine.foe))
            let outcome = store.finishQualifierBattle(round: mine.round, index: mine.index, foe: card, won: true,
                                                      fighters: [], now: today)
            #expect(outcome.pages.first == "You defeated \(card.fullName)!")
            // Yours is done: the others play, and the next round waits for its day.
            #expect(store.qualifierBattle(now: today) == nil)
            if round < 2 { #expect(store.worldsRace?.qualifier?.rounds.count == round + 2) }
        }
        let q = try #require(store.worldsRace?.qualifier)
        #expect(q.isQualified(WorldsEntrant.you) && q.record(WorldsEntrant.you) == (wins: 3, losses: 0))
        #expect(store.regionLeague(.kanto).build.funds == funds + 3 * WorldsCircuit.prize(won: true))
        #expect(store.network.legacy.contains { $0.text.hasPrefix("Qualified for the World Championship") })
        // Through to the championship, with no more battles in the qualifier.
        store.worldsTick(now: date(21))
        #expect(store.worlds?.youPlay == true)
        #expect(store.worlds?.entrants.dropFirst(8).contains(where: \.isYou) == true)
    }

    @Test func aDayAwayLetsYourTeamFight() async throws {
        let store = try makeCareer()
        try drawQualifier(store)
        store.worldsTick(now: date(14))
        let mine = try #require(store.qualifierBattle(now: date(14)))
        await store.autoPlayQualifier(round: mine.round, index: mine.index, region: .kanto, roll: 0, now: date(15))
        let q = try #require(store.worldsRace?.qualifier)
        #expect(q.record(WorldsEntrant.you).wins + q.record(WorldsEntrant.you).losses == 1)
        #expect(store.regionLeague(.kanto).news.contains { $0.text.hasSuffix("Your team fought without you.") })
        // Once is enough.
        await store.autoPlayQualifier(round: mine.round, index: mine.index, region: .kanto, roll: 0, now: date(15))
        let again = try #require(store.worldsRace?.qualifier?.record(WorldsEntrant.you))
        #expect(again == q.record(WorldsEntrant.you))
    }

    @Test func theChampionshipEndsWithStatsAndAnMVP() throws {
        let store = try makeCareer()
        store.worldsTick(now: date(21, 12, 2026))
        store.worldsTick(now: date(28, 12, 2026))
        let edition = try #require(store.worlds)
        let champion = try #require(edition.champion)
        // Every battle has a box score, and the history has everyone.
        #expect(edition.boxes.count == 15)
        #expect(store.network.worlds.history.filter { $0.edition == "2026-12" }.count == 16)
        let mvp = try #require(store.network.worlds.mvps.first)
        #expect(mvp.edition == "2026-12" && mvp.trainer == champion.id && !mvp.isYours)
        // Only once.
        store.closeWorldsStats(edition, region: .kanto, now: date(28, 12, 2026))
        #expect(store.network.worlds.mvps.count == 1)
        // Their profile shows it, and the race (the first one opened early, on November 29).
        store.worldsTick(now: date(30, 12, 2026))
        let profile = try #require(store.worldsProfile(champion.id, now: date(30, 12, 2026)))
        let before = WorldsStats.career(champion.id, history: store.worldsPast?.results ?? [])
        #expect(profile.career.titles == before.titles + 1 && profile.career.mvps == before.mvps + 1 && profile.reigning)

        #expect(profile.race != nil && profile.curve.count == 32 && profile.headline.hasPrefix("The reigning World Champion"))
        #expect(profile.quote != nil && profile.team.count > 0)
        let you = try #require(store.worldsProfile(WorldsEntrant.you, now: date(30, 12, 2026)))
        #expect(you.entrant.isYou && you.quote == nil && you.career.played == 0)
    }

    @Test func yourMVPGoesOnYourTrainerCard() throws {
        let store = try makeCareer()
        store.updateRegion(.kanto) { s in
            s.rank = .champion
            s.lp = 900
            s.displacedNPC = LeagueHierarchy.npcs(.kanto).first { $0.rank == .champion }?.id
        }
        store.worldsTick(now: date(21, 12, 2026))
        #expect(store.worlds?.youPlay == true)
        for i in 0..<4 {
            let today = date(21 + i * 2, 12, 2026)
            store.worldsTick(now: today)
            let match = try #require(store.worldsMatch(now: today))
            let foe = try #require(store.worldsFoe(match))
            _ = store.finishWorldsBattle(match, foe: foe, won: true, fighters: [], now: today)
        }
        store.worldsTick(now: date(28, 12, 2026))
        #expect(store.worlds?.champion?.isYou == true)
        let mvp = try #require(store.yourWorldsMVPs.first)
        let mon = try #require(store.activePokemon())
        #expect(mvp.mon == mon.uuid.uuidString && mvp.kos > 0)
        #expect(store.network.legacy.contains { $0.text.contains("was the MVP of the World Championship") })
        let card = store.trainerCardData(now: date(28, 12, 2026))
        #expect(card.worldTitles == 1 && card.worldMVPs == 1)
        #expect(card.highlights.contains { $0.title == "WORLD MVP" })
        #expect(card.records.contains { $0.0 == "WORLD TITLES" && $0.1 == "1" })
    }

    @Test func rightPicksPay() throws {
        let store = try makeCareer()
        store.worldsTick(now: date(21, 12, 2026))
        let edition = try #require(store.worlds)
        let match = try #require(edition.matches(.sixteen).first { !$0.hasYou })
        store.pickWorlds(match, winner: match.b.id)
        #expect(store.worlds?.pick(match) == match.b.id)
        let funds = store.regionLeague(.kanto).build.funds, candy = store.candy
        let outcome = store.finishWatching(match, winner: match.b, now: date(21, 12, 2026))
        #expect(outcome.pages.contains { $0.hasPrefix("Your pick was right!") })
        #expect(store.regionLeague(.kanto).build.funds == funds + WorldsRules.pickPrize(.sixteen))
        #expect(store.candy == candy + WorldsRules.pickCandy(.sixteen))
        // A decided battle can't be picked anymore.
        store.pickWorlds(match, winner: match.a.id)
        #expect(store.worlds?.pick(match) == match.b.id)
    }
}
