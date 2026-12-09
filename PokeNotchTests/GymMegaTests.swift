//
//  GymMegaTests.swift
//  PokeNotchTests
//
//  Mega Evolving from your own League gym: the partner walks around in its Mega
//  form (at the form's height) once the sequence bursts, and raids get the boost.
//

import Foundation
import Testing
@testable import PokeNotch

@MainActor
struct GymMegaTests {
    private func lucarioForm() -> MegaForm {
        MegaForm(formName: "lucario-mega", pokemonID: 10059, displayName: "Mega Lucario", types: ["fighting", "steel"],
                 stats: .fallback, spritePath: "/tmp/mega.png", shinySpritePath: "/tmp/mega-shiny.png",
                 stoneName: "Lucarionite", stoneSlug: "lucarionite")
    }

    /// A store whose partner Lucario is ready to Mega Evolve, plus a second walker.
    private func readyStore() throws -> (GameStore, OwnedPokemon, OwnedPokemon) {
        let (store, ctx) = try makeStore()
        let lucario = addMon(ctx, level: 40, speciesID: 448, types: ["fighting", "steel"])
        lucario.spriteLocalPath = "/tmp/lucario.png"
        let other = addMon(ctx, level: 40, speciesID: 25, types: ["electric"])
        other.spriteLocalPath = "/tmp/pikachu.png"
        store.setActive(lucario)
        store.extras.update {
            $0.mega.forms[448] = [self.lucarioForm()]
            $0.mega.hasRing = true
        }
        store.grantMegaStone(lucarioForm(), reason: "Test.")
        store.setAffection(230, for: lucario.uuid)
        store.fillMegaGauge(characters: 6_000)
        return (store, lucario, other)
    }

    @Test func thePartnerWalksInItsMegaFormDuringASurge() throws {
        let (store, lucario, other) = try readyStore()
        let start = Date()
        #expect(store.gymLook(of: lucario, now: start) == ("/tmp/lucario.png", 448))

        #expect(store.activateMega(now: start))
        // Before the sequence bursts it's still the plain Lucario…
        #expect(store.gymLook(of: lucario, revealed: false, now: start) == ("/tmp/lucario.png", 448))
        // …then the Mega sprite, and the form's id so its own height is used.
        #expect(store.gymLook(of: lucario, now: start) == ("/tmp/mega.png", 10059))
        // Nobody else changes.
        #expect(store.gymLook(of: other, now: start) == ("/tmp/pikachu.png", 25))

        let end = start.addingTimeInterval(MegaRules.surgeDuration(level: 1) + 1)
        #expect(store.gymLook(of: lucario, now: end) == ("/tmp/lucario.png", 448))
    }

    @Test func aShinyPartnerUsesTheShinyMegaSprite() throws {
        let (store, lucario, _) = try readyStore()
        lucario.isShiny = true
        let start = Date()
        #expect(store.activateMega(now: start))
        #expect(store.gymLook(of: lucario, now: start) == ("/tmp/mega-shiny.png", 10059))
    }

    @Test func raidsHitHarderWhileTheMegaLasts() throws {
        let (store, _, _) = try readyStore()
        let now = Date()
        store.extras.update {
            $0.raid = RaidState(bossSpeciesID: 6, bossName: "Charizard", bossTypes: ["fire", "flying"], stars: 3,
                                maxHP: 22_000, hp: 22_000, startedAt: now, endsAt: now.addingTimeInterval(3600))
        }
        let plain = store.raidMultiplier()
        #expect(store.megaRaidBoost(now: now) == 1)

        #expect(store.activateMega())
        #expect(store.megaRaidBoost() == MegaRules.raidDamageBoost)
        #expect(abs(store.raidMultiplier() - plain * MegaRules.raidDamageBoost) < 0.0001)

        let end = Date().addingTimeInterval(MegaRules.surgeDuration(level: 1) + 1)
        #expect(store.megaRaidBoost(now: end) == 1)
    }
}
