//
//  ZMoveTests.swift
//  PokeNotchTests
//
//  Z-Moves: used when they count (not thrown away on the first turn), the Z-Power
//  right before the move (kept when it can't move), each Pokémon's own Z-Move, and
//  their animations.
//

import Foundation
import Testing
@testable import PokeNotch

struct ZMoveTests {
    private let base = BattleStats(maxHP: 999, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)

    private func mon(_ id: String, _ types: [String], moves: [String], speed: Int = 100, hp: Int = 999,
                     pokemonID: Int? = nil) -> Combatant {
        var s = base
        s.speed = speed
        s.maxHP = hp
        return Combatant(id: id, name: id, types: types, level: 50, stats: s, spritePath: nil,
                         moves: moves.map { MoveCatalog.move($0)! }, pokemonID: pokemonID)
    }

    private func engine(_ partner: Combatant, against foes: [Combatant], seed: UInt64 = 7) -> BattleEngine {
        BattleEngine(player: [partner, mon("bench", ["normal"], moves: ["tackle"])], opponent: foes,
                     seed: seed, mechanics: [.player: [.zMove], .opponent: []], partnerID: partner.id)
    }

    private func used(_ events: [BattleEvent], by side: BattleSide) -> [String] {
        events.compactMap { if case let .useMove(s, _, move) = $0, s == side { move.id } else { nil } }
    }

    private func zPowers(_ events: [BattleEvent]) -> Int {
        events.filter { if case .zPower(.player, _) = $0 { true } else { false } }.count
    }

    // MARK: When

    @Test func savedWhenTheMoveAloneKnocksTheFoeOut() {
        // The first foe goes down to Flamethrower: the Z-Move waits for the last one.
        var e = engine(mon("partner", ["fire"], moves: ["flamethrower"], speed: 200),
                       against: [mon("weak", ["normal"], moves: ["tackle"], hp: 20),
                                 mon("ace", ["normal"], moves: ["tackle"], hp: 3000)])
        let first = e.step()
        #expect(used(first, by: .player) == ["flamethrower"])
        #expect(zPowers(first) == 0)
        var later: [BattleEvent] = []
        for _ in 0..<3 where !e.isOver { later += e.step() }
        #expect(used(later, by: .player).first == "inferno-overdrive")
        #expect(zPowers(later) == 1)
    }

    @Test func usedWhenOnlyTheZMoveKnocksItOut() {
        // Flamethrower does about 58, Inferno Overdrive about 110.
        var e = engine(mon("partner", ["fire"], moves: ["flamethrower"], speed: 200),
                       against: [mon("lead", ["normal"], moves: ["tackle"], hp: 90),
                                 mon("ace", ["normal"], moves: ["tackle"])])
        #expect(used(e.step(), by: .player) == ["inferno-overdrive"])
    }

    @Test func heldWhileNothingCallsForIt() {
        var e = engine(mon("partner", ["fire"], moves: ["flamethrower"], speed: 200),
                       against: [mon("lead", ["normal"], moves: ["tackle"]), mon("ace", ["normal"], moves: ["tackle"])])
        let first = e.step()
        #expect(used(first, by: .player) == ["flamethrower"])
        #expect(zPowers(first) == 0)
    }

    @Test func usedOnASuperEffectiveHit() {
        var e = engine(mon("partner", ["fire"], moves: ["flamethrower"], speed: 200),
                       against: [mon("lead", ["grass"], moves: ["tackle"]), mon("ace", ["normal"], moves: ["tackle"])])
        #expect(used(e.step(), by: .player) == ["inferno-overdrive"])
    }

    @Test func usedWhenItsDownToHalfItsHP() {
        var partner = mon("partner", ["fire"], moves: ["flamethrower"], speed: 200)
        partner.hp = partner.stats.maxHP / 2
        var e = engine(partner, against: [mon("lead", ["normal"], moves: ["tackle"]), mon("ace", ["normal"], moves: ["tackle"])])
        #expect(used(e.step(), by: .player) == ["inferno-overdrive"])
    }

    @Test func zPowerComesRightBeforeTheMoveAndIsKeptWhenItCantMove() {
        // Asleep on the first turn: no Z-Power, and the Z-Move is still there after.
        var partner = mon("partner", ["fire"], moves: ["flamethrower"], speed: 200)
        partner.status = .sleep
        partner.sleepTurns = 1
        var e = engine(partner, against: [mon("ace", ["normal"], moves: ["tackle"], hp: 3000)])
        let first = e.step()
        #expect(first.contains { if case .cantMove(.player, _, .asleep) = $0 { true } else { false } })
        #expect(zPowers(first) == 0)
        var all = first
        for _ in 0..<4 where !e.isOver { all += e.step() }
        #expect(zPowers(all) == 1)
        let z = all.firstIndex { if case .zPower(.player, _) = $0 { true } else { false } }!
        #expect(all[z + 1] == .useMove(side: .player, index: 0, move: ZMoveRules.zMove(for: MoveCatalog.move("flamethrower")!)!))
    }

    // MARK: Each Pokémon's own

    @Test func aPokemonsOwnZMoveTakesItsTypesPlace() {
        let thunderbolt = MoveCatalog.move("thunderbolt")!
        #expect(ZMoveRules.zMove(for: thunderbolt, pokemonID: 25)
                == BattleMove(id: "catastropika", type: "electric", power: 210, physical: true))
        // Other types keep the usual Z-Move; Raichu has none of its own.
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("iron-tail")!, pokemonID: 25)?.id == "corkscrew-crash")
        #expect(ZMoveRules.zMove(for: thunderbolt, pokemonID: 26)?.id == "gigavolt-havoc")
        #expect(ZMoveRules.zMove(for: thunderbolt, pokemonID: 10100)?.id == "stoked-sparksurfer")
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("body-slam")!, pokemonID: 143)?.power == 210)
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("stone-edge")!, pokemonID: 10126)?.id == "splintered-stormshards")
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("moonblast")!, pokemonID: 785)?.id == "guardian-of-alola")
        #expect(BattleMove(id: "lets-snuggle-forever", type: "fairy", power: 190, physical: true).displayName == "Let's Snuggle Forever")
        // Every one of them has a name.
        for own in ZMoveRules.exclusives.values { #expect(ZMoveRules.isZMove(own.move), "\(own.move)") }
    }

    @Test func guardianOfAlolaTakesThreeQuartersOfItsHP() {
        var e = engine(mon("koko", ["electric", "fairy"], moves: ["moonblast"], speed: 200, pokemonID: 785),
                       against: [mon("ace", ["normal"], moves: ["tackle"], hp: 400)])
        let events = e.step()
        let hit = events.compactMap { e -> Int? in
            if case let .attack(.player, _, _, move, damage, _, _, _) = e, move.id == "guardian-of-alola" { damage } else { nil }
        }
        #expect(hit == [300])
    }

    @Test func someOwnZMovesDoMore() {
        // Stoked Sparksurfer always paralyzes.
        var raichu = engine(mon("raichu", ["electric", "psychic"], moves: ["thunderbolt"], speed: 200, pokemonID: 10100),
                            against: [mon("ace", ["normal"], moves: ["tackle"], hp: 3000)])
        #expect(raichu.step().contains(.status(side: .opponent, index: 0, status: .paralysis)))
        // Clangorous Soulblaze raises all its stats.
        var kommo = engine(mon("kommo", ["dragon", "fighting"], moves: ["dragon-pulse"], speed: 200, pokemonID: 784),
                           against: [mon("ace", ["normal"], moves: ["tackle"], hp: 3000)])
        _ = kommo.step()
        for stat in [BattleStat.attack, .defense, .spAttack, .spDefense, .speed] {
            #expect(kommo.active(.player).volatile.stage(stat) == 1, "\(stat)")
        }
        #expect(MoveRules.data(for: "genesis-supernova").maxEffect == .terrain(.psychic))
        #expect(MoveRules.data(for: "10000000-volt-thunderbolt").critStage == 2)
    }

    // MARK: Looks

    @Test func everyZMoveHasItsBigAnimation() throws {
        for id in ZMoveRules.names.keys {
            let recipe = try #require(MoveFXLibrary.recipe(for: id), "\(id) has no animation")
            #expect(recipe.palette.count >= 4, "\(id)")
            #expect(recipe.impact > 0 && recipe.impact < recipe.duration, "\(id)")
            #expect(recipe.duration <= 2.4, "\(id) is too long")
            #expect(MoveFXLibrary.trigger(for: id) == .onHit, "\(id)")
            // All of them end in the dome of light, when the hit lands.
            let domes = recipe.elements.compactMap { if case let .zdome(at, _) = $0 { at } else { nil } }
            #expect(domes == [recipe.impact], "\(id)")
            for element in recipe.elements {
                #expect(MoveFXElementTiming.end(element) <= recipe.duration, "\(id)")
            }
            if recipe.pose == .dash {
                let peak = recipe.poseWindow.from + 0.7 * (recipe.poseWindow.to - recipe.poseWindow.from)
                #expect(abs(peak - recipe.impact) <= 0.06, "\(id)")
            }
        }
        // The dome and the black hole are the Z-Moves' own.
        let zOnly: (FXElement) -> Bool = {
            switch $0 {
            case .zdome, .blackhole: true
            default: false
            }
        }
        for id in SignatureMoves.owners.keys {
            #expect(MoveFXLibrary.recipe(for: id)?.elements.contains(where: zOnly) != true, "\(id)")
        }
    }

    @Test func zPowerTimeline() {
        typealias T = ZPowerTimeline
        #expect(T.dim(0) == 0)
        #expect(T.dim(1) > 0.5)
        #expect(T.dim(T.end) == 0)
        #expect(T.flash(T.surround - 0.01) == 0)
        #expect(T.flash(T.surround) == 0.5)
        #expect(T.flash(T.surround + 0.4) == 0)
        #expect(T.glow(0.2) == 0)
        #expect(T.glow(T.surround - 0.01) > 0.5)
        #expect(T.crystal(0.6).alpha == 1)
        #expect(T.crystal(T.crystalEnd).alpha == 0)
        #expect(T.crystal(0.3).scale > 0.9)
        #expect(T.crystalEnd > T.pourStart && T.pourStart < T.surround && T.surround < T.end)
    }
}

/// When a move animation's block is over (shared by the animation tests).
enum MoveFXElementTiming {
    static func end(_ element: FXElement) -> Double {
        switch element {
        case let .charge(_, w, _), let .beam(w, _, _), let .volley(w, _, _, _, _), let .pillars(_, w, _, _, _),
             let .vortex(_, w, _), let .slashes(w, _), let .rings(_, w, _, _, _, _), let .trail(w),
             let .bolts(w, _), let .aura(_, w), let .orbit(_, w, _, _), let .streaks(_, w),
             let .arcs(_, w, _), let .firestorm(w), let .clock(w), let .portal(_, w), let .meteor(w, _),
             let .vflame(w), let .gust(w, _), let .iceblock(w, _), let .drift(w), let .greatsword(w), let .jabs(w, _),
             let .darkvoid(w), let .snooze(_, w), let .blackhole(w): w.to
        case let .burst(_, at, _), let .thunderclap(at, _): at
        // The dome takes most of a second to swell and fade.
        case let .zdome(at, _): at + 0.9
        }
    }
}
