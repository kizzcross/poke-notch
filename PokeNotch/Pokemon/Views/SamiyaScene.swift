//
//  SamiyaScene.swift
//  PokeNotch
//
//  Samiya, the Sea Temple (MythicalEvents.samiya), from Pokémon Ranger and its movie:
//  a temple of pale stone and shells on the seabed, with spiral towers and the Sea
//  Crown on its dome, light falling from the surface, kelp, coral and Luvdisc, and the
//  Manaphy Egg on a shell before the gate. Bubbles of light drift around; touch one
//  and it floats into the temple and lights one of its lamps. After the last one the
//  Sea Crown shines down on the egg, which glows, wobbles, cracks and hatches in a
//  burst of hearts, and Manaphy floats up.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum SamiyaTimeline {
    /// The Sea Crown shines brighter and brighter, and its light reaches the egg…
    static let beamEnd = 0.8
    /// …the egg wobbles harder and cracks, and hatches…
    static let hatch = 1.5
    /// …and Manaphy floats up out of it in a burst of hearts.
    static let riseEnd = 2.4
    static let end = 3.2
}

/// Where things stand under the sea, for a scene of `size`.
struct SamiyaLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// Where the seabed begins.
    var seabed: CGFloat { h * 0.72 }
    /// The temple's foot and height.
    var temple: CGPoint { CGPoint(x: w * 0.5, y: h * 0.77) }
    var templeHeight: CGFloat { h * 0.62 }
    /// The Sea Crown, on top of the dome.
    var crown: CGPoint { CGPoint(x: temple.x, y: temple.y - templeHeight * 0.97) }
    /// The egg, on its shell before the gate.
    var egg: CGPoint { CGPoint(x: w * 0.5, y: h * 0.83) }
    var eggSize: CGSize { CGSize(width: max(11, h * 0.13), height: max(14, h * 0.17)) }
    /// A bubble at a spot.
    func bubble(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.06 + 0.88 * CGFloat(s.x)), y: h * (0.13 + 0.58 * CGFloat(s.y)))
    }

    var bubbleSize: CGFloat { max(16, h * 0.17) }

    /// The temple's lamps in an arch over its gate: one lights up for every bubble.
    func lamp(_ i: Int, of n: Int) -> CGPoint {
        let u = n > 1 ? CGFloat(i) / CGFloat(n - 1) : 0.5
        return CGPoint(x: temple.x + templeHeight * (-0.56 + 1.12 * u),
                       y: temple.y - templeHeight * (0.42 + 0.08 * sin(u * .pi)))
    }

    /// Where Manaphy floats once it's out.
    var manaphy: CGPoint { CGPoint(x: w * 0.5, y: h * 0.5) }
}

struct SamiyaScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = SamiyaLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.water()
                    draw.sunlight()
                    draw.farReef()
                    draw.swimmers()
                    draw.seabed()
                    draw.kelp()
                    draw.temple()
                    draw.lamps()
                    draw.crown()
                    draw.beam()
                    draw.egg()
                }
                bubble(layout, now: now)
                manaphy(layout, now: now, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.hatching()
                    draw.hearts()
                    draw.coral()
                    draw.rising()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: SamiyaLayout, now: Double, t: Double) -> SamiyaPainter {
        SamiyaPainter(ctx: ctx, layout: layout, now: now, t: t, lit: scene.phase.touches(scene.ritual),
                      lampCount: scene.ritual.touches, progress: scene.progress, reduced: scene.reduced)
    }

    /// The bubble of light drifting through the water.
    @ViewBuilder private func bubble(_ layout: SamiyaLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.bubbleSize
            RitualTouch(scene: scene, at: layout.bubble(scene.spot), size: CGSize(width: size * 1.4, height: size * 1.4),
                        name: "Bubble of light") {
                LightBubble(now: now)
            }
        }
    }

    /// Manaphy floating up out of the egg.
    @ViewBuilder private func manaphy(_ layout: SamiyaLayout, now: Double, t: Double) -> some View {
        if t >= SamiyaTimeline.hatch || scene.phase == .appeared {
            let size = layout.size.height * 0.74
            let p = SceneNoise.progress(t, SamiyaTimeline.hatch, SamiyaTimeline.riseEnd)
            let eased = 1 - pow(1 - p, 2.5)
            let bob = sin(now * 1.8) * 3 * p
            let y = layout.egg.y + (layout.manaphy.y - layout.egg.y) * eased + bob
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xBFF4FF).opacity(0.55), Color(hex: 0x4FC3F7).opacity(0.16), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.15, height: size * 1.15)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(0.2 + 0.8 * eased)
            }
            .frame(width: size, height: size)
            .position(x: layout.manaphy.x, y: y)
            .opacity(SceneNoise.progress(t, SamiyaTimeline.hatch, SamiyaTimeline.hatch + 0.25))
            .allowsHitTesting(false)
        }
    }
}

/// A heart centered on `c`, `s` wide on each side.
private func seaHeart(_ c: CGPoint, _ s: CGFloat) -> Path {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
    var path = Path()
    path.move(to: p(0, 0.95))
    path.addCurve(to: p(-1, -0.25), control1: p(-0.35, 0.62), control2: p(-1, 0.25))
    path.addCurve(to: p(0, -0.5), control1: p(-1, -0.95), control2: p(-0.1, -1))
    path.addCurve(to: p(1, -0.25), control1: p(0.1, -1), control2: p(1, -0.95))
    path.addCurve(to: p(0, 0.95), control1: p(1, 0.25), control2: p(0.35, 0.62))
    path.closeSubpath()
    return path
}

/// A bubble of light: clear and round, with a little heart glowing in it.
private struct LightBubble: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2 + CGFloat(sin(now * 1.7)) * size.width * 0.04,
                            y: size.height / 2 + CGFloat(sin(now * 2.3)) * size.height * 0.05)
            let r = min(size.width, size.height) * 0.36
            let breath = 0.85 + 0.15 * sin(now * 3.2)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.35, y: c.y - r * 1.35, width: r * 2.7, height: r * 2.7)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xBFF4FF).opacity(0.55 * breath), .clear]),
                                           center: c, startRadius: r * 0.6, endRadius: r * 1.35))
            let ball = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.fill(ball, with: .radialGradient(Gradient(colors: [Color.white.opacity(0.08), Color(hex: 0x9FE8FF).opacity(0.35)]),
                                                 center: c, startRadius: 0, endRadius: r))
            ctx.stroke(ball, with: .color(Color(hex: 0xE6FBFF).opacity(0.9)), lineWidth: 1.4)
            // The heart inside, beating.
            ctx.fill(seaHeart(c, r * 0.38 * breath), with: .color(Color(hex: 0xFF8FB8).opacity(0.9)))
            // Its shine.
            var shine = Path()
            shine.addArc(center: c, radius: r * 0.72, startAngle: .degrees(200), endAngle: .degrees(250), clockwise: false)
            ctx.stroke(shine, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
    }
}

/// Draws the sea, Samiya, the egg and the hatching.
private struct SamiyaPainter {
    let ctx: GraphicsContext
    let layout: SamiyaLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Lamps lit so far, and how many the temple has.
    let lit: Int
    let lampCount: Int
    /// 0…1: how close the egg is to hatching.
    let progress: Double
    let reduced: Bool

    private typealias T = SamiyaTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private var hatched: Bool { t >= T.hatch }
    private let ink = Color(hex: 0x103048)

    func water() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(stops: [.init(color: Color(hex: 0x3FB4E6), location: 0),
                                                        .init(color: Color(hex: 0x1A6CA8), location: 0.35),
                                                        .init(color: Color(hex: 0x0C3666), location: 0.72),
                                                        .init(color: Color(hex: 0x082448), location: 1)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // The surface, rippling far above.
        var surface = Path()
        for k in 0..<3 {
            let y = h * (0.015 + 0.025 * CGFloat(k))
            surface.move(to: CGPoint(x: 0, y: y))
            for s in 1...24 {
                let x = w * CGFloat(s) / 24
                surface.addLine(to: CGPoint(x: x, y: y + CGFloat(sin(Double(s) * 1.3 + now * 1.4 + Double(k))) * 1.5))
            }
        }
        ctx.stroke(surface, with: .color(Color(hex: 0xD8F6FF).opacity(0.35)), lineWidth: 1)
    }

    /// Light falling from the surface in slanted beams.
    func sunlight() {
        var soft = ctx
        soft.addFilter(.blur(radius: 7))
        for i in 0..<5 {
            let x = w * (0.08 + 0.21 * CGFloat(i)) + CGFloat(sin(now * 0.3 + Double(i))) * w * 0.02
            let breath = 0.6 + 0.4 * sin(now * 0.6 + Double(i) * 1.7)
            var beam = Path()
            beam.move(to: CGPoint(x: x - w * 0.025, y: 0))
            beam.addLine(to: CGPoint(x: x + w * 0.025, y: 0))
            beam.addLine(to: CGPoint(x: x + w * 0.09, y: layout.seabed))
            beam.addLine(to: CGPoint(x: x + w * 0.01, y: layout.seabed))
            beam.closeSubpath()
            soft.fill(beam, with: .linearGradient(Gradient(colors: [Color(hex: 0xE6FBFF).opacity(0.28 * breath), .clear]),
                                                  startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x, y: layout.seabed)))
        }
    }

    /// Rocks and coral far off in the blue.
    func farReef() {
        var ridge = Path()
        ridge.move(to: CGPoint(x: 0, y: layout.seabed))
        for s in 0...16 {
            let x = w * CGFloat(s) / 16
            let bump = h * (0.06 + 0.08 * CGFloat(rand(s, 3)))
            ridge.addLine(to: CGPoint(x: x, y: layout.seabed - bump))
        }
        ridge.addLine(to: CGPoint(x: w, y: layout.seabed + 2))
        ridge.addLine(to: CGPoint(x: 0, y: layout.seabed + 2))
        ridge.closeSubpath()
        ctx.fill(ridge, with: .color(Color(hex: 0x0E3E6A).opacity(0.8)))
        // A rock arch on each side.
        for side in [-1.0, 1.0] {
            let cx = w * 0.5 + CGFloat(side) * w * 0.36, foot = layout.seabed + 2
            var arch = Path()
            arch.move(to: CGPoint(x: cx - h * 0.2, y: foot))
            arch.addQuadCurve(to: CGPoint(x: cx + h * 0.2, y: foot), control: CGPoint(x: cx, y: foot - h * 0.5))
            arch.addLine(to: CGPoint(x: cx + h * 0.12, y: foot))
            arch.addQuadCurve(to: CGPoint(x: cx - h * 0.12, y: foot), control: CGPoint(x: cx, y: foot - h * 0.3))
            arch.closeSubpath()
            ctx.fill(arch, with: .color(Color(hex: 0x12466E).opacity(0.85)))
        }
    }

    /// A school of fish far off, and Luvdisc swimming by.
    func swimmers() {
        var school = Path()
        let drift = reduced ? 0.3 : (now * 0.02).truncatingRemainder(dividingBy: 1.4)
        let cx = w * CGFloat(1.2 - drift), cy = h * 0.3
        for i in 0..<14 {
            let x = cx + CGFloat(rand(i, 10) - 0.5) * w * 0.12
            let y = cy + CGFloat(rand(i, 11) - 0.5) * h * 0.14 + CGFloat(sin(now * 2 + Double(i))) * 1.5
            school.addEllipse(in: CGRect(x: x - 3, y: y - 1.1, width: 6, height: 2.2))
            school.move(to: CGPoint(x: x + 3, y: y))
            school.addLine(to: CGPoint(x: x + 5, y: y - 1.5))
            school.addLine(to: CGPoint(x: x + 5, y: y + 1.5))
            school.closeSubpath()
        }
        ctx.fill(school, with: .color(Color(hex: 0x0A3A62).opacity(0.75)))
        // Luvdisc, pink hearts with a tail.
        for i in 0..<3 {
            let speed = 0.025 + 0.01 * Double(i)
            let span = 1.3
            let u = reduced ? 0.3 + 0.3 * Double(i) : (now * speed + Double(i) * 0.43).truncatingRemainder(dividingBy: span)
            let rightward = i % 2 == 0
            let x = rightward ? w * CGFloat(u - 0.15) : w * CGFloat(1.15 - u)
            let y = h * (0.2 + 0.16 * CGFloat(i)) + CGFloat(sin(now * 1.5 + Double(i))) * h * 0.02
            let s = h * 0.034
            var fish = ctx
            fish.translateBy(x: x, y: y)
            fish.rotate(by: .degrees(rightward ? -90 : 90))
            fish.fill(seaHeart(.zero, s), with: .color(Color(hex: 0xF27FA8)))
            var tail = Path()
            tail.move(to: CGPoint(x: 0, y: s * 0.9))
            tail.addLine(to: CGPoint(x: -s * 0.4, y: s * 1.5))
            tail.addLine(to: CGPoint(x: s * 0.4, y: s * 1.5))
            tail.closeSubpath()
            fish.fill(tail, with: .color(Color(hex: 0xD85E8C)))
            fish.fill(Path(ellipseIn: CGRect(x: -s * 0.15, y: -s * 0.55, width: s * 0.3, height: s * 0.3)), with: .color(Color(hex: 0x3A1020)))
        }
    }

    /// Pale sand with light dancing on it.
    func seabed() {
        var sand = Path()
        sand.move(to: CGPoint(x: 0, y: layout.seabed))
        for s in 1...12 {
            sand.addLine(to: CGPoint(x: w * CGFloat(s) / 12, y: layout.seabed + h * 0.012 * CGFloat(sin(Double(s) * 2.1))))
        }
        sand.addLine(to: CGPoint(x: w, y: h + 2))
        sand.addLine(to: CGPoint(x: 0, y: h + 2))
        sand.closeSubpath()
        ctx.fill(sand, with: .linearGradient(Gradient(colors: [Color(hex: 0x6AA2B0), Color(hex: 0x2E5A6C)]),
                                             startPoint: CGPoint(x: 0, y: layout.seabed), endPoint: CGPoint(x: 0, y: h)))
        // Caustics: the surface's light rippling over the sand.
        var light = Path()
        for i in 0..<22 {
            let x = w * CGFloat(rand(i, 12)), y = layout.seabed + (h - layout.seabed) * CGFloat(rand(i, 13))
            let wobble = CGFloat(sin(now * 1.8 + Double(i) * 1.3)) * 3
            light.move(to: CGPoint(x: x - 7, y: y))
            light.addQuadCurve(to: CGPoint(x: x + 7, y: y), control: CGPoint(x: x + wobble, y: y - 3))
        }
        ctx.stroke(light, with: .color(Color(hex: 0xCFF6FF).opacity(0.4)), lineWidth: 1)
        // Shells and pebbles.
        for i in 0..<8 {
            let x = w * CGFloat(rand(i, 14)), y = layout.seabed + (h - layout.seabed) * CGFloat(0.3 + 0.6 * rand(i, 15))
            if abs(x - w * 0.5) < w * 0.2 { continue }
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3, y: y - 1.5, width: 6, height: 3.5)),
                     with: .color(Color(hex: rand(i, 16) > 0.5 ? 0xF2C6D0 : 0xE8DCC0).opacity(0.85)))
        }
    }

    /// Kelp swaying in the current.
    func kelp() {
        let roots: [(CGFloat, CGFloat)] = [(0.03, 0.72), (0.1, 0.55), (0.19, 0.62), (0.81, 0.6), (0.9, 0.7), (0.97, 0.5)]
        for (i, root) in roots.enumerated() {
            let foot = CGPoint(x: w * root.0, y: h + 2)
            let tall = h * root.1
            var stalk = Path()
            stalk.move(to: foot)
            var leaves = Path()
            let segments = 8
            for s in 1...segments {
                let u = CGFloat(s) / CGFloat(segments)
                let sway = CGFloat(sin(now * 0.9 + Double(i) * 1.3 + Double(u) * 2)) * h * 0.05 * u
                let p = CGPoint(x: foot.x + sway, y: foot.y - tall * u)
                stalk.addLine(to: p)
                let side: CGFloat = s % 2 == 0 ? 1 : -1
                let leaf = h * 0.045 * (1 - u * 0.4)
                leaves.addEllipse(in: CGRect(x: p.x + side * leaf * 0.2 - leaf * 0.5 + side * leaf * 0.5, y: p.y - leaf * 0.3,
                                             width: leaf, height: leaf * 0.55))
            }
            let color = Color(hex: i % 2 == 0 ? 0x2A7A5A : 0x3A8A52)
            ctx.stroke(stalk, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            ctx.fill(leaves, with: .color(color))
        }
    }

    /// Samiya: pale stone and shells, a scalloped dome and two spiral towers.
    func temple() {
        let foot = layout.temple, H = layout.templeHeight, cx = foot.x
        let stone = Gradient(colors: [Color(hex: 0xD6ECF2), Color(hex: 0x86AFC2)])
        // Three wide steps.
        for k in 0..<3 {
            let width = H * (1.9 - 0.2 * CGFloat(k)), top = foot.y - H * 0.05 * CGFloat(k + 1)
            let step = CGRect(x: cx - width / 2, y: top, width: width, height: H * 0.05)
            ctx.fill(Path(step), with: .linearGradient(stone, startPoint: CGPoint(x: 0, y: step.minY), endPoint: CGPoint(x: 0, y: step.maxY)))
            ctx.stroke(Path(step), with: .color(ink.opacity(0.6)), lineWidth: 0.8)
        }
        let floor = foot.y - H * 0.15
        // The spiral towers.
        for side in [-1.0, 1.0] {
            let tx = cx + CGFloat(side) * H * 0.78, width = H * 0.2
            let body = CGRect(x: tx - width / 2, y: floor - H * 0.55, width: width, height: H * 0.55)
            ctx.fill(Path(body), with: .linearGradient(stone, startPoint: CGPoint(x: body.minX, y: 0), endPoint: CGPoint(x: body.maxX, y: 0)))
            ctx.stroke(Path(body), with: .color(ink.opacity(0.7)), lineWidth: 1)
            // A round window.
            ctx.fill(Path(ellipseIn: CGRect(x: tx - width * 0.2, y: body.minY + H * 0.12, width: width * 0.4, height: width * 0.4)),
                     with: .color(Color(hex: 0x0E3050)))
            // The spire: a spiral shell.
            let spireBase = body.minY, spireTop = spireBase - H * 0.3
            var spire = Path()
            spire.move(to: CGPoint(x: tx - width * 0.62, y: spireBase))
            spire.addQuadCurve(to: CGPoint(x: tx, y: spireTop), control: CGPoint(x: tx - width * 0.4, y: spireBase - H * 0.18))
            spire.addQuadCurve(to: CGPoint(x: tx + width * 0.62, y: spireBase), control: CGPoint(x: tx + width * 0.4, y: spireBase - H * 0.18))
            spire.closeSubpath()
            ctx.fill(spire, with: .linearGradient(Gradient(colors: [Color(hex: 0xF2E2D8), Color(hex: 0xC2A6A0)]),
                                                  startPoint: CGPoint(x: tx - width, y: 0), endPoint: CGPoint(x: tx + width, y: 0)))
            ctx.stroke(spire, with: .color(ink.opacity(0.7)), lineWidth: 1)
            var swirl = Path()
            for k in 1...3 {
                let y = spireBase - H * 0.3 * CGFloat(k) / 4
                let half = width * 0.62 * (1 - CGFloat(k) / 4)
                swirl.move(to: CGPoint(x: tx - half, y: y + H * 0.02))
                swirl.addLine(to: CGPoint(x: tx + half, y: y - H * 0.02))
            }
            ctx.stroke(swirl, with: .color(Color(hex: 0x9A7E78)), lineWidth: 1)
        }
        // The hall: columns and arches.
        let hall = CGRect(x: cx - H * 0.66, y: floor - H * 0.36, width: H * 1.32, height: H * 0.36)
        ctx.fill(Path(hall), with: .linearGradient(stone, startPoint: CGPoint(x: 0, y: hall.minY), endPoint: CGPoint(x: 0, y: hall.maxY)))
        ctx.stroke(Path(hall), with: .color(ink.opacity(0.8)), lineWidth: 1)
        let arches = 6
        for k in 0..<arches where k != 2 && k != 3 {
            let ax = hall.minX + hall.width * (CGFloat(k) + 0.5) / CGFloat(arches)
            let aw = hall.width / CGFloat(arches) * 0.5
            var arch = Path()
            arch.move(to: CGPoint(x: ax - aw / 2, y: hall.maxY))
            arch.addLine(to: CGPoint(x: ax - aw / 2, y: hall.minY + H * 0.16))
            arch.addQuadCurve(to: CGPoint(x: ax + aw / 2, y: hall.minY + H * 0.16), control: CGPoint(x: ax, y: hall.minY + H * 0.06))
            arch.addLine(to: CGPoint(x: ax + aw / 2, y: hall.maxY))
            arch.closeSubpath()
            ctx.fill(arch, with: .color(Color(hex: 0x0E3050)))
        }
        // The gate, glowing more with every lamp.
        let gw = H * 0.3
        var gate = Path()
        gate.move(to: CGPoint(x: cx - gw / 2, y: hall.maxY))
        gate.addLine(to: CGPoint(x: cx - gw / 2, y: hall.minY + H * 0.12))
        gate.addQuadCurve(to: CGPoint(x: cx + gw / 2, y: hall.minY + H * 0.12), control: CGPoint(x: cx, y: hall.minY - H * 0.02))
        gate.addLine(to: CGPoint(x: cx + gw / 2, y: hall.maxY))
        gate.closeSubpath()
        ctx.fill(gate, with: .color(Color(hex: 0x0A2440)))
        let glow = min(1, progress + (t > 0 ? 0.4 : 0))
        ctx.fill(gate, with: .linearGradient(Gradient(colors: [Color(hex: 0x9FF0FF).opacity(0.75 * glow), Color(hex: 0x4FC3F7).opacity(0.2 * glow)]),
                                             startPoint: CGPoint(x: cx, y: hall.maxY), endPoint: CGPoint(x: cx, y: hall.minY)))
        ctx.stroke(gate, with: .color(ink), lineWidth: 1)
        // A frieze of little shells along the top.
        var frieze = Path()
        let count = 11
        for k in 0..<count {
            let x = hall.minX + hall.width * (CGFloat(k) + 0.5) / CGFloat(count)
            frieze.addEllipse(in: CGRect(x: x - H * 0.04, y: hall.minY - H * 0.03, width: H * 0.08, height: H * 0.06))
        }
        ctx.fill(frieze, with: .color(Color(hex: 0xF2DCD2)))
        ctx.stroke(frieze, with: .color(ink.opacity(0.6)), lineWidth: 0.7)
        // The scalloped dome.
        let domeBase = hall.minY - H * 0.02, domeR = H * 0.42, domeH = H * 0.4
        var dome = Path()
        dome.move(to: CGPoint(x: cx - domeR, y: domeBase))
        dome.addCurve(to: CGPoint(x: cx, y: domeBase - domeH), control1: CGPoint(x: cx - domeR, y: domeBase - domeH * 0.7),
                      control2: CGPoint(x: cx - domeR * 0.5, y: domeBase - domeH))
        dome.addCurve(to: CGPoint(x: cx + domeR, y: domeBase), control1: CGPoint(x: cx + domeR * 0.5, y: domeBase - domeH),
                      control2: CGPoint(x: cx + domeR, y: domeBase - domeH * 0.7))
        dome.closeSubpath()
        ctx.fill(dome, with: .linearGradient(Gradient(colors: [Color(hex: 0xF4E6DE), Color(hex: 0xB8A0A8)]),
                                             startPoint: CGPoint(x: cx - domeR, y: domeBase - domeH), endPoint: CGPoint(x: cx + domeR, y: domeBase)))
        var ribs = Path()
        for k in 1..<8 {
            let u = CGFloat(k) / 8
            ribs.move(to: CGPoint(x: cx, y: domeBase - domeH * 0.95))
            ribs.addQuadCurve(to: CGPoint(x: cx - domeR + 2 * domeR * u, y: domeBase),
                              control: CGPoint(x: cx + (u - 0.5) * domeR * 2.2, y: domeBase - domeH * 0.5))
        }
        ctx.stroke(ribs, with: .color(Color(hex: 0x9A8088).opacity(0.8)), lineWidth: 0.8)
        ctx.stroke(dome, with: .color(ink), lineWidth: 1)
    }

    /// A lamp for every bubble, lit one by one.
    func lamps() {
        var dark = Path(), glows = Path(), cores = Path()
        let r = max(2.2, h * 0.018)
        for i in 0..<lampCount {
            let p = layout.lamp(i, of: lampCount)
            if i < lit || t >= 0 {
                glows.addEllipse(in: CGRect(x: p.x - r * 3, y: p.y - r * 3, width: r * 6, height: r * 6))
                cores.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            } else {
                dark.addEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
        }
        ctx.fill(dark, with: .color(Color(hex: 0x2A4A60)))
        ctx.stroke(dark, with: .color(ink), lineWidth: 0.7)
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        soft.fill(glows, with: .color(Color(hex: 0x9FF0FF).opacity(0.7 + 0.2 * sin(now * 3))))
        ctx.fill(cores, with: .color(Color(hex: 0xF0FDFF)))
    }

    /// The Sea Crown on top of the dome: it shines brighter with every lamp, and
    /// blazes at the awakening.
    func crown() {
        let c = layout.crown, H = layout.templeHeight
        let awake = t >= 0 ? SceneNoise.progress(t, 0, T.beamEnd) : 0
        let fade = 1 - 0.5 * SceneNoise.progress(t, T.riseEnd, T.end)
        let shine = (0.25 + 0.45 * progress + 0.6 * awake) * fade
        let R = H * (0.3 + 0.35 * CGFloat(awake))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: R * 2, height: R * 2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xE6FBFF).opacity(min(0.9, shine)), Color(hex: 0x4FC3F7).opacity(0.25 * shine), .clear]),
                                       center: c, startRadius: 0, endRadius: R))
        if awake > 0, !hatched || t < T.riseEnd {
            // Rays turning around it.
            var rays = Path()
            for k in 0..<10 {
                let a = Double(k) / 10 * 2 * .pi + now * 0.6
                let inner = H * 0.08, outer = H * (0.3 + 0.25 * CGFloat(awake))
                rays.move(to: CGPoint(x: c.x + CGFloat(cos(a)) * inner, y: c.y + CGFloat(sin(a)) * inner))
                rays.addLine(to: CGPoint(x: c.x + CGFloat(cos(a + 0.06)) * outer, y: c.y + CGFloat(sin(a + 0.06)) * outer))
            }
            ctx.stroke(rays, with: .color(Color(hex: 0xE6FBFF).opacity(0.5 * awake * fade)), lineWidth: 1.5)
        }
        // The crown: a gold band with three points, and a sea-blue jewel.
        let bw = H * 0.17, bh = H * 0.05
        var points = Path()
        points.move(to: CGPoint(x: c.x - bw / 2, y: c.y))
        points.addLine(to: CGPoint(x: c.x - bw * 0.42, y: c.y - bh * 1.6))
        points.addLine(to: CGPoint(x: c.x - bw * 0.2, y: c.y - bh * 0.5))
        points.addLine(to: CGPoint(x: c.x, y: c.y - bh * 2.1))
        points.addLine(to: CGPoint(x: c.x + bw * 0.2, y: c.y - bh * 0.5))
        points.addLine(to: CGPoint(x: c.x + bw * 0.42, y: c.y - bh * 1.6))
        points.addLine(to: CGPoint(x: c.x + bw / 2, y: c.y))
        points.addLine(to: CGPoint(x: c.x + bw / 2, y: c.y + bh))
        points.addLine(to: CGPoint(x: c.x - bw / 2, y: c.y + bh))
        points.closeSubpath()
        ctx.fill(points, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE89A), Color(hex: 0xC99A2E)]),
                                               startPoint: CGPoint(x: c.x, y: c.y - bh * 2), endPoint: CGPoint(x: c.x, y: c.y + bh)))
        ctx.stroke(points, with: .color(Color(hex: 0x5A3E10)), lineWidth: 0.8)
        let jewel = bh * 0.75
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - jewel, y: c.y - jewel * 0.6, width: jewel * 2, height: jewel * 1.6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xE6FBFF), Color(hex: 0x1E9AD8)]),
                                       center: CGPoint(x: c.x - jewel * 0.3, y: c.y - jewel * 0.2), startRadius: 0, endRadius: jewel * 1.4))
    }

    /// The Sea Crown's light pouring down on the egg.
    func beam() {
        guard t >= 0, t < T.hatch + 0.5 else { return }
        let on = SceneNoise.progress(t, 0, T.beamEnd) * (1 - SceneNoise.progress(t, T.hatch, T.hatch + 0.5))
        let top = layout.crown, egg = layout.egg, H = layout.templeHeight
        var beam = Path()
        beam.move(to: CGPoint(x: top.x - H * 0.04, y: top.y))
        beam.addLine(to: CGPoint(x: top.x + H * 0.04, y: top.y))
        beam.addLine(to: CGPoint(x: egg.x + H * 0.2, y: egg.y + layout.eggSize.height * 0.4))
        beam.addLine(to: CGPoint(x: egg.x - H * 0.2, y: egg.y + layout.eggSize.height * 0.4))
        beam.closeSubpath()
        var soft = ctx
        soft.addFilter(.blur(radius: 4))
        soft.fill(beam, with: .linearGradient(Gradient(colors: [Color(hex: 0xE6FBFF).opacity(0.7 * on), Color(hex: 0x9FF0FF).opacity(0.45 * on)]),
                                              startPoint: top, endPoint: egg))
        // Sparkles drifting down it.
        for i in 0..<8 {
            let u = (now * 0.5 + rand(i, 30)).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: top.x + (egg.x - top.x) * CGFloat(u) + CGFloat(rand(i, 31) - 0.5) * H * 0.2 * CGFloat(u),
                            y: top.y + (egg.y - top.y) * CGFloat(u))
            var s = ctx
            s.translateBy(x: p.x, y: p.y)
            s.fill(SceneNoise.sparkle(2.5 + 1.5 * CGFloat(rand(i, 32))), with: .color(.white.opacity(0.9 * on)))
        }
    }

    /// The Manaphy Egg on its shell: blue and see-through, with a red heart inside
    /// and a ring of yellow dots. It wobbles as the lamps light, and cracks at the
    /// awakening.
    func egg() {
        let c = layout.egg, size = layout.eggSize
        // The open shell it rests on.
        let shellW = size.width * 2.1, shellTop = c.y + size.height * 0.32
        var shell = Path()
        shell.move(to: CGPoint(x: c.x - shellW / 2, y: shellTop))
        shell.addQuadCurve(to: CGPoint(x: c.x + shellW / 2, y: shellTop), control: CGPoint(x: c.x, y: shellTop + size.height * 0.15))
        shell.addQuadCurve(to: CGPoint(x: c.x, y: shellTop + size.height * 0.55), control: CGPoint(x: c.x + shellW * 0.4, y: shellTop + size.height * 0.5))
        shell.addQuadCurve(to: CGPoint(x: c.x - shellW / 2, y: shellTop), control: CGPoint(x: c.x - shellW * 0.4, y: shellTop + size.height * 0.5))
        shell.closeSubpath()
        ctx.fill(shell, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFD6E2), Color(hex: 0xD88AA6)]),
                                              startPoint: CGPoint(x: c.x, y: shellTop), endPoint: CGPoint(x: c.x, y: shellTop + size.height * 0.55)))
        ctx.stroke(shell, with: .color(Color(hex: 0x6A2A40)), lineWidth: 0.8)
        var ridges = Path()
        for k in 1..<6 {
            let u = CGFloat(k) / 6
            ridges.move(to: CGPoint(x: c.x, y: shellTop + size.height * 0.52))
            ridges.addLine(to: CGPoint(x: c.x - shellW / 2 + shellW * u, y: shellTop + size.height * 0.08 * sin(u * .pi)))
        }
        ctx.stroke(ridges, with: .color(Color(hex: 0xB06A86).opacity(0.7)), lineWidth: 0.6)

        let crack = t >= 0 ? SceneNoise.progress(t, T.beamEnd, T.hatch) : 0
        let glowing = 0.25 + 0.5 * progress + 0.5 * crack
        if !hatched {
            let aura = size.height * 1.4
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - aura, y: c.y - aura, width: aura * 2, height: aura * 2)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xBFF4FF).opacity(min(0.85, glowing)), .clear]),
                                           center: c, startRadius: 0, endRadius: aura))
        }
        let close = max(0, (progress - 0.55) / 0.45)
        let shake = reduced || hatched ? 0 : sin(now * 18) * (0.08 * close + 0.25 * crack)
        var egg = ctx
        egg.translateBy(x: c.x, y: c.y + size.height / 2)
        egg.rotate(by: .radians(shake))
        egg.translateBy(x: 0, y: -size.height / 2)
        let body = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        if hatched {
            // Only its broken bottom is left.
            var half = Path()
            half.move(to: CGPoint(x: body.minX + 0.5, y: body.midY + size.height * 0.05))
            for k in 1...6 {
                let x = body.minX + body.width * CGFloat(k) / 6
                half.addLine(to: CGPoint(x: x, y: body.midY + size.height * (k % 2 == 0 ? 0.05 : -0.08)))
            }
            half.addCurve(to: CGPoint(x: body.minX + 0.5, y: body.midY + size.height * 0.05),
                          control1: CGPoint(x: body.maxX + size.width * 0.05, y: body.maxY + size.height * 0.15),
                          control2: CGPoint(x: body.minX - size.width * 0.05, y: body.maxY + size.height * 0.15))
            half.closeSubpath()
            egg.fill(half, with: .linearGradient(Gradient(colors: [Color(hex: 0x9FE8FF), Color(hex: 0x2E8FD0)]),
                                                 startPoint: CGPoint(x: 0, y: body.midY), endPoint: CGPoint(x: 0, y: body.maxY)))
            egg.stroke(half, with: .color(ink), lineWidth: 0.8)
            return
        }
        let shape = Path(ellipseIn: body)
        egg.fill(shape, with: .radialGradient(Gradient(colors: [Color(hex: 0xD8FAFF), Color(hex: 0x6FCFF2), Color(hex: 0x2E8FD0)]),
                                              center: CGPoint(x: -size.width * 0.15, y: -size.height * 0.2), startRadius: 0, endRadius: size.height * 0.7))
        // The red core and its ring of yellow dots.
        let core = size.width * 0.24
        egg.fill(Path(ellipseIn: CGRect(x: -core, y: -core * 0.9, width: core * 2, height: core * 2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFF8A8A), Color(hex: 0xD8283C)]),
                                       center: CGPoint(x: -core * 0.3, y: -core * 0.3), startRadius: 0, endRadius: core * 1.3))
        var dots = Path()
        for k in 0..<6 {
            let a = Double(k) / 6 * 2 * .pi + .pi / 6
            let p = CGPoint(x: CGFloat(cos(a)) * size.width * 0.36, y: core * 0.1 + CGFloat(sin(a)) * size.height * 0.33)
            dots.addEllipse(in: CGRect(x: p.x - 1.3, y: p.y - 1.3, width: 2.6, height: 2.6))
        }
        egg.fill(dots, with: .color(Color(hex: 0xFFE04A)))
        egg.stroke(shape, with: .color(ink), lineWidth: 1)
        egg.fill(Path(ellipseIn: CGRect(x: -size.width * 0.3, y: -size.height * 0.38, width: size.width * 0.22, height: size.height * 0.16)),
                 with: .color(.white.opacity(0.8)))
        // Cracks spreading over it.
        if crack > 0 {
            var lines = Path()
            lines.move(to: CGPoint(x: body.minX + 1, y: -size.height * 0.05))
            for k in 1...6 {
                lines.addLine(to: CGPoint(x: body.minX + body.width * CGFloat(k) / 6, y: size.height * (k % 2 == 0 ? -0.05 : 0.08)))
            }
            lines.move(to: CGPoint(x: -size.width * 0.05, y: body.minY + 2))
            lines.addLine(to: CGPoint(x: size.width * 0.06, y: -size.height * 0.28))
            lines.addLine(to: CGPoint(x: -size.width * 0.04, y: -size.height * 0.12))
            egg.stroke(lines.trimmedPath(from: 0, to: crack), with: .color(.white), lineWidth: 1.4)
        }
    }

    /// The flash as it hatches, and the shell's pieces drifting away.
    func hatching() {
        guard hatched, t < T.hatch + 1.2 else { return }
        let c = layout.egg, size = layout.eggSize
        if t < T.hatch + 0.35 {
            let f = SceneNoise.progress(t, T.hatch, T.hatch + 0.35)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xE6FBFF).opacity(0.7 * (1 - f))))
        }
        let p = SceneNoise.progress(t, T.hatch, T.hatch + 1.2)
        for i in 0..<9 {
            let a = Double(i) / 9 * 2 * .pi - .pi / 2 + (rand(i, 40) - 0.5) * 0.5
            let d = h * (0.12 + 0.22 * CGFloat(rand(i, 41))) * CGFloat(1 - pow(1 - p, 2))
            var piece = ctx
            piece.translateBy(x: c.x + CGFloat(cos(a)) * d * 1.4, y: c.y - size.height * 0.2 + CGFloat(sin(a)) * d + h * 0.05 * CGFloat(p * p))
            piece.rotate(by: .radians(a + p * 4))
            let s = size.width * (0.18 + 0.1 * CGFloat(rand(i, 42)))
            var shard = Path()
            shard.move(to: CGPoint(x: -s, y: 0))
            shard.addLine(to: CGPoint(x: 0, y: -s * 0.7))
            shard.addLine(to: CGPoint(x: s * 0.8, y: s * 0.3))
            shard.closeSubpath()
            piece.fill(shard, with: .color(Color(hex: i % 3 == 0 ? 0xD8283C : 0x6FCFF2).opacity(1 - p)))
        }
    }

    /// Hearts bursting out as it hatches, then floating around Manaphy.
    func hearts() {
        guard hatched else { return }
        let burst = SceneNoise.progress(t, T.hatch, T.hatch + 1.5)
        if burst < 1 {
            let c = layout.egg
            for i in 0..<14 {
                let a = Double(i) / 14 * 2 * .pi + rand(i, 50)
                let d = h * (0.2 + 0.25 * CGFloat(rand(i, 51))) * CGFloat(1 - pow(1 - burst, 2))
                let p = CGPoint(x: c.x + CGFloat(cos(a)) * d * 1.8, y: c.y - h * 0.1 * CGFloat(burst) + CGFloat(sin(a)) * d)
                let s = h * (0.025 + 0.02 * CGFloat(rand(i, 52)))
                ctx.fill(seaHeart(p, s), with: .color(Color(hex: rand(i, 53) > 0.5 ? 0xFF8FB8 : 0xFFC2D8).opacity(1 - burst * burst)))
            }
        }
        // A few hearts keep floating up around it.
        guard t >= T.riseEnd - 0.3 else { return }
        let calm = SceneNoise.progress(t, T.riseEnd - 0.3, T.riseEnd + 0.3)
        let m = layout.manaphy
        for i in 0..<5 {
            let u = reduced ? rand(i, 54) : (now * 0.25 + rand(i, 54)).truncatingRemainder(dividingBy: 1)
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let p = CGPoint(x: m.x + side * h * (0.32 + 0.1 * CGFloat(rand(i, 55))) + CGFloat(sin(now * 2 + Double(i))) * 3,
                            y: m.y + h * 0.2 - h * 0.5 * CGFloat(u))
            ctx.fill(seaHeart(p, h * 0.028), with: .color(Color(hex: 0xFF8FB8).opacity(0.8 * calm * sin(u * .pi))))
        }
    }

    /// Coral and anemones in the near corners.
    func coral() {
        for (x, salt) in [(w * 0.05, 0), (w * 0.95, 1), (w * 0.24, 2), (w * 0.76, 3)] as [(CGFloat, Int)] {
            let foot = CGPoint(x: x, y: h + 2)
            let small = salt >= 2
            let tall = h * (small ? 0.12 : 0.2)
            // Branching coral.
            var branches = Path()
            for k in 0..<5 {
                let a = -Double.pi / 2 + (Double(k) - 2) * 0.32
                let tip = CGPoint(x: foot.x + CGFloat(cos(a)) * tall, y: foot.y + CGFloat(sin(a)) * tall)
                branches.move(to: foot)
                branches.addQuadCurve(to: tip, control: CGPoint(x: foot.x + (tip.x - foot.x) * 0.2, y: foot.y - tall * 0.5))
                let mid = CGPoint(x: foot.x + (tip.x - foot.x) * 0.6, y: foot.y + (tip.y - foot.y) * 0.6)
                branches.move(to: mid)
                branches.addLine(to: CGPoint(x: mid.x + CGFloat(k % 2 == 0 ? 1 : -1) * tall * 0.2, y: mid.y - tall * 0.22))
            }
            let color = Color(hex: [0xF27A6A, 0xF2A04A, 0xE86AA6, 0xF27A6A][salt])
            ctx.stroke(branches, with: .color(color), style: StrokeStyle(lineWidth: small ? 2 : 3, lineCap: .round))
            // A round coral beside it.
            let bx = foot.x + (salt % 2 == 0 ? 1 : -1) * tall * 0.55
            let br = tall * 0.32
            ctx.fill(Path(ellipseIn: CGRect(x: bx - br, y: h - br * 1.3, width: br * 2, height: br * 1.6)),
                     with: .color(Color(hex: [0xC8A0E8, 0xE8C86A, 0x8AD8C8, 0xC8A0E8][salt])))
            ctx.stroke(Path(ellipseIn: CGRect(x: bx - br * 0.6, y: h - br * 1.0, width: br * 1.2, height: br * 0.9)),
                       with: .color(.black.opacity(0.15)), lineWidth: 1)
        }
    }

    /// Little bubbles rising all the time.
    func rising() {
        var bubbles = Path()
        for i in 0..<26 {
            let speed = 0.05 + 0.05 * rand(i, 60)
            let u = reduced ? rand(i, 61) : (now * speed + rand(i, 61)).truncatingRemainder(dividingBy: 1)
            let x = w * CGFloat(rand(i, 62)) + CGFloat(sin(now * 2 + Double(i))) * 2
            let y = h * CGFloat(1.02 - 1.04 * u)
            let r = 1 + 2 * CGFloat(rand(i, 63))
            bubbles.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        }
        ctx.stroke(bubbles, with: .color(Color(hex: 0xE6FBFF).opacity(0.55)), lineWidth: 0.8)
    }
}
