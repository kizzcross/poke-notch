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
