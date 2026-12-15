//
//  BoxOrderTests.swift
//  PokeNotchTests
//
//  The PC Box's orders (Dex, level, newest, name, type, favorites, legendaries,
//  mythicals, starters) and the PC's hand, which moves Pokémon between the party
//  and the Box.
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

    @Test func theTypeFilterKeepsEitherTypeInTheBoxOrder() {
        let mons = box()
        // Bulbasaur is Grass/Poison: it shows under either type.
        #expect(names(BoxTypeFilter.apply(mons, type: "poison")) == ["Bulbasaur 12"])
        #expect(names(BoxTypeFilter.apply(mons, type: "grass")) == ["Bulbasaur 12"])
        // The Box's order stays (highest level first here).
        #expect(names(BoxTypeFilter.apply(BoxOrder.level.apply(mons), type: "electric")) == ["Pikachu 5", "Pikachu 3"])
        #expect(BoxTypeFilter.apply(mons, type: "dragon").isEmpty)
        // No type: everyone.
        #expect(names(BoxTypeFilter.apply(mons, type: nil)) == names(mons))
    }

    @Test func theTypeBarCountsBothTypesOfADualType() {
        let counts = BoxTypeFilter.counts(box())
        #expect(counts == ["grass": 1, "poison": 1, "fire": 1, "water": 1, "electric": 2])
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

    // MARK: The hand (Move Pokémon)

    @Test func aBoxPokemonDroppedOnAPartyMemberTakesItsPlace() throws {
        let (store, party, mewtwo) = try fullParty()
        let place = try #require(store.teamMembers().firstIndex { $0.uuid == party[2].uuid })
        #expect(store.letGo(mewtwo, on: party[2], toParty: true) == .placed)
        #expect(store.teamMembers()[place].uuid == mewtwo.uuid)
        #expect(!party[2].inTeam)
    }

    @Test func aPartyMemberDroppedOnABoxPokemonSwapsWithIt() throws {
        let (store, party, mewtwo) = try fullParty()
        let place = try #require(store.teamMembers().firstIndex { $0.uuid == party[4].uuid })
        #expect(store.letGo(party[4], on: mewtwo, toParty: false) == .placed)
        #expect(store.teamMembers()[place].uuid == mewtwo.uuid)
        #expect(!party[4].inTeam)
    }

    @Test func thePartnerNeverLeavesThePartyByHand() throws {
        let (store, party, mewtwo) = try fullParty()
        let before = store.teamMembers().map(\.uuid)
        if case .refused = store.letGo(party[0], on: mewtwo, toParty: false) {} else { Issue.record("partner swapped out") }
        if case .refused = store.letGo(mewtwo, on: party[0], toParty: true) {} else { Issue.record("partner replaced") }
        if case .refused = store.letGo(party[0], on: nil, toParty: false) {} else { Issue.record("partner deposited") }
        #expect(store.teamMembers().map(\.uuid) == before)
        #expect(!mewtwo.inTeam)
    }

    @Test func dropOnTheBoxDepositsAndOnAFreeSlotWithdraws() throws {
        let (store, party, mewtwo) = try fullParty()
        if case .refused = store.letGo(mewtwo, on: nil, toParty: true) {} else { Issue.record("joined a full party") }
        #expect(store.letGo(party[5], on: nil, toParty: false) == .placed)
        #expect(!party[5].inTeam)
        #expect(store.letGo(mewtwo, on: nil, toParty: true) == .placed)
        #expect(mewtwo.inTeam)
    }

    @Test func twoPartyMembersTradePlaces() throws {
        let (store, party, _) = try fullParty()
        let before = store.teamMembers().map(\.uuid)
        let i = try #require(before.firstIndex(of: party[1].uuid))
        let j = try #require(before.firstIndex(of: party[3].uuid))
        #expect(store.letGo(party[1], on: party[3], toParty: true) == .placed)
        var expected = before
        expected.swapAt(i, j)
        #expect(store.teamMembers().map(\.uuid) == expected)
    }

    @Test func boxOnBoxOrOnItselfPutsItBack() throws {
        let (store, party, mewtwo) = try fullParty()
        let (_, ctx) = try makeStore()
        let other = addMon(ctx, speciesID: 151)
        #expect(store.letGo(mewtwo, on: other, toParty: false) == .putBack)
        #expect(store.letGo(party[2], on: party[2], toParty: true) == .putBack)
        #expect(store.letGo(mewtwo, on: nil, toParty: false) == .putBack)
    }

    @Test func partyOrderPutsYourPartyFirstInPartyOrder() throws {
        let (store, party, mewtwo) = try fullParty()
        let ordered = BoxOrder.party.apply(store.ownedInDexOrder(), party: store.teamMembers().map(\.uuid))
        #expect(ordered.prefix(6).map(\.uuid) == store.teamMembers().map(\.uuid))
        #expect(ordered.last?.uuid == mewtwo.uuid)
        #expect(Set(ordered.prefix(6).map(\.uuid)) == Set(party.map(\.uuid)))
    }
}
