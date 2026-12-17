//
//  GymFooterTests.swift
//  PokeNotchTests
//
//  The line under your room always fits it: whatever your rank, stars and your
//  partner's Mega slot, nothing pushes the room out of its frame, under your standing.
//

import AppKit
import SwiftUI
import Testing
@testable import PokeNotch

@MainActor
struct GymFooterTests {
    private let space = GymScene.width - 2 * GymScene.footerInset

    private func form() -> MegaForm {
        MegaForm(formName: "lucario-mega", pokemonID: 10059, displayName: "Mega Lucario", types: ["fighting", "steel"],
                 stats: .fallback, spritePath: "/tmp/mega.png", shinySpritePath: "/tmp/mega-shiny.png",
                 stoneName: "Lucarionite", stoneSlug: "lucarionite")
    }

    /// Every way the Mega slot can look, from nothing to a running Mega Surge.
    enum MegaSlot: CaseIterable { case none, needsStone, weakBond, gauge, ready, surge }

    private func store(_ slot: MegaSlot) throws -> GameStore {
        let (store, ctx) = try makeStore()
        let partner = addMon(ctx, level: 70, speciesID: 448, types: ["fighting", "steel"])
        store.setActive(partner)
        store.setAffection(255, for: partner.uuid)
        guard slot != .none else { return store }
        store.extras.update {
            $0.mega.forms[448] = [self.form()]
            $0.mega.hasRing = true
        }
        guard slot != .needsStone else { return store }
        store.grantMegaStone(form(), reason: "Test.")
        switch slot {
        case .weakBond: store.setAffection(0, for: partner.uuid)
        case .gauge: store.fillMegaGauge(characters: 500)
        case .ready: store.fillMegaGauge(characters: 6_000)
        case .surge:
            store.fillMegaGauge(characters: 6_000)
            #expect(store.activateMega())
        case .none, .needsStone: break
        }
        return store
    }

    /// The longest of everything: ELITE FOUR, five stars, the widest type label.
    private func width(_ slot: MegaSlot, rank: LeagueRank, stars: Bool) throws -> CGFloat {
        let gym = PlayerGym(name: "Test Gym", type: "electric", badgeName: "B", badgeArt: 1, look: 0,
                            foundedAt: Date(), replacedLeaderID: "")
        var build = GymBuild()
        if stars {
            build.levels = Dictionary(uniqueKeysWithValues: GymPart.allCases.map { ($0.rawValue, 3) })
            build.statue = true
        }
        let footer = GymFooter(gym: gym, rank: rank, build: build).environmentObject(try store(slot))
        return NSHostingController(rootView: footer).sizeThatFits(in: CGSize(width: space, height: 18)).width
    }

    @Test(arguments: MegaSlot.allCases)
    func theFooterFitsTheRoom(_ slot: MegaSlot) throws {
        for rank in [LeagueRank.gymLeader, .eliteFour, .champion] {
            for stars in [false, true] {
                let w = try width(slot, rank: rank, stars: stars)
                #expect(w <= space, "\(slot) · \(rank) · stars \(stars): \(w) pt in \(space)")
            }
        }
    }
}
