//
//  MoreMovesTests.swift
//  PokeNotchTests
//
//  The December batch of moves: Seismic Toss and Night Shade (the user's level in
//  damage), Dream Eater (sleeping targets only), Fake Out, Super Fang, Water Spout…
//

import Foundation
import Testing
@testable import PokeNotch

struct MoreMovesTests {
    private let tank = BattleStats(maxHP: 999, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)

    private func mon(_ id: String, _ types: [String], moves: [String], speed: Int = 100, level: Int = 50) -> Combatant {
        var s = tank
        s.speed = speed
        return Combatant(id: id, name: id, types: types, level: level, stats: s, spritePath: nil,
                         moves: moves.map { MoveCatalog.move($0)! })
    }

    private func hits(_ events: [BattleEvent], by side: BattleSide) -> [(move: String, damage: Int, critical: Bool)] {
        events.compactMap {
            if case let .attack(s, _, _, move, damage, _, critical, _) = $0, s == side { (move.id, damage, critical) } else { nil }
        }
    }

    static let added = ["fake-out", "double-hit", "tri-attack", "super-fang", "thrash", "torch-song", "bitter-blade",
                        "pyro-ball", "armor-cannon", "flip-turn", "snipe-shot", "wave-crash", "water-spout", "electroweb",
                        "zing-zap", "flower-trick", "drum-beating", "ice-hammer", "mountain-gale", "double-kick",
                        "seismic-toss", "triple-arrows", "axe-kick", "poison-sting", "barb-barrage", "dire-claw",
                        "bone-rush", "psyshield-bash", "dream-eater", "infestation", "night-shade", "dragon-hammer",
                        "false-surrender", "kowtow-cleave", "spin-out", "make-it-rain"]

    @Test func thirtySixMoreMoves() {
        #expect(Set(Self.added).count == 36)
        for id in Self.added { #expect(MoveCatalog.move(id) != nil, "\(id)") }
        #expect(MoveCatalog.move("make-it-rain")?.displayName == "Make It Rain")
        // Saved learnsets are read again to pick them up.
        #expect(MoveCatalog.version == 4)
    }

    @Test func seismicTossDealsTheUsersLevel() {
        var engine = BattleEngine(player: [mon("machamp", ["fighting"], moves: ["seismic-toss"], speed: 200, level: 63)],
                                  opponent: [mon("foe", ["rock"], moves: ["tackle"])], seed: 1)
        let events = engine.step()
        let hit = hits(events, by: .player)
        #expect(hit.map(\.damage) == [63])
        #expect(hit.allSatisfy { !$0.critical })
        // Fighting on Rock, but no "super effective" for fixed damage.
        #expect(!events.contains { if case .effective = $0 { true } else { false } })
        #expect(MoveCatalog.move("seismic-toss")?.powerText == "—")
    }

    @Test func nightShadeDoesntTouchNormalTypes() {
        var engine = BattleEngine(player: [mon("gengar", ["ghost"], moves: ["night-shade"], speed: 200)],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"])], seed: 2)
        #expect(engine.step().contains(.noEffect(side: .opponent, index: 0)))
    }

    @Test func dreamEaterOnlyOnASleepingFoe() {
        var awake = BattleEngine(player: [mon("gengar", ["ghost"], moves: ["dream-eater"], speed: 200)],
                                 opponent: [mon("foe", ["normal"], moves: ["tackle"])], seed: 3)
        #expect(awake.step().contains(.failed))

        var sleeper = mon("foe", ["normal"], moves: ["tackle"])
        sleeper.status = .sleep
        sleeper.sleepTurns = 3
        var user = mon("gengar", ["ghost"], moves: ["dream-eater", "shadow-ball"], speed: 200)
        user.hp = 500
        var engine = BattleEngine(player: [user], opponent: [sleeper], seed: 4)
        let events = engine.step()
        #expect(hits(events, by: .player).first?.move == "dream-eater")
        #expect(events.contains { if case .drain(.player, _, _, _) = $0 { true } else { false } })
    }

    @Test func dreamEaterIsOnlyEverPicked() {
        let learnset = [LearnEntry(move: "dream-eater", level: 60), LearnEntry(move: "shadow-ball", level: 40),
                        LearnEntry(move: "sludge-bomb", level: 30), LearnEntry(move: "hex", level: 20)]
        #expect(!MoveCatalog.moveset(learnset: learnset, level: 70, types: ["ghost"]).map(\.id).contains("dream-eater"))
        let picked = MoveCatalog.moveset(learnset: learnset, level: 70, types: ["ghost"], chosen: ["dream-eater"])
        #expect(picked.map(\.id).contains("dream-eater"))
    }

    @Test func fakeOutOnlyOnTheFirstTurnAndFlinches() {
        var engine = BattleEngine(player: [mon("meowth", ["normal"], moves: ["fake-out"])],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"], speed: 300)], seed: 5)
        // One action per step: Fake Out, then the foe's flinch.
        let first = engine.step() + engine.step()
        // Priority +3 goes first even against a faster foe, and it flinches.
        #expect(hits(first, by: .player).first?.move == "fake-out")
        #expect(first.contains(.cantMove(side: .opponent, index: 0, reason: .flinch)))
        let later = (0..<3).flatMap { _ in engine.step() }
        #expect(later.contains(.failed))
    }

    @Test func superFangHalvesAndWaterSpoutWeakensWithHP() {
        var engine = BattleEngine(player: [mon("raticate", ["normal"], moves: ["super-fang"], speed: 200)],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"])], seed: 6)
        let events = engine.step()
        if events.contains(.miss(side: .player, index: 0)) { return } // 90% accuracy
        #expect(hits(events, by: .player).first?.damage == 499)

        let spout = MoveCatalog.move("water-spout")!
        var hurt = mon("wailord", ["water"], moves: ["water-spout"])
        let full = engine.power(of: spout, side: .player, user: hurt, foe: hurt)
        hurt.hp = hurt.stats.maxHP / 4
        #expect(full == 150)
        #expect(engine.power(of: spout, side: .player, user: hurt, foe: hurt) < 50)
    }
}
