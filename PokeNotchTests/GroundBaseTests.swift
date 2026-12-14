//
//  GroundBaseTests.swift
//  PokeNotchTests
//

import AppKit
import SwiftUI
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

    /// The feet used to be measured after the sprite was drawn, and nothing drew it
    /// again: the first time a Pokémon showed up it hovered over its base.
    @MainActor @Test func feetAreOnTheGroundFromTheFirstFrame() async throws {
        // Nothing in the cache: a sprite never shown before, 16 empty rows under it.
        let path = try Self.sprite(emptyRowsBelow: 16)
        defer { try? FileManager.default.removeItem(atPath: path) }
        let host = NSHostingView(rootView: SpriteImage(path: path, size: 96, grounded: true))
        host.frame = CGRect(x: 0, y: 0, width: 96, height: 96)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        var lowest: Int?
        for _ in 0..<100 where lowest == nil {
            try await Task.sleep(for: .milliseconds(20))
            lowest = try Self.emptyRowsUnderRed(host)
        }
        #expect(lowest == 0)
        // And it stays there.
        try await Task.sleep(for: .milliseconds(200))
        #expect(try Self.emptyRowsUnderRed(host) == 0)
    }

    /// A 96×96 sprite file: a red block with empty rows under it.
    private static func sprite(emptyRowsBelow rows: CGFloat) throws -> String {
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 96, pixelsHigh: 96, bitsPerSample: 8,
                                                samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.red.setFill()
        NSRect(x: 30, y: rows, width: 30, height: 40).fill()
        NSGraphicsContext.restoreGraphicsState()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
        return url.path
    }

    /// Points between the drawn red block and the view's bottom (nil = not drawn yet).
    @MainActor private static func emptyRowsUnderRed(_ view: NSView) throws -> Int? {
        view.layoutSubtreeIfNeeded()
        let rep = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        let x = rep.pixelsWide * 45 / 96
        for y in stride(from: rep.pixelsHigh - 1, through: 0, by: -1) {
            guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.5,
                  c.redComponent > 0.6, c.greenComponent < 0.4 else { continue }
            return Int(CGFloat(rep.pixelsHigh - 1 - y) * view.bounds.height / CGFloat(rep.pixelsHigh))
        }
        return nil
    }
}
