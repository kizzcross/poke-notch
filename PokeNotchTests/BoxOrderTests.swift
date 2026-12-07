//
//  BoxOrderTests.swift
//  PokeNotchTests
//
//  The PC Box's orders: Dex, level, newest, name, type and favorites.
//

import Foundation
import SwiftData
import Testing
@testable import PokeNotch

@MainActor
struct BoxOrderTests {
    /// Keeps the in-memory store alive while a test reads its Pokémon.
    private let container: ModelContainer

    init() throws {
        container = try Persistence.makeContainer(inMemory: true)
    }

    /// Bulbasaur, Charmander, Squirtle, Pikachu and a second Pikachu, in Dex order.
    private func box() -> [OwnedPokemon] {
        let context = ModelContext(container)
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        let mons = [
            OwnedPokemon(pokemonID: 1, speciesID: 1, name: "Bulbasaur", level: 12,
                         acquiredAt: day, types: ["grass", "poison"]),
            OwnedPokemon(pokemonID: 4, speciesID: 4, name: "Charmander", level: 30,
                         acquiredAt: day.addingTimeInterval(300), favorite: true, types: ["fire"]),
            OwnedPokemon(pokemonID: 7, speciesID: 7, name: "Squirtle", nickname: "Aqua", level: 12,
                         acquiredAt: day.addingTimeInterval(100), types: ["water"]),
            OwnedPokemon(pokemonID: 25, speciesID: 25, name: "Pikachu", level: 5,
                         acquiredAt: day.addingTimeInterval(200), types: ["electric"]),
            OwnedPokemon(pokemonID: 25, speciesID: 25, name: "Pikachu", level: 3,
                         acquiredAt: day.addingTimeInterval(400), favorite: true, types: ["electric"]),
        ]
        mons.forEach(context.insert)
        return mons
    }

    private func names(_ mons: [OwnedPokemon]) -> [String] { mons.map { "\($0.displayName) \($0.level)" } }

    @Test func dexIsTheGamesOrder() {
        let mons = box()
        #expect(names(BoxOrder.dex.apply(mons)) == names(mons))
    }

    @Test func levelPutsTheStrongestFirstAndTiesKeepTheDex() {
        let mons = box()
        #expect(names(BoxOrder.level.apply(mons)) == ["Charmander 30", "Bulbasaur 12", "Aqua 12", "Pikachu 5", "Pikachu 3"])
    }

    @Test func newestPutsTheLastCatchFirst() {
        let mons = box()
        #expect(names(BoxOrder.newest.apply(mons)) == ["Pikachu 3", "Charmander 30", "Pikachu 5", "Aqua 12", "Bulbasaur 12"])
    }

    @Test func nameUsesTheNickname() {
        let mons = box()
        #expect(names(BoxOrder.name.apply(mons)) == ["Aqua 12", "Bulbasaur 12", "Charmander 30", "Pikachu 5", "Pikachu 3"])
    }

    @Test func typeFollowsTheGamesTypeOrder() {
        let mons = box()
        // Fire, Water, Electric, Grass (Normal → Fairy).
        #expect(names(BoxOrder.type.apply(mons)) == ["Charmander 30", "Aqua 12", "Pikachu 5", "Pikachu 3", "Bulbasaur 12"])
    }

    @Test func favoritesComeFirst() {
        let mons = box()
        #expect(names(BoxOrder.favorites.apply(mons)) == ["Charmander 30", "Pikachu 3", "Bulbasaur 12", "Aqua 12", "Pikachu 5"])
    }

    @Test func theButtonStepsThroughEveryOrder() {
        var order = BoxOrder.dex
        var seen: [BoxOrder] = []
        for _ in BoxOrder.allCases {
            seen.append(order)
            order = order.next
        }
        #expect(order == .dex)
        #expect(Set(seen).count == BoxOrder.allCases.count)
    }
}
