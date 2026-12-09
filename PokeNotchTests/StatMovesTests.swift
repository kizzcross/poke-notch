//
//  StatMovesTests.swift
//  PokeNotchTests
//
//  The famous status moves (Swords Dance, Dragon Dance…), when trainers use them,
//  the Legendary and Mythical Pokémon's own moves, and their animations' data.
//

import Foundation
import Testing
@testable import PokeNotch

struct StatMovesTests {
    private let tank = BattleStats(maxHP: 999, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)
    private let flat = BattleStats(maxHP: 150, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)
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

    /// The moves the player's Pokémon used, in order.
    private func playerMoves(_ events: [BattleEvent]) -> [String] {
        events.compactMap { if case let .useMove(.player, _, move) = $0 { move.id } else { nil } }
    }

    private func move(_ id: String) -> BattleMove { MoveCatalog.move(id)! }

    // MARK: Status moves in battle

    @Test func swordsDanceWhenSafeThenAttacks() {
        var engine = BattleEngine(player: [mon("p", ["normal"], stats: tank, moves: ["swords-dance", "strength", "slam"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: weak, moves: ["tackle"])], seed: 1)
        let events = run(&engine, steps: 6)
        let used = playerMoves(events)
        #expect(used.first == "swords-dance")
        #expect(used.dropFirst().allSatisfy { $0 != "swords-dance" })
        #expect(events.contains(.stat(side: .player, index: 0, stat: .attack, stages: 2)))
        #expect(engine.active(.player).volatile.stage(.attack) == 2)
    }

    @Test func noSetUpWhenTheFoeHitsHard() {
        let brute = BattleStats(maxHP: 999, attack: 400, defense: 100, spAttack: 100, spDefense: 100, speed: 50)
        var engine = BattleEngine(player: [mon("p", ["normal"], stats: flat, moves: ["swords-dance", "strength", "slam"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: brute, moves: ["strength"])], seed: 2)
        #expect(playerMoves(engine.step()).first != "swords-dance")
    }

    @Test func noSetUpWhenItCanAlreadyFinishTheFoe() {
        var foe = mon("o", ["normal"], stats: weak, moves: ["tackle"])
        foe.hp = 10
        var engine = BattleEngine(player: [mon("p", ["normal"], stats: tank, moves: ["swords-dance", "strength", "slam"], speed: 150)],
                                  opponent: [foe], seed: 3)
        #expect(playerMoves(engine.step()).first != "swords-dance")
    }

    @Test func dragonDanceTwiceThenAttacks() {
        var engine = BattleEngine(player: [mon("p", ["dragon"], stats: tank, moves: ["dragon-dance", "dragon-claw", "crunch"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: weak, moves: ["tackle"])], seed: 4)
        let used = playerMoves(run(&engine, steps: 8))
        #expect(Array(used.prefix(2)) == ["dragon-dance", "dragon-dance"])
        #expect(used.dropFirst(2).allSatisfy { $0 != "dragon-dance" })
        #expect(engine.active(.player).volatile.stage(.attack) == 2)
        #expect(engine.active(.player).volatile.stage(.speed) == 2)
    }

    @Test func shellSmashTradesDefenseForPower() {
        var engine = BattleEngine(player: [mon("p", ["water"], stats: tank, moves: ["shell-smash", "strength", "slam"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: weak, moves: ["tackle"])], seed: 5)
        let used = playerMoves(run(&engine, steps: 8))
        #expect(used.filter { $0 == "shell-smash" }.count == 1)
        let stages = engine.active(.player).volatile
        #expect(stages.stage(.attack) == 2 && stages.stage(.spAttack) == 2 && stages.stage(.speed) == 2)
        #expect(stages.stage(.defense) == -1 && stages.stage(.spDefense) == -1)
    }

    @Test func geomancyChargesThenRaisesThreeStats() {
        let geomancy = move("geomancy")
        var engine = BattleEngine(player: [mon("p", ["fairy"], stats: tank, moves: ["geomancy", "moonblast", "psychic"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: weak, moves: ["tackle"])], seed: 6)
        #expect(engine.step() == [.useMove(side: .player, index: 0, move: geomancy),
                                  .charging(side: .player, index: 0, move: geomancy)])
        let next = run(&engine, steps: 2)
        for stat in [BattleStat.spAttack, .spDefense, .speed] {
            #expect(next.contains(.stat(side: .player, index: 0, stat: stat, stages: 2)))
        }
    }

    @Test func aStatAtItsLimitWontGoHigher() {
        // Only Swords Dance: it keeps using it, and +6 is the top.
        var engine = BattleEngine(player: [mon("p", ["normal"], stats: tank, moves: ["swords-dance"], speed: 150)],
                                  opponent: [mon("o", ["normal"], stats: weak, moves: ["tackle"])], seed: 7)
        let events = run(&engine, steps: 8)
        #expect(engine.active(.player).volatile.stage(.attack) == 6)
        #expect(events.contains(.statLimit(side: .player, index: 0, stat: .attack, up: true)))
    }

    // MARK: Legendary moves

    @Test func halfHPMovesIgnoreTypesAndStats() {
        for (id, types) in [("natures-madness", ["steel"]), ("ruination", ["fairy"])] {
            var hit: Int?
            for seed in 1...20 where hit == nil {
                var engine = BattleEngine(player: [mon("p", ["fairy", "dark"], stats: weak, moves: [id], speed: 150)],
                                          opponent: [mon("o", types, stats: tank, moves: ["tackle"])], seed: UInt64(seed))
                for event in engine.step() {
                    if case let .attack(.player, _, _, _, damage, _, _, _) = event { hit = damage }
                }
            }
            #expect(hit == 499, "\(id)")
        }
    }

    @Test func crushGripIsStrongerTheHealthierTheFoe() {
        let user = mon("p", ["normal"], stats: tank, moves: ["crush-grip"])
        var foe = mon("o", ["water"], stats: tank, moves: ["tackle"])
        let engine = BattleEngine(player: [user], opponent: [foe], seed: 8)
        #expect(engine.power(of: move("crush-grip"), side: .player, user: user, foe: foe) == 120)
        foe.hp = foe.stats.maxHP / 2
        #expect(engine.power(of: move("crush-grip"), side: .player, user: user, foe: foe) == 59)
        foe.hp = 1
        #expect(engine.power(of: move("crush-grip"), side: .player, user: user, foe: foe) == 1)
    }

    @Test func collisionCourseHitsHarderWhenSuperEffective() {
        let user = mon("p", ["fighting", "dragon"], stats: tank, moves: ["collision-course"])
        let engine = BattleEngine(player: [user], opponent: [mon("o", ["normal"], stats: tank, moves: ["tackle"])], seed: 9)
        let course = move("collision-course")
        #expect(engine.power(of: course, side: .player, user: user, foe: mon("n", ["normal"], stats: tank, moves: ["tackle"])) == 133)
        #expect(engine.power(of: course, side: .player, user: user, foe: mon("w", ["water"], stats: tank, moves: ["tackle"])) == 100)
    }

    @Test func spectralThiefTakesTheFoesBoosts() {
        var foe = mon("o", ["water"], stats: tank, moves: ["tackle"])
        foe.volatile.stages = [.attack: 2, .speed: 1, .defense: -1]
        var engine = BattleEngine(player: [mon("p", ["ghost", "fighting"], stats: tank, moves: ["spectral-thief"], speed: 150)],
                                  opponent: [foe], seed: 10)
        let events = engine.step()
        #expect(events.contains(.boostsStolen(side: .player, index: 0)))
        #expect(engine.active(.player).volatile.stage(.attack) == 2)
        #expect(engine.active(.player).volatile.stage(.speed) == 1)
        #expect(engine.active(.opponent).volatile.stage(.attack) == 0)
        // Lowered stats stay with the foe.
        #expect(engine.active(.opponent).volatile.stage(.defense) == -1)
    }

    // MARK: Movesets

    private let fighter = [LearnEntry(move: "strength", level: 1), LearnEntry(move: "slam", level: 1),
                           LearnEntry(move: "crunch", level: 1), LearnEntry(move: "swords-dance", level: 1),
                           LearnEntry(move: "nasty-plot", level: 1), LearnEntry(move: "calm-mind", level: 1)]

    @Test func automaticMovesetsOnlyAttackUnlessATrainerSetsUp() {
        let auto = MoveCatalog.moveset(learnset: fighter, level: 50, types: ["normal"])
        #expect(!auto.contains { $0.isStatus })
        let trainer = MoveCatalog.moveset(learnset: fighter, level: 50, types: ["normal"], setup: true)
        #expect(trainer.contains(move("swords-dance")))
        #expect(trainer.count <= 4)
        // Special attacks get Nasty Plot, not Swords Dance.
        let caster = [LearnEntry(move: "psychic", level: 1), LearnEntry(move: "psybeam", level: 1),
                      LearnEntry(move: "swords-dance", level: 1), LearnEntry(move: "nasty-plot", level: 1)]
        #expect(MoveCatalog.moveset(learnset: caster, level: 50, types: ["psychic"], setup: true).contains(move("nasty-plot")))
        // Not with a single attack.
        let one = [LearnEntry(move: "strength", level: 1), LearnEntry(move: "swords-dance", level: 1)]
        #expect(!MoveCatalog.moveset(learnset: one, level: 50, types: ["normal"], setup: true).contains { $0.isStatus })
    }

    @Test func atMostTwoPickedStatusMoves() {
        let picked = MoveCatalog.moveset(learnset: fighter, level: 50, types: ["normal"],
                                         chosen: ["swords-dance", "nasty-plot", "calm-mind", "strength"])
        #expect(picked.filter(\.isStatus).map(\.id) == ["swords-dance", "nasty-plot"])
        #expect(picked.filter { !$0.isStatus }.count == 2)
    }

    @Test func statusMovesReadLikeTheGames() {
        let dance = move("swords-dance")
        #expect(dance.categoryTag == "STA")
        #expect(dance.powerText == "—")
        #expect(dance.statusSummary == "Attack +2")
        #expect(move("natures-madness").powerText == "—")
        #expect(move("strength").statusSummary == nil)
    }

    @Test func oldSavesDecodeWithAnOlderMoveCatalog() throws {
        let state = try JSONDecoder().decode(GameExtrasState.self, from: Data(#"{"candy": 1}"#.utf8))
        #expect(state.learnsetCatalog < MoveCatalog.version)
        #expect(state.learnsetStale.isEmpty)
        #expect(GameExtrasState().learnsetCatalog == MoveCatalog.version)
    }

    @MainActor
    @Test func savedLearnsetsAreReadAgainOnceForTheNewMoves() async throws {
        let (store, _) = try makeStore()
        store.extras.update {
            $0.learnsetCache[4] = [LearnEntry(move: "tackle", level: 1)]
            $0.learnsetCatalog = 1
        }
        store.refreshLearnsetsForNewMoves()
        #expect(store.extras.state.learnsetStale == [4])
        #expect(store.extras.state.learnsetCatalog == MoveCatalog.version)
        // Only once.
        store.extras.update { $0.learnsetStale = [] }
        store.refreshLearnsetsForNewMoves()
        #expect(store.extras.state.learnsetStale.isEmpty)
        // One saved since then is used as it is.
        #expect(await store.learnset(pokemonID: 4) == [LearnEntry(move: "tackle", level: 1)])
    }

    // MARK: Animations

    @Test func everyLegendaryMoveAndStatusMoveHasItsAnimation() {
        for id in SignatureMoves.owners.keys {
            #expect(MoveCatalog.move(id) != nil, "\(id) isn't a battle move")
            #expect(MoveFXLibrary.recipe(for: id) != nil, "\(id) has no animation")
        }
        for (id, _) in MoveCatalog.statusMoves {
            #expect(MoveFXLibrary.recipe(for: id) != nil, "\(id) has no animation")
        }
        // At most one move per Pokémon.
        let owners = Array(SignatureMoves.owners.values)
        #expect(Set(owners).count == owners.count)
        // Ordinary moves keep the usual hit.
        #expect(MoveFXLibrary.recipe(for: "tackle") == nil)
    }

    @Test func animationsFitTheirTime() {
        let ids = Array(SignatureMoves.owners.keys) + MoveCatalog.statusMoves.map(\.id)
        for id in ids {
            guard let recipe = MoveFXLibrary.recipe(for: id) else { continue }
            #expect(recipe.palette.count >= 4, "\(id)")
            #expect(recipe.impact > 0 && recipe.impact < recipe.duration, "\(id)")
            #expect(recipe.duration <= 2, "\(id) is too long")
            for element in recipe.elements {
                let end: Double = switch element {
                case let .charge(_, w, _), let .beam(w, _, _), let .volley(w, _, _, _, _), let .pillars(_, w, _, _, _),
                     let .vortex(_, w, _), let .slashes(w, _), let .rings(_, w, _, _, _, _), let .trail(w),
                     let .bolts(w, _), let .aura(_, w), let .orbit(_, w, _, _), let .streaks(_, w),
                     let .arcs(_, w, _), let .firestorm(w), let .clock(w), let .portal(_, w), let .meteor(w, _),
                     let .vflame(w), let .gust(w, _), let .iceblock(w, _), let .drift(w), let .greatsword(w), let .jabs(w, _),
                     let .darkvoid(w), let .snooze(_, w): w.to
                case let .burst(_, at, _), let .thunderclap(at, _): at
                }
                #expect(end <= recipe.duration, "\(id)")
            }
            // A rush reaches the target when the hit lands.
            if recipe.pose == .dash {
                let peak = recipe.poseWindow.from + 0.7 * (recipe.poseWindow.to - recipe.poseWindow.from)
                #expect(abs(peak - recipe.impact) <= 0.06, "\(id)")
            }
        }
    }

    @Test func legendaryMovesHaveTheirOwnLook() throws {
        // Each of these big moves has a piece nothing else uses.
        let own: [String: (FXElement) -> Bool] = [
            "bolt-strike": { if case .thunderclap = $0 { true } else { false } },
            "blue-flare": { if case .firestorm = $0 { true } else { false } },
            "roar-of-time": { if case .clock = $0 { true } else { false } },
            "shadow-force": { if case .portal = $0 { true } else { false } },
            "dragon-ascent": { if case .meteor = $0 { true } else { false } },
            "v-create": { if case .vflame = $0 { true } else { false } },
            "freeze-shock": { if case .iceblock = $0 { true } else { false } },
            "electro-drift": { if case .drift = $0 { true } else { false } },
            "behemoth-blade": { if case .greatsword = $0 { true } else { false } },
            "plasma-fists": { if case .jabs = $0 { true } else { false } },
            "psystrike": { if case .volley(_, _, _, .converge, _) = $0 { true } else { false } },
            "thousand-arrows": { if case .volley(_, _, _, .rise, _) = $0 { true } else { false } },
            "glaciate": { if case .gust(_, .flake) = $0 { true } else { false } },
            "ice-burn": { if case .gust(_, .flame) = $0 { true } else { false } },
            "dark-void": { if case .darkvoid = $0 { true } else { false } },
        ]
        for (id, test) in own {
            let recipe = try #require(MoveFXLibrary.recipe(for: id))
            #expect(recipe.elements.contains(where: test), "\(id)")
            for other in SignatureMoves.owners.keys where other != id && own[other] == nil {
                #expect(MoveFXLibrary.recipe(for: other)?.elements.contains(where: test) != true, "\(other) borrows \(id)'s look")
            }
        }
    }

    @Test func dragonAscentFliesUpAndComesBack() throws {
        let recipe = try #require(MoveFXLibrary.recipe(for: "dragon-ascent"))
        #expect(recipe.ascent(0).visible == 1)
        // Out of sight while the comet comes down…
        #expect(recipe.ascent(recipe.impact).visible == 0)
        // …and back in place at the end.
        let end = recipe.ascent(recipe.duration)
        #expect(end.lift == 0 && end.visible == 1)
    }

    @Test func animationsPlayAtTheRightMoment() {
        #expect(MoveFXLibrary.trigger(for: "psystrike") == .onHit)
        #expect(MoveFXLibrary.trigger(for: "swords-dance") == .onUse)
        #expect(MoveFXLibrary.trigger(for: "geomancy") == .onCharge)
    }

    @Test func lightCurvesFadeInAndOut() throws {
        let recipe = try #require(MoveFXLibrary.recipe(for: "roar-of-time"))
        #expect(recipe.tintLevel(0) == 0)
        #expect(recipe.tintLevel(recipe.duration) == 0)
        #expect(abs(recipe.tintLevel(recipe.duration / 2) - recipe.tintAmount) < 0.001)
        let flash = try #require(recipe.flash)
        #expect(recipe.flashLevel(flash - 0.01) == 0)
        #expect(abs(recipe.flashLevel(flash) - 0.7) < 0.001)
        #expect(recipe.flashLevel(flash + 0.5) == 0)
        #expect(recipe.shakeOffset(0) == 0)
        #expect(StatFXScene.strength(0) == 0)
        #expect(abs(StatFXScene.strength(StatFXScene.duration / 2) - 1) < 0.001)
        #expect(StatFXScene.strength(StatFXScene.duration) == 0)
    }

    @Test func aRushGoesOutAndComesBack() throws {
        let recipe = try #require(MoveFXLibrary.recipe(for: "v-create"))
        let w = recipe.poseWindow
        #expect(recipe.dashAmount(w.from) == 0)
        #expect(abs(recipe.dashAmount(w.from + 0.7 * (w.to - w.from)) - 1) < 0.001)
        #expect(abs(recipe.dashAmount(w.to)) < 0.001)
    }
}
