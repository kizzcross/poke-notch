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

    /// Charizard, Pikachu, Eevee, Mewtwo and Mew, in Dex order.
    private func rarities() -> [OwnedPokemon] {
        let context = ModelContext(container)
        let mons = [(6, "Charizard"), (25, "Pikachu"), (133, "Eevee"), (150, "Mewtwo"), (151, "Mew")].map {
            OwnedPokemon(pokemonID: $0.0, speciesID: $0.0, name: $0.1, level: 50)
        }
        mons.forEach(context.insert)
        return mons
    }

    @Test func legendariesMythicalsOrStartersComeFirst() {
        let mons = rarities()
        #expect(names(BoxOrder.legendary.apply(mons)) == ["Mewtwo 50", "Charizard 50", "Pikachu 50", "Eevee 50", "Mew 50"])
        #expect(names(BoxOrder.mythical.apply(mons)) == ["Mew 50", "Charizard 50", "Pikachu 50", "Eevee 50", "Mewtwo 50"])
        // A starter's evolutions count as starters (Charizard).
        #expect(names(BoxOrder.starter.apply(mons)) == ["Charizard 50", "Pikachu 50", "Eevee 50", "Mewtwo 50", "Mew 50"])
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

/// Managing the party from the PC Box, like the games: withdraw, deposit, swap.
@MainActor
struct BoxPartyTests {
    /// A partner and five more: a full party, plus one in the Box.
    private func fullParty() throws -> (GameStore, [OwnedPokemon], OwnedPokemon) {
        let (store, ctx) = try makeStore()
        let partner = addMon(ctx, level: 20, speciesID: 25)
        store.setActive(partner)
        var party = [partner]
        for i in 0..<5 {
            let mon = addMon(ctx, level: 10, speciesID: 1 + i)
            store.setInTeam(mon, true)
            party.append(mon)
        }
        return (store, party, addMon(ctx, level: 5, speciesID: 150))
    }

    @Test func theNewcomerTakesThePlaceOfTheOneThatGoesToTheBox() throws {
        let (store, party, mewtwo) = try fullParty()
        #expect(store.isTeamFull)
        let order = store.teamMembers().map(\.uuid)
        let outgoing = party[3]
        let place = try #require(order.firstIndex(of: outgoing.uuid))
        #expect(store.swapPartyMember(outgoing, for: mewtwo))
        #expect(mewtwo.inTeam && !outgoing.inTeam)
        #expect(store.teamCount == 6)
        #expect(store.teamMembers()[place].uuid == mewtwo.uuid)
    }

    @Test func thePartnerStaysInTheParty() throws {
        let (store, party, mewtwo) = try fullParty()
        #expect(!store.swapPartyMember(party[0], for: mewtwo))
        #expect(party[0].inTeam && !mewtwo.inTeam)
        // Nor can someone already in the party come "from the Box".
        #expect(!store.swapPartyMember(party[1], for: party[2]))
    }

    @Test func depositThenWithdraw() throws {
        let (store, party, mewtwo) = try fullParty()
        #expect(!store.setInTeam(mewtwo, true))   // full
        #expect(store.setInTeam(party[5], false)) // deposit
        #expect(store.setInTeam(mewtwo, true))    // withdraw
        #expect(store.teamMembers().contains { $0.uuid == mewtwo.uuid })
    }

    @Test func partyOrderPutsYourPartyFirstInPartyOrder() throws {
        let (store, party, mewtwo) = try fullParty()
        let ordered = BoxOrder.party.apply(store.ownedInDexOrder(), party: store.teamMembers().map(\.uuid))
        #expect(ordered.prefix(6).map(\.uuid) == store.teamMembers().map(\.uuid))
        #expect(ordered.last?.uuid == mewtwo.uuid)
        #expect(Set(ordered.prefix(6).map(\.uuid)) == Set(party.map(\.uuid)))
    }
}
