//
//  PokemonPoolTests.swift
//  PokeNotchTests
//
//  Extra PokemonPool coverage (the base suite lives in EncounterTests) plus the
//  pure level-milestone selector.
//

import Foundation
import Testing
@testable import PokeNotch

struct PokemonPoolExtraTests {
    @Test func allowedAndLegendaryAreDisjoint() {
        let pool = PokemonPool(maxGeneration: 3)
        #expect(Set(pool.allowed).isDisjoint(with: Set(pool.legendary)))
    }

    /// Mythical Pokémon only come in their events (MythicalEvents), never in the wild.
    @Test func noMythicalInTheWild() {
        let pool = PokemonPool(maxGeneration: 9)
        #expect(Set(pool.legendary).isDisjoint(with: PokemonPool.mythicalIDs))
        #expect(Set(pool.allowed).isDisjoint(with: PokemonPool.mythicalIDs))
        #expect(pool.legendary.contains(150) && !pool.legendary.contains(151))
        for roll in stride(from: 0.0, to: 1.0, by: 0.01) {
            #expect(!PokemonPool.mythicalIDs.contains(pool.pickLegendary(level: 70, indexRoll: roll) ?? 0))
        }
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        for day in 0..<120 {
            let boss = RaidBossPicker.boss(stars: 5, day: t0.addingTimeInterval(Double(day) * 86_400))
            #expect(!PokemonPool.mythicalIDs.contains(boss), "#\(boss)")
        }
    }

    @Test func generationIsClamped() {
        #expect(PokemonPool(maxGeneration: 99).maxGeneration == PokemonPool.generationLastID.count)
        #expect(PokemonPool(maxGeneration: 0).maxGeneration == 1)
    }

    @Test func pickLegendaryNilWhenNoLegendaries() {
        let empty = PokemonPool(maxGeneration: 1, legendaryIDs: [])
        #expect(empty.pickLegendary(indexRoll: 0.5) == nil)
    }

    @Test func nonRareRollStaysInAllowed() {
        let pool = PokemonPool(maxGeneration: 1)
        let id = pool.pick(rarityRoll: 0.9, indexRoll: 0.5)
        #expect(pool.allowed.contains(id))
    }
}

struct LevelMilestoneTests {
    @Test func noMilestoneBeforeFirst() {
        #expect(LevelMilestone.reward(level: 9, lastAwarded: 0) == nil)
    }

    @Test func awardsHighestReachedNotYetGiven() {
        #expect(LevelMilestone.reward(level: 10, lastAwarded: 0)?.level == 10)
        #expect(LevelMilestone.reward(level: 60, lastAwarded: 0)?.level == 50)
        #expect(LevelMilestone.reward(level: 100, lastAwarded: 75)?.level == 100)
    }

    @Test func alreadyAwardedIsNil() {
        #expect(LevelMilestone.reward(level: 10, lastAwarded: 10) == nil)
        #expect(LevelMilestone.reward(level: 100, lastAwarded: 100) == nil)
    }

    @Test func higherMilestonesAreRarer() {
        #expect(LevelMilestone.reward(level: 100, lastAwarded: 75)?.tier == .legendary)
        #expect(LevelMilestone.reward(level: 10, lastAwarded: 0)?.tier == .common)
    }
}
