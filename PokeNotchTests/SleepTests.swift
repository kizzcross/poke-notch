//
//  SleepTests.swift
//  PokeNotchTests
//
//  Sleep, as from Gen 5: Darkrai's Dark Void, 1–3 turns without moving, waking up,
//  and when trainers use it.
//

import Foundation
import Testing
@testable import PokeNotch

struct SleepTests {
    private let tank = BattleStats(maxHP: 999, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)
    /// Barely scratches anyone.
    private let weak = BattleStats(maxHP: 999, attack: 5, defense: 100, spAttack: 5, spDefense: 100, speed: 50)

    private func mon(_ id: String, _ types: [String], stats: BattleStats, moves: [String], speed: Int? = nil) -> Combatant {
        var s = stats
        if let speed { s.speed = speed }
        return Combatant(id: id, name: id, types: types, level: 50, stats: s, spritePath: nil,
                         moves: moves.map { MoveCatalog.move($0)! })
    }

    private func run(_ engine: inout BattleEngine, steps: Int) -> [BattleEvent] {
        (0..<steps).flatMap { _ in engine.step() }
    }

    private func playerMoves(_ events: [BattleEvent]) -> [String] {
        events.compactMap { if case let .useMove(.player, _, move) = $0 { move.id } else { nil } }
    }

    /// Darkrai-like: fast, with Dark Void and a weak attack, against a sturdy foe.
    private func darkVoidBattle(seed: UInt64) -> BattleEngine {
        BattleEngine(player: [mon("darkrai", ["dark"], stats: weak, moves: ["dark-void", "crunch"], speed: 200)],
                     opponent: [mon("foe", ["normal"], stats: tank, moves: ["tackle"])], seed: seed)
    }

    @Test func darkVoidLandsAboutHalfTheTime() {
        var landed = 0, missed = 0
        for seed in 1...60 {
            var engine = darkVoidBattle(seed: UInt64(seed))
            let events = engine.step()
            #expect(playerMoves(events).first == "dark-void")
            if events.contains(.status(side: .opponent, index: 0, status: .sleep)) { landed += 1 }
            if events.contains(.miss(side: .player, index: 0)) { missed += 1 }
        }
        #expect(landed + missed == 60)
        #expect(landed > 15 && missed > 15)
    }

    @Test func asleepOneToThreeTurnsThenWakesAndMoves() {
        var lengths = Set<Int>()
        for seed in 1...60 {
            var engine = darkVoidBattle(seed: UInt64(seed))
            let events = run(&engine, steps: 30)
            guard let fell = events.firstIndex(of: .status(side: .opponent, index: 0, status: .sleep)),
                  let woke = events.firstIndex(of: .wokeUp(side: .opponent, index: 0)) else { continue }
            let between = events[fell..<woke]
            let naps = between.filter { $0 == .cantMove(side: .opponent, index: 0, reason: .asleep) }.count
            #expect((1...3).contains(naps))
            // It never moves while asleep, and moves right after waking.
            #expect(!between.contains { if case .useMove(.opponent, _, _) = $0 { true } else { false } })
            if case .useMove(.opponent, _, _) = events[woke + 1] {} else { Issue.record("didn't move after waking") }
            lengths.insert(naps)
        }
        #expect(lengths.count > 1)
    }

    @Test func sleepDoesNoDamageAtTheEndOfTheTurn() {
        var foe = mon("foe", ["normal"], stats: tank, moves: ["tackle"])
        foe.status = .sleep
        foe.sleepTurns = 3
        var engine = BattleEngine(player: [mon("p", ["normal"], stats: weak, moves: ["swords-dance"])],
                                  opponent: [foe], seed: 7)
        let events = run(&engine, steps: 6)
        #expect(!events.contains { if case .statusDamage = $0 { true } else { false } })
        #expect(engine.active(.opponent).hp == tank.maxHP)
    }

    @Test func darkVoidFailsOnAFoeWithACondition() {
        var foe = mon("foe", ["normal"], stats: tank, moves: ["tackle"])
        foe.status = .burn
        var engine = BattleEngine(player: [mon("darkrai", ["dark"], stats: weak, moves: ["dark-void"], speed: 200)],
                                  opponent: [foe], seed: 8)
        let events = engine.step()
        #expect(events.contains(.failed))
        #expect(engine.active(.opponent).status == .burn)
    }

    @Test func trainersPutTheFoeToSleepThenAttack() throws {
        // A seed where it lands on the first try.
        let seed = try #require((1...60).first { seed in
            var engine = darkVoidBattle(seed: UInt64(seed))
            return engine.step().contains(.status(side: .opponent, index: 0, status: .sleep))
        })
        var engine = darkVoidBattle(seed: UInt64(seed))
        let used = playerMoves(run(&engine, steps: 3))
        #expect(used.first == "dark-void")
        // No second Dark Void on a sleeping foe.
        #expect(used.dropFirst().first == "crunch")
    }

    @Test func noDarkVoidWhenItCanFinishTheFoe() {
        var foe = mon("foe", ["normal"], stats: tank, moves: ["tackle"])
        foe.hp = 5
        var engine = BattleEngine(player: [mon("darkrai", ["dark"], stats: tank, moves: ["dark-void", "crunch"], speed: 200)],
                                  opponent: [foe], seed: 9)
        #expect(playerMoves(engine.step()).first == "crunch")
    }

    @Test func facadeIgnoresSleepButHexCounts() {
        let engine = darkVoidBattle(seed: 1)
        var sleeper = mon("s", ["normal"], stats: tank, moves: ["facade", "hex"])
        sleeper.status = .sleep
        let awake = mon("a", ["normal"], stats: tank, moves: ["tackle"])
        let facade = MoveCatalog.move("facade")!, hex = MoveCatalog.move("hex")!
        #expect(engine.power(of: facade, side: .player, user: sleeper, foe: awake) == facade.power)
        #expect(engine.power(of: hex, side: .player, user: awake, foe: sleeper) == hex.power * 2)
    }

    // MARK: Movesets and looks

    @Test func trainersDarkraiCarriesDarkVoid() {
        let learnset = [LearnEntry(move: "dark-void", level: 66), LearnEntry(move: "nasty-plot", level: 75),
                        LearnEntry(move: "dark-pulse", level: 93), LearnEntry(move: "sludge-bomb", level: 50),
                        LearnEntry(move: "crunch", level: 40)]
        let trainer = MoveCatalog.moveset(learnset: learnset, level: 100, types: ["dark"], setup: true).map(\.id)
        #expect(trainer.contains("dark-void"))
        #expect(trainer.contains("nasty-plot"))
        #expect(trainer.count == 4)
        #expect(trainer.filter { MoveCatalog.move($0)?.isStatus == false }.count == 2)
        // Yours only uses it when you pick it.
        #expect(!MoveCatalog.moveset(learnset: learnset, level: 100, types: ["dark"]).map(\.id).contains("dark-void"))
        // Not before it's learned.
        #expect(!MoveCatalog.moveset(learnset: learnset, level: 60, types: ["dark"], setup: true).map(\.id).contains("dark-void"))
    }

    @Test func sleepLooksLikeTheGames() throws {
        #expect(MajorStatus.sleep.tag == "SLP")
        #expect(MoveCatalog.move("dark-void")?.statusSummary == "Foe sleeps")
        #expect(MoveFXLibrary.trigger(for: "dark-void") == .onStatus)
        #expect(SignatureMoves.owners["dark-void"] == "Darkrai")
        #expect(MoveFXLibrary.recipe(for: MoveFXLibrary.asleep.id) != nil)
        let recipe = try #require(MoveFXLibrary.recipe(for: "dark-void"))
        #expect(recipe.elements.contains { if case .darkvoid = $0 { true } else { false } })
    }
}
