//
//  LegendChoiceTests.swift
//  PokeNotchTests
//
//  A new Champion chooses the region's legend (Ho-Oh or Lugia…), and a rematch
//  against a stronger Elite Four brings the ones not taken.
//

import Foundation
import SwiftData
import Testing
@testable import PokeNotch

struct LegendChoiceCatalogTests {
    @Test func everyPairedRegionHasItsLegends() {
        #expect(!LegendChoiceCatalog.hasChoice(.kanto))
        #expect(LegendChoiceCatalog.scene(.kanto) == nil)
        for region in GymRegion.allCases where region != .kanto {
            let scene = LegendChoiceCatalog.scene(region)
            let legends = scene?.legends ?? []
            #expect((2...3).contains(legends.count), "\(region)")
            #expect(scene?.isRematch == false)
            // The legend it gave before stays one of the options.
            #expect(legends.contains { $0.speciesID == LeagueRules.prizeLegendary(region) }, "\(region)")
            for legend in legends {
                #expect(PokemonPool.legendaryIDs.contains(legend.speciesID), "\(legend.name)")
                #expect(GymBackdropArt.isValidArt(legend.art), "\(legend.name)")
                #expect(!legend.types.isEmpty && !legend.version.isEmpty)
                // The dialogue names every one of them on the line where they appear.
                #expect(scene?.intro[scene?.revealLine ?? 0].contains(legend.name) == true, "\(legend.name)")
            }
            #expect(scene?.intro.count == 4)
        }
        #expect(LegendChoiceCatalog.legends(.johto).map(\.name) == ["Ho-Oh", "Lugia"])
        #expect(LegendChoiceCatalog.legends(.hoenn).map(\.name) == ["Groudon", "Kyogre", "Rayquaza"])
        #expect(LegendChoiceCatalog.legends(.sinnoh).map(\.name) == ["Dialga", "Palkia", "Giratina"])
    }

    @Test func aRematchBringsTheOnesNotTaken() throws {
        let lugia = try #require(LegendChoiceCatalog.scene(.johto, taken: [250]))
        #expect(lugia.legends.map(\.name) == ["Lugia"])
        #expect(lugia.isRematch && lugia.isLast)
        #expect(lugia.prompt == "Lugia wants to travel with you!")
        #expect(lugia.intro[lugia.revealLine].contains("Lugia"))
        #expect(LegendChoiceCatalog.scene(.johto, taken: [249, 250]) == nil)

        let hoenn = try #require(LegendChoiceCatalog.scene(.hoenn, taken: [383]))
        #expect(hoenn.legends.map(\.name) == ["Kyogre", "Rayquaza"])
        #expect(hoenn.isRematch && !hoenn.isLast)
        #expect(hoenn.intro[hoenn.revealLine].contains("Kyogre and Rayquaza"))
    }

    @Test func eachRematchIsALittleStronger() {
        #expect(LegendChoiceCatalog.rematchTraining(taken: 0) == 0)
        #expect(abs(LegendChoiceCatalog.rematchTraining(taken: 1) - 0.05) < 1e-9)
        #expect(abs(LegendChoiceCatalog.rematchTraining(taken: 2) - 0.10) < 1e-9)
    }

    @Test func theScreenPagesThroughTheDialogue() throws {
        let scene = try #require(LegendChoiceCatalog.scene(.johto))
        var phase = LegendChoicePhase.intro(0)
        #expect(!phase.revealed(in: scene))
        #expect(phase.text(in: scene, chosen: nil) == scene.intro[0])
        var steps = 0
        while phase != .choose, let next = phase.advanced(in: scene) { phase = next; steps += 1 }
        #expect(steps == scene.intro.count)
        #expect(LegendChoicePhase.intro(2).revealed(in: scene))
        #expect(phase.text(in: scene, chosen: nil) == "Which legend will you take with you?")
        let lugia = scene.legends[1]
        #expect(phase.text(in: scene, chosen: lugia) == "Lugia, the guardian of the seas.")
        #expect(LegendChoicePhase.confirm.text(in: scene, chosen: lugia)
                == "So it's Lugia, the guardian of the seas? Ho-Oh will wait for your rematch.")
        let hoenn = try #require(LegendChoiceCatalog.scene(.hoenn))
        #expect(hoenn.confirm(hoenn.legends[2]) == "So it's Rayquaza, who rules the sky above? The others will wait for your rematch.")
        #expect(LegendChoicePhase.answered(0).advanced(in: scene) == .answered(1))
        #expect(LegendChoicePhase.answered(1).advanced(in: scene) == nil)
    }

    @Test func itWaitsForTheLeagueToEndAndComesBeforeTheRest() {
        func showing(fighting: Bool = false, challenge: Bool = false, evolution: Bool = false, hatch: Bool = false,
                     legend: Bool = false, encounter: Bool = false) -> NotchCard {
            NotchCard.showing(fighting: fighting, challenge: challenge, evolution: evolution, hatch: hatch,
                              legendChoice: legend, encounter: encounter, eventDetail: true, music: true)
        }
        #expect(showing(legend: true) == .legendChoice)
        #expect(showing(challenge: true, legend: true, encounter: true) == .legendChoice)
        #expect(showing(evolution: true, legend: true) == .evolution)
        #expect(showing(hatch: true, legend: true) == .hatch)
        #expect(showing(fighting: true, challenge: true, legend: true) == .challenge)
        #expect(NotchCard.legendChoice.isGameMoment)
        #expect(NotchCard.legendChoice.size(expandedWidth: 540, expandedHeight: 200)
                == NotchCard.home.size(expandedWidth: 540, expandedHeight: 200))
    }

    @Test func anOldSaveDecodesWithNothingWaiting() throws {
        let decoded = try JSONDecoder().decode(GameExtrasState.self, from: Data(#"{"candy": 3}"#.utf8))
        #expect(decoded.legendChoice == nil)
        #expect(decoded.legendsTaken.isEmpty)
        var state = GameExtrasState()
        state.legendChoice = "johto"
        state.legendsTaken = ["johto": [249]]
        let back = try JSONDecoder().decode(GameExtrasState.self, from: JSONEncoder().encode(state))
        #expect(back.legendChoice == "johto")
        #expect(back.legendsTaken == ["johto": [249]])
    }
}

@MainActor
struct LegendChoiceGameTests {
    /// An offline PokéAPI (nothing answers), so the legend is an offline placeholder.
    private static func offlineRepository() -> PokemonRepository {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pokenotch-legend-\(UUID().uuidString)",
                                                                                   isDirectory: true)
        return PokemonRepository(api: PokeAPIClient(transport: StubTransport([:]),
                                                    cache: PokeAPICache(directory: folder.appendingPathComponent("api", isDirectory: true))),
                                 sprites: SpriteCache(transport: StubTransport([:]),
                                                      root: folder.appendingPathComponent("sprites", isDirectory: true)))
    }

    private func game() throws -> GameStore {
        let ctx = ModelContext(try Persistence.makeContainer(inMemory: true))
        ctx.insert(GameSettings())
        ctx.insert(PlayerProgress())
        try ctx.save()
        return GameStore(context: ctx, repository: Self.offlineRepository(), extras: makeTestExtras(),
                         defaults: makeTestDefaults())
    }

    /// Beats the region's Champion (the title is recorded first, as the League does).
    private func win(_ store: GameStore, _ region: GymRegion) -> String? {
        let first = !store.isChampion(region)
        store.extras.update { $0.champions.insert(region.rawValue) }
        return store.awardChampionLegend(region, firstTitle: first)
    }

    @Test func aNewChampionChoosesAndTheChoiceComesForTheMasterBall() async throws {
        let store = try game()
        let page = win(store, .johto)
        #expect(page == "Something is stirring… The legends of Johto have come to meet the new Champion!")
        let scene = try #require(store.pendingLegendChoice)
        #expect(scene.legends.map(\.speciesID) == [250, 249])
        #expect(!scene.isRematch)
        #expect(store.pendingEncounters().isEmpty, "nothing appears before you choose")
        #expect(store.legendsWaiting(.johto).count == 2)

        // Not one of Johto's: ignored.
        await store.chooseLegend(150)
        #expect(store.pendingLegendChoice != nil)
        #expect(store.pendingEncounters().isEmpty)

        await store.chooseLegend(249)
        #expect(store.pendingLegendChoice == nil)
        #expect(store.extras.state.legendsTaken["johto"] == [249])
        let lugia = try #require(store.currentEncounter)
        #expect(lugia.speciesID == 249)
        #expect(store.isChampionPrize(lugia), "caught with the Master Ball")
        #expect(store.encounterLevel(lugia) == WildLevels.championPrizeLevel(.johto))
    }

    @Test func theOneYouLeftWaitsForAStrongerRematch() async throws {
        let store = try game()
        _ = win(store, .johto)
        await store.chooseLegend(249)
        #expect(store.legendsWaiting(.johto).map(\.name) == ["Ho-Oh"])
        #expect(abs(store.legendRematchTraining(.johto) - 0.05) < 1e-9)

        let page = win(store, .johto)
        #expect(page == "Something is stirring… Ho-Oh has come to meet the Champion!")
        let scene = try #require(store.pendingLegendChoice)
        #expect(scene.isRematch && scene.isLast)
        #expect(scene.legends.map(\.speciesID) == [250])
        await store.chooseLegend(250)
        #expect(Set(store.extras.state.legendsTaken["johto"] ?? []) == [249, 250])

        // Both taken: a title defense is a normal one again.
        #expect(store.legendsWaiting(.johto).isEmpty)
        #expect(store.legendRematchTraining(.johto) == 0)
        #expect(win(store, .johto) == nil)
        #expect(store.pendingLegendChoice == nil)
    }

    @Test func threeLegendsTakeTwoRematches() async throws {
        let store = try game()
        _ = win(store, .hoenn)
        await store.chooseLegend(384)
        #expect(store.legendsWaiting(.hoenn).map(\.name) == ["Groudon", "Kyogre"])
        _ = win(store, .hoenn)
        #expect(store.pendingLegendChoice?.legends.count == 2)
        await store.chooseLegend(382)
        #expect(abs(store.legendRematchTraining(.hoenn) - 0.10) < 1e-9, "the second rematch is stronger still")
        _ = win(store, .hoenn)
        await store.chooseLegend(383)
        #expect(store.legendsWaiting(.hoenn).isEmpty)
    }

    /// A save that became Champion before the choice got the region's cover
    /// legend (Ho-Oh): its next win brings Lugia.
    @Test func aChampionFromBeforeGetsTheOtherOne() async throws {
        let store = try game()
        store.extras.update { $0.champions.insert("johto") }
        #expect(store.legendsTaken(.johto) == [250])
        #expect(store.legendsWaiting(.johto).map(\.name) == ["Lugia"])
        #expect(store.pendingLegendChoice == nil, "nothing waits until the rematch is won")

        #expect(win(store, .johto) == "Something is stirring… Lugia has come to meet the Champion!")
        await store.chooseLegend(249)
        #expect(Set(store.extras.state.legendsTaken["johto"] ?? []) == [249, 250])
        #expect(store.currentEncounter?.speciesID == 249)
    }

    @Test func kantoStillGivesMewtwoRightAway() throws {
        let store = try game()
        #expect(win(store, .kanto) == "Something is stirring… A legendary Pokémon has appeared before the new Champion!")
        #expect(store.pendingLegendChoice == nil)
        #expect(store.legendsWaiting(.kanto).isEmpty)
        #expect(win(store, .kanto) == nil, "a title defense brings no other legend")
    }
}
