//
//  PledgeGroveScene.swift
//  PokeNotch
//
//  Pledge Grove (MythicalEvents.pledgeGrove), as in Black 2 and White 2: a quiet pond
//  in a grove past the Moor of Icirrus, under a heavy, rainy sky. Hoofprints of light
//  race across the water; touch them and something gallops off, leaving a trail of
//  ripples. After the last one the Swords of Justice open their eyes in the trees
//  (Terrakion, Cobalion and Virizion), a blade of light cuts through the rain, the
//  clouds part, and Keldeo leaps out of the grove and lands on the water.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum PledgeGroveTimeline {
    /// The Swords of Justice open their eyes in the trees…
    static let eyesEnd = 0.6
    /// …a blade of light cuts across the rain…
    static let slash = 0.9
    static let slashEnd = 1.25
    /// …Keldeo leaps out of the grove and lands on the water…
    static let leapStart = 1.2
    static let landing = 2.0
    /// …while the rain stops and the clouds part.
    static let clearEnd = 2.0
    static let end = 3.2

    /// How hard it rains: 1 until the blade cuts it, 0 once the sky is clear.
    static func rain(_ t: Double) -> Double {
        t < slash ? 1 : 1 - SceneNoise.progress(t, slash, clearEnd)
    }
}

/// Where things stand in the grove, for a scene of `size`.
struct PledgeGroveLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// The far edge of the pond.
    var horizon: CGFloat { h * 0.5 }
    /// Hoofprints on the water at a spot.
    func hoof(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.08 + 0.84 * CGFloat(s.x)), y: h * (0.6 + 0.3 * CGFloat(s.y)))
    }

    var hoofSize: CGFloat { max(16, h * 0.17) }
    /// The Swords of Justice's eyes in the trees: Terrakion, Cobalion and Virizion.
    var swords: [(at: CGPoint, color: Color)] {
        [(CGPoint(x: w * 0.2, y: h * 0.4), Color(hex: 0xFFB347)),
         (CGPoint(x: w * 0.5, y: h * 0.33), Color(hex: 0x7FC8FF)),
         (CGPoint(x: w * 0.8, y: h * 0.4), Color(hex: 0x8CF08A))]
    }

    /// Where Keldeo leaps from (its hooves, at the edge of the grove), and where its
    /// hooves land on the water.
    var leapFrom: CGPoint { CGPoint(x: w * 0.88, y: h * 0.56) }
    var keldeo: CGPoint { CGPoint(x: w * 0.5, y: h * 0.9) }

    /// Keldeo's hooves on its leap at `t`.
    func leap(_ t: Double) -> CGPoint {
        let p = SceneNoise.progress(t, PledgeGroveTimeline.leapStart, PledgeGroveTimeline.landing)
        if p <= 0 { return leapFrom }
        if p >= 1 { return keldeo }
        let u = CGFloat(p)
        return CGPoint(x: leapFrom.x + (keldeo.x - leapFrom.x) * u,
                       y: leapFrom.y + (keldeo.y - leapFrom.y) * u - CGFloat(sin(p * .pi)) * h * 0.3)
    }
}

struct PledgeGroveScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = PledgeGroveLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.sky()
                    draw.clouds()
                    draw.treeline()
                    draw.eyes()
                    draw.pond()
                    draw.rocks()
                    draw.trail()
                    draw.landingSplash()
                }
                hoofprints(layout, now: now)
                keldeo(layout, now: now, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.rain()
                    draw.blade()
                    draw.reeds()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: PledgeGroveLayout, now: Double, t: Double) -> PledgeGrovePainter {
        let count = scene.phase.isPuzzle ? scene.phase.touches(scene.ritual) : (t >= 0 ? scene.ritual.touches : 0)
        let marks = scene.ritual.spots.prefix(count).map { layout.hoof($0) }
        return PledgeGrovePainter(ctx: ctx, layout: layout, now: now, t: t, followed: Array(marks),
                                  progress: scene.progress, reduced: scene.reduced)
    }

    /// The hoofprints of light on the water.
    @ViewBuilder private func hoofprints(_ layout: PledgeGroveLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.hoofSize
            RitualTouch(scene: scene, at: layout.hoof(scene.spot), size: CGSize(width: size * 1.7, height: size * 1.2),
                        name: "Hoofprints") {
                Hoofprints(now: now)
            }
        }
    }

    /// Keldeo leaping out of the grove onto the water, with its reflection.
    @ViewBuilder private func keldeo(_ layout: PledgeGroveLayout, now: Double, t: Double) -> some View {
        if t >= PledgeGroveTimeline.leapStart || scene.phase == .appeared {
            let size = layout.size.height * 0.74
            let p = SceneNoise.progress(t, PledgeGroveTimeline.leapStart, PledgeGroveTimeline.landing)
            let landed = SceneNoise.progress(t, PledgeGroveTimeline.landing, PledgeGroveTimeline.landing + 0.4)
            let feet = layout.leap(t)
            let grow = 0.45 + 0.55 * (1 - pow(1 - p, 2))
            ZStack(alignment: .topLeading) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xD8F0FF).opacity(0.5), Color(hex: 0x8AB4F8).opacity(0.14), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.1, height: size * 1.1)
                    .position(x: feet.x, y: feet.y - size * 0.4 * grow)
                // Its reflection on the pond, upside down under its hooves.
                SpriteImage(path: scene.spritePath, size: size, grounded: true)
                    .frame(width: size, height: size)
                    .scaleEffect(x: 1, y: -0.6, anchor: .bottom)
                    .opacity(0.22 * landed)
                    .position(x: feet.x, y: feet.y - size / 2)
                StandingSprite(path: scene.spritePath, size: size, feet: feet, shadowWidth: 0.5,
                               shadow: 0.3 * landed, scale: grow)
            }
            .opacity(SceneNoise.progress(t, PledgeGroveTimeline.leapStart, PledgeGroveTimeline.leapStart + 0.2))
            .allowsHitTesting(false)
        }
    }
}

/// Two hoofprints of light on the water, with ripples spreading from them.
private struct Hoofprints: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.22
            let breath = 0.8 + 0.2 * sin(now * 3.4)
            // Ripples.
            for k in 0..<3 {
                let u = (now * 0.7 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let rr = r * (1 + 2.6 * CGFloat(u))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - rr * 1.5, y: c.y - rr * 0.5, width: rr * 3, height: rr)),
                           with: .color(Color(hex: 0xD8F0FF).opacity(0.7 * (1 - u))), lineWidth: 1.2)
            }
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2.6, y: c.y - r * 1.1, width: r * 5.2, height: r * 2.2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xBFE4FF).opacity(0.55 * breath), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 2.6))
            // A front and a hind print, side by side.
            for (dx, dy) in [(-0.75, 0.2), (0.75, -0.2)] as [(CGFloat, CGFloat)] {
                let p = CGPoint(x: c.x + dx * r, y: c.y + dy * r)
                var print = Path()
                print.addEllipse(in: CGRect(x: p.x - r * 0.5, y: p.y - r * 0.32, width: r, height: r * 0.64))
                ctx.fill(print, with: .color(Color(hex: 0xF4FBFF).opacity(0.95 * breath)))
                ctx.stroke(print, with: .color(Color(hex: 0x8AB4F8)), lineWidth: 1)
            }
        }
    }
}

/// Draws the rainy grove, the pond, the Swords' eyes and the blade of light.
private struct PledgeGrovePainter {
    let ctx: GraphicsContext
    let layout: PledgeGroveLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// The hoofprints followed so far.
    let followed: [CGPoint]
    let progress: Double
    let reduced: Bool

    private typealias T = PledgeGroveTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    /// 0…1: how far the clouds have parted.
    private var clear: Double { 1 - T.rain(t) }

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x262E40), Color(hex: 0x46546A)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        if clear > 0 {
            // Sunlight through the gap in the clouds.
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0xBFE0FF).opacity(0.7 * clear), Color(hex: 0xFFE8B8).opacity(0.45 * clear)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        }
        // Lightning far off, now and then, while it storms.
        if !reduced, t < T.slash {
            let beat = now.truncatingRemainder(dividingBy: 6.5)
            if beat < 0.14 {
                ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon)), with: .color(.white.opacity(0.16)))
                var bolt = Path()
                let x = w * 0.12
                bolt.move(to: CGPoint(x: x, y: 0))
                bolt.addLine(to: CGPoint(x: x - w * 0.02, y: h * 0.1))
                bolt.addLine(to: CGPoint(x: x + w * 0.01, y: h * 0.12))
                bolt.addLine(to: CGPoint(x: x - w * 0.015, y: h * 0.26))
                ctx.stroke(bolt, with: .color(Color(hex: 0xE6F2FF).opacity(0.9)), lineWidth: 1.5)
            }
        }
    }

    /// Heavy clouds that part down the middle once the blade cuts them.
    func clouds() {
        let open = CGFloat(1 - pow(1 - clear, 2))
        for half in [-1.0, 1.0] {
            var bank = Path()
            for i in 0..<9 {
                let u = CGFloat(i) / 8
                let x = w * 0.5 + CGFloat(half) * (w * 0.03 + w * 0.6 * u + w * 0.28 * open)
                let r = h * (0.12 + 0.06 * CGFloat(rand(i + (half > 0 ? 20 : 0), 2)))
                let drift = CGFloat(sin(now * 0.12 + Double(i))) * w * 0.01
                bank.addEllipse(in: CGRect(x: x - r * 1.6 + drift, y: -r * 0.6 + h * 0.06 * CGFloat(rand(i, 3)), width: r * 3.2, height: r * 1.9))
            }
            var soft = ctx
            soft.addFilter(.blur(radius: 2.5))
            soft.fill(bank, with: .linearGradient(Gradient(colors: [Color(hex: 0x161B28), Color(hex: 0x2C3446), Color(hex: 0x6A7690)]),
                                                  startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.27)))
        }
        guard clear > 0 else { return }
        // Rays pouring through the gap.
        var soft = ctx
        soft.addFilter(.blur(radius: 6))
        for k in -2...2 {
            var ray = Path()
            let top = CGPoint(x: w * 0.5 + CGFloat(k) * w * 0.02, y: 0)
            ray.move(to: CGPoint(x: top.x - w * 0.015, y: 0))
            ray.addLine(to: CGPoint(x: top.x + w * 0.015, y: 0))
            ray.addLine(to: CGPoint(x: w * 0.5 + CGFloat(k) * w * 0.17 + w * 0.03, y: h * 0.85))
            ray.addLine(to: CGPoint(x: w * 0.5 + CGFloat(k) * w * 0.17 - w * 0.03, y: h * 0.85))
            ray.closeSubpath()
            soft.fill(ray, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF4D8).opacity(0.26 * clear), .clear]),
                                                 startPoint: top, endPoint: CGPoint(x: top.x, y: h * 0.85)))
        }
    }

    /// The grove's trees along the far shore: a hazy row far off, mist, then tall
    /// trees with leafy crowns, darker and nearer.
    func treeline() {
        let shore = layout.horizon
        let sun = CGFloat(clear)
        // Far trees, hazy in the rain.
        for i in 0..<17 {
            let x = w * (CGFloat(i) + 0.4 * CGFloat(rand(i, 5))) / 16
            let r = h * (0.065 + 0.03 * CGFloat(rand(i, 6)))
            let cy = shore - h * (0.13 + 0.05 * CGFloat(rand(i, 7)))
            ctx.fill(Path(CGRect(x: x - 1, y: cy, width: 2, height: shore - cy)), with: .color(Color(hex: 0x3A4A50)))
            crown(at: CGPoint(x: x, y: cy), radius: r, seed: i * 7,
                  colors: (Color(hex: 0x62767C), Color(hex: 0x4C5F66), Color(hex: 0x3A4B52)), sun: sun * 0.5)
        }
        // Mist along the shore.
        ctx.fill(Path(CGRect(x: 0, y: shore - h * 0.12, width: w, height: h * 0.14)),
                 with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xA8B8C4).opacity(0.28), .clear]),
                                       startPoint: CGPoint(x: 0, y: shore - h * 0.12), endPoint: CGPoint(x: 0, y: shore + h * 0.02)))
        // Nearer trees: a thick wood of heavy, leafy crowns, the back ones darker.
        let near = (0..<15).map { i -> (x: CGFloat, r: CGFloat, cy: CGFloat, i: Int) in
            let x = w * (CGFloat(i) + 0.5 + CGFloat(rand(i, 8) - 0.5) * 0.7) / 15
            let r = h * (0.1 + 0.07 * CGFloat(rand(i, 9)))
            return (x, r, shore - h * 0.04 - r * (1.05 + 0.5 * CGFloat(rand(i, 10))), i)
        }.sorted { $0.r < $1.r }
        for (x, r, cy, i) in near {
            var trunk = Path()
            trunk.move(to: CGPoint(x: x - r * 0.16, y: shore + 1))
            trunk.addLine(to: CGPoint(x: x - r * 0.07, y: cy + r * 0.3))
            trunk.addLine(to: CGPoint(x: x + r * 0.07, y: cy + r * 0.3))
            trunk.addLine(to: CGPoint(x: x + r * 0.16, y: shore + 1))
            trunk.closeSubpath()
            ctx.fill(trunk, with: .linearGradient(Gradient(colors: [Color(hex: 0x4A4038), Color(hex: 0x241E1A)]),
                                                  startPoint: CGPoint(x: x - r * 0.16, y: 0), endPoint: CGPoint(x: x + r * 0.16, y: 0)))
            var branch = Path()
            let side: CGFloat = i % 2 == 0 ? 1 : -1
            branch.move(to: CGPoint(x: x, y: cy + r * 0.9))
            branch.addQuadCurve(to: CGPoint(x: x + side * r * 0.7, y: cy + r * 0.35), control: CGPoint(x: x + side * r * 0.3, y: cy + r * 0.8))
            ctx.stroke(branch, with: .color(Color(hex: 0x2C2520)), lineWidth: 1.5)
            crown(at: CGPoint(x: x, y: cy), radius: r, seed: 100 + i * 7,
                  colors: (Color(hex: 0x4F7E62), Color(hex: 0x2E5644), Color(hex: 0x173026)), sun: sun)
        }
    }

    /// A leafy crown: clumps of leaves, lit from above, shadowed beneath, with leaf
    /// texture; brighter once the sun breaks through.
    private func crown(at c: CGPoint, radius r: CGFloat, seed: Int,
                       colors: (light: Color, base: Color, dark: Color), sun: CGFloat) {
        var blob = Path()
        for k in 0..<8 {
            let a = Double(k) / 8 * 2 * .pi + rand(seed + k, 100)
            let d = r * CGFloat(0.3 + 0.3 * rand(seed + k, 101))
            let rr = r * CGFloat(0.42 + 0.22 * rand(seed + k, 102))
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * d * 1.15, y: c.y + CGFloat(sin(a)) * d * 0.8)
            blob.addEllipse(in: CGRect(x: p.x - rr, y: p.y - rr * 0.9, width: rr * 2, height: rr * 1.8))
        }
        ctx.fill(blob, with: .linearGradient(Gradient(colors: [colors.light, colors.base, colors.dark]),
                                             startPoint: CGPoint(x: c.x - r * 0.4, y: c.y - r), endPoint: CGPoint(x: c.x + r * 0.3, y: c.y + r)))
        var leaves = ctx
        leaves.clip(to: blob)
        for k in 0..<14 {
            let p = CGPoint(x: c.x + CGFloat(rand(seed + k, 103) - 0.5) * r * 2.2,
                            y: c.y + CGFloat(rand(seed + k, 104) - 0.5) * r * 1.8)
            let s = r * 0.2
            let upper = p.y < c.y
            leaves.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s * 0.6, width: s * 2, height: s * 1.2)),
                        with: .color(upper ? colors.light.opacity(0.55) : colors.dark.opacity(0.6)))
        }
        if sun > 0 {
            leaves.fill(Path(CGRect(x: c.x - r * 1.6, y: c.y - r * 1.4, width: r * 3.2, height: r * 1.4)),
                        with: .linearGradient(Gradient(colors: [Color(hex: 0xB8E89A).opacity(0.45 * Double(sun)), .clear]),
                                              startPoint: CGPoint(x: c.x, y: c.y - r * 1.2), endPoint: CGPoint(x: c.x, y: c.y)))
        }
    }

    /// The Swords of Justice opening their eyes in the trees.
    func eyes() {
        guard t >= 0 else { return }
        let open = SceneNoise.progress(t, 0.1, T.eyesEnd) * (1 - SceneNoise.progress(t, T.landing + 0.3, T.end))
        guard open > 0 else { return }
        for (i, sword) in layout.swords.enumerated() {
            let c = sword.at, r = h * 0.11
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.4, y: c.y - r, width: r * 2.8, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [sword.color.opacity(0.35 * open), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 1.4))
            let blink = reduced ? 1.0 : (sin(now * 0.8 + Double(i) * 2) > 0.97 ? 0.2 : 1.0)
            for side in [-1.0, 1.0] {
                let e = CGPoint(x: c.x + CGFloat(side) * h * 0.04, y: c.y)
                var eye = Path()
                eye.move(to: CGPoint(x: e.x - h * 0.022, y: e.y))
                eye.addQuadCurve(to: CGPoint(x: e.x + h * 0.022, y: e.y - h * 0.004 * CGFloat(side)),
                                 control: CGPoint(x: e.x, y: e.y - h * 0.016 * CGFloat(blink)))
                eye.addQuadCurve(to: CGPoint(x: e.x - h * 0.022, y: e.y), control: CGPoint(x: e.x, y: e.y + h * 0.01 * CGFloat(blink)))
                eye.closeSubpath()
                ctx.fill(eye, with: .color(sword.color.opacity(open)))
                ctx.fill(Path(ellipseIn: CGRect(x: e.x - 1, y: e.y - 1, width: 2, height: 2)), with: .color(.white.opacity(open)))
            }
        }
    }

    /// The pond: the sky and the trees in it, and rain rippling it.
    func pond() {
        let top = layout.horizon
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x3A4A5E), Color(hex: 0x1C2838)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        if clear > 0 {
            ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
                     with: .linearGradient(Gradient(colors: [Color(hex: 0xBFE0FF).opacity(0.35 * clear), Color(hex: 0x6A90B8).opacity(0.2 * clear)]),
                                           startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
            // The sun glittering on the water.
            var glints = Path()
            for i in 0..<16 {
                let y = top + h * 0.02 + (h - top) * 0.9 * CGFloat(rand(i, 16))
                let spread = w * (0.04 + 0.1 * (y - top) / (h - top))
                let x = w * 0.5 + CGFloat(rand(i, 17) - 0.5) * spread * 2 + CGFloat(sin(now * 1.2 + Double(i))) * 2
                let len = w * (0.015 + 0.02 * CGFloat(rand(i, 18)))
                glints.move(to: CGPoint(x: x - len, y: y))
                glints.addLine(to: CGPoint(x: x + len, y: y))
            }
            ctx.stroke(glints, with: .color(Color(hex: 0xFFF4D8).opacity(0.6 * clear)), lineWidth: 1.2)
        }
        // The trees reflected.
        var mirror = Path()
        mirror.move(to: CGPoint(x: 0, y: top))
        for s in 0...30 {
            let x = w * CGFloat(s) / 30
            mirror.addLine(to: CGPoint(x: x, y: top + h * (0.06 + 0.04 * CGFloat(rand(s, 5)))))
        }
        mirror.addLine(to: CGPoint(x: w, y: top))
        mirror.closeSubpath()
        ctx.fill(mirror, with: .color(Color(hex: 0x16302A).opacity(0.5)))
        // Long ripples across it.
        var lines = Path()
        for i in 0..<14 {
            let y = top + (h - top) * CGFloat(rand(i, 9))
            let x = w * CGFloat(rand(i, 10)) + CGFloat(sin(now * 0.5 + Double(i))) * w * 0.02
            let len = w * (0.05 + 0.08 * CGFloat(rand(i, 11)))
            lines.move(to: CGPoint(x: x, y: y))
            lines.addLine(to: CGPoint(x: x + len, y: y))
        }
        ctx.stroke(lines, with: .color(Color(hex: 0xBFD8F0).opacity(0.25)), lineWidth: 1)
        // Raindrops landing.
        let rain = T.rain(t)
        guard rain > 0 else { return }
        for i in 0..<18 {
            let u = reduced ? rand(i, 12) : (now * (0.9 + 0.4 * rand(i, 13)) + rand(i, 12)).truncatingRemainder(dividingBy: 1)
            let x = w * CGFloat(rand(i + Int(now * (0.9 + 0.4 * rand(i, 13)) + rand(i, 12)), 14))
            let y = top + h * 0.03 + (h - top) * CGFloat(rand(i + Int(now * (0.9 + 0.4 * rand(i, 13)) + rand(i, 12)), 15)) * 0.95
            let r = h * 0.025 * CGFloat(0.3 + u)
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r * 1.6, y: y - r * 0.45, width: r * 3.2, height: r * 0.9)),
                       with: .color(Color(hex: 0xD8E8F8).opacity(0.5 * (1 - u) * rain)), lineWidth: 0.8)
        }
    }

    /// Mossy rocks standing in the water.
    func rocks() {
        for (x, y, s) in [(w * 0.08, h * 0.56, 1.0), (w * 0.32, h * 0.53, 0.6), (w * 0.7, h * 0.54, 0.7), (w * 0.95, h * 0.6, 1.1)]
            as [(CGFloat, CGFloat, CGFloat)] {
            let r = h * 0.07 * s
            var rock = Path()
            rock.move(to: CGPoint(x: x - r * 1.4, y: y))
            rock.addQuadCurve(to: CGPoint(x: x - r * 0.3, y: y - r * 1.1), control: CGPoint(x: x - r * 1.3, y: y - r * 0.8))
            rock.addQuadCurve(to: CGPoint(x: x + r * 1.4, y: y), control: CGPoint(x: x + r * 1.2, y: y - r * 1.1))
            rock.closeSubpath()
            ctx.fill(rock, with: .linearGradient(Gradient(colors: [Color(hex: 0x6A7480), Color(hex: 0x3A424C)]),
                                                 startPoint: CGPoint(x: x, y: y - r), endPoint: CGPoint(x: x, y: y)))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.9, y: y - r * 1.0, width: r * 1.2, height: r * 0.45)),
                     with: .color(Color(hex: 0x4E7A44).opacity(0.85)))
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r * 1.6, y: y - r * 0.15, width: r * 3.2, height: r * 0.35)),
                       with: .color(Color(hex: 0xBFD8F0).opacity(0.3)), lineWidth: 0.8)
        }
    }

    /// The hoofprints already followed: faint marks fading on the water.
    func trail() {
        guard !followed.isEmpty else { return }
        let fade = t >= 0 ? 1 - SceneNoise.progress(t, 0, T.slash) : 1
        guard fade > 0 else { return }
        var marks = Path(), path = Path()
        for (k, p) in followed.enumerated() {
            let r = h * 0.02
            marks.addEllipse(in: CGRect(x: p.x - r * 2.2, y: p.y - r * 0.6, width: r * 1.6, height: r))
            marks.addEllipse(in: CGRect(x: p.x + r * 0.6, y: p.y - r * 0.3, width: r * 1.6, height: r))
            if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        ctx.fill(marks, with: .color(Color(hex: 0xD8F0FF).opacity(0.45 * fade)))
        ctx.stroke(path, with: .color(Color(hex: 0xD8F0FF).opacity(0.12 * fade)),
                   style: StrokeStyle(lineWidth: 1, dash: [3, 5]))
    }

    /// The splash as Keldeo lands on the water.
    func landingSplash() {
        guard t >= T.landing else { return }
        let c = layout.keldeo
        for k in 0..<3 {
            let p = SceneNoise.progress(t, T.landing + Double(k) * 0.2, T.landing + 1 + Double(k) * 0.2)
            guard p > 0, p < 1 else { continue }
            let r = w * 0.25 * CGFloat(p)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.18, width: r * 2, height: r * 0.36)),
                       with: .color(Color(hex: 0xE6F4FF).opacity(0.8 * (1 - p))), lineWidth: 1.5)
        }
        // Calm rings once it stands there.
        if t > T.landing + 1 {
            let u = reduced ? 0.5 : (now * 0.4).truncatingRemainder(dividingBy: 1)
            let r = w * 0.08 * CGFloat(0.5 + u)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.18, width: r * 2, height: r * 0.36)),
                       with: .color(Color(hex: 0xE6F4FF).opacity(0.5 * (1 - u))), lineWidth: 1)
        }
        let drops = SceneNoise.progress(t, T.landing, T.landing + 0.7)
        guard drops < 1 else { return }
        var spray = Path()
        for i in 0..<14 {
            let a = -Double.pi * (0.1 + 0.8 * rand(i, 20))
            let d = h * (0.1 + 0.15 * CGFloat(rand(i, 21))) * CGFloat(drops)
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * d * 2, y: c.y + CGFloat(sin(a)) * d + h * 0.3 * CGFloat(drops * drops))
            spray.addEllipse(in: CGRect(x: p.x - 1.5, y: p.y - 1.5, width: 3, height: 3))
        }
        ctx.fill(spray, with: .color(Color(hex: 0xE6F4FF).opacity(1 - drops)))
    }

    /// Slanted rain over everything, until the blade cuts it.
    func rain() {
        let rain = T.rain(t)
        guard rain > 0 else { return }
        var streaks = Path()
        for i in 0..<70 {
            let speed = 1.3 + 0.6 * rand(i, 30)
            let u = reduced ? rand(i, 31) : (now * speed + rand(i, 31)).truncatingRemainder(dividingBy: 1)
            let x = w * CGFloat(rand(i, 32)) * 1.1 - w * 0.05 + CGFloat(u) * w * 0.06
            let y = h * CGFloat(u) * 1.1 - h * 0.05
            let len = h * 0.07
            streaks.move(to: CGPoint(x: x, y: y))
            streaks.addLine(to: CGPoint(x: x - len * 0.3, y: y - len))
        }
        ctx.stroke(streaks, with: .color(Color(hex: 0xC8D8EC).opacity(0.45 * rain)), lineWidth: 1)
        // A grey veil over the scene.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0x8090A8).opacity(0.08 * rain)))
    }

    /// Keldeo's blade of light cutting across the rain.
    func blade() {
        guard t >= T.slash - 0.05, t < T.slashEnd + 0.6 else { return }
        let grow = SceneNoise.progress(t, T.slash - 0.05, T.slashEnd)
        let fade = 1 - SceneNoise.progress(t, T.slashEnd, T.slashEnd + 0.6)
        if t >= T.slash, t < T.slash + 0.3 {
            let f = SceneNoise.progress(t, T.slash, T.slash + 0.3)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(.white.opacity(0.5 * (1 - f))))
        }
        var cut = Path()
        cut.move(to: CGPoint(x: w * 0.9, y: h * 0.08))
        cut.addQuadCurve(to: CGPoint(x: w * 0.1, y: h * 0.78), control: CGPoint(x: w * 0.42, y: h * 0.18))
        let drawn = cut.trimmedPath(from: max(0, CGFloat(grow) - 0.45), to: CGFloat(grow))
        var soft = ctx
        soft.addFilter(.blur(radius: 5))
        soft.stroke(drawn, with: .color(Color(hex: 0x8AB4F8).opacity(0.9 * fade)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        ctx.stroke(drawn, with: .color(Color(hex: 0xF4FBFF).opacity(fade)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    /// Reeds in the near corners.
    func reeds() {
        for (x, flip) in [(w * 0.015, 1.0), (w * 0.045, 1.0), (w * 0.955, -1.0), (w * 0.985, -1.0)] as [(CGFloat, Double)] {
            for k in 0..<4 {
                let foot = CGPoint(x: x + CGFloat(k) * 2 * CGFloat(flip), y: h + 2)
                let tall = h * (0.24 + 0.08 * CGFloat(k % 2))
                let sway = CGFloat(sin(now * 1.2 + Double(k) + Double(x))) * h * 0.02
                var reed = Path()
                reed.move(to: foot)
                reed.addQuadCurve(to: CGPoint(x: foot.x + sway + CGFloat(flip) * h * 0.04, y: foot.y - tall),
                                  control: CGPoint(x: foot.x, y: foot.y - tall * 0.6))
                ctx.stroke(reed, with: .color(Color(hex: 0x4E6A3A)), lineWidth: 1.5)
                if k % 2 == 0 {
                    let top = CGPoint(x: foot.x + sway + CGFloat(flip) * h * 0.04, y: foot.y - tall)
                    ctx.fill(Path(roundedRect: CGRect(x: top.x - 2, y: top.y, width: 4, height: h * 0.06), cornerRadius: 2),
                             with: .color(Color(hex: 0x6A4A2E)))
                }
            }
        }
    }
}
