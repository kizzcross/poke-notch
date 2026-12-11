//
//  FlowerParadiseScene.swift
//  PokeNotch
//
//  Flower Paradise on a spring day (MythicalEvents.flowerParadise), as in Platinum:
//  a meadow full of closed Gracidea, ringed by trees (Showdown's painted meadow, see
//  SceneBackdrop; offline, the drawn sea and cliff with the stone tablet show). One
//  bud glows; touch it and it blooms, and another bud starts to glow. After the last
//  one the whole field bursts into bloom, petals fly in the wind, a green light rises
//  out of the flowers, and Shaymin pops out of them and stands among them.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum FlowerParadiseTimeline {
    /// The field blooms from the last bud outward.
    static let bloomEnd = 1.2
    /// A green light rises out of the flowers…
    static let glowStart = 0.9
    static let glowEnd = 1.9
    /// …and Shaymin pops out.
    static let popStart = 1.5
    static let popEnd = 2.2
    static let end = 2.8
}

/// Where things stand in the meadow, for a scene of `size`.
struct FlowerParadiseLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.3 }
    /// Where the sea gives way to the meadow.
    var meadow: CGFloat { size.height * 0.58 }
    /// The bud's height, near.
    var bud: CGFloat { max(20, size.height * 0.26) }

    /// The foot of the bud at a spot, and how big it looks.
    func spot(_ s: RitualSpot) -> (point: CGPoint, scale: CGFloat) {
        let y = meadow + (size.height * 0.96 - meadow) * (0.16 + 0.84 * s.y)
        return (CGPoint(x: size.width * (0.12 + 0.78 * s.x), y: y), 0.65 + 0.35 * s.y)
    }
}

struct FlowerParadiseScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = FlowerParadiseLayout(size: size)
            let painter = { (ctx: GraphicsContext) in
                FlowerParadisePainter(ctx: ctx, layout: layout, now: now, t: t, ritual: scene.ritual,
                                      bloomed: scene.phase.touches(scene.ritual), progress: scene.progress,
                                      reduced: scene.reduced)
            }
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx)
                    draw.sky()
                    draw.sea()
                }
                // The trees around the meadow, painted.
                SceneBackdrop(art: "sprites/gen6bgs/bg-meadow.jpg", focus: 0)
                Canvas { ctx, _ in
                    let draw = painter(ctx)
                    draw.meadow()
                    draw.glow()
                }
                bud(layout, now: now)
                shaymin(layout, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx)
                    draw.clump()
                    draw.petals()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// The glowing bud.
    @ViewBuilder private func bud(_ layout: FlowerParadiseLayout, now: Double) -> some View {
        if scene.showsTouch {
            let (foot, scale) = layout.spot(scene.spot)
            let h = layout.bud * scale
            RitualTouch(scene: scene, at: CGPoint(x: foot.x, y: foot.y - h * 0.5),
                        size: CGSize(width: h * 0.9, height: h), name: "Flower bud") {
                GracideaBud(now: now)
            }
        }
    }

    /// Shaymin popping out of the flowers.
    @ViewBuilder private func shaymin(_ layout: FlowerParadiseLayout, t: Double) -> some View {
        if t >= FlowerParadiseTimeline.popStart || scene.phase == .appeared {
            let size = layout.size.height * 0.86
            let foot = layout.spot(scene.last).point
            let p = SceneNoise.progress(t, FlowerParadiseTimeline.popStart, FlowerParadiseTimeline.popEnd)
            let hop = (1 - p) * size * 0.3 - CGFloat(sin(p * .pi)) * size * 0.2
            StandingSprite(path: scene.spritePath, size: size, feet: CGPoint(x: foot.x, y: foot.y + hop),
                           shadowWidth: 0.4, shadow: 0.3 * p)
                .opacity(min(1, p * 3))
                .allowsHitTesting(false)
        }
    }
}

/// A closed Gracidea bud on its stem, glowing softly.
private struct GracideaBud: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let sway = CGFloat(sin(now * 2)) * w * 0.05
            let base = CGPoint(x: w / 2, y: h * 0.98)
            let top = CGPoint(x: w / 2 + sway, y: h * 0.42)
            let pulse = 0.6 + 0.4 * sin(now * 3.2)
            ctx.fill(Path(ellipseIn: CGRect(x: top.x - w * 0.5, y: top.y - w * 0.5, width: w, height: w)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6D0).opacity(0.7 * pulse), .clear]),
                                           center: top, startRadius: 0, endRadius: w * 0.5))
            var stem = Path()
            stem.move(to: base)
            stem.addQuadCurve(to: top, control: CGPoint(x: w / 2, y: h * 0.7))
            ctx.stroke(stem, with: .color(Color(hex: 0x3E8A3A)), lineWidth: max(1.5, w * 0.06))
            for side in [-1.0, 1.0] as [CGFloat] {
                var leaf = Path()
                let at = CGPoint(x: w / 2 + sway * 0.4, y: h * 0.72)
                leaf.move(to: at)
                leaf.addQuadCurve(to: CGPoint(x: at.x + side * w * 0.3, y: at.y - h * 0.1),
                                  control: CGPoint(x: at.x + side * w * 0.2, y: at.y + h * 0.04))
                leaf.addQuadCurve(to: at, control: CGPoint(x: at.x + side * w * 0.12, y: at.y - h * 0.12))
                ctx.fill(leaf, with: .color(Color(hex: 0x56A84A)))
            }
            // The bud: pink petals still folded, held in green.
            var petals = Path()
            petals.move(to: CGPoint(x: top.x, y: top.y - h * 0.3))
            petals.addQuadCurve(to: CGPoint(x: top.x + w * 0.16, y: top.y), control: CGPoint(x: top.x + w * 0.2, y: top.y - h * 0.2))
            petals.addLine(to: CGPoint(x: top.x - w * 0.16, y: top.y))
            petals.addQuadCurve(to: CGPoint(x: top.x, y: top.y - h * 0.3), control: CGPoint(x: top.x - w * 0.2, y: top.y - h * 0.2))
            petals.closeSubpath()
            ctx.fill(petals, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFA8CC), Color(hex: 0xE5609A)]),
                                                   startPoint: CGPoint(x: top.x, y: top.y - h * 0.3), endPoint: top))
            ctx.stroke(petals, with: .color(Color(hex: 0x9C3A66)), lineWidth: 1)
            var sepals = Path()
            sepals.move(to: CGPoint(x: top.x - w * 0.18, y: top.y - h * 0.08))
            sepals.addQuadCurve(to: CGPoint(x: top.x + w * 0.18, y: top.y - h * 0.08), control: CGPoint(x: top.x, y: top.y + h * 0.1))
            sepals.addLine(to: CGPoint(x: top.x + w * 0.06, y: top.y - h * 0.02))
            sepals.addLine(to: CGPoint(x: top.x, y: top.y - h * 0.12))
            sepals.addLine(to: CGPoint(x: top.x - w * 0.06, y: top.y - h * 0.02))
            sepals.closeSubpath()
            ctx.fill(sepals, with: .color(Color(hex: 0x4E9A44)))
        }
    }
}

/// Draws the sky, the sea with its path, the meadow, the blooms and the petals.
private struct FlowerParadisePainter {
    let ctx: GraphicsContext
    let layout: FlowerParadiseLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    let ritual: MythicalRitual
    /// Buds bloomed so far.
    let bloomed: Int
    /// 0…1: how much of the meadow is in flower before the awakening.
    let progress: Double
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private var last: CGPoint { layout.spot(ritual.spots[ritual.touches - 1]).point }

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x6EC0F6), Color(hex: 0xBFE6FF), Color(hex: 0xF0F9FF)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        let sun = CGPoint(x: w * 0.78, y: h * 0.08)
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - h * 0.3, y: sun.y - h * 0.3, width: h * 0.6, height: h * 0.6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF8D8).opacity(0.8), .clear]),
                                       center: sun, startRadius: h * 0.04, endRadius: h * 0.3))
        for i in 0..<3 {
            let span = w * 1.4
            let x = (span * CGFloat(rand(i, 1)) + CGFloat(now) * 4).truncatingRemainder(dividingBy: span) - w * 0.2
            let y = layout.horizon * (0.25 + 0.4 * CGFloat(rand(i, 2)))
            let s = h * 0.045
            var cloud = Path()
            for (dx, dy, k) in [(0.0, 0.0, 1.0), (1.1, 0.2, 0.8), (-1.0, 0.25, 0.7)] as [(CGFloat, CGFloat, CGFloat)] {
                cloud.addEllipse(in: CGRect(x: x + dx * s - s * k, y: y + dy * s - s * k * 0.7, width: s * k * 2, height: s * k * 1.4))
            }
            ctx.fill(cloud, with: .color(.white.opacity(0.9)))
        }
    }

    /// The sea, the cliff with the stone tablet, and the path that opened across.
    func sea() {
        let top = layout.horizon, bottom = layout.meadow
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: bottom - top + 2)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x3AA3E2), Color(hex: 0x5CC0EE)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        for i in 0..<16 {
            let x = w * rand(i, 10), y = top + (bottom - top) * (0.15 + 0.7 * rand(i, 11))
            let shimmer = 0.5 + 0.5 * sin(now * 2 + rand(i, 12) * 6)
            ctx.fill(Path(CGRect(x: x, y: y, width: 4 + 4 * rand(i, 13), height: 1)), with: .color(.white.opacity(0.55 * shimmer)))
        }
        // The cliff far away, with the tablet on it.
        var cliff = Path()
        cliff.move(to: CGPoint(x: 0, y: top + h * 0.02))
        cliff.addLine(to: CGPoint(x: 0, y: top - h * 0.12))
        cliff.addLine(to: CGPoint(x: w * 0.1, y: top - h * 0.13))
        cliff.addLine(to: CGPoint(x: w * 0.15, y: top + h * 0.02))
        cliff.closeSubpath()
        ctx.fill(cliff, with: .color(Color(hex: 0x6E8F6A)))
        ctx.fill(Path(CGRect(x: 0, y: top - h * 0.14, width: w * 0.105, height: h * 0.025)), with: .color(Color(hex: 0x5FAE52)))
        let tablet = CGRect(x: w * 0.05, y: top - h * 0.21, width: h * 0.045, height: h * 0.075)
        ctx.fill(Path(ellipseIn: tablet.insetBy(dx: -6, dy: -6)),
                 with: .radialGradient(Gradient(colors: [.white.opacity(0.6), .clear]),
                                       center: CGPoint(x: tablet.midX, y: tablet.midY), startRadius: 0, endRadius: tablet.height))
        ctx.fill(Path(roundedRect: tablet, cornerRadius: 1.5), with: .color(Color(hex: 0x9EA6B0)))
        // The Seabreak Path: sandbars from the cliff to the meadow.
        for k in 0..<5 {
            let f = CGFloat(k) / 4
            let x = w * (0.13 + 0.14 * f), y = top + (bottom - top) * (0.15 + 0.75 * f)
            let s = h * (0.025 + 0.02 * f)
            ctx.fill(Path(ellipseIn: CGRect(x: x - s * 2, y: y - s * 0.5, width: s * 4, height: s)), with: .color(Color(hex: 0xF1DFA4)))
        }
    }

    /// Whether the meadow flower at `p` is open.
    private func open(_ i: Int, at p: CGPoint) -> Bool {
        if t > 0 {
            let wave = SceneNoise.progress(t, 0, FlowerParadiseTimeline.bloomEnd) * w * 0.85
            return hypot(p.x - last.x, (p.y - last.y) * 2) < wave || rand(i, 20) < 0.15 + 0.55 * progress
        }
        return rand(i, 20) < 0.15 + 0.55 * progress
    }

    /// The meadow, its flowers (closed until they bloom) and the Gracidea you opened.
    func meadow() {
        let top = layout.meadow
        var grass = Path()
        grass.move(to: CGPoint(x: 0, y: top))
        for s in 0...16 {
            grass.addLine(to: CGPoint(x: w * CGFloat(s) / 16, y: top - h * 0.015 * CGFloat(sin(Double(s) * 1.3) + 1)))
        }
        grass.addLine(to: CGPoint(x: w, y: h))
        grass.addLine(to: CGPoint(x: 0, y: h))
        grass.closeSubpath()
        ctx.fill(grass, with: .linearGradient(Gradient(colors: [Color(hex: 0x8ED66C), Color(hex: 0x58AE48)]),
                                              startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        let flowers = (0..<170).map { i -> (Int, CGPoint, CGFloat) in
            let depth = CGFloat(rand(i, 21))
            let p = CGPoint(x: w * CGFloat(rand(i, 22)), y: top + (h - top) * (0.04 + 0.96 * depth))
            return (i, p, 1.5 + 3 * depth)
        }.sorted { $0.1.y < $1.1.y }
        for (i, p, s) in flowers {
            if rand(i, 23) < 0.25 {
                // White and yellow wildflowers.
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.6, y: p.y - s * 0.6, width: s * 1.2, height: s * 1.2)),
                         with: .color(Color(hex: rand(i, 24) < 0.5 ? 0xFFFFFF : 0xFFE36A)))
            } else if open(i, at: p) {
                gracidea(at: p, radius: s, open: 1)
            } else {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.35, y: p.y - s * 0.7, width: s * 0.7, height: s)),
                         with: .color(Color(hex: 0xC85A8A)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.4, y: p.y - s * 0.2, width: s * 0.8, height: s * 0.5)),
                         with: .color(Color(hex: 0x3E8A3A)))
            }
        }
        // The buds you opened, big.
        for k in 0..<min(bloomed, ritual.touches) where !(t >= 0 && k == ritual.touches - 1) {
            let (foot, scale) = layout.spot(ritual.spots[k])
            let r = layout.bud * scale * 0.22
            let sway = CGFloat(sin(now * 2 + Double(k))) * 1.5
            var stem = Path()
            stem.move(to: foot)
            stem.addLine(to: CGPoint(x: foot.x + sway, y: foot.y - layout.bud * scale * 0.5))
            ctx.stroke(stem, with: .color(Color(hex: 0x3E8A3A)), lineWidth: 1.5)
            gracidea(at: CGPoint(x: foot.x + sway, y: foot.y - layout.bud * scale * 0.55), radius: r, open: 1, glow: true)
        }
    }

    /// A Gracidea: five pink petals around a yellow middle.
    private func gracidea(at c: CGPoint, radius r: CGFloat, open: CGFloat, glow: Bool = false) {
        if glow {
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2.4, y: c.y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6D0).opacity(0.6), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 2.4))
        }
        var petals = Path()
        for k in 0..<5 {
            let a = Double(k) / 5 * 2 * .pi - .pi / 2
            let pc = CGPoint(x: c.x + CGFloat(cos(a)) * r * 0.6 * open, y: c.y + CGFloat(sin(a)) * r * 0.6 * open)
            petals.addEllipse(in: CGRect(x: pc.x - r * 0.55, y: pc.y - r * 0.55, width: r * 1.1, height: r * 1.1))
        }
        ctx.fill(petals, with: .color(Color(hex: 0xFF86B5)))
        if r > 3 { ctx.stroke(petals, with: .color(Color(hex: 0xC64F82)), lineWidth: 0.8) }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.35, y: c.y - r * 0.35, width: r * 0.7, height: r * 0.7)),
                 with: .color(Color(hex: 0xFFE36A)))
    }

    /// The green light rising out of the flowers before Shaymin pops out.
    func glow() {
        guard t >= FlowerParadiseTimeline.glowStart, t < FlowerParadiseTimeline.glowEnd + 0.4 else { return }
        let on = SceneNoise.progress(t, FlowerParadiseTimeline.glowStart, FlowerParadiseTimeline.glowStart + 0.3)
        let off = 1 - SceneNoise.progress(t, FlowerParadiseTimeline.glowEnd, FlowerParadiseTimeline.glowEnd + 0.4)
        let r = h * 0.32
        ctx.fill(Path(ellipseIn: CGRect(x: last.x - r, y: last.y - r * 1.3, width: r * 2, height: r * 1.8)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xE8FFD0).opacity(0.85 * on * off), Color(hex: 0x8CE07A).opacity(0.35 * on * off), .clear]),
                                       center: CGPoint(x: last.x, y: last.y - r * 0.4), startRadius: 0, endRadius: r))
        guard !reduced else { return }
        for i in 0..<10 {
            let rise = (t * 0.8 + rand(i, 40)).truncatingRemainder(dividingBy: 1)
            let x = last.x + CGFloat(rand(i, 41) - 0.5) * r * 1.2
            let y = last.y - CGFloat(rise) * r * 1.4
            var star = ctx
            star.translateBy(x: x, y: y)
            star.fill(SceneNoise.sparkle(2.5), with: .color(Color(hex: 0xF2FFE0).opacity(on * off * (1 - rise))))
        }
    }

    /// Flowers in front of where Shaymin comes out, so it pops up from among them.
    func clump() {
        guard t >= 0 || bloomed >= ritual.touches else { return }
        let (foot, scale) = layout.spot(ritual.spots[ritual.touches - 1])
        let width = h * 0.4 * scale, tall = h * 0.09 * scale
        // A low bush, a mound of leaves…
        var bush = Path()
        for i in 0..<6 {
            let f = CGFloat(i) / 5 - 0.5
            let r = tall * (0.75 + 0.35 * (1 - abs(f) * 2))
            bush.addEllipse(in: CGRect(x: foot.x + f * width * 0.8 - r, y: foot.y - r * 1.1 + 2, width: r * 2, height: r * 1.4))
        }
        ctx.fill(bush, with: .linearGradient(Gradient(colors: [Color(hex: 0x6CC257), Color(hex: 0x3E8A3A)]),
                                             startPoint: CGPoint(x: foot.x, y: foot.y - tall * 1.4), endPoint: CGPoint(x: foot.x, y: foot.y + 2)))
        ctx.stroke(bush, with: .color(Color(hex: 0x2E6E2C).opacity(0.5)), lineWidth: 0.8)
        // …in flower.
        for i in 0..<6 {
            let x = foot.x + CGFloat(rand(i, 30) - 0.5) * width * 0.85
            let y = foot.y - tall * (0.5 + 0.7 * CGFloat(rand(i, 31)))
            gracidea(at: CGPoint(x: x, y: y), radius: (2.6 + 1.4 * CGFloat(rand(i, 32))) * scale + 0.6, open: 1)
        }
    }

    /// Petals flying in the wind once the field is in bloom.
    func petals() {
        guard t > 0, !reduced else { return }
        let count = t < FlowerParadiseTimeline.end ? 26 : 12
        for i in 0..<count {
            let speed = 0.25 + 0.2 * rand(i, 50)
            let u = (now * speed + rand(i, 51)).truncatingRemainder(dividingBy: 1)
            let x = -w * 0.05 + w * 1.1 * CGFloat(u)
            let y = h * (0.15 + 0.75 * CGFloat(rand(i, 52))) + CGFloat(sin(now * 2 + Double(i))) * h * 0.05
            var petal = ctx
            petal.translateBy(x: x, y: y)
            petal.rotate(by: .radians(now * 3 + Double(i)))
            petal.fill(Path(ellipseIn: CGRect(x: -3, y: -1.6, width: 6, height: 3.2)),
                       with: .color(Color(hex: rand(i, 53) < 0.7 ? 0xFF9EC4 : 0xFFFFFF).opacity(0.9)))
        }
    }
}
