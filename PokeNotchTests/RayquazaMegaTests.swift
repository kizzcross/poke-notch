import Foundation
import Testing
@testable import PokeNotch

/// Rayquaza Mega Evolves by knowing Dragon Ascent, not with a stone (as in the games).
@MainActor
struct RayquazaMegaTests {
    private let form = MegaForm(formName: "rayquaza-mega", pokemonID: 10079, displayName: "Mega Rayquaza",
                                types: ["dragon", "flying"], stats: .fallback, spritePath: "/tmp/mega-rayquaza.png",
                                shinySpritePath: nil, stoneName: "Dragon Ascent", stoneSlug: nil)

    private let learnset = [LearnEntry(move: "dragon-ascent", level: 1), LearnEntry(move: "dragon-claw", level: 1),
                            LearnEntry(move: "extreme-speed", level: 1), LearnEntry(move: "fly", level: 1),
                            LearnEntry(move: "dragon-pulse", level: 1)]

    private func rayquaza(learnset: [LearnEntry]?) throws -> (GameStore, OwnedPokemon) {
        let (store, ctx) = try makeStore()
        let mon = addMon(ctx, level: 72, speciesID: 384, types: ["dragon", "flying"])
        store.setActive(mon)
        store.extras.update {
            $0.mega.forms[384] = [self.form]
            $0.mega.hasRing = true
            $0.learnsetCache[384] = learnset
        }
        store.setAffection(230, for: mon.uuid)
        return (store, mon)
    }

    @Test func dragonAscentIsAMoveNotAStone() {
        #expect(MegaRules.requiredMove(forForm: "rayquaza-mega") == "dragon-ascent")
        #expect(MegaRules.requiredMove(forForm: "lucario-mega") == nil)
        #expect(MegaRules.block(hasRing: true, form: form, hasStone: false, affection: 255, gauge: 1, active: false)
                == .noMove("Dragon Ascent"))
        #expect(MegaRules.Block.noMove("Dragon Ascent").message == "Must know Dragon Ascent.")
    }

    @Test func knowingDragonAscentUnlocksItsMega() async throws {
        let (store, mon) = try rayquaza(learnset: learnset)
        // The game picks its moves: Dragon Ascent is among them, and no stone is needed.
        #expect(!store.hasStone(form))
        #expect(store.knowsMove("dragon-ascent", mon: mon))
        #expect(store.hasMegaKey(form, for: mon))
        #expect(store.megaBlock(for: mon) == .gaugeNotFull(0))
        #expect(await store.battleMegaTransform(for: mon, level: 72)?.name == "Mega Rayquaza")
    }

    @Test func fourMovesWithoutDragonAscentBlockIt() async throws {
        let (store, mon) = try rayquaza(learnset: learnset)
        store.setChosenMoves(["dragon-claw", "extreme-speed", "fly", "dragon-pulse"], for: mon)
        #expect(!store.hasMegaKey(form, for: mon))
        #expect(store.megaBlock(for: mon) == .noMove("Dragon Ascent"))
        #expect(await store.battleMegaTransform(for: mon, level: 72) == nil)

        store.setChosenMoves(["dragon-claw", "dragon-ascent"], for: mon)
        #expect(store.megaBlock(for: mon) == .gaugeNotFull(0))
        #expect(await store.battleMegaTransform(for: mon, level: 72) != nil)
    }

    @Test func stillNeedsTheBond() async throws {
        let (store, mon) = try rayquaza(learnset: learnset)
        store.setAffection(62, for: mon.uuid)
        #expect(store.megaBlock(for: mon) == .weakBond(62))
        #expect(await store.battleMegaTransform(for: mon, level: 72) == nil)
    }

    @Test func unknownMovesUntilTheLearnsetLoads() throws {
        let (store, mon) = try rayquaza(learnset: nil)
        #expect(store.megaBlock(for: mon) == .noMove("Dragon Ascent"))
    }
}
