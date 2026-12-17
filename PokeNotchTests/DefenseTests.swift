//
//  DefenseTests.swift
//  PokeNotchTests
//
//  Keeping your region safe: the threats of every region, the story's order, the
//  battles, a missed call's cost, and the notch card.
//

import Foundation
import Testing
@testable import PokeNotch

private let now = Date(timeIntervalSince1970: 1_800_000_000)

struct DefenseCatalogTests {
    @Test func everyTeamHasStoriesThatBuildUpToAClimax() {
        for region in GymRegion.allCases {
            let threats = DefenseCatalog.threats(region)
            #expect(threats.region == region)
            #expect(!threats.teams.isEmpty)
            // Five Pokémon out of control, so they don't come back every story.
            #expect(threats.rogues.count == 5, "\(region)")
            #expect(Set(threats.rogues.map(\.speciesID)).count == threats.rogues.count, "\(region)")
            #expect(threats.arcs.allSatisfy { threats.team($0.team) != nil })
            for team in threats.teams {
                let stories = threats.arcs.filter { $0.team == team.id }
                #expect(stories.count >= 3, "\(team.id)")
                var inStories: Set<Int> = []
                for (n, story) in stories.enumerated() {
                    #expect(story.id.hasPrefix(region.rawValue + "-"), "\(story.id)")
                    #expect(!story.title.isEmpty && story.title.count <= 26, "\(story.title)")
                    // Every story the same size: grunts, then grunts and an admin, then another
                    // admin and the boss.
                    let foes = story.chapters.map(\.foes)
                    guard foes.count == 3, case let .admin(a)? = foes[1].last, case let .admin(b)? = foes[2].first else {
                        Issue.record("\(story.id): \(foes)")
                        continue
                    }
                    #expect(foes == [[.grunt, .grunt], [.grunt, .grunt, .admin(a)], [.admin(b), .boss]], "\(story.id)")
                    #expect(a != b && team.admins.indices.contains(a) && team.admins.indices.contains(b), "\(story.id)")
                    #expect(story.cast == [.grunt, .admin(a), .admin(b), .boss])
                    inStories.formUnion([a, b])
                    for (k, chapter) in story.chapters.enumerated() {
                        #expect(chapter.team == team.id)
                        #expect(chapter.id.hasPrefix(region.rawValue + "-") && chapter.id.hasSuffix("-\(k + 1)"),
                                "\(chapter.id)")
                        #expect(GymBackdropArt.isValidArt(chapter.art), "\(chapter.art)")
                        #expect(!chapter.plea.isEmpty && !chapter.thanks.isEmpty)
                    }
                    // After the team's first story (their own lines), everyone in it says something of its own.
                    let figures: Set<String> = [team.admins[a].id, team.admins[b].id, team.boss.id]
                    if n == 0 {
                        #expect(Set(story.lines.keys).isSubset(of: figures), "\(story.id)")
                    } else {
                        #expect(Set(story.lines.keys) == figures, "\(story.id)")
                    }
                }
                #expect(inStories == Set(team.admins.indices), "every admin of \(team.id) is in a story")
                #expect(team.grunts.names.count == team.grunts.sprites.count * 3 || team.grunts.names.count >= 2)
                #expect(team.grunts.pool.count >= 3)
                #expect(team.boss.roster.count == 6, "\(team.boss.name)")
            }
            for rogue in threats.rogues {
                #expect(rogue.id.hasPrefix(region.rawValue + "-"))
                #expect(GymBackdropArt.isValidArt(rogue.art), "\(rogue.art)")
                #expect(rogue.speciesID > 0 && rogue.speciesID <= 1025)
                #expect(!rogue.species.isEmpty)
            }
        }
        // Ids are unique, so a saved call always finds its threat again.
        let ids = DefenseCatalog.allChapters.map(\.id) + DefenseCatalog.allRogues.map(\.id) + DefenseCatalog.allArcs.map(\.id)
        #expect(Set(ids).count == ids.count)
        // The first story of each team keeps the ids saved before stories.
        #expect(DefenseCatalog.arc(ofChapter: "kanto-rocket-3")?.id == "kanto-rocket-silph")
        #expect(DefenseCatalog.chapter("unova-plasma-3")?.place == "Opelucid City")
    }

    /// Everything said fits the DS text box, even with a long name.
    @Test func everyLineFitsTheTextBox() {
        let you = "Champion Maximiliana", name = "Maximiliana", gym = "Maximiliana's Dragon Gym"
        func check(_ line: String, place: String, _ what: String) {
            let filled = DefenseRules.fill(line, you: you, name: name, gym: gym, place: place)
            #expect(filled.count <= 110, "\(what): \(filled.count) — \(filled)")
            #expect(!filled.contains("{") && !filled.contains("}"), "\(what): \(filled)")
        }
        for region in GymRegion.allCases {
            let threats = DefenseCatalog.threats(region)
            for team in threats.teams {
                for line in team.grunts.intro + team.grunts.defeat { check(line, place: "", team.id) }
                for figure in team.admins + [team.boss] {
                    for line in figure.intro + [figure.defeat] { check(line, place: "", figure.id) }
                }
                for story in threats.arcs where story.team == team.id {
                    check(story.ending, place: "", story.id)
                    for (id, lines) in story.lines {
                        for line in lines.intro + [lines.defeat] { check(line, place: "", "\(story.id) \(id)") }
                    }
                    for chapter in story.chapters {
                        for line in chapter.plea + chapter.thanks + [chapter.deed] {
                            check(line, place: chapter.place, chapter.id)
                        }
                        // What the news says when they come.
                        check("\(chapter.caller.name) came to your gym for help. \(chapter.deed)", place: chapter.place,
                              chapter.id)
                    }
                }
            }
            for rogue in threats.rogues {
                for line in rogue.plea + [rogue.deed, rogue.calmed, DefenseRules.rogueIntro(rogue)] {
                    check(line, place: rogue.place, rogue.id)
                }
                check("\(rogue.caller.name) came to your gym for help. \(rogue.deed)", place: rogue.place, rogue.id)
            }
        }
    }

    @Test func peopleAreShowdownSprites() {
        // Sprites checked against Showdown when the catalog was written; these never existed.
        let missing: Set<String> = ["looker", "schoolkidf", "archie", "maxie", "aliana", "celosia"]
        for region in GymRegion.allCases {
            let threats = DefenseCatalog.threats(region)
            let people = threats.teams.flatMap { [$0.boss.sprite] + $0.admins.map(\.sprite) + $0.grunts.sprites }
                + threats.chapters.map(\.caller.sprite) + threats.rogues.map(\.caller.sprite)
            for sprite in people {
                #expect(!sprite.isEmpty && !missing.contains(sprite), "\(sprite)")
            }
        }
        #expect(DefenseCatalog.townsfolk.allSatisfy { !missing.contains($0) })
    }
}

struct DefenseRulesTests {
    /// Two chapters, a Pokémon out of control, the boss, another one; then the plan
    /// starts over (Hoenn: the other team).
    @Test func theStoryGoesChapterByChapter() {
        var arc = DefenseArc()
        var kinds: [DefenseThreatKind] = []
        var ids: [String] = []
        var finished = false
        for _ in 0..<DefenseBalance.cycle.count {
            let incident = DefenseRules.incident(.kanto, arc: arc, now: now, seed: 3)
            kinds.append(incident!.kind)
            ids.append(incident!.threatID)
            (arc, finished) = DefenseRules.advanced(arc)
        }
        #expect(kinds == [.villain, .villain, .rogue, .villain, .rogue])
        #expect(ids == ["kanto-rocket-1", "kanto-rocket-2", "kanto-snorlax", "kanto-rocket-3", "kanto-electabuzz"])
        #expect(finished && arc.step == 0 && arc.arc == 1 && arc.rogue == 2)
        // The next story starts small again, somewhere else.
        #expect(DefenseRules.story(.kanto, arc: arc)?.id == "kanto-rocket-lavender")
        #expect(DefenseRules.incident(.kanto, arc: arc, now: now, seed: 3)?.threatID == "kanto-rocket-lavender-1")
        // Hoenn takes turns: Magma, then Aqua.
        #expect(DefenseRules.team(.hoenn, arc: DefenseArc())?.id == "magma")
        var second = DefenseArc()
        second.arc = 1
        #expect(DefenseRules.team(.hoenn, arc: second)?.id == "aqua")
        #expect(DefenseRules.incident(.hoenn, arc: second, now: now, seed: 1)?.threatID == "hoenn-aqua-1")
    }

    /// Endless: every story once each time round, shuffled after the first, never the
    /// same one twice in a row, and always the same order for the same save.
    @Test func storiesComeAroundAgainAndAgain() throws {
        for region in GymRegion.allCases {
            let arcs = DefenseCatalog.threats(region).arcs
            var previous: String?
            for round in 0..<8 {
                var seen: [String] = []
                for k in arcs.indices {
                    var arc = DefenseArc()
                    arc.arc = round * arcs.count + k
                    let story = try #require(DefenseRules.story(region, arc: arc))
                    #expect(story.id != previous, "\(region): \(story.id) twice in a row")
                    previous = story.id
                    seen.append(story.id)
                }
                #expect(Set(seen).count == arcs.count, "\(region), round \(round)")
                if round == 0 { #expect(seen == arcs.map(\.id)) }
            }
        }
        #expect(DefenseRules.storyOrder(count: 6, round: 5, salt: 2) == DefenseRules.storyOrder(count: 6, round: 5, salt: 2))
        #expect((1...12).contains { DefenseRules.storyOrder(count: 6, round: $0, salt: 2) != Array(0..<6) })
    }

    @Test func stepsAndTheFinale() {
        let first = DefenseIncident(region: .johto, kind: .villain, threatID: "johto-rocket-1", startedAt: now, seed: 1)
        let last = DefenseIncident(region: .johto, kind: .villain, threatID: "johto-rocket-3", startedAt: now, seed: 1)
        let rogue = DefenseIncident(region: .johto, kind: .rogue, threatID: "johto-red-gyarados", startedAt: now, seed: 1)
        #expect(DefenseRules.step(of: first) == .chapter(0))
        #expect(DefenseRules.step(of: last) == .chapter(2) && DefenseRules.isFinale(last))
        #expect(DefenseRules.step(of: rogue) == .rogue && !DefenseRules.isFinale(rogue))
        // A later story: its chapters by place in the story, not by id.
        let tower = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-lavender-2", startedAt: now, seed: 1)
        let top = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-lavender-3", startedAt: now, seed: 1)
        #expect(DefenseRules.step(of: tower) == .chapter(1) && !DefenseRules.isFinale(tower))
        #expect(DefenseRules.step(of: top) == .chapter(2) && DefenseRules.isFinale(top))
        #expect(first.deadline == now.addingTimeInterval(48 * 3600))
        #expect(rogue.rogue?.shiny == true)
    }

    @Test func whoYouFight() {
        let call = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-2", startedAt: now, seed: 11)
        let grunt = DefenseRules.foe(call, index: 0, teamLevel: 50)!
        #expect(grunt.title == "Team Rocket Grunt" && grunt.team.count == 3)
        #expect(Set(grunt.team.map(\.species)).count == 3)
        #expect(grunt.team.allSatisfy { $0.level == 47 } && grunt.training == 0)
        // The same call always has the same grunts.
        #expect(DefenseRules.foe(call, index: 0, teamLevel: 50) == grunt)
        let admin = DefenseRules.foe(call, index: 2, teamLevel: 50)!
        #expect(admin.name == "Petrel" && admin.team.count == 4 && admin.level == 51)
        #expect(DefenseRules.foe(call, index: 3, teamLevel: 50) == nil)

        let boss = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-3", startedAt: now, seed: 2)
        let giovanni = DefenseRules.foe(boss, index: 1, teamLevel: 99)!
        #expect(giovanni.name == "Giovanni" && giovanni.team.count == 6 && giovanni.level == 100)
        #expect(DefenseRules.nextLine(boss, after: 0) == "Giovanni is waiting for you. This is it!")

        // Their own lines in their team's first story; the story's lines in the others.
        #expect(DefenseRules.defeatLine(boss, index: 1) == DefenseCatalog.threats(.kanto).team("rocket")?.boss.defeat)
        let top = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-lavender-3", startedAt: now, seed: 2)
        let archer = DefenseRules.foe(top, index: 0, teamLevel: 50)!
        #expect(archer.name == "Archer" && archer.line.hasPrefix("Archer: The boss is busy with the ghost."))
        #expect(DefenseRules.foe(top, index: 1, teamLevel: 50)?.line.contains("ghost Marowak") == true)
        #expect(DefenseRules.defeatLine(top, index: 1)?.hasPrefix("Giovanni: Hmph. The ghost can stay.") == true)

        let snorlax = DefenseIncident(region: .kanto, kind: .rogue, threatID: "kanto-snorlax", startedAt: now, seed: 2)
        let wild = DefenseRules.foe(snorlax, index: 0, teamLevel: 40)!
        #expect(wild.team == [FoeMon(species: 143, level: 45)])
        #expect(snorlax.foes == [.boss])
        #expect(DefenseRules.level(.grunt, rogue: false, teamLevel: 3, index: 0) == 5)
    }

    @Test func theFileShowsWhereThePlanIs() {
        var arc = DefenseArc()
        #expect(DefenseRules.chapterMarks(arc, incident: nil) == [.next, .later, .later])
        let call = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-1", startedAt: now, seed: 1)
        #expect(DefenseRules.chapterMarks(arc, incident: call) == [.now, .later, .later])
        arc.step = 3
        let marks = DefenseRules.chapterMarks(arc, incident: nil)
        #expect(marks == [.done, .done, .next])
    }

    @Test func theWantedBoardFillsUpAsYouBeatThem() {
        func wanted(_ foe: ThreatFoe, _ arc: DefenseArc, _ incident: DefenseIncident? = nil) -> WantedState {
            DefenseRules.wanted(foe, chapters: DefenseRules.story(.kanto, arc: arc)?.chapters ?? [],
                                marks: DefenseRules.chapterMarks(arc, incident: incident), incident: incident)
        }
        // Before anything: the grunts are wanted, the rest are dark shapes.
        var arc = DefenseArc()
        #expect(wanted(.grunt, arc) == .wanted && wanted(.admin(0), arc) == .unknown && wanted(.boss, arc) == .unknown)
        // Two chapters done: the grunts and the first admin are stamped.
        arc.step = 3
        #expect(wanted(.grunt, arc) == .defeated && wanted(.admin(0), arc) == .defeated)
        #expect(wanted(.admin(1), arc) == .unknown && wanted(.boss, arc) == .unknown)
        // The finale: both show up; the admin is stamped once beaten, then the boss.
        var finale = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-3", startedAt: now, seed: 1)
        #expect(wanted(.admin(1), arc, finale) == .wanted && wanted(.boss, arc, finale) == .wanted)
        finale.won = 1
        #expect(wanted(.admin(1), arc, finale) == .defeated && wanted(.boss, arc, finale) == .wanted)
        arc.step = 4
        #expect(wanted(.boss, arc) == .defeated)
        // The next story: a clean board, with its own cast.
        arc = DefenseRules.advanced(arc).arc
        #expect(wanted(.boss, arc) == .unknown && wanted(.grunt, arc) == .wanted && wanted(.admin(2), arc) == .unknown)
        #expect(DefenseRules.story(.kanto, arc: arc)?.cast == [.grunt, .admin(2), .admin(3), .boss])
    }

    @Test func everyTownYouSaveSendsACard() throws {
        var state = DefenseState()
        state.addLog(DefenseLogEntry(date: now, region: .unova, place: "Nacrene City", text: "You drove Team Plasma out.",
                                     sprite: nil, outcome: .saved, threatID: "unova-plasma-1"))
        state.addLog(DefenseLogEntry(date: now, region: .unova, place: "Driftveil City", text: "Iris went instead.",
                                     sprite: nil, outcome: .missed, threatID: "unova-plasma-2"))
        state.addLog(DefenseLogEntry(date: now, region: .johto, place: "the Lake of Rage", text: "You calmed it.",
                                     sprite: nil, pokemonID: 130, outcome: .calmed, threatID: "johto-red-gyarados"))
        // Saved before cards existed: its place tells which one it was.
        state.addLog(DefenseLogEntry(date: now, region: .kanto, place: "Celadon City", text: "You drove Team Rocket out.",
                                     sprite: nil, outcome: .saved))
        let unova = DefenseRules.postcards(state.log, region: .unova)
        let nacrene = try #require(DefenseCatalog.chapter("unova-plasma-1"))
        #expect(unova.count == 1, "a call someone else answered sends no card")
        #expect(unova.first?.caller == nacrene.caller && unova.first?.art == nacrene.art)
        #expect(unova.first?.thanks == nacrene.thanks.last)
        #expect(DefenseRules.postcards(state.log, region: .kanto).first?.caller == DefenseCatalog.chapter("kanto-rocket-2")?.caller)
        let lake = try #require(DefenseRules.postcards(state.log, region: .johto).first)
        #expect(lake.rogue?.id == "johto-red-gyarados" && lake.caller != nil)
        #expect(lake.thanks?.hasPrefix("Thank you, {you}! The Lake of Rage") == true)
    }

    @Test func savedCallsComeBack() throws {
        var state = DefenseState()
        var call = DefenseIncident(region: .sinnoh, kind: .villain, threatID: "sinnoh-galactic-2", startedAt: now, seed: 5)
        call.won = 1
        call.answered = true
        state.incident = call
        state.arcs["sinnoh"] = DefenseArc()
        state.addLog(DefenseLogEntry(date: now, region: .sinnoh, place: "Eterna City", text: "x", sprite: nil, outcome: .saved))
        state.disbanded = ["galactic"]
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(DefenseState.self, from: data) == state)
        // Saves from before: nothing there, nothing breaks.
        #expect(try JSONDecoder().decode(DefenseState.self, from: Data("{}".utf8)) == DefenseState())
        let network = try JSONDecoder().decode(LeagueNetworkState.self, from: Data("{}".utf8))
        #expect(network.defense == DefenseState())
    }

    @Test func theLogKeepsTheNewest() {
        var state = DefenseState()
        for i in 0..<(DefenseBalance.maxLog + 5) {
            state.addLog(DefenseLogEntry(date: now, region: .kanto, place: "\(i)", text: "", sprite: nil, outcome: .saved))
        }
        #expect(state.log.count == DefenseBalance.maxLog && state.log.first?.place == "\(DefenseBalance.maxLog + 4)")
    }

    @Test func theNotchOpensOnACallAfterAMythical() {
        let card = NotchCard.showing(fighting: false, challenge: true, evolution: false, hatch: false,
                                     mythical: false, sos: true, encounter: true, eventDetail: false, music: false)
        #expect(card == .sos && card.isGameMoment)
        #expect(NotchCard.showing(fighting: false, challenge: false, evolution: false, hatch: false, mythical: true,
                                  sos: true, encounter: false, eventDetail: false, music: false) == .mythical)
        #expect(NotchCard.showing(fighting: true, challenge: false, evolution: false, hatch: false, mythical: false,
                                  sos: true, encounter: false, eventDetail: false, music: false) == .challenge)
    }
}

@MainActor
struct DefenseStoreTests {
    private func makeLeader(lp: Int = 500) throws -> GameStore {
        let (store, ctx) = try makeStore()
        let mon = addMon(ctx, level: 50, speciesID: 94, types: ["ghost", "poison"], active: true)
        store.extras.update { $0.champions = ["kanto"] }
        store.foundGym(region: .kanto, name: "Haunt", type: "ghost", badgeName: "", badgeArt: 1, look: 0, now: now)
        _ = store.setInTeam(mon, true)
        store.updateRegion(.kanto) { $0.lp = lp }
        return store
    }

    @Test func aCallComesSoonAfterYourGymOpens() throws {
        let store = try makeLeader()
        store.defenseTick(now: now)
        #expect(store.defense.incident == nil)
        #expect(store.defense.nextAt == now.addingTimeInterval(DefenseBalance.firstDelay))
        let later = now.addingTimeInterval(DefenseBalance.firstDelay + 1)
        store.defenseTick(now: later)
        let call = try #require(store.defense.incident)
        #expect(call.threatID == "kanto-rocket-1")
        #expect(store.pendingSOS(now: later) == call)
        #expect(store.regionLeague(.kanto).news.first?.text.contains("Policeman Dale came to your gym") == true)
        // "Later": the notch waits an hour, the siren doesn't.
        store.putOffSOS(now: later)
        #expect(store.pendingSOS(now: later) == nil)
        #expect(store.sosWaiting(now: later) != nil)
        #expect(store.pendingSOS(now: later.addingTimeInterval(3601)) != nil)
        store.callBackSOS()
        #expect(store.pendingSOS(now: later) != nil)
    }

    /// Two days and nobody came: the Champion went, and it cost you a little.
    @Test func aMissedCallCostsALittleLP() throws {
        let store = try makeLeader(lp: 500)
        let stand = try #require(DefenseRules.standIn(.kanto, state: store.regionLeague(.kanto)))
        let ratingBefore = store.regionLeague(.kanto).npcRating[stand.id] ?? 0
        let reputation = store.regionLeague(.kanto).reputation
        store.defenseTick(now: now)
        let start = now.addingTimeInterval(DefenseBalance.firstDelay + 1)
        store.defenseTick(now: start)
        store.defenseTick(now: start.addingTimeInterval(DefenseBalance.window + 1))
        let r = store.regionLeague(.kanto)
        #expect(r.lp == 485)
        #expect(r.reputation == max(0, reputation - DefenseBalance.missedReputation))
        #expect(r.npcRating[stand.id] == ratingBefore + DefenseBalance.stepInRating)
        #expect(store.defense.incident == nil && store.defense.missed == 1)
        #expect(store.defense.arc(.kanto).step == 1)
        #expect(store.defense.log.first?.outcome == .missed)
        #expect(store.defense.nextAt != nil)
    }

    @Test func savingTheTownPaysAndMovesTheStoryOn() async throws {
        let store = try makeLeader(lp: 500)
        let call = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-1", startedAt: now, seed: 7)
        store.extras.update { $0.leagueNetwork.defense.incident = call }
        let candy = store.extras.state.candy
        let first = try #require(DefenseRules.foe(call, index: 0, teamLevel: 50))

        // A loss: try again, nothing gained or lost.
        let lost = store.finishDefenseBattle(call, index: 0, foe: first, won: false, fighters: [], now: now)
        #expect(lost.pages.first == "You're out of usable Pokémon!")
        #expect(store.defense.incident?.won == 0 && store.defense.incident?.lost == 1)

        let won = store.finishDefenseBattle(call, index: 0, foe: first, won: true, fighters: [], now: now)
        #expect(won.pages.last == "Another one is still in the way!")
        #expect(store.defense.incident?.won == 1 && store.defense.incident?.isCleared == false)
        // The same battle can't pay twice.
        #expect(store.finishDefenseBattle(call, index: 0, foe: first, won: true, fighters: [], now: now).pages.isEmpty)

        var open = try #require(store.defense.incident)
        let second = try #require(DefenseRules.foe(open, index: 1, teamLevel: 50))
        let cleared = store.finishDefenseBattle(open, index: 1, foe: second, won: true, fighters: [], now: now)
        #expect(cleared.pages.last == "You got 10 LP and 3 candy.")
        open = try #require(store.defense.incident)
        #expect(open.isCleared)
        #expect(store.regionLeague(.kanto).lp == 510)
        #expect(store.extras.state.candy == candy + 3)
        #expect(store.defense.saved == 1 && store.defense.arc(.kanto).step == 1)
        #expect(store.defense.log.first?.text == "You drove Team Rocket out of Cerulean City.")
        // Cerulean City sends you a card, with the policeman's thanks.
        let card = try #require(DefenseRules.postcards(store.defense.log, region: .kanto).first)
        #expect(card.entry.threatID == "kanto-rocket-1")
        let thanks = store.postcardLine(card)
        #expect(thanks.hasPrefix("Policeman Dale: ") && !thanks.contains("{"))
        // The town celebrates on the notch until you close it.
        #expect(store.pendingSOS(now: now) == open && store.sosWaiting(now: now) == nil)
        await store.closeDefense(now: now)
        #expect(store.defense.incident == nil)
    }

    /// The climax: the boss falls, and the story ends its own way.
    @Test func theClimaxEndsTheStory() async throws {
        let store = try makeLeader(lp: 500)
        var call = DefenseIncident(region: .kanto, kind: .villain, threatID: "kanto-rocket-lavender-3", startedAt: now, seed: 4)
        call.won = 1
        var arc = DefenseArc()
        arc.arc = 1
        arc.step = 3
        store.extras.update {
            $0.leagueNetwork.defense.incident = call
            $0.leagueNetwork.defense.arcs["kanto"] = arc
        }
        let giovanni = try #require(DefenseRules.foe(call, index: 1, teamLevel: 50))
        let won = store.finishDefenseBattle(call, index: 1, foe: giovanni, won: true, fighters: [], now: now)
        #expect(won.pages.contains("Giovanni: Hmph. The ghost can stay. Team Rocket is leaving Lavender, for now."))
        #expect(won.pages.contains("Team Rocket left Lavender Town, and the tower's ghosts can rest again."))
        #expect(won.pages.last == "You got 25 LP and 10 candy.")
        #expect(store.defense.bosses == 1 && store.defense.log.first?.outcome == .boss)
        // One more call in the story (a Pokémon out of control), after a quiet spell.
        #expect(store.defense.arc(.kanto).step == 4 && store.defense.arc(.kanto).arc == 1)
        #expect(try #require(store.defense.nextAt) >= now.addingTimeInterval(DefenseBalance.peaceHours.lowerBound * 3600))
    }

    @Test func aCallFromAnotherRegionIsDropped() throws {
        let store = try makeLeader()
        let call = DefenseIncident(region: .johto, kind: .villain, threatID: "johto-rocket-1", startedAt: now, seed: 7)
        store.extras.update { $0.leagueNetwork.defense.incident = call }
        #expect(store.pendingSOS(now: now) == nil)
        store.defenseTick(now: now)
        #expect(store.defense.incident == nil)
        #expect(store.regionLeague(.kanto).lp == 500)
    }
}
