//
//  FarawayIslandScene.swift
//  PokeNotch
//
//  Faraway Island on a sunny day (MythicalEvents.farawayIsland), as in Emerald: the
//  whole island is tall grass, and something hides in it. One patch rustles, with a
//  pink tail peeking out; touch it and it runs off to another patch. After the last
//  touch it's cornered: the grass bursts open, a pink bubble rises out of it and
//  pops, and Mew floats there giggling. The sky, the sea and the far shore are
//  Showdown's painted beach (SceneBackdrop); the grass is drawn over it.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum FarawayTimeline {
    /// The grass bursts open.
    static let burstEnd = 0.6
    /// A pink bubble rises out of it…
    static let bubbleStart = 0.3
    static let bubbleTop = 1.3
    /// …and pops.
    static let pop = 1.55
    static let end = 2.6

    /// How far the bubble has risen (0…1).
    static func rise(_ t: Double) -> Double {
        let p = SceneNoise.progress(t, bubbleStart, bubbleTop)
        return 1 - pow(1 - p, 2)
    }
}

/// Where things stand on the island, for a scene of `size`.
struct FarawayLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.3 }
    /// Where the beach gives way to the grass.
    var shore: CGFloat { size.height * 0.42 }
    /// The rustling patch's height, near.
    var patch: CGFloat { max(24, size.height * 0.36) }

    /// The foot of the patch at a spot, and how big it looks.
    func spot(_ s: RitualSpot) -> (point: CGPoint, scale: CGFloat) {
        let y = shore + (size.height * 0.96 - shore) * (0.2 + 0.8 * s.y)
        return (CGPoint(x: size.width * (0.1 + 0.8 * s.x), y: y), 0.65 + 0.35 * s.y)
    }

    /// Where Mew floats once it's out.
    func floating(above s: RitualSpot) -> CGPoint {
        let foot = spot(s).point
        return CGPoint(x: foot.x, y: max(size.height * 0.32, foot.y - size.height * 0.38))
    }
}

struct FarawayIslandScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = FarawayLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = FarawayPainter(ctx: ctx, layout: layout, now: now, t: t, last: scene.last,
                                              reduced: scene.reduced)
                    draw.sky()
                    draw.sea()
                    draw.island()
                }
                SceneBackdrop(art: "sprites/gen6bgs/bg-beach.jpg", focus: 0.1)
                Canvas { ctx, _ in
                    let draw = FarawayPainter(ctx: ctx, layout: layout, now: now, t: t, last: scene.last,
                                              reduced: scene.reduced)
                    draw.grass()
                    draw.burst()
                }
                patch(layout, now: now)
                mew(layout, now: now, t: t)
                Canvas { ctx, _ in
                    FarawayPainter(ctx: ctx, layout: layout, now: now, t: t, last: scene.last,
                                   reduced: scene.reduced).bubble()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// The patch of grass where it hides.
    @ViewBuilder private func patch(_ layout: FarawayLayout, now: Double) -> some View {
        if scene.showsTouch {
            let (foot, scale) = layout.spot(scene.spot)
            let h = layout.patch * scale
            RitualTouch(scene: scene, at: CGPoint(x: foot.x, y: foot.y - h * 0.5),
                        size: CGSize(width: h * 1.2, height: h), name: "Rustling grass") {
                RustlingGrass(now: now)
            }
        }
    }

    /// Mew in its bubble, then out of it, floating and giggling.
    @ViewBuilder private func mew(_ layout: FarawayLayout, now: Double, t: Double) -> some View {
        if t >= FarawayTimeline.bubbleStart || scene.phase == .appeared {
            let size = layout.size.height * 0.72
            let foot = layout.spot(scene.last).point
            let top = layout.floating(above: scene.last)
            let rise = FarawayTimeline.rise(t)
            let out = SceneNoise.progress(t, FarawayTimeline.pop - 0.05, FarawayTimeline.pop + 0.25)
            let scale = 0.55 + 0.45 * out + 0.08 * sin(out * .pi)
            let bob = sin(now * 2.2) * 3 * out
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFB8DA).opacity(0.5), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.45))
                    .frame(width: size, height: size)
                    .opacity(out)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(scale)
                    .opacity(0.55 + 0.45 * out)
            }
            .frame(width: size, height: size)
            .position(x: foot.x, y: foot.y + (top.y - foot.y) * rise + bob)
            .opacity(SceneNoise.progress(t, FarawayTimeline.bubbleStart, FarawayTimeline.bubbleStart + 0.2))
            .allowsHitTesting(false)
        }
    }
}

/// The patch it hides in: tall grass shaking hard, leaves hopping out, and the tip
/// of a pink tail.
private struct RustlingGrass: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, base = h * 0.95
            // A soft glow on the ground so you can spot it.
            let pulse = 0.75 + 0.25 * sin(now * 4)
            ctx.fill(Path(ellipseIn: CGRect(x: 0, y: base - h * 0.5, width: w, height: h * 0.6)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6B0).opacity(0.75 * pulse), .clear]),
                                           center: CGPoint(x: w / 2, y: base - h * 0.2), startRadius: 0, endRadius: w * 0.5))
            // The pink tail, curling over the grass.
            let wave = sin(now * 3)
            var tail = Path()
            tail.move(to: CGPoint(x: w * 0.55, y: base - h * 0.4))
            tail.addCurve(to: CGPoint(x: w * (0.7 + 0.06 * wave), y: h * 0.12),
                          control1: CGPoint(x: w * 0.62, y: h * 0.4), control2: CGPoint(x: w * (0.52 + 0.05 * wave), y: h * 0.18))
            ctx.stroke(tail, with: .color(Color(hex: 0xC2588A)), style: StrokeStyle(lineWidth: max(3.5, w * 0.08), lineCap: .round))
            ctx.stroke(tail, with: .color(Color(hex: 0xF7A8CB)), style: StrokeStyle(lineWidth: max(2, w * 0.055), lineCap: .round))
            let tip = CGPoint(x: w * (0.7 + 0.06 * wave), y: h * 0.12)
            let tipRect = CGRect(x: tip.x - w * 0.08, y: tip.y - w * 0.065, width: w * 0.16, height: w * 0.13)
            ctx.fill(Path(ellipseIn: tipRect), with: .color(Color(hex: 0xF7A8CB)))
            ctx.stroke(Path(ellipseIn: tipRect), with: .color(Color(hex: 0xC2588A)), lineWidth: 1)
            // The grass, shaking.
            let shake = sin(now * 24) * w * 0.05
            for k in 0..<7 {
                let x = w * (0.18 + 0.64 * CGFloat(k) / 6)
                let tall = h * (0.62 + 0.22 * CGFloat(SceneNoise.rand(k, 5)))
                let lean = (x - w / 2) * 0.35 + shake * (k % 2 == 0 ? 1 : -0.7)
                var blade = Path()
                blade.move(to: CGPoint(x: x - w * 0.06, y: base))
                blade.addQuadCurve(to: CGPoint(x: x + lean, y: base - tall), control: CGPoint(x: x - w * 0.02, y: base - tall * 0.6))
                blade.addQuadCurve(to: CGPoint(x: x + w * 0.06, y: base), control: CGPoint(x: x + w * 0.03, y: base - tall * 0.5))
                blade.closeSubpath()
                ctx.fill(blade, with: .linearGradient(Gradient(colors: [Color(hex: 0xD8F58A), Color(hex: 0x3E9A38)]),
                                                      startPoint: CGPoint(x: x, y: base - tall), endPoint: CGPoint(x: x, y: base)))
                ctx.stroke(blade, with: .color(Color(hex: 0x1D5E24)), lineWidth: 1)
            }
            // Leaves hopping out.
            for k in 0..<3 {
                let cycle = (now * 1.6 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let x = w * (0.3 + 0.2 * CGFloat(k)) + CGFloat(cycle) * w * 0.1 * (k == 1 ? -1 : 1)
                let y = base - h * 0.55 - CGFloat(sin(cycle * .pi)) * h * 0.25
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 1.5, width: 6, height: 3)),
                         with: .color(Color(hex: 0x6FCB4E).opacity(1 - cycle)))
            }
        }
    }
}

/// Draws the sunny sky, the sea, the island and its grass on a Canvas.
private struct FarawayPainter {
    let ctx: GraphicsContext
    let layout: FarawayLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Where Mew comes out.
    let last: RitualSpot
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x4FB0F2), Color(hex: 0x9BD8FF), Color(hex: 0xD6F1FF)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        let sun = CGPoint(x: w * 0.88, y: h * 0.1), r = h * 0.07
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r * 4, y: sun.y - r * 4, width: r * 8, height: r * 8)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6C8).opacity(0.7), .clear]),
                                       center: sun, startRadius: r, endRadius: r * 4))
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFFBE6)))
        for i in 0..<4 {
            let span = w * 1.4
            let x = (span * CGFloat(rand(i, 1)) + CGFloat(now) * 5).truncatingRemainder(dividingBy: span) - w * 0.2
            let y = layout.horizon * (0.2 + 0.45 * CGFloat(rand(i, 2)))
            let s = h * (0.05 + 0.03 * CGFloat(rand(i, 3)))
            var cloud = Path()
            for (dx, dy, k) in [(0.0, 0.0, 1.0), (1.1, 0.25, 0.8), (-1.0, 0.3, 0.75), (0.4, -0.45, 0.85)] as [(CGFloat, CGFloat, CGFloat)] {
                cloud.addEllipse(in: CGRect(x: x + dx * s - s * k, y: y + dy * s - s * k * 0.7, width: s * k * 2, height: s * k * 1.4))
            }
            ctx.fill(cloud, with: .color(.white.opacity(0.92)))
        }
    }

    func sea() {
        let top = layout.horizon, bottom = layout.shore
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: bottom - top + 2)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x2E9AE0), Color(hex: 0x4DB8EE)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        for i in 0..<18 {
            let x = w * rand(i, 10), y = top + (bottom - top) * (0.15 + 0.6 * rand(i, 11))
            let shimmer = 0.5 + 0.5 * sin(now * 2 + rand(i, 12) * 6)
            ctx.fill(Path(CGRect(x: x, y: y, width: 4 + 5 * rand(i, 13), height: 1)), with: .color(.white.opacity(0.6 * shimmer)))
        }
    }

    func island() {
        let shore = layout.shore
        // The beach, with foam where the waves come in.
        var sand = Path()
        sand.move(to: CGPoint(x: 0, y: shore - h * 0.03))
        for s in 0...20 {
            let x = w * CGFloat(s) / 20
            sand.addLine(to: CGPoint(x: x, y: shore - h * 0.03 + sin(Double(s) * 0.9 + now * 1.2) * 1.2))
        }
        sand.addLine(to: CGPoint(x: w, y: shore + h * 0.03))
        sand.addLine(to: CGPoint(x: 0, y: shore + h * 0.03))
        sand.closeSubpath()
        ctx.fill(sand, with: .color(Color(hex: 0xF3E2A6)))
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 0, y: shore - h * 0.03))
            for s in 0...20 {
                p.addLine(to: CGPoint(x: w * CGFloat(s) / 20, y: shore - h * 0.03 + sin(Double(s) * 0.9 + now * 1.2) * 1.2))
            }
        }, with: .color(.white.opacity(0.85)), lineWidth: 1.5)
        // The field of grass.
        ctx.fill(Path(CGRect(x: 0, y: shore + h * 0.02, width: w, height: h - shore)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x6CC753), Color(hex: 0x3C9638)]),
                                       startPoint: CGPoint(x: 0, y: shore), endPoint: CGPoint(x: 0, y: h)))
        palm(at: CGPoint(x: w * 0.03, y: shore + h * 0.04), height: h * 0.4, lean: 1)
        palm(at: CGPoint(x: w * 0.97, y: shore + h * 0.02), height: h * 0.36, lean: -1)
    }

    private func palm(at base: CGPoint, height: CGFloat, lean: CGFloat) {
        let top = CGPoint(x: base.x + lean * height * 0.18, y: base.y - height)
        var trunk = Path()
        trunk.move(to: base)
        trunk.addQuadCurve(to: top, control: CGPoint(x: base.x + lean * height * 0.02, y: base.y - height * 0.6))
        ctx.stroke(trunk, with: .color(Color(hex: 0x8B6236)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        ctx.stroke(trunk, with: .color(Color(hex: 0xB0834E)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 4]))
        let sway = sin(now * 1.3) * 0.08
        for k in 0..<6 {
            let a = -Double.pi / 2 + (Double(k) - 2.5) * 0.55 + sway
            let length = height * 0.42
            let end = CGPoint(x: top.x + cos(a) * length, y: top.y + sin(a) * length * 0.6 + length * 0.35)
            var leaf = Path()
            leaf.move(to: top)
            leaf.addQuadCurve(to: end, control: CGPoint(x: top.x + cos(a) * length * 0.6, y: top.y + sin(a) * length * 0.7 - length * 0.1))
            ctx.stroke(leaf, with: .color(Color(hex: 0x2E8A3A)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            ctx.stroke(leaf, with: .color(Color(hex: 0x5FC25A)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: top.x - 4, y: top.y, width: 5, height: 5)), with: .color(Color(hex: 0x6B4A22)))
        ctx.fill(Path(ellipseIn: CGRect(x: top.x, y: top.y + 2, width: 5, height: 5)), with: .color(Color(hex: 0x6B4A22)))
    }

    /// Rows of tall grass swaying in the wind, from the back to the front.
    func grass() {
        let shore = layout.shore
        for row in 0..<7 {
            let depth = CGFloat(row) / 6
            let y = shore + (h * 1.02 - shore) * (0.08 + 0.92 * depth)
            let count = 16 + row * 3
            let size = layout.patch * (0.35 + 0.45 * depth)
            var dark = Path(), light = Path()
            for col in 0..<count {
                let x = w * (CGFloat(col) + (row % 2 == 0 ? 0.25 : 0.75)) / CGFloat(count) + CGFloat(rand(row * 50 + col, 60) - 0.5) * 6
                let sway = CGFloat(sin(now * 1.8 + Double(x) * 0.04)) * size * 0.12
                for k in 0..<3 {
                    let bx = x + CGFloat(k - 1) * size * 0.16
                    let tall = size * (0.75 + 0.25 * CGFloat(rand(row * 50 + col, 61 + k)))
                    var blade = Path()
                    blade.move(to: CGPoint(x: bx - size * 0.07, y: y))
                    blade.addQuadCurve(to: CGPoint(x: bx + sway + CGFloat(k - 1) * size * 0.1, y: y - tall),
                                       control: CGPoint(x: bx - size * 0.02, y: y - tall * 0.6))
                    blade.addQuadCurve(to: CGPoint(x: bx + size * 0.07, y: y), control: CGPoint(x: bx + size * 0.03, y: y - tall * 0.5))
                    blade.closeSubpath()
                    if k == 1 { light.addPath(blade) } else { dark.addPath(blade) }
                }
            }
            ctx.fill(dark, with: .color(Color(hex: 0x2E8433)))
            ctx.fill(light, with: .color(Color(hex: 0x58B842)))
        }
    }

    /// The grass bursting open where Mew was cornered.
    func burst() {
        guard t > 0, t < FarawayTimeline.burstEnd, !reduced else { return }
        let foot = layout.spot(last).point
        let p = t / FarawayTimeline.burstEnd
        for i in 0..<12 {
            let a = -Double.pi / 2 + (rand(i, 70) - 0.5) * 2.4
            let d = layout.patch * (0.5 + 0.8 * CGFloat(rand(i, 71))) * CGFloat(p)
            let x = foot.x + CGFloat(cos(a)) * d
            let y = foot.y - layout.patch * 0.3 + CGFloat(sin(a)) * d + CGFloat(p * p) * layout.patch * 0.8
            var leaf = ctx
            leaf.translateBy(x: x, y: y)
            leaf.rotate(by: .radians(a + p * 6))
            leaf.fill(Path(ellipseIn: CGRect(x: -4, y: -1.5, width: 8, height: 3)),
                      with: .color(Color(hex: 0x6FCB4E).opacity(1 - p)))
        }
    }

    /// The pink bubble rising out of the grass, then popping into sparkles; after that,
    /// sparkles twinkle around Mew.
    func bubble() {
        guard t > 0 else { return }
        let foot = layout.spot(last).point
        let top = layout.floating(above: last)
        let c = CGPoint(x: foot.x, y: foot.y + (top.y - foot.y) * FarawayTimeline.rise(t))
        let r = h * 0.2
        if t >= FarawayTimeline.bubbleStart, t < FarawayTimeline.pop {
            let grow = SceneNoise.progress(t, FarawayTimeline.bubbleStart, FarawayTimeline.bubbleStart + 0.4)
            let rr = r * (0.4 + 0.6 * grow)
            let wobble = 1 + 0.05 * sin(now * 9)
            let rect = CGRect(x: c.x - rr * wobble, y: c.y - rr / wobble, width: rr * 2 * wobble, height: rr * 2 / wobble)
            ctx.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [Color(hex: 0xFFD3E8).opacity(0.15), Color(hex: 0xFF8CC6).opacity(0.55)]),
                                                                  center: c, startRadius: 0, endRadius: rr))
            ctx.stroke(Path(ellipseIn: rect), with: .color(Color(hex: 0xFFC4E1).opacity(0.9)), lineWidth: 1.5)
            var shine = Path()
            shine.addArc(center: c, radius: rr * 0.72, startAngle: .degrees(200), endAngle: .degrees(250), clockwise: false)
            ctx.stroke(shine, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        let since = t - FarawayTimeline.pop
        if since >= 0, since < 0.6, !reduced {
            let ring = r * (1 + 1.2 * since)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring, width: ring * 2, height: ring * 2)),
                       with: .color(Color(hex: 0xFFC4E1).opacity(1 - since / 0.6)), lineWidth: 2)
        }
        guard since >= 0 else { return }
        for i in 0..<7 {
            let a = Double(i) / 7 * 2 * .pi + now * 0.6
            let d = r * (1.05 + 0.35 * CGFloat(rand(i, 80)))
            let twinkle = 0.5 + 0.5 * sin(now * 4 + Double(i) * 1.7)
            var star = ctx
            star.translateBy(x: c.x + CGFloat(cos(a)) * d, y: c.y + CGFloat(sin(a)) * d * 0.8 + CGFloat(sin(now * 2.2)) * 3)
            star.fill(SceneNoise.sparkle(3 + 2.5 * CGFloat(twinkle)), with: .color(Color(hex: 0xFFE0F0).opacity(0.5 + 0.5 * twinkle)))
        }
    }
}
