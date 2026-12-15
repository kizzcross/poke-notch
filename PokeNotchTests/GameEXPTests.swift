//
//  GameEXPTests.swift
//  PokeNotchTests
//
//  Battle EXP like Pokémon X & Y: the growth curves, the yields, the formula, the
//  bridge to the app's level bar, and who earns what in a battle (BattleEXPLedger).
//

import Testing
@testable import PokeNotch

struct GameEXPTests {
    @Test func theGrowthCurvesAreTheGames() {
        #expect(GrowthRate.mediumFast.total(at: 100) == 1_000_000)
        #expect(GrowthRate.slow.total(at: 100) == 1_250_000)
        #expect(GrowthRate.fast.total(at: 100) == 800_000)
        #expect(GrowthRate.mediumSlow.total(at: 100) == 1_059_860)
        #expect(GrowthRate.erratic.total(at: 100) == 600_000)
        #expect(GrowthRate.fluctuating.total(at: 100) == 1_640_000)
        for rate in GrowthRate.allCases {
            #expect(rate.total(at: 1) == 0)
            // Always more for the next level.
            for level in 1..<100 { #expect(rate.total(at: level + 1) > rate.total(at: level)) }
        }
        #expect(GrowthRate.mediumSlow.total(at: 60) == 211_060)
        #expect(GrowthRate.fluctuating.total(at: 15) == 1_957)
    }

    @Test func yieldsAndCurvesComeFromTheData() {
        #expect(ExpYield.baseYield(pokemonID: 1) == 64)       // Bulbasaur
        #expect(ExpYield.baseYield(pokemonID: 445) == 270)    // Garchomp
        #expect(ExpYield.growth(pokemonID: 1) == .mediumSlow)
        #expect(ExpYield.growth(pokemonID: 25) == .mediumFast)
        #expect(ExpYield.growth(pokemonID: 445) == .slow)
        // A form has its own yield and grows like its species (Mega Scizor).
        #expect(ExpYield.baseYield(pokemonID: 10046) == 210)
        #expect(ExpYield.growth(pokemonID: 10046) == ExpYield.growth(pokemonID: 212))
        // Unknown: a middling yield and Medium Fast.
        #expect(ExpYield.baseYield(pokemonID: 999_999) == 100)
        #expect(ExpYield.growth(pokemonID: 999_999) == .mediumFast)
    }

    @Test func theFormulaIsXAndYs() {
        // A trainer's Lv. 50 Garchomp: 270 · 50 / 7 · 1.5.
        #expect(XYExperience.points(foeYield: 270, foeLevel: 50, fought: true) == 2892)
        // The Exp. Share: half.
        #expect(XYExperience.points(foeYield: 270, foeLevel: 50, fought: false) == 1446)
        // Two hearts of affection: ×1.2.
        #expect(XYExperience.points(foeYield: 270, foeLevel: 50, fought: true, affectionate: true) == 3471)
        // A wild one is worth less.
        #expect(XYExperience.points(foeYield: 270, foeLevel: 50, trainer: false, fought: true) == 1928)
        #expect(XYExperience.points(foeYield: 0, foeLevel: 2, fought: false) == 1)
    }

    @Test func theBridgeGivesTheGamesLevels() {
        let levels = LevelService()
        // The start of a level is its total on the curve.
        #expect(EXPBridge.points(level: 30, currentXP: 0, growth: .mediumFast) == 27_000)
        // Exactly what's missing → the next level, empty bar.
        let gap = GrowthRate.mediumFast.total(at: 31) - 27_000
        #expect(EXPBridge.toNextLevel(level: 30, currentXP: 0, growth: .mediumFast) == gap)
        let up = EXPBridge.add(gap, level: 30, currentXP: 0, growth: .mediumFast)
        #expect(up.level == 31 && up.currentXP == 0 && up.levelsGained == 1)
        #expect(up.appXP == levels.xpToNext(level: 30))
        // Half the gap → half the app's bar.
        let half = EXPBridge.add(gap / 2, level: 30, currentXP: 0, growth: .mediumFast)
        #expect(half.level == 30)
        #expect(abs(Double(half.currentXP) / Double(levels.xpToNext(level: 30)) - 0.5) < 0.01)
        // Enough for everything: Lv. 100, and nothing more after it.
        let top = EXPBridge.add(2_000_000, level: 1, currentXP: 0, growth: .slow)
        #expect(top.level == 100)
        #expect(EXPBridge.add(500, level: 100, currentXP: 0, growth: .slow).appXP == 0)
        // A low level catches up: the same points are more levels for it.
        let low = EXPBridge.add(20_000, level: 20, currentXP: 0, growth: .mediumFast)
        let high = EXPBridge.add(20_000, level: 60, currentXP: 0, growth: .mediumFast)
        #expect(low.levelsGained > high.levelsGained)
    }

    @Test func workEXPIsWorthTheSameLevelsToThePartner() {
        // What the partner's work is worth in points, added back, lands where the
        // app's bar would: the two ways agree.
        let levels = LevelService()
        let after = levels.apply(xp: 900, level: 40, currentXP: 100)
        let points = EXPBridge.points(forAppXP: 900, level: 40, currentXP: 100, growth: .mediumSlow)
        let viaPoints = EXPBridge.add(points, level: 40, currentXP: 100, growth: .mediumSlow)
        #expect(viaPoints.level == after.level)
        #expect(abs(viaPoints.currentXP - after.currentXP) <= 2)
    }

    @Test func anEliteFourRunGrowsAFewLevelsNotTwenty() {
        // ~28 trainer Pokémon around Lv. 60 with a typical yield, like a League run.
        var fighter = EXPStanding(level: 60, currentXP: 0)
        var bench = EXPStanding(level: 42, currentXP: 0)
        for _ in 0..<28 {
            let full = XYExperience.points(foeYield: 200, foeLevel: 60, fought: true)
            let share = XYExperience.points(foeYield: 200, foeLevel: 60, fought: false)
            let f = EXPBridge.add(full, level: fighter.level, currentXP: fighter.currentXP, growth: .mediumSlow)
            let b = EXPBridge.add(share, level: bench.level, currentXP: bench.currentXP, growth: .slow)
            fighter = EXPStanding(level: f.level, currentXP: f.currentXP)
            bench = EXPStanding(level: b.level, currentXP: b.currentXP)
        }
        #expect((63...68).contains(fighter.level))
        // The one far behind catches up faster, but not to the front.
        #expect((45...52).contains(bench.level))
    }
}

struct BattleEXPLedgerTests {
    private func member(_ id: String, level: Int = 30, growth: GrowthRate = .mediumFast,
                        affectionate: Bool = false) -> BattleEXPMember {
        BattleEXPMember(id: id, name: id.capitalized, pokemonID: 25, spritePath: nil, level: level, currentXP: 0,
                        growth: growth, affectionate: affectionate)
    }

    @Test func whoFoughtGetsAllAndTheRestHalf() throws {
        // Two fight (a, b), one stays home (c).
        var ledger = BattleEXPLedger(roster: [member("a"), member("b"), member("c")], fighters: ["a", "b"])
        let batchPaid = ledger.foeFainted(0, name: "Onix", yield: 77, level: 30)
        let batch = try #require(batchPaid)
        let full = XYExperience.points(foeYield: 77, foeLevel: 30, fought: true)
        let half = XYExperience.points(foeYield: 77, foeLevel: 30, fought: false)
        #expect(batch.gains.map(\.id) == ["a", "b", "c"])
        #expect(batch.gains.map(\.points) == [full, half, half])
        #expect(batch.gains.map(\.fought) == [true, false, false])
    }

    @Test func everyoneWhoMetTheFoeShares() throws {
        var ledger = BattleEXPLedger(roster: [member("a"), member("b"), member("c")], fighters: ["a", "b", "c"])
        // a meets the foe, then b switches in and knocks it out.
        ledger.playerSent(1)
        let firstPaid = ledger.foeFainted(0, name: "Geodude", yield: 60, level: 20)
        let first = try #require(firstPaid)
        #expect(first.gains.filter(\.fought).map(\.id) == ["a", "b"])
        // The next foe only ever saw b.
        ledger.foeSent(1)
        let secondPaid = ledger.foeFainted(1, name: "Onix", yield: 77, level: 22)
        let second = try #require(secondPaid)
        #expect(second.gains.filter(\.fought).map(\.id) == ["b"])
    }

    @Test func faintedAndMaxedEarnNothing() throws {
        var ledger = BattleEXPLedger(roster: [member("a"), member("b"), member("c", level: 100)],
                                     fighters: ["a", "b", "c"])
        ledger.playerFainted(0)
        ledger.playerSent(1)
        let batchPaid = ledger.foeFainted(0, name: "Onix", yield: 77, level: 30)
        let batch = try #require(batchPaid)
        #expect(batch.gains.map(\.id) == ["b"])
        let rows = BattleEXPResult.rows(ledger)
        #expect(rows.map(\.points) == [0, batch.gains[0].points, 0])
        #expect(rows[0].fainted && !rows[1].fainted)
        // Nobody can gain: no batch.
        var maxed = BattleEXPLedger(roster: [member("z", level: 100)], fighters: ["z"])
        let none = maxed.foeFainted(0, name: "Onix", yield: 77, level: 30)
        #expect(none == nil)
    }

    @Test func affectionAddsTwentyPercent() throws {
        var ledger = BattleEXPLedger(roster: [member("a", affectionate: true), member("b")], fighters: ["a", "b"])
        let batchPaid = ledger.foeFainted(0, name: "Garchomp", yield: 270, level: 50)
        let batch = try #require(batchPaid)
        #expect(batch.gains[0].points == 3471)
        #expect(batch.gains[1].points == 1446)
    }

    @Test func theStandingCarriesFromFoeToFoe() throws {
        var ledger = BattleEXPLedger(roster: [member("a", level: 10)], fighters: ["a"])
        let firstPaid = ledger.foeFainted(0, name: "Onix", yield: 77, level: 30)
        let first = try #require(firstPaid)
        ledger.foeSent(1)
        let secondPaid = ledger.foeFainted(1, name: "Onix", yield: 77, level: 30)
        let second = try #require(secondPaid)
        #expect(second.gains[0].from == first.gains[0].to)
        #expect(ledger.totals["a"] == first.gains[0].points + second.gains[0].points)
        let row = try #require(BattleEXPResult.rows(ledger).first)
        #expect(row.from == EXPStanding(level: 10, currentXP: 0))
        #expect(row.to == second.gains[0].to)
        #expect(row.levelsGained > 0)
    }
}

@MainActor
struct BattleEXPSessionTests {
    /// A real battle, played to the end: the fighter and the bench earn their EXP,
    /// the save gets it, and the results open on the EXP window.
    @Test func aBattlePaysThePartyAndOpensOnTheEXPWindow() async throws {
        let (store, ctx) = try makeStore()
        let fighter = addMon(ctx, level: 90, speciesID: 1)
        let bench = addMon(ctx, level: 5, speciesID: 4, types: ["fire"])
        fighter.inTeam = true
        bench.inTeam = true
        try ctx.save()
        let before = fighter.totalXP
        func mon(_ id: String, level: Int, pokemonID: Int? = nil) -> Combatant {
            Combatant(id: id, name: id, types: ["normal"], level: level, stats: BattleStats.compute(base: .fallback, level: level),
                      spritePath: nil, moves: [MoveCatalog.move("strength")!], pokemonID: pokemonID)
        }
        let arena = Gym(region: .kanto, leader: "Ren", type: "rock", badge: "", aceLevel: 0, roster: [95], title: "Rival",
                        fixedLevel: 20, plainArena: true)
        let session = BattleSession(gym: arena, player: [mon(fighter.uuid.uuidString, level: 90)],
                                    opponent: (0..<3).map { mon("onix-\($0)", level: 20, pokemonID: 95) }, seed: 4)
        var result: Bool?
        session.onFinish = { won in result = won; return GymBattleOutcome(pages: ["You won!"], badgePage: 0) }
        store.giveBattleEXP(in: session)
        session.skip()
        session.start()
        for _ in 0..<100 where result == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(result == true)

        // Three Lv. 20 Onix: the fighter in full, the bench half each (×1.2 with two
        // hearts: a Lv. 90 starts with them).
        let loved = { (mon: OwnedPokemon) in BondRules.hearts(store.affection(of: mon)) >= XYExperience.affectionHearts }
        let full = XYExperience.points(foeYield: 77, foeLevel: 20, fought: true, affectionate: loved(fighter))
        let half = XYExperience.points(foeYield: 77, foeLevel: 20, fought: false, affectionate: loved(bench))
        #expect(loved(fighter) && !loved(bench))
        #expect(session.expResults.map(\.points) == [3 * full, 3 * half])
        #expect(fighter.totalXP > before)
        // 135 + 3·165 Exp. Points on Medium Slow: Lv. 5 → Lv. 10.
        #expect(bench.level == 10)
        #expect(session.expResults[1].to.level == 10)
        // The EXP comes first; the rest of the pages follow, the badge page with them.
        #expect(session.outcome.expPage == 0)
        #expect(session.outcome.pages.count == 2 && session.outcome.pages[1] == "You won!")
        #expect(session.outcome.badgePage == 1)
    }

    @Test func aBattleWithoutEXPHasNoWindow() async throws {
        func mon(_ id: String, level: Int) -> Combatant {
            Combatant(id: id, name: id, types: ["normal"], level: level, stats: BattleStats.compute(base: .fallback, level: level),
                      spritePath: nil, moves: [MoveCatalog.move("strength")!])
        }
        let arena = Gym(region: .kanto, leader: "Kai", type: "normal", badge: "", aceLevel: 0, roster: [1], title: "Friend",
                        fixedLevel: 50, plainArena: true)
        let session = BattleSession(gym: arena, player: [mon("a", level: 90)], opponent: [mon("b", level: 10)], seed: 2)
        var result: Bool?
        session.onFinish = { won in result = won; return GymBattleOutcome(pages: ["You won!"], badgePage: nil) }
        session.skip()
        session.start()
        for _ in 0..<100 where result == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(session.expResults.isEmpty && session.outcome.expPage == nil)
        #expect(session.outcome.pages == ["You won!"])
    }
}
