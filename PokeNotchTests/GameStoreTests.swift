//
//  GameStoreTests.swift
//  PokeNotchTests
//
//  Integration tests over the real SwiftData store (in-memory) for team rules,
//  slots, prestige, expeditions, and capture — no network (never calls resolve).
//

import Foundation
import SwiftData
import Testing
@testable import PokeNotch

@MainActor
func makeStore() throws -> (GameStore, ModelContext) {
    let container = try Persistence.makeContainer(inMemory: true)
    let context = ModelContext(container)
    context.insert(GameSettings())
    context.insert(PlayerProgress())
    try context.save()
    return (GameStore(context: context, extras: makeTestExtras(), defaults: makeTestDefaults()), context)
}

/// An extras store in a throwaway temp file (never the real Application Support).
@MainActor
func makeTestExtras() -> GameExtrasStore {
    GameExtrasStore(url: FileManager.default.temporaryDirectory
        .appendingPathComponent("pokenotch-tests-\(UUID().uuidString).json"))
}

func makeTestDefaults() -> UserDefaults {
    let name = "pokenotch-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@MainActor
@discardableResult
func addMon(_ context: ModelContext, level: Int = 5, speciesID: Int = 1,
                    types: [String] = ["grass"], active: Bool = false) -> OwnedPokemon {
    let mon = OwnedPokemon(pokemonID: speciesID, speciesID: speciesID, name: "P\(speciesID)",
                           level: level, isActive: active, types: types)
    context.insert(mon)
    try? context.save()
    return mon
}

@MainActor
struct GameStoreTeamTests {
    @Test func activeIsInTeamAndCannotBeRemoved() throws {
        let (store, ctx) = try makeStore()
        let active = addMon(ctx)
        store.setActive(active)
        #expect(active.isActive)
        #expect(active.inTeam)
        #expect(store.setInTeam(active, false) == false)
        #expect(active.inTeam)
    }

    @Test func sixFromTheStartWhateverTheirLevel() throws {
        let (store, ctx) = try makeStore()
        store.setActive(addMon(ctx, level: 1))
        var added = 0
        for i in 0..<7 {
            let mon = addMon(ctx, level: 1, speciesID: 10 + i)
            #expect(store.teamAddBlockReason(mon) == (added < 5 ? nil : "Team full: take one out first"))
            if store.setInTeam(mon, true) { added += 1 }
        }
        #expect(store.teamCount == 6)   // active + 5
        #expect(added == 5)
        #expect(store.isTeamFull)
    }

    /// No bans: any number of legendaries and mythicals may join the party (the
    /// rotation decides how many fight at full power).
    @Test func anyNumberOfLegendariesMayJoin() throws {
        let (store, ctx) = try makeStore()
        store.setActive(addMon(ctx, level: 40))
        let leg1 = addMon(ctx, speciesID: 150)  // Mewtwo
        let leg2 = addMon(ctx, speciesID: 151)  // Mew
        let leg3 = addMon(ctx, speciesID: 249)  // Lugia
        #expect(store.isLegendary(leg1) && store.isLegendary(leg2))
        #expect(store.setInTeam(leg1, true))
        #expect(store.teamAddBlockReason(leg2) == nil)
        #expect(store.setInTeam(leg2, true))
        #expect(store.setInTeam(leg3, true))
        #expect(store.teamLegendaryCount == 3)
    }

    /// A partner picked from the Box joins the team, so the team has to have room.
    @Test func partnerFromTheBoxNeedsRoomOnTheTeam() throws {
        let (store, ctx) = try makeStore()
        let first = addMon(ctx, level: 1)
        store.setActive(first)
        for i in 0..<5 { #expect(store.setInTeam(addMon(ctx, speciesID: 10 + i), true)) }
        let boxed = addMon(ctx, speciesID: 30)

        #expect(store.partnerBlockReason(boxed) == "Team full: take one out first")
        #expect(store.setActive(boxed) == false)
        #expect(first.isActive && !boxed.isActive && !boxed.inTeam)
        #expect(store.teamCount == 6)

        // Anyone already on the team can still take over as partner.
        let member = try #require(store.teamMembers().first { !$0.isActive })
        #expect(store.partnerBlockReason(member) == nil)
        #expect(store.setActive(member))
        #expect(member.isActive && !first.isActive && store.teamCount == 6)

        // With a free place, the one in the Box can be your partner.
        #expect(store.setInTeam(first, false))
        #expect(store.setActive(boxed))
        #expect(boxed.isActive && boxed.inTeam && store.teamCount == 6)
    }

    @Test func partnerFromTheBoxCanBeASecondLegendary() throws {
        let (store, ctx) = try makeStore()
        store.setActive(addMon(ctx, level: 40))
        let onTeam = addMon(ctx, speciesID: 150)  // Mewtwo
        let boxed = addMon(ctx, speciesID: 151)   // Mew
        #expect(store.setInTeam(onTeam, true))

        #expect(store.partnerBlockReason(boxed) == nil)
        #expect(store.setActive(boxed))
        #expect(boxed.isActive && boxed.inTeam && store.teamLegendaryCount == 2)
    }
}
