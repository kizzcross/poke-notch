//
//  GroundBaseTests.swift
//  PokeNotchTests
//

import CoreGraphics
import Testing
@testable import PokeNotch

/// Pokémon stand in the middle of their base, like in the games: neither on its
/// back rim (floating) nor its front one (sunk).
struct GroundBaseTests {
    @Test func captureBasesSitUnderTheFeet() {
        for size in [CGSize(width: 620, height: 240), CGSize(width: 480, height: 200)] {
            let g = CaptureGeometry(size: size)
            #expect(g.wildPlatform.y == g.wildCenter.y + g.wildSpriteSize / 2)
            #expect(g.partnerPlatform.y == g.partnerCenter.y + g.partnerSpriteSize / 2)
            #expect(g.wildPlatform.x == g.wildCenter.x)
            #expect(g.partnerPlatform.x == g.partnerCenter.x)
        }
    }
}
