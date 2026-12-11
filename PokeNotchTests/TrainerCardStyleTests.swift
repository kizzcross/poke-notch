//
//  TrainerCardStyleTests.swift
//  PokeNotchTests
//

import Foundation
import Testing
@testable import PokeNotch

/// Your Trainer Card's colour and pattern (like customizing it in Black and White).
@MainActor
struct TrainerCardStyleTests {
    @Test func olderSavesStartOnAutoStripes() throws {
        let old = try JSONDecoder().decode(TrainerState.self, from: Data(#"{"spriteID":"red","defeated":3}"#.utf8))
        #expect(old.cardColor == "auto")
        #expect(old.cardPattern == "stripes")
        #expect(old.defeated == 3)
    }

    @Test func pickAColourAndAPattern() throws {
        let (store, _) = try makeStore()
        store.setTrainerCard(color: .teal, pattern: .dots)
        let data = store.trainerCardData()
        #expect(data.cardColor == .teal)
        #expect(data.cardPattern == .dots)
        #expect(data.palette.name == "TEAL")
    }

    @Test func theMetalsNeedTheirStars() throws {
        let (store, _) = try makeStore()
        #expect(store.trainerCardData().stars == 0)
        store.setTrainerCard(color: .gold)
        #expect(store.trainerCardData().cardColor == .auto)
        #expect(store.trainerCardData().palette.name == "BLUE")
        #expect(TrainerCardColor.bronze.starsNeeded == 2)
        #expect(TrainerCardColor.silver.starsNeeded == 3)
        #expect(TrainerCardColor.gold.starsNeeded == 4)
        #expect(TrainerCardColor.allCases.filter { $0.starsNeeded == 0 }.count == 13)
    }
}

/// The card's Pokémon side, from what the save already keeps.
@MainActor
struct TrainerCardHighlightTests {
    @Test func firstBestFriendMostTrainedAndLatest() throws {
        let (store, ctx) = try makeStore()
        let now = Date()
        func mon(_ id: Int, _ name: String, daysAgo: Double, xp: Int) -> OwnedPokemon {
            let m = OwnedPokemon(pokemonID: id, speciesID: id, name: name, level: 10, totalXP: xp,
                                 acquiredAt: now.addingTimeInterval(-86_400 * daysAgo))
            ctx.insert(m)
            return m
        }
        let first = mon(1, "Bulbasaur", daysAgo: 30, xp: 100)
        let friend = mon(25, "Pikachu", daysAgo: 10, xp: 200)
        _ = mon(6, "Charizard", daysAgo: 5, xp: 900)
        _ = mon(94, "Gengar", daysAgo: 1, xp: 50)
        try ctx.save()
        store.extras.update { $0.bond.affection[friend.uuid] = 250; $0.bond.affection[first.uuid] = 60 }
        let h = store.trainerCardData(now: now).highlights
        #expect(h.map(\.title) == ["FIRST POKÉMON", "BEST FRIEND", "MOST TRAINED", "LATEST CATCH"])
        #expect(h.map(\.member.name) == ["Bulbasaur", "Pikachu", "Charizard", "Gengar"])
        #expect(h[0].detail == "31 DAYS TOGETHER")
        #expect(h[1].hearts == 4)
    }

    @Test func noPokemonNoHighlights() throws {
        let (store, _) = try makeStore()
        #expect(store.trainerCardData().highlights.isEmpty)
        #expect(store.trainerCardData().allTime.map(\.label) == ["DAYS", "CATCHES", "BATTLES WON", "PRs", "MEGAS"])
    }
}

/// The card shows every region's badges, not just one region's.
@MainActor
struct TrainerCardBadgeTests {
    @Test func everyRegionsBadges() throws {
        let (store, _) = try makeStore()
        let kanto = GymCatalog.gyms(in: .kanto).map(\.id)
        let galar = GymCatalog.gyms(in: .galar).prefix(2).map(\.id)
        store.extras.update { $0.badges = Set(kanto + galar) }
        let cases = store.trainerCardData().allBadges
        #expect(cases.map(\.region) == GymRegion.allCases.map(\.name))
        #expect(cases.allSatisfy { $0.gyms.count == 8 && $0.earned.count == 8 })
        #expect(cases.reduce(0) { $0 + $1.gyms.count } == GymCatalog.all.count)
        #expect(cases.first { $0.region == "Kanto" }?.count == 8)
        #expect(cases.first { $0.region == "Galar" }?.count == 2)
        #expect(cases.first { $0.region == "Paldea" }?.count == 0)
    }
}

/// The saved card's photo stands your partner next to you to scale.
@MainActor
struct TrainerCardPhotoTests {
    @Test func partnersHeightComesWithTheCard() throws {
        let (store, ctx) = try makeStore()
        let mon = OwnedPokemon(pokemonID: 384, speciesID: 384, name: "Rayquaza", level: 70, isActive: true)
        ctx.insert(mon)
        try ctx.save()
        #expect(store.trainerCardData().partnerMeters == nil)
        store.extras.update { $0.heights[384] = 70 }
        #expect(store.trainerCardData().partnerMeters == 7.0)
    }
}
