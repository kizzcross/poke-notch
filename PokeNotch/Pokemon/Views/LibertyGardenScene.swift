//
//  LibertyGardenScene.swift
//  PokeNotch
//
//  Liberty Garden on a festival night (MythicalEvents.libertyGarden), as in Black and
//  White: the lighthouse on the little island across the bay from Castelia City,
//  whose towers glitter on the water while fireworks pop over them, with the
//  Skyarrow Bridge far away. Team Plasma grunts hide behind the bushes, looking for
//  Victini; touch one and he runs off, and the lighthouse's lamp burns warmer with
//  every grunt gone. After the last one the lamp blazes, a fireball shoots out of it
//  and writes a giant V of fire across the sky, fireworks burst all around, and
//  Victini comes out of the V's point.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum LibertyGardenTimeline {
    /// The lamp blazes…
    static let lampEnd = 0.5
    /// …a fireball shoots out of it to the V's first tip…
    static let launchEnd = 1.1
    /// …and writes the V: down to its point, then up to the other tip.
    static let pointAt = 1.5
    static let vEnd = 1.9
    /// Victini comes out of the V's point.
    static let victiniStart = 2.2
    static let victiniEnd = 2.9
    static let end = 3.8
    /// The fireworks that burst around the V, and where (across and down the sky).
    static let bursts: [(at: Double, x: Double, y: Double)] = [
        (1.9, 0.5, 0.17), (2.1, 0.17, 0.2), (2.35, 0.71, 0.3), (2.6, 0.3, 0.4), (2.95, 0.08, 0.36), (3.3, 0.6, 0.08),
    ]
}

/// Where things stand in Liberty Garden, for a scene of `size`.
struct LibertyGardenLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// Where the bay meets Castelia City.
    var horizon: CGFloat { h * 0.5 }
    /// The island's shore.
    var lawn: CGFloat { h * 0.66 }
    var lighthouseFoot: CGPoint { CGPoint(x: w * 0.85, y: h * 0.74) }
    var lighthouseHeight: CGFloat { h * 0.66 }
    /// The lamp, in the glass room at the top.
    var lamp: CGPoint { CGPoint(x: lighthouseFoot.x, y: lighthouseFoot.y - lighthouseHeight * 0.825) }
    /// The V of fire: its two tips and its point.
    var vLeft: CGPoint { CGPoint(x: w * 0.3, y: h * 0.1) }
    var vPoint: CGPoint { CGPoint(x: w * 0.5, y: h * 0.58) }
    var vRight: CGPoint { CGPoint(x: w * 0.7, y: h * 0.1) }
    /// Where Victini floats, in front of the V.
    var victini: CGPoint { CGPoint(x: w * 0.5, y: h * 0.56) }
    /// A grunt's height, near.
    var grunt: CGFloat { max(26, h * 0.4) }

    /// A grunt's foot at a spot, and how big he looks.
    func spot(_ s: RitualSpot) -> (point: CGPoint, scale: CGFloat) {
        let depth = CGFloat(s.y)
        let y = lawn + (h * 0.98 - lawn) * (0.3 + 0.7 * depth)
        return (CGPoint(x: w * (0.07 + 0.66 * CGFloat(s.x)), y: y), 0.7 + 0.3 * depth)
    }

    /// The bush a grunt hides behind.
    func bush(scale: CGFloat) -> CGSize { CGSize(width: grunt * 0.95 * scale, height: grunt * 0.42 * scale) }

    /// Where the fireball is, nil when it isn't flying.
    func fireball(_ t: Double) -> CGPoint? {
        typealias T = LibertyGardenTimeline
        if t >= T.lampEnd, t < T.launchEnd {
            let u = CGFloat(SceneNoise.progress(t, T.lampEnd, T.launchEnd))
            return quad(lamp, CGPoint(x: w * 0.6, y: -h * 0.06), vLeft, u)
        }
        if t >= T.launchEnd, t < T.pointAt {
            return lerp(vLeft, vPoint, CGFloat(pow(SceneNoise.progress(t, T.launchEnd, T.pointAt), 1.4)))
        }
        if t >= T.pointAt, t < T.vEnd {
            return lerp(vPoint, vRight, CGFloat(1 - pow(1 - SceneNoise.progress(t, T.pointAt, T.vEnd), 1.4)))
        }
        return nil
    }

    /// The V written so far.
    func vPath(_ t: Double) -> Path {
        typealias T = LibertyGardenTimeline
        var path = Path()
        guard t >= T.launchEnd else { return path }
        path.move(to: vLeft)
        if t < T.pointAt, let at = fireball(t) {
            path.addLine(to: at)
            return path
        }
        path.addLine(to: vPoint)
        if t < T.vEnd, let at = fireball(t) {
            path.addLine(to: at)
            return path
        }
        path.addLine(to: vRight)
        return path
    }

    private func lerp(_ a: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
    }

    private func quad(_ a: CGPoint, _ c: CGPoint, _ b: CGPoint, _ u: CGFloat) -> CGPoint {
        let v = 1 - u
        return CGPoint(x: v * v * a.x + 2 * v * u * c.x + u * u * b.x, y: v * v * a.y + 2 * v * u * c.y + u * u * b.y)
    }
}

struct LibertyGardenScene: View {
    let scene: RitualScene
    /// The grunts' Black and White sprite, once it's downloaded.
    @State private var gruntSprite = TrainerArt.cachedPath(PlasmaGrunt.sprite)

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = LibertyGardenLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.sky()
                    draw.cityFireworks()
                    draw.city()
                    draw.bridge()
                    draw.bay()
                    draw.island()
                    draw.bushes(scene.ritual.spots.map { layout.spot($0) })
                    draw.lighthouse()
                    draw.beam()
                }
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.celebration()
                    draw.fireV()
                    draw.fireball()
                }
                .allowsHitTesting(false)
                grunt(layout, now: now)
                victini(layout, now: now, t: t)
                Canvas { ctx, _ in
                    painter(ctx, layout, now: now, t: t).embers()
                }
                .allowsHitTesting(false)
            }
        }
        .task { if gruntSprite == nil { gruntSprite = await TrainerArt.ensure(PlasmaGrunt.sprite) } }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: LibertyGardenLayout, now: Double, t: Double) -> LibertyGardenPainter {
        LibertyGardenPainter(ctx: ctx, layout: layout, now: now, t: t, progress: scene.progress, reduced: scene.reduced)
    }

    /// The Plasma Grunt hiding behind a bush.
    @ViewBuilder private func grunt(_ layout: LibertyGardenLayout, now: Double) -> some View {
        if scene.showsTouch {
            let spot = layout.spot(scene.spot)
            let box = CGSize(width: layout.grunt * spot.scale, height: layout.grunt * 1.35 * spot.scale)
            RitualTouch(scene: scene, at: CGPoint(x: spot.point.x, y: spot.point.y - box.height / 2), size: box,
                        name: "Plasma Grunt") {
                PlasmaGrunt(now: now, bush: layout.bush(scale: spot.scale), sprite: gruntSprite)
            }
        }
    }

    /// Victini coming out of the V's point and floating in front of it.
    @ViewBuilder private func victini(_ layout: LibertyGardenLayout, now: Double, t: Double) -> some View {
        if t >= LibertyGardenTimeline.victiniStart || scene.phase == .appeared {
            let size = layout.size.height * 0.72
            let p = SceneNoise.progress(t, LibertyGardenTimeline.victiniStart, LibertyGardenTimeline.victiniEnd)
            let eased = 1 - pow(1 - p, 3)
            let bob = sin(now * 2.4) * 3 * p
            let y = layout.vPoint.y + (layout.victini.y - layout.vPoint.y) * eased + bob
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFB347).opacity(0.6), Color(hex: 0xFF6A1A).opacity(0.18), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.15, height: size * 1.15)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(0.3 + 0.7 * eased)
            }
            .frame(width: size, height: size)
            .position(x: layout.victini.x, y: y)
            .opacity(SceneNoise.progress(t, LibertyGardenTimeline.victiniStart, LibertyGardenTimeline.victiniStart + 0.25))
            .allowsHitTesting(false)
        }
    }
}

/// A bush in Liberty Garden: grunts hide behind them.
enum LibertyBush {
    static func draw(_ ctx: GraphicsContext, foot: CGPoint, size: CGSize) {
        let w = size.width, h = size.height
        var bush = Path()
        bush.addEllipse(in: CGRect(x: foot.x - w * 0.5, y: foot.y - h * 0.72, width: w * 0.56, height: h * 0.78))
        bush.addEllipse(in: CGRect(x: foot.x - w * 0.06, y: foot.y - h * 0.8, width: w * 0.56, height: h * 0.86))
        bush.addEllipse(in: CGRect(x: foot.x - w * 0.3, y: foot.y - h, width: w * 0.6, height: h))
        ctx.fill(bush, with: .linearGradient(Gradient(colors: [Color(hex: 0x3C8446), Color(hex: 0x1A4024)]),
                                             startPoint: CGPoint(x: foot.x, y: foot.y - h), endPoint: foot))
        // Leaves catching the city's light.
        for i in 0..<5 {
            let x = foot.x + CGFloat(SceneNoise.rand(i, 70) - 0.5) * w * 0.7
            let y = foot.y - h * (0.45 + 0.4 * CGFloat(SceneNoise.rand(i, 71)))
            ctx.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 1, width: 4, height: 2)), with: .color(Color(hex: 0x5FAE5E).opacity(0.7)))
        }
    }
}

/// A Team Plasma grunt peeking out from behind a bush, with a "!" over his head: his
/// sprite from Black and White (a Showdown trainer sprite, like the trainer battles'),
/// or a drawn one until it's downloaded.
private struct PlasmaGrunt: View {
    static let sprite = "plasmagrunt-gen5bw"
    let now: Double
    let bush: CGSize
    let sprite: String?

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height, u = height / 1.35
            let peek = CGFloat(sin(now * 2.2)) * u * 0.05
            ZStack(alignment: .topLeading) {
                if let sprite {
                    SpriteImage(path: sprite, size: height * 1.08, grounded: true)
                        .frame(width: height * 1.08, height: height * 1.08)
                        .position(x: geo.size.width / 2 + peek, y: height * 0.46 + bush.height * 0.22)
                }
                Canvas { ctx, size in
                    if sprite == nil { Self.drawn(ctx, size: size, now: now) }
                    Self.exclamation(ctx, at: CGPoint(x: size.width / 2 + peek + u * 0.3, y: u * 0.08 + CGFloat(sin(now * 4)) * 1.2),
                                     radius: max(4, u * 0.12))
                    LibertyBush.draw(ctx, foot: CGPoint(x: size.width / 2, y: size.height), size: bush)
                }
            }
        }
    }

    /// "!": he's looking for Victini.
    private static func exclamation(_ ctx: GraphicsContext, at bubble: CGPoint, radius r: CGFloat) {
        let ink = Color(hex: 0x1B2238)
        let circle = Path(ellipseIn: CGRect(x: bubble.x - r, y: bubble.y - r, width: r * 2, height: r * 2))
        ctx.fill(circle, with: .color(.white))
        ctx.stroke(circle, with: .color(ink), lineWidth: 1)
        ctx.fill(Path(CGRect(x: bubble.x - r * 0.14, y: bubble.y - r * 0.62, width: r * 0.28, height: r * 0.78)), with: .color(Color(hex: 0xD8343C)))
        ctx.fill(Path(CGRect(x: bubble.x - r * 0.14, y: bubble.y + r * 0.32, width: r * 0.28, height: r * 0.28)), with: .color(Color(hex: 0xD8343C)))
    }

    /// A grunt in his hooded tunic, drawn: only until the sprite is downloaded.
    private static func drawn(_ ctx: GraphicsContext, size: CGSize, now: Double) {
        do {
            let width = size.width, height = size.height
            let u = height / 1.35
            let peek = CGFloat(sin(now * 2.2)) * u * 0.05
            let cx = width / 2 + peek
            let shoulders = height - u * 0.66
            let ink = Color(hex: 0x1B2238)

            // The tunic.
            var robe = Path()
            robe.move(to: CGPoint(x: cx - u * 0.2, y: shoulders + u * 0.04))
            robe.addQuadCurve(to: CGPoint(x: cx + u * 0.2, y: shoulders + u * 0.04), control: CGPoint(x: cx, y: shoulders - u * 0.06))
            robe.addLine(to: CGPoint(x: cx + u * 0.27, y: height))
            robe.addLine(to: CGPoint(x: cx - u * 0.27, y: height))
            robe.closeSubpath()
            ctx.fill(robe, with: .linearGradient(Gradient(colors: [Color(hex: 0xD3DAE8), Color(hex: 0x8E9AB4)]),
                                                 startPoint: CGPoint(x: cx, y: shoulders), endPoint: CGPoint(x: cx, y: height)))
            ctx.stroke(robe, with: .color(ink), lineWidth: 1)
            var trim = Path()
            trim.move(to: CGPoint(x: cx, y: shoulders + u * 0.06))
            trim.addLine(to: CGPoint(x: cx, y: height))
            ctx.stroke(trim, with: .color(Color(hex: 0x3E4A6E)), lineWidth: max(1, u * 0.05))

            // Team Plasma's shield on the chest.
            let s = u * 0.16, sy = shoulders + u * 0.2
            var shield = Path()
            shield.move(to: CGPoint(x: cx - s / 2, y: sy - s / 2))
            shield.addLine(to: CGPoint(x: cx + s / 2, y: sy - s / 2))
            shield.addLine(to: CGPoint(x: cx + s / 2, y: sy))
            shield.addQuadCurve(to: CGPoint(x: cx, y: sy + s * 0.6), control: CGPoint(x: cx + s / 2, y: sy + s * 0.45))
            shield.addQuadCurve(to: CGPoint(x: cx - s / 2, y: sy), control: CGPoint(x: cx - s / 2, y: sy + s * 0.45))
            shield.closeSubpath()
            ctx.fill(shield, with: .color(Color(hex: 0x24305A)))
            ctx.stroke(shield, with: .color(.white.opacity(0.7)), lineWidth: 0.7)
            ctx.fill(Path(CGRect(x: cx - s * 0.12, y: sy - s * 0.3, width: s * 0.24, height: s * 0.6)), with: .color(Color(hex: 0x7FD3FF)))

            // The hood, pointed like a knight's.
            var hood = Path()
            hood.move(to: CGPoint(x: cx - u * 0.17, y: shoulders + u * 0.05))
            hood.addQuadCurve(to: CGPoint(x: cx, y: shoulders - u * 0.38), control: CGPoint(x: cx - u * 0.21, y: shoulders - u * 0.3))
            hood.addQuadCurve(to: CGPoint(x: cx + u * 0.17, y: shoulders + u * 0.05), control: CGPoint(x: cx + u * 0.21, y: shoulders - u * 0.3))
            hood.closeSubpath()
            ctx.fill(hood, with: .linearGradient(Gradient(colors: [Color(hex: 0xE2E7F0), Color(hex: 0xA6B1C8)]),
                                                 startPoint: CGPoint(x: cx, y: shoulders - u * 0.38), endPoint: CGPoint(x: cx, y: shoulders)))
            ctx.stroke(hood, with: .color(ink), lineWidth: 1)
            let face = CGRect(x: cx - u * 0.1 + peek * 0.4, y: shoulders - u * 0.2, width: u * 0.2, height: u * 0.19)
            ctx.fill(Path(ellipseIn: face), with: .color(Color(hex: 0xF0C8A0)))
            ctx.fill(Path(ellipseIn: CGRect(x: face.minX, y: face.minY - u * 0.02, width: face.width, height: face.height * 0.42)),
                     with: .color(Color(hex: 0x8E9AB4)))
            for side in [-1.0, 1.0] {
                let eye = CGPoint(x: face.midX + CGFloat(side) * u * 0.045, y: face.midY + u * 0.01)
                ctx.fill(Path(ellipseIn: CGRect(x: eye.x - 1, y: eye.y - 1.2, width: 2, height: 2.4)), with: .color(ink))
            }

        }
    }
}

/// Draws the night over the bay, Castelia City, the island, the lighthouse, the V of
/// fire and the fireworks.
private struct LibertyGardenPainter {
    let ctx: GraphicsContext
    let layout: LibertyGardenLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// 0…1: how many grunts ran off.
    let progress: Double
    let reduced: Bool

    private typealias T = LibertyGardenTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private static let palette: [UInt] = [0xFFD34E, 0xFF8A3D, 0xFF5A5A, 0xFFF4D6, 0xFF8FD0, 0x8FE3FF]

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x070A24), Color(hex: 0x1A1D4E), Color(hex: 0x3F2C66), Color(hex: 0x8A4A6A)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        for i in 0..<28 {
            let x = w * rand(i, 1), y = layout.horizon * 0.6 * rand(i, 2)
            let twinkle = 0.3 + 0.5 * (0.5 + 0.5 * sin(now * 2 + rand(i, 3) * 6))
            ctx.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)), with: .color(.white.opacity(twinkle)))
        }
        // The whole sky flashes when the V is written.
        if t >= T.vEnd, t < T.vEnd + 0.5 {
            let p = SceneNoise.progress(t, T.vEnd, T.vEnd + 0.5)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xFFB060).opacity(0.3 * (1 - p))))
        }
    }

    /// A firework: sparks flying out from `c`, drooping and fading as `age` goes 0…1.
    private func firework(_ c: CGPoint, radius: CGFloat, age: Double, color: Color, seed: Int) {
        guard age >= 0, age < 1 else { return }
        let spread = CGFloat(1 - pow(1 - age, 3))
        let drop = radius * 0.35 * CGFloat(age * age)
        let fade = 1 - age
        var trails = Path(), sparks = Path()
        let n = 22
        for k in 0..<n {
            let a = Double(k) / Double(n) * 2 * .pi + rand(seed, k) * 0.2
            let d = radius * spread * CGFloat(0.8 + 0.2 * rand(seed + k, 3))
            let dx = CGFloat(cos(a)), dy = CGFloat(sin(a))
            let p = CGPoint(x: c.x + dx * d, y: c.y + dy * d + drop)
            trails.move(to: CGPoint(x: c.x + dx * d * 0.72, y: c.y + dy * d * 0.72 + drop * 0.8))
            trails.addLine(to: p)
            sparks.addEllipse(in: CGRect(x: p.x - 1.6, y: p.y - 1.6, width: 3.2, height: 3.2))
        }
        var glow = ctx
        glow.addFilter(.blur(radius: 2))
        glow.stroke(trails, with: .color(color.opacity(0.8 * fade)), lineWidth: 3)
        ctx.stroke(trails, with: .color(color.opacity(fade)), lineWidth: 1.5)
        ctx.fill(sparks, with: .color(Color.white.opacity(0.9 * fade)))
        if age < 0.12 {
            let f = 1 - age / 0.12
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius * 0.3, y: c.y - radius * 0.3, width: radius * 0.6, height: radius * 0.6)),
                     with: .radialGradient(Gradient(colors: [Color.white.opacity(f), .clear]), center: c, startRadius: 0, endRadius: radius * 0.3))
        }
    }

    /// Small fireworks over Castelia City, all night long.
    func cityFireworks() {
        guard !reduced else { return }
        for slot in 0..<3 {
            let period = 3.0
            let shifted = now + Double(slot) * 1.1
            let cycle = Int(floor(shifted / period))
            let age = (shifted - Double(cycle) * period) / 1.5
            let seed = abs(cycle &* 7 &+ slot &* 131)
            let c = CGPoint(x: w * (0.05 + 0.5 * rand(seed, 1)), y: h * (0.08 + 0.2 * rand(seed, 2)))
            firework(c, radius: h * CGFloat(0.06 + 0.04 * rand(seed, 3)), age: age,
                     color: Color(hex: Self.palette[seed % Self.palette.count]).opacity(0.75), seed: seed)
        }
    }

    /// Castelia City's towers across the bay, their windows lit, and their light on the water.
    func city() {
        let base = layout.horizon
        let end = w * 0.66
        var x: CGFloat = -2
        var i = 0
        var lit = Path(), dim = Path(), glints = Path()
        while x < end {
            let bw = w * CGFloat(0.022 + 0.03 * rand(i, 10))
            let middle = max(0.3, 1 - abs(Double(x / end) - 0.45) * 1.4)
            let bh = h * CGFloat(0.08 + 0.27 * rand(i, 11) * middle)
            let tower = CGRect(x: x, y: base - bh, width: bw, height: bh + 1)
            let shade = 0.85 + 0.3 * rand(i, 12)
            ctx.fill(Path(tower), with: .linearGradient(Gradient(colors: [Color(hex: 0x2A2D5E).opacity(shade), Color(hex: 0x15173A)]),
                                                        startPoint: CGPoint(x: x, y: tower.minY), endPoint: CGPoint(x: x, y: base)))
            let cols = max(1, Int(bw / 3.5)), rows = max(1, Int((bh - 3) / 4))
            for r in 0..<rows {
                for c in 0..<cols {
                    let k = i * 1000 + r * 31 + c
                    let window = CGRect(x: x + 1.5 + CGFloat(c) * 3.5, y: tower.minY + 2.5 + CGFloat(r) * 4, width: 1.4, height: 1.6)
                    if rand(k, 13) < 0.42 { lit.addRect(window) } else if rand(k, 14) < 0.3 { dim.addRect(window) }
                }
            }
            // The tallest ones have a red light blinking on top.
            if bh > h * 0.25 {
                var mast = Path()
                mast.move(to: CGPoint(x: x + bw / 2, y: tower.minY))
                mast.addLine(to: CGPoint(x: x + bw / 2, y: tower.minY - h * 0.05))
                ctx.stroke(mast, with: .color(Color(hex: 0x2A2D5E)), lineWidth: 1)
                let blink = sin(now * 3 + Double(i)) > 0 ? 1.0 : 0.25
                ctx.fill(Path(ellipseIn: CGRect(x: x + bw / 2 - 1.2, y: tower.minY - h * 0.05 - 1.2, width: 2.4, height: 2.4)),
                         with: .color(Color(hex: 0xFF4A4A).opacity(blink)))
            }
            // Its lights shimmer on the bay.
            for k in 0..<3 {
                let y = base + (layout.lawn - base) * CGFloat(k + 1) / 4.5
                let sway = CGFloat(sin(now * 2 + Double(i * 3 + k))) * 2
                glints.addRect(CGRect(x: x + bw * 0.2 + sway, y: y, width: bw * 0.6, height: 1))
            }
            x += bw + w * 0.004
            i += 1
        }
        ctx.fill(dim, with: .color(Color(hex: 0xFFD98A).opacity(0.35)))
        ctx.fill(lit, with: .color(Color(hex: 0xFFE3A0).opacity(0.85)))
        ctx.fill(glints, with: .color(Color(hex: 0xFFD98A).opacity(0.3)))
    }

    /// The Skyarrow Bridge, far away to the right.
    func bridge() {
        let deck = layout.horizon - h * 0.025
        let towers = [w * 0.7, w * 0.95]
        var line = Path()
        line.move(to: CGPoint(x: w * 0.62, y: deck))
        line.addLine(to: CGPoint(x: w + 2, y: deck))
        ctx.stroke(line, with: .color(Color(hex: 0x3A3F72)), lineWidth: 2)
        var cables = Path()
        for x in towers {
            ctx.fill(Path(CGRect(x: x - 1.5, y: deck - h * 0.14, width: 3, height: h * 0.14)), with: .color(Color(hex: 0x3A3F72)))
        }
        cables.move(to: CGPoint(x: w * 0.62, y: deck))
        cables.addQuadCurve(to: CGPoint(x: towers[0], y: deck - h * 0.14), control: CGPoint(x: w * 0.68, y: deck - h * 0.02))
        cables.addQuadCurve(to: CGPoint(x: towers[1], y: deck - h * 0.14), control: CGPoint(x: (towers[0] + towers[1]) / 2, y: deck + h * 0.04))
        ctx.stroke(cables, with: .color(Color(hex: 0x4A5088)), lineWidth: 1)
        var lights = Path()
        var x = w * 0.63
        while x < w {
            lights.addEllipse(in: CGRect(x: x, y: deck - 1, width: 1.6, height: 1.6))
            x += 7
        }
        ctx.fill(lights, with: .color(Color(hex: 0xFFE7A8).opacity(0.8)))
    }

    func bay() {
        ctx.fill(Path(CGRect(x: 0, y: layout.horizon, width: w, height: h - layout.horizon)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x2A2556), Color(hex: 0x121433)]),
                                       startPoint: CGPoint(x: 0, y: layout.horizon), endPoint: CGPoint(x: 0, y: layout.lawn)))
        ctx.fill(Path(CGRect(x: 0, y: layout.horizon, width: w, height: 1)), with: .color(Color(hex: 0x8A6A9A).opacity(0.5)))
        var ripples = Path()
        for i in 0..<16 {
            let y = layout.horizon + (layout.lawn - layout.horizon) * CGFloat(rand(i, 20))
            let x = w * CGFloat(rand(i, 21)) + CGFloat(sin(now * 0.8 + Double(i))) * 6
            ripples.addRect(CGRect(x: x, y: y, width: 6 + 10 * CGFloat(rand(i, 22)), height: 0.8))
        }
        ctx.fill(ripples, with: .color(Color(hex: 0x8C8ACC).opacity(0.25)))
    }

    /// The island: a lawn behind a stone seawall, trees, a path to the lighthouse and lamps.
    func island() {
        var edge = Path()
        edge.move(to: CGPoint(x: -2, y: layout.lawn))
        for s in 1...24 {
            let x = w * CGFloat(s) / 24
            edge.addLine(to: CGPoint(x: x, y: layout.lawn + h * 0.012 * CGFloat(sin(Double(s) * 1.3))))
        }
        var ground = edge
        ground.addLine(to: CGPoint(x: w + 2, y: h + 2))
        ground.addLine(to: CGPoint(x: -2, y: h + 2))
        ground.closeSubpath()
        ctx.fill(ground, with: .linearGradient(Gradient(colors: [Color(hex: 0x2E6A3A), Color(hex: 0x173A22)]),
                                               startPoint: CGPoint(x: 0, y: layout.lawn), endPoint: CGPoint(x: 0, y: h)))
        ctx.stroke(edge, with: .color(Color(hex: 0xC9C1A6).opacity(0.85)), lineWidth: 2.5)
        var under = edge
        under = under.offsetBy(dx: 0, dy: 2.2)
        ctx.stroke(under, with: .color(Color(hex: 0x5E5A4C)), lineWidth: 1)

        // Trees behind the lighthouse and at the edges.
        for (x, s) in [(w * 0.75, 1.0), (w * 0.97, 1.1), (w * 0.015, 0.9)] as [(CGFloat, CGFloat)] {
            let size = h * 0.15 * s
            let foot = CGPoint(x: x, y: layout.lawn + h * 0.05)
            ctx.fill(Path(CGRect(x: foot.x - 1.5, y: foot.y - size * 0.5, width: 3, height: size * 0.5)), with: .color(Color(hex: 0x3A2A1E)))
            var crown = Path()
            crown.addEllipse(in: CGRect(x: foot.x - size * 0.5, y: foot.y - size * 1.2, width: size * 0.65, height: size * 0.7))
            crown.addEllipse(in: CGRect(x: foot.x - size * 0.15, y: foot.y - size * 1.25, width: size * 0.65, height: size * 0.75))
            crown.addEllipse(in: CGRect(x: foot.x - size * 0.35, y: foot.y - size * 1.5, width: size * 0.7, height: size * 0.7))
            ctx.fill(crown, with: .linearGradient(Gradient(colors: [Color(hex: 0x2E6B3E), Color(hex: 0x153A22)]),
                                                  startPoint: CGPoint(x: foot.x, y: foot.y - size * 1.5), endPoint: CGPoint(x: foot.x, y: foot.y - size * 0.5)))
        }

        // The stone path up to the lighthouse door.
        let door = layout.lighthouseFoot
        var path = Path()
        path.move(to: CGPoint(x: door.x - h * 0.035, y: door.y))
        path.addLine(to: CGPoint(x: door.x + h * 0.035, y: door.y))
        path.addLine(to: CGPoint(x: w * 0.82, y: h + 2))
        path.addLine(to: CGPoint(x: w * 0.68, y: h + 2))
        path.closeSubpath()
        ctx.fill(path, with: .color(Color(hex: 0x8D8672).opacity(0.55)))

        // Flower beds in Victini's colors.
        var flowers = Path(), gold = Path()
        for i in 0..<70 {
            let x = w * CGFloat(rand(i, 30)), y = layout.lawn + h * 0.04 + (h - layout.lawn) * CGFloat(rand(i, 31)) * 0.9
            let dot = CGRect(x: x, y: y, width: 1.8, height: 1.8)
            if rand(i, 32) < 0.5 { flowers.addEllipse(in: dot) } else { gold.addEllipse(in: dot) }
        }
        ctx.fill(flowers, with: .color(Color(hex: 0xFF7A4A).opacity(0.75)))
        ctx.fill(gold, with: .color(Color(hex: 0xFFD25A).opacity(0.7)))

        // Lamps along the path.
        for x in [w * 0.64, w * 0.94] {
            let foot = CGPoint(x: x, y: h * 0.9)
            ctx.fill(Path(CGRect(x: foot.x - 0.8, y: foot.y - h * 0.17, width: 1.6, height: h * 0.17)), with: .color(Color(hex: 0x1E2236)))
            let bulb = CGPoint(x: foot.x, y: foot.y - h * 0.18)
            ctx.fill(Path(ellipseIn: CGRect(x: bulb.x - 9, y: bulb.y - 9, width: 18, height: 18)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE3A0).opacity(0.55), .clear]), center: bulb, startRadius: 0, endRadius: 9))
            ctx.fill(Path(ellipseIn: CGRect(x: bulb.x - 2, y: bulb.y - 2, width: 4, height: 4)), with: .color(Color(hex: 0xFFF1C8)))
        }
    }

    /// The bushes the grunts hide behind.
    func bushes(_ spots: [(point: CGPoint, scale: CGFloat)]) {
        for (foot, scale) in spots.sorted(by: { $0.point.y < $1.point.y }) {
            LibertyBush.draw(ctx, foot: foot, size: layout.bush(scale: scale))
        }
    }

    /// How bright the lamp burns: warmer with every grunt gone, blazing at the awakening.
    private var glow: Double {
        let warm = 0.25 + 0.6 * progress + 0.05 * sin(now * 7)
        if t < 0 { return warm }
        if t < T.lampEnd { return warm + (1.5 - warm) * SceneNoise.progress(t, 0, T.lampEnd) }
        if t < T.launchEnd { return 1.5 }
        return 1.5 - 0.5 * SceneNoise.progress(t, T.launchEnd, T.vEnd)
    }

    /// The lighthouse: white, with a patina-green gallery and dome like Liberty's.
    func lighthouse() {
        let foot = layout.lighthouseFoot, tall = layout.lighthouseHeight, cx = foot.x
        let patina = Color(hex: 0x5FAE98), ink = Color(hex: 0x1E2338)
        let lamp = min(1, glow)

        // Plinth.
        let plinth = CGRect(x: cx - tall * 0.17, y: foot.y - tall * 0.08, width: tall * 0.34, height: tall * 0.08 + 2)
        ctx.fill(Path(plinth), with: .linearGradient(Gradient(colors: [Color(hex: 0xB8BCCF), Color(hex: 0x7C8098)]),
                                                     startPoint: CGPoint(x: plinth.minX, y: 0), endPoint: CGPoint(x: plinth.maxX, y: 0)))
        ctx.stroke(Path(plinth), with: .color(ink), lineWidth: 1)

        // The tower.
        let bottom = foot.y - tall * 0.08, top = foot.y - tall * 0.745
        var tower = Path()
        tower.move(to: CGPoint(x: cx - tall * 0.105, y: bottom))
        tower.addLine(to: CGPoint(x: cx - tall * 0.065, y: top))
        tower.addLine(to: CGPoint(x: cx + tall * 0.065, y: top))
        tower.addLine(to: CGPoint(x: cx + tall * 0.105, y: bottom))
        tower.closeSubpath()
        ctx.fill(tower, with: .linearGradient(Gradient(colors: [Color(hex: 0xF6F3EA), Color(hex: 0xE0DCCF), Color(hex: 0x9EA4BE)]),
                                              startPoint: CGPoint(x: cx - tall * 0.1, y: 0), endPoint: CGPoint(x: cx + tall * 0.1, y: 0)))
        ctx.stroke(tower, with: .color(ink), lineWidth: 1)
        // Windows warming up, and the door.
        for k in 0..<3 {
            let y = bottom - (bottom - top) * (0.25 + 0.25 * CGFloat(k))
            let win = CGRect(x: cx - tall * 0.015, y: y - tall * 0.03, width: tall * 0.03, height: tall * 0.05)
            ctx.fill(Path(roundedRect: win, cornerRadius: tall * 0.015), with: .color(Color(hex: 0xFFD27A).opacity(0.25 + 0.7 * lamp)))
        }
        let door = CGRect(x: cx - tall * 0.028, y: bottom - tall * 0.09, width: tall * 0.056, height: tall * 0.09)
        ctx.fill(Path(roundedRect: door, cornerRadius: tall * 0.028), with: .color(Color(hex: 0xFFC860).opacity(0.5 + 0.4 * lamp)))
        ctx.stroke(Path(roundedRect: door, cornerRadius: tall * 0.028), with: .color(ink), lineWidth: 0.8)

        // Gallery and railing.
        let gallery = CGRect(x: cx - tall * 0.11, y: top - tall * 0.005, width: tall * 0.22, height: tall * 0.03)
        ctx.fill(Path(gallery), with: .color(patina))
        ctx.stroke(Path(gallery), with: .color(ink), lineWidth: 1)
        var rail = Path()
        rail.move(to: CGPoint(x: gallery.minX + 1, y: top - tall * 0.035))
        rail.addLine(to: CGPoint(x: gallery.maxX - 1, y: top - tall * 0.035))
        for k in 0...6 {
            let x = gallery.minX + 1 + (gallery.width - 2) * CGFloat(k) / 6
            rail.move(to: CGPoint(x: x, y: top - tall * 0.035))
            rail.addLine(to: CGPoint(x: x, y: top))
        }
        ctx.stroke(rail, with: .color(Color(hex: 0x2F5E52)), lineWidth: 0.8)

        // The glass lamp room.
        let room = CGRect(x: cx - tall * 0.055, y: foot.y - tall * 0.875, width: tall * 0.11, height: tall * 0.1)
        ctx.fill(Path(room), with: .color(Color(hex: 0x2A2E48)))
        ctx.fill(Path(room), with: .color(Color(hex: 0xFFE6A0).opacity(0.3 + 0.7 * lamp)))
        var mullions = Path()
        for k in 1...2 {
            let x = room.minX + room.width * CGFloat(k) / 3
            mullions.move(to: CGPoint(x: x, y: room.minY))
            mullions.addLine(to: CGPoint(x: x, y: room.maxY))
        }
        ctx.stroke(mullions, with: .color(ink.opacity(0.7)), lineWidth: 0.8)
        ctx.stroke(Path(room), with: .color(ink), lineWidth: 1)

        // The dome and its spike.
        var dome = Path()
        dome.move(to: CGPoint(x: cx - tall * 0.075, y: room.minY))
        dome.addQuadCurve(to: CGPoint(x: cx + tall * 0.075, y: room.minY), control: CGPoint(x: cx, y: room.minY - tall * 0.12))
        dome.closeSubpath()
        ctx.fill(dome, with: .linearGradient(Gradient(colors: [Color(hex: 0x8FD6C0), patina, Color(hex: 0x3E7E6C)]),
                                             startPoint: CGPoint(x: cx - tall * 0.07, y: 0), endPoint: CGPoint(x: cx + tall * 0.07, y: 0)))
        ctx.stroke(dome, with: .color(ink), lineWidth: 1)
        var spike = Path()
        spike.move(to: CGPoint(x: cx, y: room.minY - tall * 0.055))
        spike.addLine(to: CGPoint(x: cx, y: foot.y - tall))
        ctx.stroke(spike, with: .color(ink), lineWidth: 1.2)

        // The lamp's halo.
        let p = layout.lamp, r = h * 0.12 * CGFloat(glow)
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE3A0).opacity(0.6 * lamp), Color(hex: 0xFF9A3C).opacity(0.2 * lamp), .clear]),
                                       center: p, startRadius: 0, endRadius: r))
    }

    /// The lighthouse's beam sweeping over the bay.
    func beam() {
        let s = reduced ? 0.6 : sin(now * 1.1)
        let dir: CGFloat = s >= 0 ? 1 : -1
        let length = w * 0.8 * CGFloat(abs(s))
        guard length > 4 else { return }
        let p = layout.lamp, spread = h * 0.07
        var cone = Path()
        cone.move(to: p)
        cone.addLine(to: CGPoint(x: p.x + dir * length, y: p.y - spread * 0.5))
        cone.addLine(to: CGPoint(x: p.x + dir * length, y: p.y + spread))
        cone.closeSubpath()
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        soft.fill(cone, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE9B0).opacity(0.5 * min(1, glow + 0.2)), .clear]),
                                              startPoint: p, endPoint: CGPoint(x: p.x + dir * length, y: p.y)))
    }

    /// The fireworks around the V: one by one at the awakening, then on and on.
    func celebration() {
        guard t >= T.bursts[0].at else { return }
        if t < T.end {
            for (i, burst) in T.bursts.enumerated() {
                let c = CGPoint(x: w * burst.x, y: h * burst.y)
                firework(c, radius: h * CGFloat(0.18 + 0.05 * rand(i, 40)), age: (t - burst.at) / 1.3,
                         color: Color(hex: Self.palette[i % Self.palette.count]), seed: i * 17 + 3)
            }
        } else if !reduced {
            for slot in 0..<4 {
                let period = 2.4
                let shifted = now + Double(slot) * 0.6
                let cycle = Int(floor(shifted / period))
                let age = (shifted - Double(cycle) * period) / 1.3
                let seed = abs(cycle &* 11 &+ slot &* 97)
                let burst = T.bursts[seed % T.bursts.count]
                let c = CGPoint(x: w * (burst.x + (rand(seed, 41) - 0.5) * 0.08), y: h * (burst.y + (rand(seed, 42) - 0.5) * 0.08))
                firework(c, radius: h * CGFloat(0.15 + 0.06 * rand(seed, 43)), age: age,
                         color: Color(hex: Self.palette[seed % Self.palette.count]), seed: seed)
            }
        }
    }

    /// The V of fire: a burning stroke with flames licking up along it.
    func fireV() {
        guard t >= T.launchEnd else { return }
        let v = layout.vPath(t)
        let heat: Double = t < T.vEnd ? 1 : (t < T.victiniEnd ? 1.25 : 0.85 + 0.1 * sin(now * 3))
        var outer = ctx
        outer.addFilter(.blur(radius: 6))
        outer.stroke(v, with: .color(Color(hex: 0xFF5A14).opacity(min(1, 0.75 * heat))),
                     style: StrokeStyle(lineWidth: h * 0.11, lineCap: .round, lineJoin: .round))
        ctx.stroke(v, with: .color(Color(hex: 0xFF8A2E).opacity(min(1, 0.9 * heat))),
                   style: StrokeStyle(lineWidth: h * 0.055, lineCap: .round, lineJoin: .round))
        ctx.stroke(v, with: .color(Color(hex: 0xFFE6A0).opacity(min(1, heat))),
                   style: StrokeStyle(lineWidth: h * 0.022, lineCap: .round, lineJoin: .round))

        // Flames along the written part.
        let legs = [(layout.vLeft, layout.vPoint, T.launchEnd, T.pointAt), (layout.vPoint, layout.vRight, T.pointAt, T.vEnd)]
        var outerFlames = Path(), innerFlames = Path()
        var k = 0
        for (a, b, start, stop) in legs where t >= start {
            let written = t >= stop ? 1 : SceneNoise.progress(t, start, stop)
            let samples = 16
            for s in 0...samples where Double(s) / Double(samples) <= written {
                let u = CGFloat(s) / CGFloat(samples)
                let p = CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
                let flicker = reduced ? 0.8 : 0.6 + 0.4 * sin(now * 9 + Double(k) * 1.7)
                let tall = h * 0.07 * CGFloat(flicker) * CGFloat(min(1.2, heat))
                outerFlames.addPath(flame(at: p, tall: tall, wide: h * 0.024))
                innerFlames.addPath(flame(at: CGPoint(x: p.x, y: p.y + 1), tall: tall * 0.55, wide: h * 0.012))
                k += 1
            }
        }
        ctx.fill(outerFlames, with: .color(Color(hex: 0xFF7A1F).opacity(0.85)))
        ctx.fill(innerFlames, with: .color(Color(hex: 0xFFE07A)))
    }

    private func flame(at p: CGPoint, tall: CGFloat, wide: CGFloat) -> Path {
        var f = Path()
        f.move(to: CGPoint(x: p.x - wide, y: p.y))
        f.addQuadCurve(to: CGPoint(x: p.x, y: p.y - tall), control: CGPoint(x: p.x - wide, y: p.y - tall * 0.55))
        f.addQuadCurve(to: CGPoint(x: p.x + wide, y: p.y), control: CGPoint(x: p.x + wide, y: p.y - tall * 0.55))
        f.addQuadCurve(to: CGPoint(x: p.x - wide, y: p.y), control: CGPoint(x: p.x, y: p.y + wide))
        f.closeSubpath()
        return f
    }

    /// The fireball, with sparks streaming behind it.
    func fireball() {
        guard let head = layout.fireball(t) else { return }
        var sparks = Path()
        for k in 1...9 {
            guard let back = layout.fireball(t - Double(k) * 0.022) else { continue }
            let r = 3.2 - CGFloat(k) * 0.3
            sparks.addEllipse(in: CGRect(x: back.x - r, y: back.y - r, width: r * 2, height: r * 2))
        }
        ctx.fill(sparks, with: .color(Color(hex: 0xFFB347).opacity(0.8)))
        let r = h * 0.045
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r * 3, y: head.y - r * 3, width: r * 6, height: r * 6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFF9A3C).opacity(0.8), .clear]), center: head, startRadius: r * 0.5, endRadius: r * 3))
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF4D0)))
    }

    /// A burst of light at the V's point as Victini comes out, then embers rising around it.
    func embers() {
        if t >= T.victiniStart - 0.1, t < T.victiniStart + 0.6 {
            let p = SceneNoise.progress(t, T.victiniStart - 0.1, T.victiniStart + 0.6)
            let c = layout.vPoint, r = h * (0.1 + 0.5 * CGFloat(p))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [Color.white.opacity(0.9 * (1 - p)), Color(hex: 0xFF8A2E).opacity(0.5 * (1 - p)), .clear]),
                                           center: c, startRadius: 0, endRadius: r))
        }
        guard t >= T.victiniStart else { return }
        let shown = SceneNoise.progress(t, T.victiniStart, T.victiniEnd)
        let size = h * 0.72
        var embers = Path()
        for i in 0..<16 {
            let rise = (now * 0.45 + rand(i, 60)).truncatingRemainder(dividingBy: 1)
            let x = layout.victini.x + CGFloat(rand(i, 61) - 0.5) * size * 1.1 + CGFloat(sin(now * 2 + Double(i))) * 3
            let y = layout.victini.y + size * 0.35 - CGFloat(rise) * size * 0.9
            let r = 1 + 1.2 * CGFloat(rand(i, 62)) * CGFloat(1 - rise)
            embers.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        ctx.fill(embers, with: .color(Color(hex: 0xFFC060).opacity(0.85 * shown)))
    }
}
