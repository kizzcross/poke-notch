//
//  SpriteTrimTests.swift
//  PokeNotchTests
//

import AppKit
import Testing
@testable import PokeNotch

struct SpriteTrimTests {
    /// 96×96 transparent canvas with an opaque 20×40 block (a "tall Pokémon").
    private func paddedPNG() -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 96, pixelsHigh: 96, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.clear.setFill()
        NSRect(x: 0, y: 0, width: 96, height: 96).fill()
        NSColor.red.setFill()
        NSRect(x: 30, y: 10, width: 20, height: 40).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    @Test func cropsToOpaqueBounds() throws {
        let trimmed = try #require(SpriteImage.trimTransparentPadding(paddedPNG()))
        #expect(trimmed.size.width == 20)
        #expect(trimmed.size.height == 40)
    }

    /// The block sits low (10 px of room below, 46 above), like most sprites: the crop
    /// must keep the creature itself. Cropping the mirrored rows cut the feet off
    /// (Zacian sank into the ground) and left empty rows under others (they floated).
    @Test func keepsTheCreatureNotTheEmptyRows() throws {
        let trimmed = try #require(SpriteImage.trimTransparentPadding(paddedPNG()))
        let cg = try #require(trimmed.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try #require(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let opaque = stride(from: 3, to: px.count, by: 4).filter { px[$0] > 200 }.count
        #expect(opaque == w * h)
    }
}
