//
//  NewmoonIslandScene.swift
//  PokeNotch
//
//  Newmoon Island on the night of the new moon (MythicalEvents.newmoonIsland), as in
//  Diamond and Pearl: a dark forest under a sky with no moon. A shadow with one cold
//  blue eye watches you from between the trees; touch it and it slips away somewhere
//  else while the fog thickens. After the last touch the fog swirls into the clearing,
//  an eye opens in the dark, and Darkrai comes out of it. The forest is Showdown's
//  painted forest turned to night (SceneBackdrop), with the drawn one as the fallback.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum NewmoonTimeline {
    /// The fog swirls into the clearing while the night grows darker.
    static let swirlEnd = 1.3
    /// An eye opens in the dark.
    static let eyes = 1.0
    /// Darkrai rises out of the dark: a shadow first, then itself.
    static let riseStart = 1.5
    static let riseEnd = 2.6
    static let end = 3.0

    /// How much darker the night grows (0…1).
    static func gloom(_ t: Double) -> Double {
        guard t > 0 else { return 0 }
        if t < swirlEnd { return 0.55 * t / swirlEnd }
        return max(0.12, 0.55 - 0.43 * SceneNoise.progress(t, swirlEnd, end))
    }

    /// Darkrai's colors coming through its shadow (0 = all shadow).
    static func color(_ t: Double) -> Double { SceneNoise.progress(t, riseStart + 0.3, riseEnd) }
}

/// Where things stand in the forest, for a scene of `size`.
struct NewmoonLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.4 }
    var clearing: CGPoint { CGPoint(x: size.width * 0.5, y: size.height * 0.8) }
    var clearingRadii: CGSize { CGSize(width: size.width * 0.17, height: size.height * 0.12) }
    /// The shadow's height, near.
    var shadow: CGFloat { max(24, size.height * 0.34) }

    /// Where the shadow floats at a spot (its feet), and how big it looks: deeper
    /// spots are higher and smaller.
    func spot(_ s: RitualSpot) -> (point: CGPoint, scale: CGFloat) {
        let y = horizon + (size.height * 0.94 - horizon) * (0.18 + 0.82 * s.y)
        return (CGPoint(x: size.width * (0.08 + 0.84 * s.x), y: y), 0.6 + 0.4 * s.y)
    }
}

struct NewmoonIslandScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = NewmoonLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = NewmoonPainter(ctx: ctx, layout: layout, now: now, t: t, thickness: scene.progress,
                                              reduced: scene.reduced)
                    draw.night()
                    draw.forest()
                }
                // The forest by night: the painted forest under no moon.
                SceneBackdrop(art: "sprites/gen6bgs/bg-forest.jpg", focus: 0.2)
                    .colorMultiply(Color(hex: 0x7A84DC))
                    .saturation(0.6)
                Canvas { ctx, _ in
                    NewmoonPainter(ctx: ctx, layout: layout, now: now, t: t, thickness: scene.progress,
                                   reduced: scene.reduced).fog()
                }
                .allowsHitTesting(false)
                Color.black.opacity(NewmoonTimeline.gloom(t))
                    .allowsHitTesting(false)
                Canvas { ctx, _ in
                    let draw = NewmoonPainter(ctx: ctx, layout: layout, now: now, t: t, thickness: scene.progress,
                                              reduced: scene.reduced)
                    draw.swirl()
                    draw.eye()
                }
                .allowsHitTesting(false)
                shadow(layout, now: now)
                darkrai(layout, now: now, t: t)
                Canvas { ctx, _ in
                    NewmoonPainter(ctx: ctx, layout: layout, now: now, t: t, thickness: scene.progress,
                                   reduced: scene.reduced).frontTrees()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// The shadow between the trees, until the fog takes it.
    @ViewBuilder private func shadow(_ layout: NewmoonLayout, now: Double) -> some View {
        if scene.showsTouch {
            let (foot, scale) = layout.spot(scene.spot)
            let h = layout.shadow * scale
            let drift = sin(now * 1.7) * 2
            RitualTouch(scene: scene, at: CGPoint(x: foot.x + drift, y: foot.y - h * 0.5 + sin(now * 2.3) * 1.5),
                        size: CGSize(width: h * 0.9, height: h), name: "Shadow") {
                ShadowWisp(now: now)
            }
        }
    }

    /// Darkrai in the clearing: a shadow rising out of the fog, then itself.
    @ViewBuilder private func darkrai(_ layout: NewmoonLayout, now: Double, t: Double) -> some View {
        if t >= NewmoonTimeline.riseStart || scene.phase == .appeared {
            let size = layout.size.height * 0.66
            let appear = SceneNoise.progress(t, NewmoonTimeline.riseStart, NewmoonTimeline.riseStart + 0.4)
            let color = NewmoonTimeline.color(t)
            let rise = (1 - SceneNoise.progress(t, NewmoonTimeline.riseStart, NewmoonTimeline.riseEnd)) * size * 0.18
            let pulse = 0.5 + 0.5 * sin(now * 1.6)
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0x7A45E0).opacity(0.5 + 0.15 * pulse),
                                                  Color(hex: 0x2A1260).opacity(0.35), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.6))
                    .frame(width: size * 1.3, height: size * 1.05)
                    .offset(y: -size * 0.12)
                SpriteImage(path: scene.spritePath, size: size, silhouette: true, grounded: true)
                    .opacity(1 - color)
                SpriteImage(path: scene.spritePath, size: size, grounded: true)
                    .opacity(color)
            }
            .frame(width: size * 1.3, height: size * 1.1, alignment: .bottom)
            .position(x: layout.clearing.x, y: layout.clearing.y - size * 0.55 + rise + sin(now * 1.2) * 1.5)
            .opacity(appear)
            .allowsHitTesting(false)
        }
    }
}

/// The shadow: a ragged cloak in the dark with one cold blue eye and a white wisp,
/// glowing purple so you can find it.
private struct ShadowWisp: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, cx = w / 2
            var glow = ctx
            glow.addFilter(.blur(radius: w * 0.13))
            glow.fill(Path(ellipseIn: CGRect(x: w * 0.1, y: h * 0.06, width: w * 0.8, height: h * 0.84)),
                      with: .color(Color(hex: 0x7A45E0).opacity(0.65)))
            // The cloak: a hood flowing down into ragged ends that sway.
            let top = h * 0.12, head = w * 0.2
            var cloak = Path()
            cloak.move(to: CGPoint(x: cx - head, y: top + head))
            cloak.addQuadCurve(to: CGPoint(x: cx + head, y: top + head), control: CGPoint(x: cx, y: top - head * 0.9))
            cloak.addQuadCurve(to: CGPoint(x: cx + w * 0.32, y: h * 0.78), control: CGPoint(x: cx + w * 0.36, y: h * 0.42))
            let rags = 5
            for k in 0..<rags {
                let x0 = cx + w * 0.32 - w * 0.64 * CGFloat(k) / CGFloat(rags)
                let x1 = cx + w * 0.32 - w * 0.64 * CGFloat(k + 1) / CGFloat(rags)
                let sway = sin(now * 3 + Double(k) * 1.3) * w * 0.035
                cloak.addLine(to: CGPoint(x: (x0 + x1) / 2 + sway, y: h * (k % 2 == 0 ? 0.97 : 0.9)))
                cloak.addLine(to: CGPoint(x: x1, y: h * 0.78))
            }
            cloak.addQuadCurve(to: CGPoint(x: cx - head, y: top + head), control: CGPoint(x: cx - w * 0.36, y: h * 0.42))
            cloak.closeSubpath()
            ctx.fill(cloak, with: .linearGradient(Gradient(colors: [Color(hex: 0x241A44), Color(hex: 0x06050C)]),
                                                  startPoint: CGPoint(x: cx, y: top), endPoint: CGPoint(x: cx, y: h)))
            ctx.stroke(cloak, with: .color(Color(hex: 0x5A43A0).opacity(0.9)), lineWidth: 1)
            // The white wisp over its head, like Darkrai's.
            var wisp = Path()
            wisp.move(to: CGPoint(x: cx - head * 0.3, y: top))
            wisp.addQuadCurve(to: CGPoint(x: cx + head * 1.5, y: top + head * 0.6 + sin(now * 2) * 2),
                              control: CGPoint(x: cx + head * 1.1, y: top - head * 1.1))
            ctx.stroke(wisp, with: .color(.white.opacity(0.8)), style: StrokeStyle(lineWidth: max(2, w * 0.07), lineCap: .round))
            // One cold blue eye that blinks now and then.
            let eye = CGPoint(x: cx - head * 0.35, y: top + head * 0.8)
            let open: CGFloat = now.truncatingRemainder(dividingBy: 3.7) < 0.14 ? 0.15 : 1
            let r = w * 0.075
            ctx.fill(Path(ellipseIn: CGRect(x: eye.x - r * 2.2, y: eye.y - r * 1.6, width: r * 4.4, height: r * 3.2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0x6FE6FF).opacity(0.6), .clear]),
                                           center: eye, startRadius: 0, endRadius: r * 2.2))
            ctx.fill(Path(ellipseIn: CGRect(x: eye.x - r, y: eye.y - r * 0.5 * open, width: r * 2, height: r * open)),
                     with: .color(Color(hex: 0xA8F4FF)))
        }
    }
}

/// Draws the moonless night, the forest and the fog on a Canvas.
private struct NewmoonPainter {
    let ctx: GraphicsContext
    let layout: NewmoonLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// 0…1: how thick the fog has grown with the touches.
    let thickness: Double
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }

    func night() {
        let sky = Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1))
        ctx.fill(sky, with: .linearGradient(Gradient(colors: [Color(hex: 0x03040C), Color(hex: 0x0B0D26), Color(hex: 0x1C1A42)]),
                                            startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        for i in 0..<40 {
            let x = w * rand(i), y = layout.horizon * 0.9 * rand(i, 1)
            let twinkle = 0.2 + 0.4 * (0.5 + 0.5 * sin(now * (1 + rand(i, 2) * 2) + rand(i, 3) * 6))
            ctx.fill(Path(CGRect(x: x, y: y, width: 1, height: 1)), with: .color(.white.opacity(twinkle)))
        }
        // The new moon: a dark disc with only a faint rim.
        let c = CGPoint(x: w * 0.84, y: h * 0.16), r = h * 0.075
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2, y: c.y - r * 2, width: r * 4, height: r * 4)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0x3A3F7A).opacity(0.25), .clear]),
                                       center: c, startRadius: r, endRadius: r * 2))
        let moon = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        ctx.fill(moon, with: .color(Color(hex: 0x080A1C)))
        ctx.stroke(moon, with: .color(Color(hex: 0x6A70A8).opacity(0.45)), lineWidth: 1)
    }

    /// A pine: three tiers of branches on a trunk.
    private func pine(at base: CGPoint, height: CGFloat, color: Color, top lit: Color? = nil) {
        let width = height * 0.5
        var tree = Path()
        tree.addRect(CGRect(x: base.x - width * 0.05, y: base.y - height * 0.2, width: width * 0.1, height: height * 0.2))
        for tier in 0..<3 {
            let f = CGFloat(tier)
            let top = base.y - height * (1 - f * 0.22)
            let bottom = base.y - height * (0.45 - f * 0.18)
            let half = width * (0.3 + f * 0.1)
            tree.move(to: CGPoint(x: base.x, y: top))
            tree.addLine(to: CGPoint(x: base.x + half, y: bottom))
            tree.addLine(to: CGPoint(x: base.x - half, y: bottom))
            tree.closeSubpath()
        }
        if let lit {
            ctx.fill(tree, with: .linearGradient(Gradient(colors: [lit, color]),
                                                 startPoint: CGPoint(x: base.x, y: base.y - height),
                                                 endPoint: CGPoint(x: base.x, y: base.y)))
        } else {
            ctx.fill(tree, with: .color(color))
        }
    }

    func forest() {
        let ground = CGRect(x: 0, y: layout.horizon, width: w, height: h - layout.horizon)
        ctx.fill(Path(ground), with: .linearGradient(Gradient(colors: [Color(hex: 0x121430), Color(hex: 0x07080F)]),
                                                     startPoint: CGPoint(x: 0, y: ground.minY), endPoint: CGPoint(x: 0, y: h)))
        // The far tree line.
        for i in 0..<30 {
            let x = w * (CGFloat(i) + 0.5 * CGFloat(rand(i, 10))) / 29
            pine(at: CGPoint(x: x, y: layout.horizon + 3), height: h * (0.14 + 0.12 * rand(i, 11)),
                 color: Color(hex: 0x0E1028))
        }
        // The clearing, a little lighter than the forest floor.
        let c = layout.clearing, r = layout.clearingRadii
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r.width, y: c.y - r.height, width: r.width * 2, height: r.height * 2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0x272A52), Color(hex: 0x14162E).opacity(0)]),
                                       center: c, startRadius: 0, endRadius: r.width))
        // Bigger pines on both sides, from the back to the front.
        let pines = (0..<12).map { i -> (CGPoint, CGFloat) in
            let left = i % 2 == 0
            let x = w * (left ? 0.02 + 0.28 * rand(i, 20) : 0.7 + 0.28 * rand(i, 20))
            let y = layout.horizon + (h * 0.72 - layout.horizon) * CGFloat(rand(i, 21))
            return (CGPoint(x: x, y: y), h * (0.38 + 0.3 * CGFloat(rand(i, 22))) * (0.6 + (y - layout.horizon) / h))
        }.sorted { $0.0.y < $1.0.y }
        for (base, height) in pines {
            pine(at: base, height: height, color: Color(hex: 0x08091A), top: Color(hex: 0x252A5C))
        }
    }

    /// Fog drifting between the trees, thicker with every touch; the awakening pulls
    /// it into the clearing.
    func fog() {
        let fade = t > 0 ? max(0, 1 - t / NewmoonTimeline.swirlEnd) : 1
        var layer = ctx
        layer.addFilter(.blur(radius: 9))
        for i in 0..<8 {
            let span = w * 1.6
            let x = (w * 1.6 * CGFloat(rand(i, 30)) + CGFloat(now) * (6 + 6 * CGFloat(rand(i, 31)))).truncatingRemainder(dividingBy: span) - w * 0.3
            let y = layout.horizon + (h - layout.horizon) * (0.1 + 0.85 * CGFloat(rand(i, 32)))
            let width = w * (0.35 + 0.3 * CGFloat(rand(i, 33))), height = h * (0.07 + 0.06 * CGFloat(rand(i, 34)))
            layer.fill(Path(ellipseIn: CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height)),
                       with: .color(Color(hex: 0xC9C6F0).opacity((0.07 + 0.16 * thickness) * fade)))
        }
    }

    /// The fog spinning into the clearing, and a purple ring when the eye opens.
    func swirl() {
        guard t > 0 else { return }
        let c = layout.clearing, r = layout.clearingRadii
        let gather = SceneNoise.progress(t, 0, NewmoonTimeline.swirlEnd)
        var layer = ctx
        layer.addFilter(.blur(radius: 4))
        for k in 0..<6 {
            let start = Double(k) / 6 * 2 * .pi + t * 4
            let radius = r.width * (1.9 - 1.1 * gather) * (0.8 + 0.25 * CGFloat(rand(k, 40)))
            var arc = Path()
            for s in 0...12 {
                let a = start + Double(s) * 0.12
                let p = CGPoint(x: c.x + cos(a) * radius, y: c.y - h * 0.12 + sin(a) * radius * 0.32)
                if s == 0 { arc.move(to: p) } else { arc.addLine(to: p) }
            }
            let alpha = t < NewmoonTimeline.swirlEnd ? 0.45 : max(0.1, 0.45 - 0.35 * SceneNoise.progress(t, NewmoonTimeline.swirlEnd, NewmoonTimeline.end))
            layer.stroke(arc, with: .color(Color(hex: 0xD7D2FF).opacity(alpha)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        let since = t - NewmoonTimeline.eyes
        if since > 0, since < 0.7 {
            let ring = r.width * (0.4 + 1.8 * since)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - h * 0.12 - ring * 0.3, width: ring * 2, height: ring * 0.6)),
                       with: .color(Color(hex: 0x9C7BE8).opacity(0.8 * (1 - since / 0.7))), lineWidth: 3)
        }
    }

    /// An eye opening in the dark where Darkrai will stand.
    func eye() {
        guard t >= NewmoonTimeline.eyes, t < NewmoonTimeline.riseEnd else { return }
        let open = SceneNoise.progress(t, NewmoonTimeline.eyes, NewmoonTimeline.eyes + 0.25)
        let fade = 1 - SceneNoise.progress(t, NewmoonTimeline.riseStart, NewmoonTimeline.riseEnd)
        let c = CGPoint(x: layout.clearing.x - h * 0.03, y: layout.clearing.y - h * 0.42)
        let r = h * 0.035
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 3, y: c.y - r * 2, width: r * 6, height: r * 4)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0x6FE6FF).opacity(0.7 * fade), .clear]),
                                       center: c, startRadius: 0, endRadius: r * 3))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.5 * open, width: r * 2, height: r * open)),
                 with: .color(Color(hex: 0xA8F4FF).opacity(fade)))
    }

    /// Big dark trunks framing the scene, in front of everything.
    func frontTrees() {
        for (x, lean) in [(w * 0.015, 1.0), (w * 0.985, -1.0)] as [(CGFloat, CGFloat)] {
            var trunk = Path()
            trunk.move(to: CGPoint(x: x - 9, y: h))
            trunk.addLine(to: CGPoint(x: x - 5 + lean * 3, y: 0))
            trunk.addLine(to: CGPoint(x: x + 5 + lean * 3, y: 0))
            trunk.addLine(to: CGPoint(x: x + 9, y: h))
            trunk.closeSubpath()
            ctx.fill(trunk, with: .color(Color(hex: 0x030409)))
            for k in 0..<3 {
                let y = h * (0.12 + 0.22 * CGFloat(k))
                var branch = Path()
                branch.move(to: CGPoint(x: x, y: y))
                branch.addLine(to: CGPoint(x: x + lean * w * 0.06, y: y + h * 0.08))
                ctx.stroke(branch, with: .color(Color(hex: 0x030409)), lineWidth: 3)
            }
        }
        // Low fog in front.
        var layer = ctx
        layer.addFilter(.blur(radius: 8))
        let drift = CGFloat(sin(now * 0.4)) * w * 0.03
        layer.fill(Path(ellipseIn: CGRect(x: -w * 0.1 + drift, y: h * 0.9, width: w * 1.2, height: h * 0.2)),
                   with: .color(Color(hex: 0xC9C6F0).opacity(0.08 + 0.1 * thickness)))
    }
}
