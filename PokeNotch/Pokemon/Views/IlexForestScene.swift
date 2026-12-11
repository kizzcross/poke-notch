//
//  IlexForestScene.swift
//  PokeNotch
//
//  The shrine in Ilex Forest (MythicalEvents.ilexForest), as in Crystal: a little
//  wooden shrine on a stone base deep in the forest, with the GS Ball before it and
//  light falling through the leaves. Little green lights drift between the trees;
//  touch one and it flies into the shrine and circles it. After the last one the
//  lights spiral into the GS Ball, which shakes and opens, time ripples around the
//  shrine, leaves swirl, and Celebi flies out. The forest itself is Showdown's
//  painted forest (SceneBackdrop), with the drawn one as the fallback.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum IlexForestTimeline {
    /// The lights spiral into the GS Ball, which shakes harder and harder…
    static let gatherEnd = 1.0
    /// …and opens, and time ripples around the shrine…
    static let rippleEnd = 2.3
    /// …while Celebi flies out of it.
    static let riseStart = 1.25
    static let riseEnd = 2.4
    static let end = 3.2
}

/// Where things stand in the forest, for a scene of `size`.
struct IlexForestLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// Where the forest floor begins.
    var ground: CGFloat { h * 0.66 }
    /// The shrine's foot and height.
    var shrine: CGPoint { CGPoint(x: w * 0.5, y: h * 0.93) }
    var shrineHeight: CGFloat { h * 0.56 }
    /// The GS Ball, on the shrine's top step.
    var ball: CGPoint { CGPoint(x: shrine.x, y: shrine.y - shrineHeight * 0.18 - ballRadius) }
    var ballRadius: CGFloat { max(6, h * 0.068) }
    /// A green light at a spot.
    func light(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.08 + 0.84 * CGFloat(s.x)), y: h * (0.14 + 0.56 * CGFloat(s.y)))
    }

    var lightSize: CGFloat { max(16, h * 0.18) }
    /// Where Celebi floats once it's out.
    var celebi: CGPoint { CGPoint(x: w * 0.5, y: h * 0.36) }
}

struct IlexForestScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = IlexForestLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.forest()
                    draw.floor()
                }
                SceneBackdrop(art: "sprites/gen6bgs/bg-forest.jpg", focus: 0.42)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.sunbeams()
                    draw.shrine()
                    draw.gsBall()
                    draw.circling()
                }
                light(layout, now: now)
                celebi(layout, now: now, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.ripples()
                    draw.leaves()
                    draw.mist()
                    draw.ferns()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: IlexForestLayout, now: Double, t: Double) -> IlexForestPainter {
        IlexForestPainter(ctx: ctx, layout: layout, now: now, t: t, gathered: scene.phase.touches(scene.ritual),
                          progress: scene.progress, reduced: scene.reduced)
    }

    /// The green light drifting between the trees.
    @ViewBuilder private func light(_ layout: IlexForestLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.lightSize
            RitualTouch(scene: scene, at: layout.light(scene.spot), size: CGSize(width: size * 1.5, height: size * 1.5),
                        name: "Green light") {
                ForestLight(now: now)
            }
        }
    }

    /// Celebi flying up out of the GS Ball.
    @ViewBuilder private func celebi(_ layout: IlexForestLayout, now: Double, t: Double) -> some View {
        if t >= IlexForestTimeline.riseStart || scene.phase == .appeared {
            let size = layout.size.height * 0.68
            let p = SceneNoise.progress(t, IlexForestTimeline.riseStart, IlexForestTimeline.riseEnd)
            let eased = 1 - pow(1 - p, 2.5)
            let bob = sin(now * 2) * 3 * p
            let y = layout.ball.y + (layout.celebi.y - layout.ball.y) * eased + bob
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xC8FF9A).opacity(0.5), Color(hex: 0x6FD36A).opacity(0.14), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.15, height: size * 1.15)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(0.25 + 0.75 * eased)
            }
            .frame(width: size, height: size)
            .position(x: layout.celebi.x, y: y)
            .opacity(SceneNoise.progress(t, IlexForestTimeline.riseStart, IlexForestTimeline.riseStart + 0.3))
            .allowsHitTesting(false)
        }
    }
}

/// A little green light: a glowing mote with a leaf of light turning in it.
private struct ForestLight: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2 + CGFloat(sin(now * 2.6)) * size.height * 0.06)
            let r = min(size.width, size.height) * 0.32
            let breath = 0.8 + 0.2 * sin(now * 4)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xD8FFB0).opacity(0.75 * breath), Color(hex: 0x6FD36A).opacity(0.3), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 1.5))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.38, y: c.y - r * 0.38, width: r * 0.76, height: r * 0.76)),
                     with: .color(Color(hex: 0xF4FFE6)))
            var leaf = ctx
            leaf.translateBy(x: c.x, y: c.y)
            leaf.rotate(by: .radians(now * 0.9))
            var shape = Path()
            shape.move(to: CGPoint(x: 0, y: -r * 0.9))
            shape.addQuadCurve(to: CGPoint(x: 0, y: r * 0.9), control: CGPoint(x: r * 0.7, y: 0))
            shape.addQuadCurve(to: CGPoint(x: 0, y: -r * 0.9), control: CGPoint(x: -r * 0.7, y: 0))
            leaf.stroke(shape, with: .color(Color(hex: 0xB8F58A).opacity(0.8)), lineWidth: 1)
            leaf.rotate(by: .degrees(90))
            leaf.fill(SceneNoise.sparkle(r * 0.7 * breath, thin: 0.2), with: .color(.white.opacity(0.7)))
        }
    }
}

/// Draws the forest, the shrine, the GS Ball and the ripples of time.
private struct IlexForestPainter {
    let ctx: GraphicsContext
    let layout: IlexForestLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Lights gathered at the shrine so far.
    let gathered: Int
    /// 0…1: how close the GS Ball is to opening.
    let progress: Double
    let reduced: Bool

    private typealias T = IlexForestTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    /// The GS Ball has opened.
    private var opened: Bool { t >= T.gatherEnd }

    func forest() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x0C2418), Color(hex: 0x1E4A30), Color(hex: 0x2C5E3A)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.ground)))
        // Far trunks in the haze, then nearer, darker ones.
        for layer in 0..<2 {
            let count = layer == 0 ? 14 : 7
            for i in 0..<count {
                let x = w * (CGFloat(i) + CGFloat(rand(i + layer * 50, 1)) * 0.6) / CGFloat(count)
                let wide = h * (layer == 0 ? 0.05 : 0.1) * CGFloat(0.7 + 0.6 * rand(i + layer * 50, 2))
                let color = layer == 0 ? Color(hex: 0x2E5A3E).opacity(0.7) : Color(hex: 0x2A1E14)
                let foot = layout.ground + h * (layer == 0 ? 0.02 : 0.08)
                // Leave the middle open around the shrine.
                if layer == 1, abs(x - w * 0.5) < w * 0.16 { continue }
                var trunk = Path()
                trunk.move(to: CGPoint(x: x - wide * 0.5, y: foot))
                trunk.addLine(to: CGPoint(x: x - wide * 0.38, y: -2))
                trunk.addLine(to: CGPoint(x: x + wide * 0.38, y: -2))
                trunk.addLine(to: CGPoint(x: x + wide * 0.5, y: foot))
                trunk.closeSubpath()
                ctx.fill(trunk, with: .color(color))
                if layer == 1 {
                    // Bark and a lit edge.
                    ctx.fill(Path(CGRect(x: x - wide * 0.4, y: 0, width: wide * 0.12, height: foot)), with: .color(Color(hex: 0x4A3826).opacity(0.7)))
                    // Roots.
                    var roots = Path()
                    roots.move(to: CGPoint(x: x - wide * 0.9, y: foot + 2))
                    roots.addQuadCurve(to: CGPoint(x: x - wide * 0.3, y: foot - wide * 0.5), control: CGPoint(x: x - wide * 0.5, y: foot))
                    roots.addLine(to: CGPoint(x: x + wide * 0.3, y: foot - wide * 0.5))
                    roots.addQuadCurve(to: CGPoint(x: x + wide * 0.9, y: foot + 2), control: CGPoint(x: x + wide * 0.5, y: foot))
                    roots.closeSubpath()
                    ctx.fill(roots, with: .color(Color(hex: 0x2A1E14)))
                }
            }
            if layer == 0 {
                // A soft haze between the layers.
                ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0x6FA87A).opacity(0.08)))
            }
        }
        // The canopy: heavy leaves across the top.
        var canopy = Path()
        for i in 0..<18 {
            let x = w * CGFloat(i) / 17
            let r = h * (0.1 + 0.06 * CGFloat(rand(i, 5)))
            canopy.addEllipse(in: CGRect(x: x - r * 1.3, y: -r * 0.9 + CGFloat(rand(i, 6)) * h * 0.05, width: r * 2.6, height: r * 1.8))
        }
        ctx.fill(canopy, with: .linearGradient(Gradient(colors: [Color(hex: 0x0A1E12), Color(hex: 0x1E4A2A)]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.2)))
        // Leaves catching the light along its lower edge.
        var lit = Path()
        for i in 0..<40 {
            let x = w * CGFloat(rand(i, 7)), y = h * (0.06 + 0.12 * CGFloat(rand(i, 8)))
            lit.addEllipse(in: CGRect(x: x - 3, y: y - 1.5, width: 6, height: 3))
        }
        ctx.fill(lit, with: .color(Color(hex: 0x4E8A4A).opacity(0.6)))
    }

    /// Ferns and bushes in the near corners.
    func ferns() {
        for (x, flip) in [(w * 0.04, 1.0), (w * 0.2, -1.0), (w * 0.8, 1.0), (w * 0.97, -1.0)] as [(CGFloat, Double)] {
            let foot = CGPoint(x: x, y: h + 2)
            for k in 0..<5 {
                let a = (-0.5 - Double(k) * 0.28) * flip - .pi / 2 + (flip > 0 ? 0 : 0)
                let sway = sin(now * 1.1 + Double(k) + Double(x)) * 0.04
                let length = h * (0.2 + 0.06 * CGFloat(k % 3))
                let tip = CGPoint(x: foot.x + CGFloat(cos(a + sway)) * length, y: foot.y + CGFloat(sin(a + sway)) * length)
                var frond = Path()
                frond.move(to: foot)
                frond.addQuadCurve(to: tip, control: CGPoint(x: foot.x + (tip.x - foot.x) * 0.3, y: tip.y))
                ctx.stroke(frond, with: .color(Color(hex: 0x3E7A3A)), lineWidth: 1.5)
                for s in 1...6 {
                    let u = CGFloat(s) / 7
                    let p = CGPoint(x: foot.x + (tip.x - foot.x) * u, y: foot.y + (tip.y - foot.y) * u - sin(u * .pi) * h * 0.02)
                    let leaf = h * 0.03 * (1 - u * 0.6)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - leaf, y: p.y - leaf * 0.35, width: leaf * 2, height: leaf * 0.7)),
                             with: .color(Color(hex: s % 2 == 0 ? 0x4E9A48 : 0x3E8A3C)))
                }
            }
        }
    }

    /// Light falling through the leaves.
    func sunbeams() {
        var soft = ctx
        soft.addFilter(.blur(radius: 6))
        for (i, x) in [w * 0.22, w * 0.47, w * 0.74].enumerated() {
            let breath = 0.7 + 0.3 * sin(now * 0.7 + Double(i) * 2)
            var beam = Path()
            beam.move(to: CGPoint(x: x - w * 0.03, y: 0))
            beam.addLine(to: CGPoint(x: x + w * 0.03, y: 0))
            beam.addLine(to: CGPoint(x: x + w * 0.12, y: layout.ground + h * 0.1))
            beam.addLine(to: CGPoint(x: x + w * 0.02, y: layout.ground + h * 0.1))
            beam.closeSubpath()
            soft.fill(beam, with: .linearGradient(Gradient(colors: [Color(hex: 0xF4FFB8).opacity(0.22 * breath), Color(hex: 0xE8F5A0).opacity(0.04)]),
                                                  startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x, y: layout.ground)))
        }
    }

    /// Moss, a path to the shrine and grass.
    func floor() {
        var ground = Path()
        ground.move(to: CGPoint(x: 0, y: layout.ground))
        for s in 1...12 {
            ground.addLine(to: CGPoint(x: w * CGFloat(s) / 12, y: layout.ground + h * 0.015 * CGFloat(sin(Double(s) * 1.7))))
        }
        ground.addLine(to: CGPoint(x: w, y: h + 2))
        ground.addLine(to: CGPoint(x: 0, y: h + 2))
        ground.closeSubpath()
        ctx.fill(ground, with: .linearGradient(Gradient(colors: [Color(hex: 0x2F5A2E), Color(hex: 0x16301A)]),
                                               startPoint: CGPoint(x: 0, y: layout.ground), endPoint: CGPoint(x: 0, y: h)))
        var path = Path()
        path.move(to: CGPoint(x: w * 0.46, y: layout.shrine.y))
        path.addLine(to: CGPoint(x: w * 0.54, y: layout.shrine.y))
        path.addLine(to: CGPoint(x: w * 0.62, y: h + 2))
        path.addLine(to: CGPoint(x: w * 0.38, y: h + 2))
        path.closeSubpath()
        ctx.fill(path, with: .color(Color(hex: 0x6A5A3A).opacity(0.45)))
        var grass = Path()
        for i in 0..<60 {
            let x = w * CGFloat(rand(i, 20)), y = layout.ground + (h - layout.ground) * CGFloat(rand(i, 21))
            let sway = CGFloat(sin(now * 1.3 + Double(i))) * 1.2
            grass.move(to: CGPoint(x: x, y: y))
            grass.addLine(to: CGPoint(x: x + sway - 1.5, y: y - 5))
            grass.move(to: CGPoint(x: x + 1, y: y))
            grass.addLine(to: CGPoint(x: x + sway + 2, y: y - 4))
        }
        ctx.stroke(grass, with: .color(Color(hex: 0x5E9A4A).opacity(0.7)), lineWidth: 1)
    }

    /// The little wooden shrine on its stone base.
    func shrine() {
        let foot = layout.shrine, tall = layout.shrineHeight, cx = foot.x
        let ink = Color(hex: 0x1E140C)
        // Two stone steps.
        let low = CGRect(x: cx - tall * 0.48, y: foot.y - tall * 0.1, width: tall * 0.96, height: tall * 0.1)
        let high = CGRect(x: cx - tall * 0.36, y: foot.y - tall * 0.18, width: tall * 0.72, height: tall * 0.08)
        for step in [low, high] {
            ctx.fill(Path(step), with: .linearGradient(Gradient(colors: [Color(hex: 0xB0B4A6), Color(hex: 0x7A7E70)]),
                                                       startPoint: CGPoint(x: 0, y: step.minY), endPoint: CGPoint(x: 0, y: step.maxY)))
            ctx.stroke(Path(step), with: .color(ink.opacity(0.7)), lineWidth: 1)
        }
        // Moss on the stones.
        for i in 0..<6 {
            let x = low.minX + low.width * CGFloat(rand(i, 30))
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: low.minY - 1, width: 6, height: 3)), with: .color(Color(hex: 0x4E8A3E)))
        }
        // The wooden box with its doors.
        let box = CGRect(x: cx - tall * 0.22, y: high.minY - tall * 0.44, width: tall * 0.44, height: tall * 0.44)
        ctx.fill(Path(box), with: .linearGradient(Gradient(colors: [Color(hex: 0x9A6A40), Color(hex: 0x6A4426)]),
                                                  startPoint: CGPoint(x: box.minX, y: 0), endPoint: CGPoint(x: box.maxX, y: 0)))
        ctx.stroke(Path(box), with: .color(ink), lineWidth: 1)
        let doors = box.insetBy(dx: tall * 0.06, dy: tall * 0.07).offsetBy(dx: 0, dy: tall * 0.03)
        let inside = progress + (t > 0 ? 1 : 0)
        ctx.fill(Path(doors), with: .color(Color(hex: 0x2A1A0E)))
        ctx.fill(Path(doors), with: .color(Color(hex: 0x9BE86E).opacity(min(0.6, 0.45 * inside))))
        var lattice = Path()
        lattice.move(to: CGPoint(x: doors.midX, y: doors.minY))
        lattice.addLine(to: CGPoint(x: doors.midX, y: doors.maxY))
        for k in 1...3 {
            let y = doors.minY + doors.height * CGFloat(k) / 4
            lattice.move(to: CGPoint(x: doors.minX, y: y))
            lattice.addLine(to: CGPoint(x: doors.maxX, y: y))
        }
        ctx.stroke(lattice, with: .color(Color(hex: 0x6A4426)), lineWidth: 1)
        // The roof, wide and curving up at the ends.
        let eave = box.minY + tall * 0.02
        var roof = Path()
        roof.move(to: CGPoint(x: cx - tall * 0.42, y: eave - tall * 0.04))
        roof.addQuadCurve(to: CGPoint(x: cx, y: eave - tall * 0.26), control: CGPoint(x: cx - tall * 0.2, y: eave - tall * 0.06))
        roof.addQuadCurve(to: CGPoint(x: cx + tall * 0.42, y: eave - tall * 0.04), control: CGPoint(x: cx + tall * 0.2, y: eave - tall * 0.06))
        roof.addLine(to: CGPoint(x: cx + tall * 0.36, y: eave + tall * 0.02))
        roof.addLine(to: CGPoint(x: cx - tall * 0.36, y: eave + tall * 0.02))
        roof.closeSubpath()
        ctx.fill(roof, with: .linearGradient(Gradient(colors: [Color(hex: 0x5A4030), Color(hex: 0x3A281A)]),
                                             startPoint: CGPoint(x: cx, y: eave - tall * 0.26), endPoint: CGPoint(x: cx, y: eave)))
        ctx.stroke(roof, with: .color(ink), lineWidth: 1)
        // A rope with paper streamers.
        var rope = Path()
        rope.move(to: CGPoint(x: box.minX, y: box.minY + tall * 0.05))
        rope.addQuadCurve(to: CGPoint(x: box.maxX, y: box.minY + tall * 0.05), control: CGPoint(x: cx, y: box.minY + tall * 0.1))
        ctx.stroke(rope, with: .color(Color(hex: 0xE0D2A8)), lineWidth: 1.5)
        for side in [-1.0, 1.0] {
            let x = cx + CGFloat(side) * tall * 0.11, y = box.minY + tall * 0.07
            var paper = Path()
            paper.move(to: CGPoint(x: x, y: y))
            paper.addLine(to: CGPoint(x: x + 2.5, y: y + 3))
            paper.addLine(to: CGPoint(x: x - 1, y: y + 5))
            paper.addLine(to: CGPoint(x: x + 2.5, y: y + 8))
            ctx.stroke(paper, with: .color(.white.opacity(0.9)), lineWidth: 1.6)
        }
    }

    /// The GS Ball: gold on top, silver below. It shakes as the lights gather and opens
    /// at the awakening.
    func gsBall() {
        let c = layout.ball, r = layout.ballRadius
        let close = max(0, (progress - 0.55) / 0.45)
        let gather = t >= 0 ? SceneNoise.progress(t, 0, T.gatherEnd) : 0
        let shake = reduced ? 0 : sin(now * 28) * (0.12 * close + 0.25 * gather) * (opened ? 0 : 1)
        // Its glow.
        let glow = 0.2 + 0.5 * progress + 0.6 * gather
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 3, y: c.y - r * 3, width: r * 6, height: r * 6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xD8FFB0).opacity(min(0.8, glow)), .clear]),
                                       center: c, startRadius: 0, endRadius: r * 3))
        var ball = ctx
        ball.translateBy(x: c.x, y: c.y + r)
        ball.rotate(by: .radians(shake))
        ball.translateBy(x: 0, y: -r)
        let open = opened ? SceneNoise.progress(t, T.gatherEnd, T.gatherEnd + 0.5) : 0
        // The silver half.
        var bottom = Path()
        bottom.addArc(center: .zero, radius: r, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        bottom.closeSubpath()
        ball.fill(bottom, with: .linearGradient(Gradient(colors: [Color(hex: 0xF0F2F6), Color(hex: 0x9EA4AE)]),
                                                startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: r)))
        ball.stroke(bottom, with: .color(Color(hex: 0x2A2A30)), lineWidth: 1)
        if opened {
            // Light pouring out.
            ball.fill(Path(ellipseIn: CGRect(x: -r * 0.9, y: -r * 0.3, width: r * 1.8, height: r * 0.6)),
                      with: .color(Color(hex: 0xF4FFE6).opacity(1 - 0.5 * open)))
        }
        // The gold half, lifting open.
        var lid = ball
        lid.translateBy(x: r * CGFloat(open) * 0.4, y: -r * CGFloat(open) * 0.9)
        lid.rotate(by: .radians(-1.1 * open))
        var top = Path()
        top.addArc(center: .zero, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        top.closeSubpath()
        lid.fill(top, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE68A), Color(hex: 0xC99A2E)]),
                                            startPoint: CGPoint(x: 0, y: -r), endPoint: CGPoint(x: 0, y: 0)))
        lid.stroke(top, with: .color(Color(hex: 0x2A2A30)), lineWidth: 1)
        var band = Path()
        band.move(to: CGPoint(x: -r, y: 0))
        band.addLine(to: CGPoint(x: r, y: 0))
        lid.stroke(band, with: .color(Color(hex: 0x2A2A30)), lineWidth: 1.5)
        let button = r * 0.34
        lid.fill(Path(ellipseIn: CGRect(x: -button, y: -button, width: button * 2, height: button * 2)), with: .color(.white))
        lid.stroke(Path(ellipseIn: CGRect(x: -button, y: -button, width: button * 2, height: button * 2)), with: .color(Color(hex: 0x2A2A30)), lineWidth: 1)
        // A glint.
        lid.fill(Path(ellipseIn: CGRect(x: -r * 0.6, y: -r * 0.75, width: r * 0.35, height: r * 0.22)), with: .color(.white.opacity(0.7)))
    }

    /// The lights already gathered circle the shrine, then spiral into the GS Ball.
    func circling() {
        let n = t >= 0 ? max(gathered, 1) : gathered
        guard n > 0, t < T.gatherEnd else { return }
        let c = layout.ball
        let spiral = t >= 0 ? SceneNoise.progress(t, 0, T.gatherEnd) : 0
        let radius = layout.shrineHeight * 0.55 * CGFloat(1 - spiral)
        var glows = Path(), cores = Path()
        for i in 0..<n {
            let a = now * (1.2 + 4 * spiral) + Double(i) / Double(n) * 2 * .pi
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * radius * 1.4, y: c.y - layout.shrineHeight * 0.2 * CGFloat(1 - spiral) + CGFloat(sin(a)) * radius * 0.5)
            glows.addEllipse(in: CGRect(x: p.x - 6, y: p.y - 6, width: 12, height: 12))
            cores.addEllipse(in: CGRect(x: p.x - 1.8, y: p.y - 1.8, width: 3.6, height: 3.6))
        }
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        soft.fill(glows, with: .color(Color(hex: 0x9BE86E).opacity(0.6)))
        ctx.fill(cores, with: .color(Color(hex: 0xF4FFE6)))
    }

    /// Time rippling out from the GS Ball as it opens, and the forest flickering.
    func ripples() {
        guard opened, t < T.rippleEnd else { return }
        let c = layout.ball
        if t < T.gatherEnd + 0.25 {
            let f = SceneNoise.progress(t, T.gatherEnd, T.gatherEnd + 0.25)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xF4FFE6).opacity(0.55 * (1 - f))))
        }
        let span = T.rippleEnd - T.gatherEnd
        // The forest flickers to its old colors and back.
        let flicker = SceneNoise.progress(t, T.gatherEnd, T.rippleEnd)
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .color(Color(hex: 0xE8D7A8).opacity(0.18 * sin(flicker * .pi) * (0.7 + 0.3 * sin(now * 20)))))
        for k in 0..<4 {
            let start = T.gatherEnd + span * Double(k) * 0.18
            let p = SceneNoise.progress(t, start, start + span * 0.6)
            guard p > 0, p < 1 else { continue }
            let r = w * 0.65 * CGFloat(p)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.45, width: r * 2, height: r * 0.9)),
                       with: .color(Color(hex: 0xD8FFB0).opacity(0.7 * (1 - p))), lineWidth: 2)
        }
    }

    /// Leaves swirling up around Celebi.
    func leaves() {
        guard t >= T.gatherEnd else { return }
        let swirl = SceneNoise.progress(t, T.gatherEnd, T.riseEnd)
        let rise = 1 - pow(1 - SceneNoise.progress(t, T.riseStart, T.riseEnd), 2.5)
        let center = CGPoint(x: layout.celebi.x, y: layout.ball.y + (layout.celebi.y - layout.ball.y) * CGFloat(rise))
        let calm = t > T.end ? 0.6 : 1.0
        for i in 0..<16 {
            let a = now * (1.6 * calm) + Double(i) / 16 * 2 * .pi
            let d = h * (0.22 + 0.1 * CGFloat(rand(i, 40))) * CGFloat(0.4 + 0.6 * swirl)
            let y = center.y + CGFloat(sin(a)) * d * 0.45 + CGFloat(rand(i, 41) - 0.5) * h * 0.2
            var leaf = ctx
            leaf.translateBy(x: center.x + CGFloat(cos(a)) * d * 1.4, y: y)
            leaf.rotate(by: .radians(a * 2 + rand(i, 42) * 3))
            let size = 3 + 2 * CGFloat(rand(i, 43))
            leaf.fill(Path(ellipseIn: CGRect(x: -size, y: -size * 0.45, width: size * 2, height: size * 0.9)),
                      with: .color(Color(hex: rand(i, 44) > 0.5 ? 0x8FD66A : 0x5FB24A).opacity(0.9 * swirl)))
        }
    }

    /// A low mist over the forest floor.
    func mist() {
        var soft = ctx
        soft.addFilter(.blur(radius: 8))
        var banks = Path()
        for i in 0..<5 {
            let drift = CGFloat(sin(now * 0.2 + Double(i))) * w * 0.04
            let x = w * CGFloat(i) / 4 + drift
            banks.addEllipse(in: CGRect(x: x - w * 0.14, y: layout.ground + h * 0.06, width: w * 0.28, height: h * 0.1))
        }
        soft.fill(banks, with: .color(Color(hex: 0xDDEFD8).opacity(0.14)))
    }
}
