//
//  SpearPillarScene.swift
//  PokeNotch
//
//  Spear Pillar at the top of Mt. Coronet (MythicalEvents.spearPillar), as in Diamond
//  and Pearl: broken pillars on a stone floor above a sea of clouds, under the stars.
//  The Azure Flute's notes float in the air; touch one and it becomes a step of light
//  in a staircase climbing into the sky. After the last note the staircase reaches
//  the sky, the Hall of Origin opens in a golden ring of light, and Arceus comes down
//  the stairs.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum SpearPillarTimeline {
    /// The staircase climbs the rest of the way…
    static let climbEnd = 0.9
    /// …the Hall of Origin opens in a ring of light…
    static let ringStart = 0.6
    static let ringEnd = 1.6
    /// …and Arceus comes down the stairs.
    static let descendStart = 1.5
    static let descendEnd = 2.9
    static let end = 3.4
}

/// Where things stand at Spear Pillar, for a scene of `size`.
struct SpearPillarLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// The top of the sea of clouds.
    var clouds: CGFloat { h * 0.6 }
    /// The far edge of the stone floor.
    var floor: CGFloat { h * 0.68 }
    /// The foot of the staircase, in the middle of the ruins.
    var stairFoot: CGPoint { CGPoint(x: w * 0.5, y: h * 0.82) }
    /// The Hall of Origin, high in the sky.
    var hall: CGPoint { CGPoint(x: w * 0.5, y: h * 0.1) }
    /// Steps between the floor and the Hall: one for each note, then the rest.
    static let extraSteps = 5

    /// Step `i` of `n` (0 = the lowest): its middle and its width.
    func step(_ i: Int, of n: Int) -> (center: CGPoint, width: CGFloat) {
        // Nearer steps stand farther apart, as they would on a real staircase.
        let u = 1 - pow(1 - CGFloat(i + 1) / CGFloat(n + 1), 1.5)
        return (CGPoint(x: w * 0.5, y: stairFoot.y + (hall.y - stairFoot.y) * u), w * (0.2 - 0.14 * u))
    }

    /// A note at a spot.
    func note(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.1 + 0.8 * CGFloat(s.x)), y: h * (0.1 + 0.42 * CGFloat(s.y)))
    }

    var noteSize: CGFloat { max(18, h * 0.2) }
    /// Where Arceus's hooves stand at the foot of the stairs.
    var arceus: CGPoint { CGPoint(x: w * 0.5, y: h * 0.9) }
}

struct SpearPillarScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = SpearPillarLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.sky()
                    draw.clouds()
                    draw.floor()
                    draw.backPillars()
                    draw.hall()
                    draw.stairs()
                }
                note(layout, now: now)
                arceus(layout, now: now, t: t)
                Canvas { ctx, _ in
                    painter(ctx, layout, now: now, t: t).frontPillars()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: SpearPillarLayout, now: Double, t: Double) -> SpearPillarPainter {
        SpearPillarPainter(ctx: ctx, layout: layout, now: now, t: t, steps: scene.phase.touches(scene.ritual),
                           notes: scene.ritual.touches, reduced: scene.reduced)
    }

    /// The note of light floating in the air.
    @ViewBuilder private func note(_ layout: SpearPillarLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.noteSize
            RitualTouch(scene: scene, at: layout.note(scene.spot), size: CGSize(width: size * 1.4, height: size * 1.4),
                        name: "Note of light") {
                LightNote(now: now)
            }
        }
    }

    /// Arceus coming down the staircase, growing as it nears.
    @ViewBuilder private func arceus(_ layout: SpearPillarLayout, now: Double, t: Double) -> some View {
        if t >= SpearPillarTimeline.descendStart || scene.phase == .appeared {
            let size = layout.size.height * 0.74
            let p = SceneNoise.progress(t, SpearPillarTimeline.descendStart, SpearPillarTimeline.descendEnd)
            let eased = 1 - pow(1 - p, 2.2)
            let feet = CGPoint(x: layout.arceus.x, y: layout.hall.y + (layout.arceus.y - layout.hall.y) * eased)
            let grow = 0.3 + 0.7 * eased
            ZStack(alignment: .topLeading) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFF1B8).opacity(0.55), Color(hex: 0xFFE07A).opacity(0.15), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.2, height: size * 1.2)
                    .position(x: feet.x, y: feet.y - size * 0.45 * grow)
                StandingSprite(path: scene.spritePath, size: size, feet: feet, shadowWidth: 0.6,
                               shadow: 0.45 * eased, scale: grow)
            }
            .opacity(SceneNoise.progress(t, SpearPillarTimeline.descendStart, SpearPillarTimeline.descendStart + 0.4))
            .allowsHitTesting(false)
        }
    }
}

/// A note of the Azure Flute: a glowing ♪ that bobs and sways.
private struct LightNote: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.34
            let breath = 0.85 + 0.15 * sin(now * 3.5)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.4, y: c.y - r * 1.4, width: r * 2.8, height: r * 2.8)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xA8E8FF).opacity(0.6 * breath), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 1.4))
            var note = ctx
            note.translateBy(x: c.x, y: c.y + CGFloat(sin(now * 2.4)) * r * 0.08)
            note.rotate(by: .radians(sin(now * 1.7) * 0.12))
            var head = Path()
            head.addEllipse(in: CGRect(x: -r * 0.62, y: r * 0.35, width: r * 0.62, height: r * 0.44))
            var stem = Path()
            stem.addRect(CGRect(x: -r * 0.08, y: -r * 0.75, width: r * 0.14, height: r * 1.32))
            var flag = Path()
            flag.move(to: CGPoint(x: r * 0.04, y: -r * 0.75))
            flag.addQuadCurve(to: CGPoint(x: r * 0.5, y: -r * 0.05), control: CGPoint(x: r * 0.55, y: -r * 0.5))
            flag.addQuadCurve(to: CGPoint(x: r * 0.04, y: -r * 0.38), control: CGPoint(x: r * 0.3, y: -r * 0.3))
            flag.closeSubpath()
            var head2 = head
            head2 = head2.applying(CGAffineTransform(rotationAngle: -0.35))
            let shape = Path { p in
                p.addPath(head2)
                p.addPath(stem)
                p.addPath(flag)
            }
            note.fill(shape, with: .color(Color(hex: 0xE6F8FF)))
            note.stroke(shape, with: .color(Color(hex: 0x5FB8E8)), lineWidth: 1)
            for i in 0..<3 {
                let a = now * 1.3 + Double(i) * 2.1
                var spark = ctx
                spark.translateBy(x: c.x + CGFloat(cos(a)) * r * 1.1, y: c.y + CGFloat(sin(a)) * r * 0.9)
                spark.fill(SceneNoise.sparkle(2.4), with: .color(.white.opacity(0.5 + 0.5 * sin(a * 2))))
            }
        }
    }
}

/// Draws the sky, the sea of clouds, the ruins, the Hall of Origin and the staircase.
private struct SpearPillarPainter {
    let ctx: GraphicsContext
    let layout: SpearPillarLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Steps made so far (one a note).
    let steps: Int
    /// How many notes there are.
    let notes: Int
    let reduced: Bool

    private typealias T = SpearPillarTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private var stone: Gradient { Gradient(colors: [Color(hex: 0xE4E0F0), Color(hex: 0xBDB8D2), Color(hex: 0x837E9E)]) }

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.clouds + 2)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x080C28), Color(hex: 0x1A2152), Color(hex: 0x3C4482)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.clouds)))
        var stars = Path(), bright = Path()
        for i in 0..<70 {
            let x = w * rand(i, 1), y = layout.clouds * rand(i, 2)
            if rand(i, 3) > 0.88 { bright.addRect(CGRect(x: x, y: y, width: 2, height: 2)) } else { stars.addRect(CGRect(x: x, y: y, width: 1, height: 1)) }
        }
        ctx.fill(stars, with: .color(.white.opacity(0.6 + 0.2 * sin(now * 1.5))))
        ctx.fill(bright, with: .color(Color(hex: 0xDDE6FF).opacity(0.9)))
        // Mt. Coronet's other peaks, white with snow, poking out of the clouds.
        for (x, peak, wide) in [(w * 0.12, h * 0.36, w * 0.16), (w * 0.86, h * 0.3, w * 0.2), (w * 0.3, h * 0.48, w * 0.1)] as [(CGFloat, CGFloat, CGFloat)] {
            var m = Path()
            m.move(to: CGPoint(x: x - wide, y: layout.clouds + 4))
            m.addLine(to: CGPoint(x: x, y: peak))
            m.addLine(to: CGPoint(x: x + wide, y: layout.clouds + 4))
            m.closeSubpath()
            ctx.fill(m, with: .linearGradient(Gradient(colors: [Color(hex: 0x5A6198), Color(hex: 0x2C3266)]),
                                              startPoint: CGPoint(x: x, y: peak), endPoint: CGPoint(x: x, y: layout.clouds)))
            var snow = Path()
            let cap = (layout.clouds - peak) * 0.3
            snow.move(to: CGPoint(x: x - wide * cap / (layout.clouds - peak), y: peak + cap))
            snow.addLine(to: CGPoint(x: x, y: peak))
            snow.addLine(to: CGPoint(x: x + wide * cap / (layout.clouds - peak), y: peak + cap))
            snow.closeSubpath()
            ctx.fill(snow, with: .color(Color(hex: 0xDCE2FF).opacity(0.85)))
        }
    }

    /// A sea of clouds below the summit, drifting slowly.
    func clouds() {
        var soft = ctx
        soft.addFilter(.blur(radius: 4))
        // The cloud bank, and billows drifting along its top.
        soft.fill(Path(CGRect(x: -10, y: layout.clouds + h * 0.02, width: w + 20, height: layout.floor - layout.clouds + h * 0.06)),
                  with: .linearGradient(Gradient(colors: [Color(hex: 0x9AA2D4).opacity(0.75), Color(hex: 0x6E76AE).opacity(0.8)]),
                                        startPoint: CGPoint(x: 0, y: layout.clouds), endPoint: CGPoint(x: 0, y: layout.floor)))
        let tints: [UInt] = [0x7E86BE, 0x98A0D2, 0xB8BEE6]
        for row in 0..<3 {
            let y = layout.clouds + CGFloat(row) * h * 0.028
            let span = Double(w) * 1.3
            var puffs = Path()
            for i in 0..<12 {
                let k = i + row * 20
                let x0 = rand(k, 11) * span + now * (3 + Double(row) * 2)
                let x = CGFloat(x0.truncatingRemainder(dividingBy: span)) - w * 0.15
                let r = h * (0.03 + 0.045 * CGFloat(rand(k, 10)))
                puffs.addEllipse(in: CGRect(x: x - r * 1.9, y: y - r * 0.8, width: r * 3.8, height: r * 1.6))
            }
            soft.fill(puffs, with: .color(Color(hex: tints[row]).opacity(0.85)))
        }
    }

    /// The stone floor of the ruins.
    func floor() {
        let top = layout.floor
        var slab = Path()
        slab.move(to: CGPoint(x: w * 0.04, y: top))
        slab.addLine(to: CGPoint(x: w * 0.96, y: top))
        slab.addLine(to: CGPoint(x: w + 2, y: h + 2))
        slab.addLine(to: CGPoint(x: -2, y: h + 2))
        slab.closeSubpath()
        ctx.fill(slab, with: .linearGradient(Gradient(colors: [Color(hex: 0x9C98B8), Color(hex: 0x56536E)]),
                                             startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        // Tiles in perspective.
        var lines = Path()
        let vanish = CGPoint(x: w * 0.5, y: h * 0.3)
        for i in 0...10 {
            let x = w * (-0.1 + 1.2 * CGFloat(i) / 10)
            let u = (top - vanish.y) / (h - vanish.y)
            lines.move(to: CGPoint(x: vanish.x + (x - vanish.x) * u, y: top))
            lines.addLine(to: CGPoint(x: x, y: h))
        }
        for k in 1...4 {
            let y = top + (h - top) * pow(CGFloat(k) / 4.6, 1.5)
            lines.move(to: CGPoint(x: 0, y: y))
            lines.addLine(to: CGPoint(x: w, y: y))
        }
        ctx.stroke(lines, with: .color(Color(hex: 0x3E3B56).opacity(0.45)), lineWidth: 0.8)
        var rim = Path()
        rim.move(to: CGPoint(x: w * 0.04, y: top))
        rim.addLine(to: CGPoint(x: w * 0.96, y: top))
        ctx.stroke(rim, with: .color(Color(hex: 0xD6D2EA).opacity(0.7)), lineWidth: 1.5)
        // The staircase's light on the floor.
        let lit = Double(steps) / Double(max(1, notes)) + (t > 0 ? 1 : 0)
        let foot = layout.stairFoot
        ctx.fill(Path(ellipseIn: CGRect(x: foot.x - w * 0.16, y: foot.y - h * 0.06, width: w * 0.32, height: h * 0.14)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xBFEFFF).opacity(min(0.6, 0.15 + 0.3 * lit)), .clear]),
                                       center: foot, startRadius: 0, endRadius: w * 0.16))
    }

    /// A column, whole or broken, standing on `foot`.
    private func pillar(foot: CGPoint, height: CGFloat, width: CGFloat, broken: CGFloat?) {
        let shaftTop = foot.y - height * (broken ?? 0.9)
        let base = CGRect(x: foot.x - width * 0.7, y: foot.y - height * 0.05, width: width * 1.4, height: height * 0.05)
        ctx.fill(Path(base), with: .linearGradient(stone, startPoint: CGPoint(x: base.minX, y: 0), endPoint: CGPoint(x: base.maxX, y: 0)))
        var shaft = Path()
        shaft.move(to: CGPoint(x: foot.x - width / 2, y: base.minY))
        if let broken {
            // A jagged break.
            shaft.addLine(to: CGPoint(x: foot.x - width / 2, y: shaftTop + height * 0.04))
            shaft.addLine(to: CGPoint(x: foot.x - width * 0.15, y: shaftTop - height * 0.03))
            shaft.addLine(to: CGPoint(x: foot.x + width * 0.1, y: shaftTop + height * 0.02))
            shaft.addLine(to: CGPoint(x: foot.x + width / 2, y: shaftTop - height * 0.05 * broken))
        } else {
            shaft.addLine(to: CGPoint(x: foot.x - width / 2, y: shaftTop))
            shaft.addLine(to: CGPoint(x: foot.x + width / 2, y: shaftTop))
        }
        shaft.addLine(to: CGPoint(x: foot.x + width / 2, y: base.minY))
        shaft.closeSubpath()
        ctx.fill(shaft, with: .linearGradient(stone, startPoint: CGPoint(x: foot.x - width / 2, y: 0), endPoint: CGPoint(x: foot.x + width / 2, y: 0)))
        var flutes = Path()
        for k in 1...3 {
            let x = foot.x - width / 2 + width * CGFloat(k) / 4
            flutes.move(to: CGPoint(x: x, y: base.minY))
            flutes.addLine(to: CGPoint(x: x, y: shaftTop + height * 0.06))
        }
        ctx.stroke(flutes, with: .color(Color(hex: 0x6E6A8C).opacity(0.5)), lineWidth: 0.8)
        ctx.stroke(shaft, with: .color(Color(hex: 0x3A3752)), lineWidth: 1)
        ctx.stroke(Path(base), with: .color(Color(hex: 0x3A3752)), lineWidth: 1)
        if broken == nil {
            let capital = CGRect(x: foot.x - width * 0.75, y: shaftTop - height * 0.06, width: width * 1.5, height: height * 0.06)
            ctx.fill(Path(capital), with: .linearGradient(stone, startPoint: CGPoint(x: capital.minX, y: 0), endPoint: CGPoint(x: capital.maxX, y: 0)))
            ctx.stroke(Path(capital), with: .color(Color(hex: 0x3A3752)), lineWidth: 1)
        } else {
            // Rubble at its foot.
            for k in 0..<3 {
                let r = width * (0.18 + 0.1 * CGFloat(k % 2))
                let x = foot.x + width * (0.8 + 0.4 * CGFloat(k)) * (k == 1 ? -1 : 1)
                ctx.fill(Path(roundedRect: CGRect(x: x - r, y: foot.y - r * 1.2, width: r * 2, height: r * 1.2), cornerRadius: r * 0.3),
                         with: .color(Color(hex: 0xA29EBC)))
            }
        }
    }

    /// The far row of pillars.
    func backPillars() {
        let y = layout.floor + h * 0.04
        for (x, broken) in [(w * 0.2, nil), (w * 0.34, 0.55), (w * 0.66, nil), (w * 0.8, 0.7)] as [(CGFloat, CGFloat?)] {
            pillar(foot: CGPoint(x: x, y: y), height: h * 0.4, width: h * 0.06, broken: broken)
        }
    }

    /// The near pillars framing the scene.
    func frontPillars() {
        pillar(foot: CGPoint(x: w * 0.05, y: h * 1.02), height: h * 0.95, width: h * 0.12, broken: nil)
        pillar(foot: CGPoint(x: w * 0.95, y: h * 1.02), height: h * 0.95, width: h * 0.12, broken: 0.62)
    }

    /// The Hall of Origin opening: a golden ring of light with Arceus's four jewels, and
    /// light pouring down the stairs.
    func hall() {
        guard t >= T.ringStart else { return }
        let c = layout.hall
        let open = 1 - pow(1 - SceneNoise.progress(t, T.ringStart, T.ringEnd), 2)
        let r = h * 0.2 * CGFloat(open)
        // Rays turning slowly.
        var rays = Path()
        for i in 0..<16 {
            let a = Double(i) / 16 * 2 * .pi + now * 0.2
            rays.move(to: c)
            rays.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * r * 3.2, y: c.y + CGFloat(sin(a)) * r * 3.2))
        }
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        soft.stroke(rays, with: .color(Color(hex: 0xFFF1B8).opacity(0.3 * open)), lineWidth: 3)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.8, y: c.y - r * 1.8, width: r * 3.6, height: r * 3.6)),
                 with: .radialGradient(Gradient(colors: [Color.white.opacity(0.9 * open), Color(hex: 0xFFE07A).opacity(0.4 * open), .clear]),
                                       center: c, startRadius: 0, endRadius: r * 1.8))
        soft.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFD34E)), lineWidth: 5)
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF1B8)), lineWidth: 2)
        for k in 0..<4 {
            let a = Double(k) / 4 * 2 * .pi + .pi / 4 + now * 0.3
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            let jewel = max(2, r * 0.16)
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - jewel, y: p.y - jewel, width: jewel * 2, height: jewel * 2)), with: .color(Color(hex: 0x7FE0C8)))
            ctx.stroke(Path(ellipseIn: CGRect(x: p.x - jewel, y: p.y - jewel, width: jewel * 2, height: jewel * 2)), with: .color(.white), lineWidth: 1)
        }
        // Light pouring down the staircase.
        let pour = SceneNoise.progress(t, T.ringStart + 0.3, T.ringEnd)
        let foot = layout.stairFoot
        let bottom = c.y + (foot.y - c.y) * CGFloat(pour)
        soft.fill(Path(CGRect(x: c.x - w * 0.05, y: c.y, width: w * 0.1, height: bottom - c.y)),
                  with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFFF1B8).opacity(0.45), .clear]),
                                        startPoint: CGPoint(x: c.x - w * 0.05, y: 0), endPoint: CGPoint(x: c.x + w * 0.05, y: 0)))
    }

    /// The staircase of light: a step for every note, then the rest up to the Hall.
    func stairs() {
        let all = notes + SpearPillarLayout.extraSteps
        let climb = t >= 0 ? SceneNoise.progress(t, 0, T.climbEnd) : 0
        let shown = min(all, (t >= 0 ? notes : steps) + Int((Double(SpearPillarLayout.extraSteps) * climb).rounded(.up)))
        let shine = t >= 0 ? 1.0 : 0.75 + 0.1 * sin(now * 2)
        for i in 0..<shown {
            let (c, width) = layout.step(i, of: all)
            let u = CGFloat(i + 1) / CGFloat(all + 1)
            let thick = max(2, h * 0.03 * (1 - 0.55 * u))
            let slab = CGRect(x: c.x - width / 2, y: c.y - thick / 2, width: width, height: thick)
            var glow = ctx
            glow.addFilter(.blur(radius: 4))
            glow.fill(Path(roundedRect: slab.insetBy(dx: -3, dy: -3), cornerRadius: thick), with: .color(Color(hex: 0x9FE0FF).opacity(0.55 * shine)))
            ctx.fill(Path(roundedRect: slab, cornerRadius: thick * 0.4),
                     with: .linearGradient(Gradient(colors: [Color.white.opacity(0.95 * shine), Color(hex: 0xBFEFFF).opacity(0.7 * shine)]),
                                           startPoint: CGPoint(x: 0, y: slab.minY), endPoint: CGPoint(x: 0, y: slab.maxY)))
            // Twinkles on the step's edge.
            let k = Int(now * 3 + Double(i)) % 5
            var star = ctx
            star.translateBy(x: slab.minX + slab.width * CGFloat(k) / 4, y: slab.minY)
            star.fill(SceneNoise.sparkle(2.2), with: .color(.white.opacity(0.8 * shine)))
        }
    }
}
