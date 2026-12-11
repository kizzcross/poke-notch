//
//  DSEventArt.swift
//  PokeNotch
//
//  The pixel art of the Mythical events (DSEventScene): little pictures built pixel
//  by pixel, either from rows of characters or from a shape, with a dark outline as
//  the DS games draw their objects, and the effects of the awakenings drawn in
//  square pixels too.
//

import SwiftUI

/// A pixel's colour and how opaque it is.
nonisolated struct PixelInk: ExpressibleByIntegerLiteral, Equatable, Sendable {
    var hex: UInt
    var alpha: Double = 1

    init(_ hex: UInt, _ alpha: Double = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    init(integerLiteral value: UInt) { hex = value }
}

/// A little pixel-art picture: `width`×`height` pixels, each a colour or clear.
nonisolated struct DSPixels: Sendable {
    let width: Int
    let height: Int
    let pixels: [PixelInk?]

    /// Drawn from a function of each pixel. `outline` rings the shape's edges, holes
    /// included (the picture grows by a pixel all round for it).
    static func shape(_ width: Int, _ height: Int, outline: PixelInk? = nil,
                      _ fill: (_ x: Int, _ y: Int) -> PixelInk?) -> DSPixels {
        let pad = outline == nil ? 0 : 1
        let w = width + pad * 2, h = height + pad * 2
        var pixels = [PixelInk?](repeating: nil, count: w * h)
        for y in 0..<height {
            for x in 0..<width { pixels[(y + pad) * w + x + pad] = fill(x, y) }
        }
        guard let outline else { return DSPixels(width: w, height: h, pixels: pixels) }
        func solid(_ x: Int, _ y: Int) -> Bool {
            x >= 0 && y >= 0 && x < w && y < h && (pixels[y * w + x]?.alpha ?? 0) >= 0.5
        }
        var ringed = pixels
        for y in 0..<h {
            for x in 0..<w where pixels[y * w + x] == nil {
                if solid(x + 1, y) || solid(x - 1, y) || solid(x, y + 1) || solid(x, y - 1) {
                    ringed[y * w + x] = outline
                }
            }
        }
        return DSPixels(width: w, height: h, pixels: ringed)
    }

    /// From rows of characters, each one a colour of `palette` (others are clear).
    static func grid(_ rows: [String], _ palette: [Character: PixelInk], outline: PixelInk? = nil) -> DSPixels {
        let chars = rows.map(Array.init)
        let width = chars.map(\.count).max() ?? 0
        return shape(width, chars.count, outline: outline) { x, y in
            x < chars[y].count ? palette[chars[y][x]] : nil
        }
    }

    func size(_ pixel: CGFloat) -> CGSize {
        CGSize(width: CGFloat(width) * pixel, height: CGFloat(height) * pixel)
    }

    /// Draws it with its top-left corner at `origin`, each pixel `pixel` points wide.
    func draw(_ ctx: GraphicsContext, at origin: CGPoint, pixel: CGFloat, opacity: Double = 1) {
        let o = CGPoint(x: (origin.x / pixel).rounded() * pixel, y: (origin.y / pixel).rounded() * pixel)
        for y in 0..<height {
            for x in 0..<width {
                guard let ink = pixels[y * width + x] else { continue }
                let rect = CGRect(x: o.x + CGFloat(x) * pixel, y: o.y + CGFloat(y) * pixel,
                                  width: pixel + 0.02, height: pixel + 0.02)
                ctx.fill(Path(rect), with: .color(Color(hex: ink.hex).opacity(ink.alpha * opacity)))
            }
        }
    }

    /// Draws it standing on `feet` (the middle of its bottom edge).
    func draw(_ ctx: GraphicsContext, feet: CGPoint, pixel: CGFloat, opacity: Double = 1) {
        let s = size(pixel)
        draw(ctx, at: CGPoint(x: feet.x - s.width / 2, y: feet.y - s.height), pixel: pixel, opacity: opacity)
    }
}

/// A pixel picture as a view, standing on the bottom middle of its frame.
struct DSPixelView: View {
    let art: DSPixels
    let pixel: CGFloat
    var opacity: Double = 1

    var body: some View {
        Canvas { ctx, size in
            art.draw(ctx, feet: CGPoint(x: size.width / 2, y: size.height), pixel: pixel, opacity: opacity)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - The pictures

/// The events' pixel pictures.
nonisolated enum DSArt {
    /// The Team Plasma Grunt of Black and White (a Showdown trainer sprite, TrainerArt).
    static let gruntSprite = "plasmagrunt-gen5bw"

    /// A point inside a polygon (pixel centers against its corners).
    private static func inside(_ x: Double, _ y: Double, _ poly: [(Double, Double)]) -> Bool {
        var hit = false
        var j = poly.count - 1
        for i in 0..<poly.count {
            let (xi, yi) = poly[i], (xj, yj) = poly[j]
            if (yi > y) != (yj > y), x < (xj - xi) * (y - yi) / (yj - yi) + xi { hit.toggle() }
            j = i
        }
        return hit
    }

    private static func dist(_ x: Int, _ y: Int, _ cx: Double, _ cy: Double) -> Double {
        let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy
        return (dx * dx + dy * dy).squareRoot()
    }

    /// Birth Island's triangle: a blue stone pyramid, lit from the left.
    static let triangle = DSPixels.shape(19, 17, outline: 0x1B2050) { x, y in
        let half = Double(y + 1) * 9.5 / 17
        let dx = Double(x) + 0.5 - 9.5
        guard abs(dx) <= half else { return nil }
        if y >= 15 { return 0x36428E }
        if y <= 1 { return 0xFFFFFF }
        let rel = dx / max(1, half)
        if rel < -0.5 { return 0xD8E2FF }
        if rel < 0.05 { return 0x93A6F2 }
        if rel < 0.55 { return 0x6378D8 }
        return 0x4656B6
    }

    /// A tuft of tall grass with a pink tail sticking out of it (Mew).
    static let grassTail: DSPixels = {
        let blades: [(cx: Double, half: Double, top: Double)] = [
            (2.5, 2.6, 6), (6, 2.8, 2), (9.5, 2.6, 5), (13, 2.8, 1), (16.5, 2.6, 4), (20, 2.4, 7),
        ]
        let tail = [".pp.", "pPPp", "pPPp", ".pp.", "..p.", "..p.", "..p."]
        return DSPixels.shape(23, 18, outline: 0x17431F) { x, y in
            let fx = Double(x) + 0.5, fy = Double(y) + 0.5
            for blade in blades where fy >= blade.top {
                let k = (fy - blade.top) / (18 - blade.top)
                let dx = fx - blade.cx
                if abs(dx) <= blade.half * min(1, k * 2.2) + 0.2 {
                    if fy - blade.top < 2 { return 0x9AE27E }
                    if y >= 15 { return 0x2C7536 }
                    return dx < 0 ? 0x6CC85E : 0x3F9A47
                }
            }
            if y >= 12 { return y >= 15 ? 0x2C7536 : 0x48A84E }
            let tx = x - 16, ty = y - 2
            if tx >= 0, tx < 4, ty >= 0, ty < tail.count {
                let c = Array(tail[ty])[tx]
                if c == "p" { return 0xF08CB8 }
                if c == "P" { return 0xFFC4DC }
            }
            return nil
        }
    }()

    /// A Gracidea still closed: a pink bud on its stem.
    static let bud = DSPixels.grid([
        "..q..",
        ".qpq.",
        ".qpq.",
        ".qpq.",
        ".gqg.",
        "..g..",
        "..g..",
        ".lg..",
        "..g..",
    ], ["q": 0xE0689A, "p": 0xFFB4CE, "g": 0x3E9E48, "l": 0x7ED46A], outline: 0x214A28)

    /// A Gracidea in bloom.
    static let bloom = DSPixels.grid([
        "..p.p..",
        ".pPpPp.",
        "ppPyPpp",
        ".pPpPp.",
        "..p.p..",
        "...g...",
        "..lg...",
        "...g...",
    ], ["p": 0xF27AAA, "P": 0xFFC4DA, "y": 0xFFE070, "g": 0x3E9E48, "l": 0x7ED46A], outline: 0x6E2246)

    /// A round green bush (a grunt hides behind it).
    static let bush = DSPixels.shape(32, 17, outline: 0x173F1E) { x, y in
        let lumps: [(Double, Double, Double)] = [(6, 11, 6.2), (14, 7.5, 7.8), (23, 9, 7), (28, 12.5, 4.5)]
        let hit = lumps.contains { dist(x, y, $0.0, $0.1) <= $0.2 } || (y >= 12 && x >= 1 && x <= 30)
        guard hit else { return nil }
        if (x * 7 + y * 3) % 11 == 0, y < 12 { return 0x9ADE78 }
        if y >= 14 { return 0x2A6E32 }
        let lit = lumps.contains { dist(x, y, $0.0 - 2, $0.1 - 2.5) <= $0.2 * 0.55 }
        return lit ? 0x74C85C : 0x44A046
    }

    /// A wishing star.
    static let star: DSPixels = {
        var poly: [(Double, Double)] = []
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * .pi / 5
            let r = i % 2 == 0 ? 6.6 : 2.8
            poly.append((6.5 + cos(a) * r, 7 + sin(a) * r))
        }
        return DSPixels.shape(13, 13, outline: 0x8A5A08) { x, y in
            guard inside(Double(x) + 0.5, Double(y) + 0.5, poly) else { return nil }
            if dist(x, y, 6.5, 7) < 1.8 { return 0xFFFFFF }
            return Double(x) + Double(y) > 15 ? 0xF0B21E : 0xFFE45A
        }
    }()

    /// Jirachi's crystal, asleep on the hill.
    static let crystal = DSPixels.shape(18, 26, outline: 0x6A4808) { x, y in
        let fy = Double(y)
        var half = 9.0
        if y < 7 { half = 2 + fy } else if y > 19 { half = 9 - (fy - 19) * 1.1 }
        let dx = Double(x) + 0.5 - 9
        guard abs(dx) <= half else { return nil }
        if abs(dx + 4) < 0.8, y > 4, y < 22 { return 0xFFFFFF }
        if dx < -3 { return 0xFFF2AE }
        if dx < 3 { return 0xF6CF46 }
        return 0xD6981E
    }

    /// A little light of the forest (Celebi's).
    static let orb = DSPixels.shape(9, 9) { x, y in
        let d = dist(x, y, 4.5, 4.5)
        if d < 1.6 { return 0xFFFFFF }
        if d < 2.9 { return 0xCBFF9C }
        if d < 4.3 { return PixelInk(0x66D458, 0.85) }
        return nil
    }

    /// A bubble of light (Samiya).
    static let bubble = DSPixels.shape(11, 11) { x, y in
        let d = dist(x, y, 5.5, 5.5)
        if (x == 3 && y == 3) || (x == 3 && y == 4) || (x == 4 && y == 3) { return 0xFFFFFF }
        if d >= 4.3, d <= 5.4 { return PixelInk(0xC4F6FF, 0.95) }
        if d < 4.3 { return PixelInk(0x7FD8FF, 0.25) }
        return nil
    }

    /// A golden ring (Hoopa's).
    static let ring = DSPixels.shape(15, 15, outline: 0x6A4006) { x, y in
        let d = dist(x, y, 7.5, 7.5)
        guard d >= 4.2, d <= 6.9 else { return nil }
        if x + y < 11 { return 0xFFF0A2 }
        return x + y > 17 ? 0xC6881A : 0xF6C232
    }

    /// A note of the Azure Flute, glowing.
    static let note = DSPixels.grid([
        "....cw..",
        "....cww.",
        "....c.ww",
        "....c..w",
        "....c...",
        "....c...",
        "....c...",
        "..ccc...",
        ".cwwc...",
        ".cwwc...",
        "..cc....",
    ], ["c": 0xBDEFFF, "w": 0xFFFFFF], outline: 0x2E5EA8)

    /// Keldeo's hoofprints, shining in the shallow water.
    static let hoofprints = DSPixels.grid([
        "bb.bb.........",
        "ab.ba.........",
        "aa.aa...bb.bb.",
        ".aaa....ab.ba.",
        "........aa.aa.",
        ".........aaa..",
    ], ["a": 0xA8F0FF, "b": 0x56C2EE])

    /// A wall switch in the lab: red light and lever up until it's thrown.
    static func lever(on: Bool) -> DSPixels {
        DSPixels.shape(11, 16, outline: 0x15151C) { x, y in
            if y < 4 {
                guard x >= 3, x <= 7 else { return y == 0 ? nil : 0x5A6070 }
                if y == 0 { return nil }
                return on ? 0x5CF06A : 0xFF4A4A
            }
            if x >= 4, x <= 6, y >= 6, y <= 13 { return 0x23232B }
            let knobY = on ? 12 : 6
            if x >= 3, x <= 7, abs(y - knobY) <= 1 { return on ? 0x8CE0FF : 0xE8E8F0 }
            return y == 4 ? 0x80889A : 0x5A6070
        }
    }

    /// The GS Ball: gold on top, silver below.
    static let gsBall = DSPixels.shape(11, 11, outline: 0x2A2418) { x, y in
        let d = dist(x, y, 5.5, 5.5)
        guard d <= 5.4 else { return nil }
        if d < 1.2 { return 0xFFFFFF }
        if y == 5 || d < 2.2 { return 0x46464E }
        if y < 5 { return (x < 4 && y < 3) ? 0xFFEBA4 : 0xF0BE30 }
        return x + y > 15 ? 0xA8A8B4 : 0xD8D8E0
    }

    /// The old wooden shrine in Ilex Forest.
    static let shrine = DSPixels.shape(30, 30, outline: 0x2A1608) { x, y in
        let fx = Double(x) + 0.5
        if y <= 8 {
            guard abs(fx - 15) <= 7 + Double(y) else { return nil }
            if y == 0 { return 0x4A2A14 }
            if y == 8 { return 0x5A2414 }
            return y % 2 == 0 ? 0xA4502E : 0x8A3A26
        }
        if y <= 24 {
            guard x >= 4, x < 26 else { return nil }
            if x >= 11, x < 19, y >= 13 {
                return (x + y) % 2 == 0 ? 0x6A4426 : 0x4A2C16
            }
            if y == 9 { return 0x3A2212 }
            return x % 4 == 0 ? 0x94603A : 0xB27A44
        }
        guard x >= 2, x < 28 else { return nil }
        if y == 25 { return 0xC4C4CC }
        return x % 6 == 0 ? 0x76767E : 0x9A9AA2
    }

    /// Manaphy's egg: clear blue, with a red heart in it.
    static let egg = DSPixels.shape(20, 24, outline: 0x1C4C8C) { x, y in
        let fy = Double(y) + 0.5, fx = Double(x) + 0.5
        let ry = 12.0, cy = 12.0
        let rx = 9.8 * (fy < cy ? (0.72 + 0.28 * fy / cy) : 1)
        let nx = (fx - 10) / rx, ny = (fy - cy) / ry
        guard nx * nx + ny * ny <= 1 else { return nil }
        let core = dist(x, y, 10, 13.5)
        if core < 1.6 { return 0xFFE04A }
        if core < 4.2 { return 0xE04848 }
        if (x == 5 && (y == 5 || y == 6)) || (x == 6 && y == 4) { return 0xFFFFFF }
        if nx < -0.45 || ny < -0.6 { return 0x9CE6FF }
        if nx > 0.5 || ny > 0.62 { return 0x2F8ED0 }
        return 0x58BEF0
    }

    /// The glass capsule in the P2 Laboratory, a dark shape asleep inside.
    static let capsule = DSPixels.shape(26, 50, outline: 0x1A1A24) { x, y in
        if y < 6 {
            guard x >= 2, x < 24 else { return nil }
            if y >= 2, y <= 3, x >= 12, x <= 13 { return 0xFF4A4A }
            return y == 0 ? 0xB8BDCC : (y == 5 ? 0x5A5F6E : 0x8A8F9E)
        }
        if y < 40 {
            guard x >= 4, x < 22 else { return nil }
            if x == 4 || x == 21 { return PixelInk(0x3FA894, 0.85) }
            if x == 6, y > 8, y < 36 { return PixelInk(0xE6FFFA, 0.8) }
            if dist(x, y, 13, 24) < 7.5, abs(Double(x) - 13) < 5.5 { return PixelInk(0x3A2850, 0.9) }
            if (x * 5 + y * 3) % 23 == 0 { return PixelInk(0xD0FFF4, 0.8) }
            return PixelInk(0x5FD6BE, 0.55)
        }
        if y == 40 { return 0x9EA3B2 }
        return y == 49 ? 0x4A4F5E : 0x6A6F7E
    }

    /// A lighthouse far off, red and white.
    static let lighthouse = DSPixels.shape(12, 46, outline: 0x22222E) { x, y in
        let fx = Double(x) + 0.5
        if y < 5 { return abs(fx - 6) <= Double(y) * 0.9 + 0.5 ? 0x9A2A2A : nil }
        if y <= 10 {
            guard x >= 3, x < 9 else { return nil }
            return (y == 5 || y == 10) ? 0x3A3A48 : 0xFFE88A
        }
        if y == 11 { return x >= 1 && x < 11 ? 0x3A3A48 : nil }
        let half = 3 + Double(y - 12) / 34 * 2.6
        guard abs(fx - 6) <= half else { return nil }
        let red = ((y - 12) / 8) % 2 == 1
        let shade = fx - 6 > half * 0.4
        if red { return shade ? 0xA83234 : 0xD8484A }
        return shade ? 0xC4C4CC : 0xF4F4F4
    }
}

// MARK: - Pixel effects

/// The awakenings' effects, in square pixels of `px` points.
enum DSPixelFX {
    static func square(_ ctx: GraphicsContext, _ p: CGPoint, _ size: CGFloat, _ hex: UInt, _ opacity: Double,
                       px: CGFloat) {
        let x = (p.x / px).rounded() * px - size / 2, y = (p.y / px).rounded() * px - size / 2
        ctx.fill(Path(CGRect(x: x, y: y, width: size, height: size)), with: .color(Color(hex: hex).opacity(opacity)))
    }

    /// A soft glow (not pixelated: light spills).
    static func glow(_ ctx: GraphicsContext, _ at: CGPoint, radius: CGFloat, _ hex: UInt, _ opacity: Double) {
        guard opacity > 0, radius > 0 else { return }
        let rect = CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2)
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
            Gradient(colors: [Color(hex: hex).opacity(opacity), Color(hex: hex).opacity(opacity * 0.35), .clear]),
            center: at, startRadius: 0, endRadius: radius))
    }

    /// A meteor falling from the top right onto `to` (k: 0…1).
    static func meteor(_ ctx: GraphicsContext, to: CGPoint, k: Double, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        let from = CGPoint(x: to.x + 190, y: to.y - 120)
        let head = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
        glow(ctx, head, radius: px * 12, 0xFFD27A, 0.7)
        for i in (0..<18).reversed() {
            let back = CGFloat(i) * px * 3
            let p = CGPoint(x: head.x + back * 0.78, y: head.y - back * 0.62)
            let s = px * max(1, 4 - CGFloat(i) / 4)
            let hex: UInt = i < 2 ? 0xFFFFFF : (i < 7 ? 0xFFE27A : (i < 12 ? 0xFF9A3D : 0xC0402A))
            square(ctx, p, s, hex, 1 - Double(i) / 20, px: px)
        }
    }

    /// Shards flying out from `at` (k: 0…1).
    static func shards(_ ctx: GraphicsContext, at: CGPoint, k: Double, colors: [UInt], reach: CGFloat, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        for i in 0..<18 {
            let a = Double(i) / 18 * 2 * .pi + SceneNoise.rand(i, 3)
            let d = CGFloat(k) * reach * (0.6 + 0.5 * CGFloat(SceneNoise.rand(i, 7)))
            let p = CGPoint(x: at.x + CGFloat(cos(a)) * d, y: at.y + CGFloat(sin(a)) * d + CGFloat(k * k) * reach * 0.4)
            square(ctx, p, px * (i % 3 == 0 ? 3 : 2), colors[i % colors.count], 1 - k, px: px)
        }
    }

    /// Leaves or petals blown out of `at` and falling (k: 0…1).
    static func leaves(_ ctx: GraphicsContext, at: CGPoint, k: Double, colors: [UInt], reach: CGFloat, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        for i in 0..<16 {
            let a = -Double.pi / 2 + (SceneNoise.rand(i, 9) - 0.5) * 2.8
            let d = CGFloat(k) * reach * (0.5 + 0.6 * CGFloat(SceneNoise.rand(i, 10)))
            let p = CGPoint(x: at.x + CGFloat(cos(a)) * d,
                            y: at.y + CGFloat(sin(a)) * d + CGFloat(k * k) * reach * 0.8)
            let rect = CGRect(x: (p.x / px).rounded() * px, y: (p.y / px).rounded() * px, width: px * 2, height: px)
            ctx.fill(Path(rect), with: .color(Color(hex: colors[i % colors.count]).opacity(1 - k * k)))
        }
    }

    /// Petals drifting across the whole scene.
    static func petals(_ ctx: GraphicsContext, size: CGSize, now: Double, amount: Double, px: CGFloat) {
        guard amount > 0 else { return }
        for i in 0..<Int(28 * amount) {
            let speed = 0.08 + 0.06 * SceneNoise.rand(i, 2)
            let u = (now * speed + SceneNoise.rand(i, 1)).truncatingRemainder(dividingBy: 1)
            let x = size.width * (u * 1.2 - 0.1)
            let y = size.height * (0.1 + 0.8 * SceneNoise.rand(i, 4)) + CGFloat(sin(now * 2 + Double(i))) * px * 4
            let hex: UInt = i % 3 == 0 ? 0xFFFFFF : (i % 3 == 1 ? 0xFFB4CE : 0xF27AAA)
            let rect = CGRect(x: (x / px).rounded() * px, y: (y / px).rounded() * px, width: px * 2, height: px)
            ctx.fill(Path(rect), with: .color(Color(hex: hex).opacity(0.9)))
        }
    }

    /// A comet crossing the sky from the left (k: 0…1).
    static func comet(_ ctx: GraphicsContext, size: CGSize, k: Double, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        let head = CGPoint(x: size.width * (-0.1 + 1.2 * k), y: size.height * (0.1 + 0.16 * k))
        glow(ctx, head, radius: px * 22, 0xBFE8FF, 0.85)
        for i in (0..<44).reversed() {
            let back = CGFloat(i) * px * 3.5
            let p = CGPoint(x: head.x - back, y: head.y - back * 0.13 + CGFloat(sin(Double(i) * 1.7)) * px)
            let hex: UInt = i < 3 ? 0xFFFFFF : (i < 14 ? 0xBFEFFF : 0x6FA8FF)
            square(ctx, p, px * max(1, 5 - CGFloat(i) / 9), hex, 1 - Double(i) / 46, px: px)
            if i % 4 == 1 { square(ctx, CGPoint(x: p.x, y: p.y + px * 4), px, 0xFFFFFF, 0.7 - Double(i) / 70, px: px) }
        }
    }

    /// Victini's V of fire, written across the sky (k: 0…1).
    static func flameV(_ ctx: GraphicsContext, size: CGSize, k: Double, now: Double, px: CGFloat) {
        guard k > 0 else { return }
        let a = CGPoint(x: size.width * 0.24, y: size.height * 0.06)
        let b = CGPoint(x: size.width * 0.5, y: size.height * 0.62)
        let c = CGPoint(x: size.width * 0.76, y: size.height * 0.06)
        let steps = 60
        let shown = Int(Double(steps) * min(1, k))
        for i in 0...shown {
            let u = Double(i) / Double(steps)
            let p = u < 0.5
                ? CGPoint(x: a.x + (b.x - a.x) * u * 2, y: a.y + (b.y - a.y) * u * 2)
                : CGPoint(x: b.x + (c.x - b.x) * (u - 0.5) * 2, y: b.y + (c.y - b.y) * (u - 0.5) * 2)
            let flicker = SceneNoise.rand(i, Int(now * 14))
            let hex: UInt = i == shown ? 0xFFFFFF : (flicker < 0.35 ? 0xFFE27A : (flicker < 0.75 ? 0xFF8A2A : 0xE04A1E))
            square(ctx, CGPoint(x: p.x, y: p.y - CGFloat(flicker) * px * 2), px * 3, hex, 0.95, px: px)
            if flicker > 0.6 { square(ctx, CGPoint(x: p.x + px * 2, y: p.y - px * 4), px * 2, 0xFFE27A, 0.8, px: px) }
        }
        if k < 1 {
            let u = Double(shown) / Double(steps)
            let head = u < 0.5
                ? CGPoint(x: a.x + (b.x - a.x) * u * 2, y: a.y + (b.y - a.y) * u * 2)
                : CGPoint(x: b.x + (c.x - b.x) * (u - 0.5) * 2, y: b.y + (c.y - b.y) * (u - 0.5) * 2)
            glow(ctx, head, radius: px * 12, 0xFFB04A, 0.8)
        }
    }

    /// The staircase of light at Spear Pillar: `count` of `total` steps, climbing from
    /// the ground at `foot` up into the sky.
    static func staircase(_ ctx: GraphicsContext, foot: CGPoint, size: CGSize, count: Double, total: Int,
                          now: Double, px: CGFloat) {
        guard count > 0 else { return }
        for i in 0..<total where Double(i) < count {
            let f = Double(i) / Double(total)
            let y = foot.y - (foot.y - size.height * 0.04) * CGFloat(f) - px * 2
            let width = size.height * 0.62 * CGFloat(1 - 0.6 * f)
            let fade = min(1, count - Double(i))
            let rect = CGRect(x: ((foot.x - width / 2) / px).rounded() * px, y: (y / px).rounded() * px,
                              width: (width / px).rounded() * px, height: px * 2)
            glow(ctx, CGPoint(x: foot.x, y: y + px), radius: width * 0.6, 0x9FE4FF, 0.25 * fade)
            ctx.fill(Path(rect), with: .color(Color(hex: 0xE8FAFF).opacity(0.95 * fade)))
            ctx.fill(Path(rect.offsetBy(dx: 0, dy: px * 2).insetBy(dx: px, dy: 0).insetBy(dx: 0, dy: 0)),
                     with: .color(Color(hex: 0x6FC8F0).opacity(0.8 * fade)))
            _ = now
        }
    }

    /// A column of light falling on `x` (k: 0…1, it widens then fades).
    static func beam(_ ctx: GraphicsContext, x: CGFloat, bottom: CGFloat, k: Double, hex: UInt, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        let width = px * CGFloat(4 + 26 * sin(k * .pi))
        let rect = CGRect(x: ((x - width / 2) / px).rounded() * px, y: 0, width: (width / px).rounded() * px, height: bottom)
        ctx.fill(Path(rect), with: .color(Color(hex: hex).opacity(0.75 * sin(k * .pi))))
        let core = rect.insetBy(dx: rect.width * 0.3, dy: 0)
        ctx.fill(Path(core), with: .color(Color.white.opacity(0.9 * sin(k * .pi))))
    }

    /// Lightning crawling around `at` (it changes every few frames).
    static func lightning(_ ctx: GraphicsContext, at: CGPoint, reach: CGFloat, now: Double, amount: Double, px: CGFloat) {
        guard amount > 0 else { return }
        let frame = Int(now * 12)
        for bolt in 0..<3 {
            guard SceneNoise.rand(bolt, frame) < amount else { continue }
            var p = CGPoint(x: at.x + reach * CGFloat(SceneNoise.rand(bolt, frame + 1) - 0.5) * 1.6, y: at.y - reach)
            for step in 0..<10 {
                square(ctx, p, px * 2, step % 3 == 0 ? 0xFFFFFF : 0xFFF07A, 0.95, px: px)
                p.x += px * 2 * CGFloat(SceneNoise.rand(bolt * 20 + step, frame) > 0.5 ? 1 : -1)
                p.y += reach * 0.2
            }
        }
    }

    /// A big golden ring opening at `at` (k: 0…1).
    static func bigRing(_ ctx: GraphicsContext, at: CGPoint, radius: CGFloat, k: Double, px: CGFloat) {
        guard k > 0 else { return }
        let r = radius * CGFloat(min(1, k))
        glow(ctx, at, radius: r * 1.2, 0xFFE27A, 0.35 * min(1, k))
        let steps = max(12, Int(r / px * 4))
        for i in 0..<steps {
            let a = Double(i) / Double(steps) * 2 * .pi
            let p = CGPoint(x: at.x + CGFloat(cos(a)) * r, y: at.y + CGFloat(sin(a)) * r * 1.05)
            let lit = sin(a + 2.4) > 0.3
            square(ctx, p, px * 3, lit ? 0xFFF0A2 : 0xF0B428, 1, px: px)
        }
    }

    /// A blade of light slashing across the scene (k: 0…1).
    static func slash(_ ctx: GraphicsContext, size: CGSize, k: Double, px: CGFloat) {
        guard k > 0, k < 1 else { return }
        let from = CGPoint(x: size.width * 0.18, y: size.height * 0.15)
        let to = CGPoint(x: size.width * 0.82, y: size.height * 0.82)
        let head = min(1, k * 1.6), tail = max(0, k * 1.6 - 0.6)
        let steps = 70
        for i in 0..<steps {
            let u = Double(i) / Double(steps)
            guard u >= tail, u <= head else { continue }
            let p = CGPoint(x: from.x + (to.x - from.x) * u, y: from.y + (to.y - from.y) * u)
            square(ctx, p, px * 3, u > head - 0.06 ? 0xFFFFFF : 0xBFF0FF, 0.95, px: px)
        }
    }

    /// Rain over the whole scene.
    static func rain(_ ctx: GraphicsContext, size: CGSize, now: Double, px: CGFloat) {
        for i in 0..<46 {
            let speed = 0.9 + 0.5 * SceneNoise.rand(i, 2)
            let u = (now * speed + SceneNoise.rand(i, 1)).truncatingRemainder(dividingBy: 1)
            let x = size.width * SceneNoise.rand(i, 3) - CGFloat(u) * size.height * 0.25
            let y = size.height * (CGFloat(u) * 1.2 - 0.1)
            for s in 0..<3 {
                let rect = CGRect(x: ((x + CGFloat(s) * px * 0.5) / px).rounded() * px,
                                  y: ((y - CGFloat(s) * px * 2) / px).rounded() * px, width: px, height: px * 2)
                ctx.fill(Path(rect), with: .color(Color(hex: 0xCFE6FF).opacity(0.55 - Double(s) * 0.12)))
            }
        }
    }

    /// Little stars twinkling in the top of the sky.
    static func stars(_ ctx: GraphicsContext, size: CGSize, now: Double, band: CGFloat, px: CGFloat) {
        for i in 0..<26 {
            let p = CGPoint(x: size.width * SceneNoise.rand(i, 21), y: size.height * band * SceneNoise.rand(i, 22))
            let tw = 0.45 + 0.55 * (0.5 + 0.5 * sin(now * (1.2 + SceneNoise.rand(i, 23) * 2) + Double(i)))
            square(ctx, p, px * (i % 5 == 0 ? 2 : 1), 0xFFFFFF, tw, px: px)
        }
    }

    /// Leaves swirling in to `at` (k: 0…1).
    static func swirl(_ ctx: GraphicsContext, at: CGPoint, reach: CGFloat, k: Double, now: Double, colors: [UInt],
                      px: CGFloat) {
        guard k > 0, k < 1 else { return }
        for i in 0..<14 {
            let a = Double(i) / 14 * 2 * .pi + now * 5
            let r = reach * CGFloat(1 - k) * (0.6 + 0.4 * CGFloat(SceneNoise.rand(i, 5)))
            let p = CGPoint(x: at.x + CGFloat(cos(a)) * r, y: at.y + CGFloat(sin(a)) * r * 0.55)
            let rect = CGRect(x: (p.x / px).rounded() * px, y: (p.y / px).rounded() * px, width: px * 2, height: px)
            ctx.fill(Path(rect), with: .color(Color(hex: colors[i % colors.count]).opacity(0.95)))
        }
    }
}
