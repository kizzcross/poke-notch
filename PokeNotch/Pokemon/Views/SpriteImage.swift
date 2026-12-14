//
//  SpriteImage.swift
//  PokeNotch
//
//  Renders a cached pixel-art sprite from a local path with crisp (non-interpolated)
//  scaling and a graceful placeholder. Decodes off the main thread; no broken images.
//

import SwiftUI

struct SpriteImage: View {
    let path: String?
    var size: CGFloat = 28
    /// Crop the sprite's transparent padding so the creature itself fills `size`
    /// (tight spots like the collapsed notch, where every point of height counts).
    var trimmed = false
    /// Draw only the outline-filled shape (Pokédex "seen", unknown opponents).
    var silhouette = false
    /// Stand the creature on the bottom edge of the frame: PNG sprites carry
    /// transparent space under the feet (a Geodude sits mid-canvas), which made
    /// Pokémon look like they hover over their platform. Grounded sprites are
    /// shifted down by exactly that empty space, keeping their relative size.
    var grounded = false

    /// The decoded image with the sprite it's for. Grids reuse a view for another
    /// Pokémon (the PC Box's slots when you change boxes): an image kept on its
    /// own showed the previous Pokémon until the new one loaded.
    @State private var loaded: Loaded?

    private struct Loaded {
        let key: NSString
        let sprite: Decoded
    }

    /// A decoded sprite and where its feet are, always together. Measured apart, the
    /// feet arrived after the picture was drawn and nothing drew it again: every
    /// Pokémon hovered the first time it showed up after the app opened.
    nonisolated final class Decoded: Sendable {
        let image: NSImage
        let ground: Ground?

        init?(_ data: Data, trimmed: Bool) {
            if trimmed, let cropped = SpriteImage.trimTransparentPadding(data) {
                image = cropped
                // Trimmed sprites have no padding: only the letterbox matters.
                ground = Ground(bottomPad: 0, aspect: cropped.size.height / max(1, cropped.size.width))
            } else {
                guard let whole = NSImage(data: data) else { return nil }
                image = whole
                ground = SpriteImage.groundMetrics(data)
            }
        }
    }

    /// The sprite for the current path, if it's decoded.
    private var shown: Decoded? {
        if let loaded, loaded.key == cacheKey { return loaded.sprite }
        return cacheKey.flatMap { Self.cache.object(forKey: $0) }
    }

    /// Empty space under the creature (fraction of the image height) and the
    /// image's height/width ratio.
    nonisolated struct Ground: Sendable, Equatable {
        var bottomPad: CGFloat
        var aspect: CGFloat
    }

    /// Decoded sprites shared across every grid, so scrolling back (or reopening a
    /// tab) never re-reads and re-decodes the PNG.
    private static let cache: NSCache<NSString, Decoded> = {
        let cache = NSCache<NSString, Decoded>()
        cache.countLimit = 600
        return cache
    }()

    var body: some View {
        let sprite = shown
        ZStack {
            if let image = sprite?.image {
                if silhouette {
                    Image(nsImage: image)
                        .renderingMode(.template)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color(white: 0.16))
                } else {
                    Image(nsImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                }
            } else {
                PlaceholderSprite()
            }
        }
        .offset(y: grounded ? Self.groundShift(sprite?.ground, size: size) : 0)
        .frame(width: size, height: size)
        .task(id: cacheKey) {
            guard let path, let key = cacheKey else { loaded = nil; return }
            let sprite = await Self.decoded(path, trimmed: trimmed)
            guard !Task.isCancelled else { return }
            loaded = sprite.map { Loaded(key: key, sprite: $0) }
        }
    }

    /// How far to push the sprite down so its lowest pixel meets the frame's bottom.
    nonisolated static func groundShift(_ ground: Ground?, size: CGFloat) -> CGFloat {
        guard let ground else { return 0 }
        // scaledToFit: a wide sprite is letterboxed (centered) inside the square frame.
        let shown = ground.aspect >= 1 ? size : size * ground.aspect
        return ((size - shown) / 2 + ground.bottomPad * shown).rounded()
    }

    /// Measures the transparent rows under the creature.
    nonisolated static func groundMetrics(_ data: Data) -> Ground? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Buffer rows run top → bottom: find the lowest row with an opaque pixel.
        var lowest = -1
        for y in stride(from: h - 1, through: 0, by: -1) {
            if (0..<w).contains(where: { pixels[(y * w + $0) * 4 + 3] > 8 }) { lowest = y; break }
        }
        guard lowest >= 0 else { return nil }
        return Ground(bottomPad: CGFloat(h - 1 - lowest) / CGFloat(h), aspect: CGFloat(h) / CGFloat(w))
    }

    private var cacheKey: NSString? { path.map { Self.key($0, trimmed: trimmed) } }

    private static func key(_ path: String, trimmed: Bool) -> NSString {
        (trimmed ? path + "#trimmed" : path) as NSString
    }

    /// The decoded sprite, decoding it once (off the main thread) for everyone.
    @discardableResult
    static func decoded(_ path: String, trimmed: Bool = false) async -> Decoded? {
        let key = key(path, trimmed: trimmed)
        if let hit = cache.object(forKey: key) { return hit }
        let sprite = await Task.detached(priority: .utility) {
            FileManager.default.contents(atPath: path).flatMap { Decoded($0, trimmed: trimmed) }
        }.value
        if let sprite { cache.setObject(sprite, forKey: key) }
        return sprite
    }

    /// Synchronously warms the cache (previews/snapshots, where `.task` never runs).
    static func preload(_ path: String, trimmed: Bool = false) {
        let key = key(path, trimmed: trimmed)
        guard cache.object(forKey: key) == nil,
              let sprite = FileManager.default.contents(atPath: path).flatMap({ Decoded($0, trimmed: trimmed) }) else { return }
        cache.setObject(sprite, forKey: key)
    }

    /// The trimmed image if it's decoded already (cheap; safe in a view body).
    static func cachedTrimmed(_ path: String) -> NSImage? {
        cache.object(forKey: key(path, trimmed: true))?.image
    }

    /// The trimmed image, decoding it once (shared with every trimmed SpriteImage).
    static func trimmedImage(_ path: String) async -> NSImage? {
        await decoded(path, trimmed: true)?.image
    }

    /// Crops fully transparent rows/columns around the sprite.
    nonisolated static func trimTransparentPadding(_ data: Data) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 8 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        // Both the buffer's rows and CGImage cropping run top → bottom. (Flipping the
        // rows here cut the feet off sprites with more room above than below, like
        // Zacian, which then sank into the ground, and left a gap under the others,
        // which floated.)
        let rect = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        guard let cropped = cg.cropping(to: rect) else { return nil }
        return NSImage(cgImage: cropped, size: NSSize(width: cropped.width, height: cropped.height))
    }
}

/// Shown while a sprite is missing/loading. A neutral silhouette, never a broken image.
struct PlaceholderSprite: View {
    var body: some View {
        Image(systemName: "circle.dashed")
            .resizable()
            .scaledToFit()
            .foregroundStyle(.secondary.opacity(0.5))
            .padding(2)
    }
}
