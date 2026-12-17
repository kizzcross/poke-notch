//
//  LeagueHomeLayoutTests.swift
//  PokeNotchTests
//
//  The League home always fits the narrowest notch: the Bond row (hearts and the
//  Mega slot, in every state) fits the standing, and the line under your room fits
//  the room. Something too wide pushes its whole column out of its frame.
//

import AppKit
import SwiftUI
import Testing
@testable import PokeNotch

@MainActor
struct LeagueHomeLayoutTests {
    private func form() -> MegaForm {
        MegaForm(formName: "lucario-mega", pokemonID: 10059, displayName: "Mega Lucario", types: ["fighting", "steel"],
                 stats: .fallback, spritePath: "/tmp/mega.png", shinySpritePath: "/tmp/mega-shiny.png",
                 stoneName: "Lucarionite", stoneSlug: "lucarionite")
    }

    /// Every way the Mega slot can look, from nothing to a running Mega Surge.
    enum MegaSlot: CaseIterable { case none, needsStone, weakBond, gauge, ready, surge }

    private func store(_ slot: MegaSlot) throws -> (GameStore, OwnedPokemon) {
        let (store, ctx) = try makeStore()
        let partner = addMon(ctx, level: 70, speciesID: 448, types: ["fighting", "steel"])
        store.setActive(partner)
        store.setAffection(255, for: partner.uuid)
        guard slot != .none else { return (store, partner) }
        store.extras.update {
            $0.mega.forms[448] = [self.form()]
            $0.mega.hasRing = true
        }
        guard slot != .needsStone else { return (store, partner) }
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
        return (store, partner)
    }

    private func width<V: View>(_ view: V, in space: CGFloat, height: CGFloat) -> CGFloat {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: space, height: height)).width
    }

    @Test func aRowTakesItsChromePlusItsValue() {
        let row = InfoLine(label: "Partner", labelWidth: LeagueHomeLayout.label, index: 0) {
            Color.clear.frame(width: 100, height: 5)
        }
        #expect(NSHostingView(rootView: row).fittingSize.width == InfoLine<EmptyView>.chrome(labelWidth: LeagueHomeLayout.label) + 100)
    }

    /// At its own size (a button squeezed into less space cuts its label short, so
    /// "fits when proposed less" proves nothing), and no taller than the row.
    @Test(arguments: MegaSlot.allCases)
    func theBondRowFitsTheStanding(_ slot: MegaSlot) throws {
        let (store, partner) = try store(slot)
        let bond = NSHostingView(rootView: PartnerBond(partner: partner).font(.poke(10)).environmentObject(store)).fittingSize
        #expect(bond.width <= LeagueHomeLayout.value, "\(slot): \(bond.width) pt in \(LeagueHomeLayout.value)")
        #expect(bond.height <= 17, "\(slot): \(bond.height) pt tall in a 17 pt row")
    }

    @Test func theLineUnderYourRoomFitsIt() {
        let space = LeagueHomeLayout.room - 2 * GymScene.footerInset
        var full = GymBuild()
        full.levels = Dictionary(uniqueKeysWithValues: GymPart.allCases.map { ($0.rawValue, GymPart.maxLevel) })
        full.statue = true
        for type in ["electric", "psychic", "fighting"] {
            let gym = PlayerGym(name: "Test Gym", type: type, badgeName: "B", badgeArt: 1, look: 0,
                                foundedAt: Date(), replacedLeaderID: "")
            for build in [GymBuild(), full] {
                let w = width(GymFooter(gym: gym, build: build), in: space, height: 18)
                #expect(w <= space, "\(type) · level \(build.gymLevel): \(w) pt in \(space)")
            }
        }
    }
}
