//
//  BirthIslandScene.swift
//  PokeNotch
//
//  Birth Island during the meteor showers (MythicalEvents): a night sky full of
//  shooting stars and an aurora, the island in the sea, and on it the triangle from
//  FireRed and LeafGreen. Touch it and it hops somewhere else; after the last touch
//  it shines, a meteor falls on it, it shatters and Deoxys comes down from space.
//  Fight, and it's the wild battle (MythicalEventView).
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum BirthIslandTimeline {
    /// The triangle shines brighter and brighter, and the sky fills with meteors.
    static let meteorStart = 0.75
    /// The big meteor hits the triangle: a flash, and it shatters.
    static let impact = 1.6
    /// Deoxys comes down…
    static let descentStart = 1.85
    /// …and lands.
    static let landing = 2.8
    static let end = 3.2

    /// The white flash of the impact (0…1).
    static func flash(_ t: Double) -> Double {
        guard t >= impact else { return 0 }
        return 0.85 * max(0, 1 - (t - impact) / 0.6)
    }

    /// How far Deoxys still is from the ground (1 = out of sight above, 0 = landed).
    static func descent(_ t: Double) -> Double {
        let p = min(1, max(0, (t - descentStart) / (landing - descentStart)))
        return pow(1 - p, 2.2)
    }
}

/// Where things stand on the island, for a scene of `size`.
struct BirthIslandLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.5 }
    var islandWidth: CGFloat { min(size.width * 0.62, size.height * 2.6) }
    /// The island's top face: an ellipse seen from the side.
    var topCenter: CGPoint { CGPoint(x: size.width * 0.5, y: size.height * 0.64) }
    var topRadii: CGSize { CGSize(width: islandWidth * 0.36, height: size.height * 0.12) }
    /// The triangle's height.
    var triangle: CGFloat { max(20, size.height * 0.22) }

    /// The foot of the triangle at a spot of the ritual.
    func spot(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: topCenter.x + (s.x - 0.5) * topRadii.width * 2 * 0.8,
                y: topCenter.y - topRadii.height * 0.35 + s.y * topRadii.height * 1.05)
    }
}

/// The night, the island, the triangle and, after the awakening, Deoxys.
struct BirthIslandScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = BirthIslandLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = BirthIslandPainter(ctx: ctx, layout: layout, now: now, t: t, last: scene.last,
                                                  reduced: scene.reduced)
                    draw.night()
                    draw.island()
                }
                Canvas { ctx, _ in
                    BirthIslandPainter(ctx: ctx, layout: layout, now: now, t: t, last: scene.last,
                                       reduced: scene.reduced).awakening()
                }
                triangle(layout, now: now, t: t)
                deoxys(layout, t: t)
                Color.white.opacity(BirthIslandTimeline.flash(t))
                    .allowsHitTesting(false)
            }
        }
    }

    /// Touchable until the meteor hits it.
    @ViewBuilder private func triangle(_ layout: BirthIslandLayout, now: Double, t: Double) -> some View {
        if scene.phase != .appeared, t < BirthIslandTimeline.impact {
            let foot = layout.spot(scene.spot)
            let size = layout.triangle
            let glow = min(1, scene.progress + max(0, t) / BirthIslandTimeline.impact)
            let bob = sin(now * 2.4) * 1.5
            let shake = t > 0 && !scene.reduced ? sin(now * 60) * 1.2 * min(1, t) : 0
            let shine = t > 0 ? min(1, t / BirthIslandTimeline.impact) : 0
            RitualTouch(scene: scene, at: CGPoint(x: foot.x + shake, y: foot.y - size * 0.62 + bob),
                        size: CGSize(width: size * 1.6, height: size * 1.4), name: "Strange triangle") {
                TriangleStone(glow: glow, pulse: 0.5 + 0.5 * sin(now * (3 + glow * 6)), shine: shine)
            }
        }
    }

    /// Deoxys coming down from space and standing where the triangle was.
    @ViewBuilder private func deoxys(_ layout: BirthIslandLayout, t: Double) -> some View {
        if t >= BirthIslandTimeline.descentStart || scene.phase == .appeared {
            let fall = scene.phase == .appeared ? 0 : BirthIslandTimeline.descent(t)
            let foot = layout.spot(scene.last)
            let size = layout.size.height * 0.62
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFF8A3D).opacity(0.55), Color(hex: 0x3DE0FF).opacity(0.2), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.55))
                    .frame(width: size * 1.2, height: size * 1.1)
                    .offset(y: -size * 0.1)
                    .opacity(1 - fall * 0.5)
                SpriteImage(path: scene.spritePath, size: size, grounded: true)
            }
            .frame(width: size * 1.3, height: size * 1.2, alignment: .bottom)
            .position(x: foot.x, y: foot.y - size * 0.6 - fall * layout.size.height * 1.1)
            .opacity(min(1, (1 - fall) * 3))
            .allowsHitTesting(false)
        }
    }
}

/// The triangle: a stone of pale blue light, glowing more with every touch.
private struct TriangleStone: View {
    /// 0…1: how close it is to shining.
    let glow: Double
    /// 0…1, for its breathing light.
    let pulse: Double
    /// 0…1: it shines white before the meteor hits.
    var shine: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tri = CGRect(x: w * 0.19, y: h * 0.12, width: w * 0.62, height: h * 0.76)
            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.35))
                    .frame(width: tri.width * 0.9, height: h * 0.1)
                    .position(x: w / 2, y: tri.maxY)
                Triangle()
                    .fill(Color(hex: 0x9EE7FF))
                    .frame(width: tri.width * (1.25 + 0.7 * shine), height: tri.height * (1.2 + 0.7 * shine))
                    .position(x: w / 2, y: tri.midY)
                    .blur(radius: 6 + glow * 6 + shine * 6)
                    .opacity(min(1, 0.2 + 0.45 * glow + 0.15 * pulse + 0.4 * shine))
                Triangle()
                    .fill(LinearGradient(colors: [Color(hex: 0xB8C8FF), Color(hex: 0x5866C2)], startPoint: .top, endPoint: .bottom))
                    .overlay(Triangle().stroke(Color(hex: 0x1C2248), lineWidth: 2))
                    .frame(width: tri.width, height: tri.height)
                    .position(x: w / 2, y: tri.midY)
                Triangle()
                    .fill(Color.white.opacity(0.35 + 0.4 * glow * pulse))
                    .frame(width: tri.width * 0.42, height: tri.height * 0.42)
                    .position(x: w / 2, y: tri.minY + tri.height * 0.58)
                Triangle()
                    .fill(Color.white)
                    .frame(width: tri.width, height: tri.height)
                    .position(x: w / 2, y: tri.midY)
                    .opacity(shine * 0.85)
            }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Painting

/// Draws the night and the island on a Canvas.
private struct BirthIslandPainter {
    let ctx: GraphicsContext
    let layout: BirthIslandLayout
    /// Seconds, for the twinkling and the shooting stars (0 = still).
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Where Deoxys comes down.
    let last: RitualSpot
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }

    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }

    func night() {
        let sky = Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1))
        ctx.fill(sky, with: .linearGradient(Gradient(colors: [Color(hex: 0x070A24), Color(hex: 0x16205A), Color(hex: 0x2B3A7A)]),
                                            startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        aurora()
        stars()
        moon()
        shootingStars()
        sea()
    }

    private func aurora() {
        var layer = ctx
        layer.addFilter(.blur(radius: 2.5))
        for band in 0..<2 {
            let color = band == 0 ? Color(hex: 0x5CF2B5) : Color(hex: 0xC48BFF)
            let y0 = h * (0.06 + 0.1 * Double(band))
            let fall = h * (band == 0 ? 0.24 : 0.16)
            var x: CGFloat = w * (band == 0 ? 0.22 : 0.4)
            let stop = w * (band == 0 ? 0.98 : 0.85)
            while x < stop {
                let u = Double(x / w)
                let top = y0 + sin(u * 9 + now * 0.35 + Double(band) * 2) * h * 0.05
                let edge = min(1, min(u - (band == 0 ? 0.22 : 0.4), (band == 0 ? 0.98 : 0.85) - u) * 8)
                let flicker = 0.55 + 0.45 * sin(u * 37 + now * 1.1 + Double(band))
                let alpha = (band == 0 ? 0.42 : 0.26) * edge * flicker
                let rect = CGRect(x: x, y: top, width: 2.2, height: fall * (0.7 + 0.3 * sin(u * 13 + now * 0.5)))
                layer.fill(Path(rect), with: .linearGradient(Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                                                             startPoint: CGPoint(x: x, y: rect.minY),
                                                             endPoint: CGPoint(x: x, y: rect.maxY)))
                x += 3
            }
        }
    }

    private func stars() {
        for i in 0..<48 {
            let x = w * rand(i), y = layout.horizon * 0.95 * rand(i, 1)
            let twinkle = 0.45 + 0.55 * (0.5 + 0.5 * sin(now * (1.5 + rand(i, 2) * 2) + rand(i, 3) * 6))
            let s: CGFloat = rand(i, 4) > 0.8 ? 2 : 1
            ctx.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(twinkle)))
        }
    }

    private func moon() {
        let c = CGPoint(x: w * 0.12, y: h * 0.2), r = h * 0.06
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2.4, y: c.y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6D0).opacity(0.25), .clear]),
                                       center: c, startRadius: r, endRadius: r * 2.4))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF6D0)))
    }

    /// Shooting stars, more and more of them while the triangle shines.
    private func shootingStars() {
        guard !reduced else { return }
        let rush = t > 0 && t < BirthIslandTimeline.impact
        let period = rush ? 0.22 : 0.85
        let life = 0.7
        let first = Int((now - life) / period)
        for n in first...Int(now / period) {
            let age = now - Double(n) * period
            guard age >= 0, age < life else { continue }
            let p = age / life
            let start = CGPoint(x: w * (0.25 + 0.8 * rand(n, 7)), y: layout.horizon * (0.02 + 0.4 * rand(n, 8)))
            let length = h * (0.25 + 0.25 * rand(n, 9))
            let dir = CGVector(dx: -0.86, dy: 0.5)
            let head = CGPoint(x: start.x + dir.dx * length * 1.6 * p, y: start.y + dir.dy * length * 1.6 * p)
            let tail = CGPoint(x: head.x - dir.dx * length * min(1, p * 2.5), y: head.y - dir.dy * length * min(1, p * 2.5))
            let fade = sin(p * .pi)
            var streak = Path()
            streak.move(to: tail)
            streak.addLine(to: head)
            ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.9 * fade)]),
                                                     startPoint: tail, endPoint: head), lineWidth: 1.5)
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - 1.5, y: head.y - 1.5, width: 3, height: 3)),
                     with: .color(.white.opacity(fade)))
        }
    }

    private func sea() {
        let top = layout.horizon
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x1E2F66), Color(hex: 0x0B1434)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        // The moon on the water, and the waves catching the starlight.
        for i in 0..<16 {
            let y = top + (h - top) * CGFloat(i) / 16 + 2
            let wobble = sin(now * 1.3 + Double(i)) * 3
            let width = 6 + CGFloat(i) * 1.4
            ctx.fill(Path(CGRect(x: w * 0.12 - width / 2 + wobble, y: y, width: width, height: 1.5)),
                     with: .color(Color(hex: 0xFFF6D0).opacity(0.35 - Double(i) * 0.015)))
        }
        for i in 0..<22 {
            let x = w * rand(i, 20), y = top + (h - top) * (0.1 + 0.85 * rand(i, 21))
            let shimmer = 0.5 + 0.5 * sin(now * 1.7 + rand(i, 22) * 6)
            ctx.fill(Path(CGRect(x: x, y: y, width: 5 + 6 * rand(i, 23), height: 1)),
                     with: .color(Color(hex: 0x7FA3FF).opacity(0.25 * shimmer)))
        }
    }

    /// The island: an uneven grassy top on a cliff of layered rock, lit by the moon
    /// from the left, with far islets on the horizon and its reflection in the sea.
    func island() {
        let c = layout.topCenter, r = layout.topRadii, half = layout.islandWidth / 2
        let water = h * 0.97
        // Far islets on the horizon, for depth.
        for (x, s) in [(0.08, 0.05), (0.82, 0.075), (0.9, 0.045)] as [(CGFloat, CGFloat)] {
            var islet = Path()
            islet.move(to: CGPoint(x: w * x - h * s * 1.6, y: layout.horizon + 1))
            islet.addQuadCurve(to: CGPoint(x: w * x + h * s * 1.6, y: layout.horizon + 1),
                               control: CGPoint(x: w * x, y: layout.horizon - h * s * 1.4))
            ctx.fill(islet, with: .color(Color(hex: 0x141B44)))
        }
        // Its reflection, a dark shimmer under it.
        for i in 0..<10 {
            let y = water + CGFloat(i) * 2.5
            guard y < h else { break }
            let width = layout.islandWidth * (0.9 - 0.05 * CGFloat(i)) + CGFloat(sin(now * 1.5 + Double(i))) * 4
            ctx.fill(Path(CGRect(x: c.x - width / 2, y: y, width: width, height: 1.5)),
                     with: .color(Color(hex: 0x05081C).opacity(0.5 - 0.04 * Double(i))))
        }
        // The rim of the top: an uneven oval.
        func rim(_ a: Double) -> CGPoint {
            let k = 1 + 0.05 * sin(a * 3 + 1) + 0.035 * sin(a * 7 + 2) + 0.02 * sin(a * 13)
            return CGPoint(x: c.x + CGFloat(cos(a) * k) * r.width, y: c.y + CGFloat(sin(a) * k) * r.height)
        }
        let samples = 60
        let front = (0...samples / 2).map { rim(Double($0) / Double(samples) * 2 * .pi) }  // right → left, nearest edge
        // The cliff: from the front of the top down to the sea, wider at the bottom.
        func foot(_ dir: CGFloat) -> [CGPoint] {
            (1...6).map { k in
                let f = CGFloat(k) / 6
                let jag = k == 6 ? 0 : CGFloat(rand(k, dir > 0 ? 50 : 51) - 0.5) * half * 0.12
                return CGPoint(x: c.x + dir * (r.width + (half - r.width) * pow(f, 0.7)) + dir * jag,
                               y: c.y + (water - c.y) * f)
            }
        }
        var cliff = Path()
        cliff.move(to: front[0])
        for p in foot(1) { cliff.addLine(to: p) }
        for p in foot(-1).reversed() { cliff.addLine(to: p) }
        for p in front.reversed() { cliff.addLine(to: p) }
        cliff.closeSubpath()
        ctx.fill(cliff, with: .linearGradient(Gradient(colors: [Color(hex: 0x5E557E), Color(hex: 0x3A3358), Color(hex: 0x1C1834)]),
                                              startPoint: CGPoint(x: 0, y: c.y), endPoint: CGPoint(x: 0, y: water)))
        var rock = ctx
        rock.clip(to: cliff)
        // Layers of rock, each a little ledge catching the moonlight.
        for band in 0..<6 {
            let y0 = c.y + r.height * 0.6 + (water - c.y) * CGFloat(band) / 6.5
            var ledge = Path()
            ledge.move(to: CGPoint(x: c.x - half * 1.1, y: y0))
            for s in 0...24 {
                let x = c.x - half * 1.1 + half * 2.2 * CGFloat(s) / 24
                ledge.addLine(to: CGPoint(x: x, y: y0 + CGFloat(sin(Double(s) * 1.7 + Double(band) * 2.1)) * 2.2))
            }
            rock.stroke(ledge, with: .color(Color(hex: 0x9D94C8).opacity(0.35)), lineWidth: 1)
            ledge.addLine(to: CGPoint(x: c.x + half * 1.1, y: y0 + 5))
            ledge.addLine(to: CGPoint(x: c.x - half * 1.1, y: y0 + 5))
            ledge.closeSubpath()
            rock.fill(ledge, with: .color(Color(hex: 0x0E0A1E).opacity(0.22)))
        }
        // Moonlight from the left, shadow on the right.
        rock.fill(Path(CGRect(x: c.x - half * 1.1, y: c.y, width: half * 2.2, height: water - c.y)),
                  with: .linearGradient(Gradient(colors: [Color(hex: 0xC9C2EC).opacity(0.28), .clear, Color(hex: 0x05030E).opacity(0.45)]),
                                        startPoint: CGPoint(x: c.x - half, y: 0), endPoint: CGPoint(x: c.x + half, y: 0)))
        // Boulders at the foot, and cracks.
        for i in 0..<9 {
            let x = c.x + CGFloat(rand(i, 63) - 0.5) * half * 1.8
            let s = h * (0.03 + 0.03 * CGFloat(rand(i, 64)))
            let boulder = Path(ellipseIn: CGRect(x: x - s * 1.3, y: water - s * 1.4, width: s * 2.6, height: s * 1.7))
            rock.fill(boulder, with: .linearGradient(Gradient(colors: [Color(hex: 0x6B6290), Color(hex: 0x2A2444)]),
                                                     startPoint: CGPoint(x: x - s, y: water - s * 1.4), endPoint: CGPoint(x: x + s, y: water)))
        }
        for i in 0..<6 {
            let x0 = c.x + CGFloat(rand(i, 60) - 0.5) * r.width * 1.8
            var crack = Path()
            var p = CGPoint(x: x0, y: c.y + r.height * 0.8)
            crack.move(to: p)
            for k in 0..<3 {
                p = CGPoint(x: p.x + CGFloat(rand(i * 4 + k, 61) - 0.5) * 8 + (x0 - c.x) * 0.05,
                            y: p.y + (water - c.y) * (0.1 + 0.07 * CGFloat(rand(i * 4 + k, 62))))
                crack.addLine(to: p)
            }
            rock.stroke(crack, with: .color(Color(hex: 0x0E0A1E).opacity(0.5)), lineWidth: 1)
        }
        ctx.stroke(cliff, with: .color(Color(hex: 0x120E26).opacity(0.8)), lineWidth: 1.2)
        // Foam where it meets the sea.
        for i in 0..<10 {
            let x = c.x - half + layout.islandWidth * (CGFloat(i) + 0.5) / 10
            let lift = sin(now * 1.6 + Double(i)) * 1.5
            ctx.fill(Path(ellipseIn: CGRect(x: x - 9, y: water - 2 + lift, width: 18, height: 3)),
                     with: .color(.white.opacity(0.4)))
        }
        // The top: moonlit grass with bare rock showing through, and a rim of rock.
        var top = Path()
        for k in 0..<samples {
            let p = rim(Double(k) / Double(samples) * 2 * .pi)
            if k == 0 { top.move(to: p) } else { top.addLine(to: p) }
        }
        top.closeSubpath()
        let topRect = CGRect(x: c.x - r.width, y: c.y - r.height, width: r.width * 2, height: r.height * 2)
        ctx.fill(top, with: .linearGradient(Gradient(colors: [Color(hex: 0x6E9A86), Color(hex: 0x3F6A5E)]),
                                            startPoint: CGPoint(x: 0, y: topRect.minY), endPoint: CGPoint(x: 0, y: topRect.maxY)))
        var inner = ctx
        inner.clip(to: top)
        // Bare rock in the middle, where the triangle stands.
        inner.fill(Path(ellipseIn: topRect.insetBy(dx: r.width * 0.28, dy: r.height * 0.3)),
                   with: .radialGradient(Gradient(colors: [Color(hex: 0x9A93BC), Color(hex: 0x7C759E).opacity(0.6), .clear]),
                                         center: CGPoint(x: c.x, y: c.y), startRadius: 0, endRadius: r.width * 0.55))
        // Moonlight on the far half.
        inner.fill(Path(topRect), with: .linearGradient(Gradient(colors: [Color(hex: 0xD8F0E6).opacity(0.22), .clear]),
                                                        startPoint: CGPoint(x: topRect.minX, y: topRect.minY),
                                                        endPoint: CGPoint(x: topRect.midX, y: topRect.midY)))
        // Tufts of grass and a few stones.
        for i in 0..<34 {
            let a = Double.pi * 2 * rand(i, 70)
            let d = 0.55 + 0.42 * rand(i, 71)
            let p = CGPoint(x: c.x + CGFloat(cos(a) * d) * r.width, y: c.y + CGFloat(sin(a) * d) * r.height)
            var tuft = Path()
            for k in -1...1 {
                tuft.move(to: CGPoint(x: p.x + CGFloat(k) * 1.2, y: p.y))
                tuft.addLine(to: CGPoint(x: p.x + CGFloat(k) * 2.4, y: p.y - 3 - CGFloat(rand(i * 3 + k + 1, 72)) * 2))
            }
            inner.stroke(tuft, with: .color(Color(hex: rand(i, 73) < 0.5 ? 0x8FC4A4 : 0x2F5A4C)), lineWidth: 1)
        }
        for i in 0..<6 {
            let p = CGPoint(x: c.x + CGFloat(rand(i, 80) - 0.5) * r.width * 1.4,
                            y: c.y + CGFloat(rand(i, 81) - 0.3) * r.height * 1.1)
            let s = 2 + 2.5 * CGFloat(rand(i, 82))
            inner.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s * 0.55, width: s * 2, height: s * 1.1)),
                       with: .color(Color(hex: 0x8E87B0)))
            inner.fill(Path(ellipseIn: CGRect(x: p.x - s * 0.7, y: p.y - s * 0.5, width: s * 1.1, height: s * 0.5)),
                       with: .color(Color(hex: 0xC6C0E4)))
        }
        // The rim: rock catching the moon on the far edge, a darker lip in front.
        var far = Path()
        for k in samples / 2...samples {
            let p = rim(Double(k) / Double(samples) * 2 * .pi)
            if k == samples / 2 { far.move(to: p) } else { far.addLine(to: p) }
        }
        ctx.stroke(far, with: .color(Color(hex: 0xCFE8DC).opacity(0.7)), lineWidth: 1.2)
        var near = Path()
        near.move(to: front[0])
        for p in front.dropFirst() { near.addLine(to: p) }
        ctx.stroke(near, with: .color(Color(hex: 0x8D86B4)), lineWidth: 2)
        ctx.stroke(near, with: .color(Color(hex: 0x1C1834)), style: StrokeStyle(lineWidth: 0.8, dash: [6, 3]))
    }

    /// The big meteor, the impact and the triangle's shards.
    func awakening() {
        guard t > 0 else { return }
        let foot = layout.spot(last)
        let target = CGPoint(x: foot.x, y: foot.y - layout.triangle * 0.6)
        if !reduced, t >= BirthIslandTimeline.meteorStart, t < BirthIslandTimeline.impact {
            let p = (t - BirthIslandTimeline.meteorStart) / (BirthIslandTimeline.impact - BirthIslandTimeline.meteorStart)
            let from = CGPoint(x: w * 0.92, y: -h * 0.08)
            let e = pow(p, 1.6)
            let head = CGPoint(x: from.x + (target.x - from.x) * e, y: from.y + (target.y - from.y) * e)
            let tail = CGPoint(x: head.x + (from.x - target.x) * 0.45, y: head.y + (from.y - target.y) * 0.45)
            var streak = Path()
            streak.move(to: tail)
            streak.addLine(to: head)
            ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFF6A2B).opacity(0.8), Color(hex: 0xFFE9A8)]),
                                                     startPoint: tail, endPoint: head), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            let r: CGFloat = 8 + 4 * p
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - r * 2.5, y: head.y - r * 2.5, width: r * 5, height: r * 5)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB45A).opacity(0.7), .clear]),
                                           center: head, startRadius: r * 0.5, endRadius: r * 2.5))
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(.white))
        }
        if !reduced, t < BirthIslandTimeline.impact {
            let strength = min(1, t / BirthIslandTimeline.impact)
            for i in 0..<10 {
                let a = Double(i) / 10 * 2 * .pi + now * 0.8
                let len = layout.triangle * (1.2 + 1.4 * strength) * (0.7 + 0.3 * rand(i, 90))
                var ray = Path()
                ray.move(to: target)
                ray.addLine(to: CGPoint(x: target.x + cos(a) * len, y: target.y + sin(a) * len * 0.8))
                ctx.stroke(ray, with: .linearGradient(Gradient(colors: [Color(hex: 0xDFF6FF).opacity(0.7 * strength), .clear]),
                                                      startPoint: target,
                                                      endPoint: CGPoint(x: target.x + cos(a) * len, y: target.y + sin(a) * len * 0.8)),
                           lineWidth: 2)
            }
        }
        guard t >= BirthIslandTimeline.impact else { return }
        let since = t - BirthIslandTimeline.impact
        // A ring of light across the island.
        if since < 0.9 {
            let ring = layout.topRadii.width * (0.3 + 1.6 * since)
            let rect = CGRect(x: foot.x - ring, y: foot.y - ring * 0.25, width: ring * 2, height: ring * 0.5)
            ctx.stroke(Path(ellipseIn: rect), with: .color(Color(hex: 0x9EE7FF).opacity(0.9 * (1 - since / 0.9))), lineWidth: 3)
        }
        // The shards fly off and fade.
        if since < 0.9, !reduced {
            for i in 0..<9 {
                let a = Double(i) / 9 * 2 * .pi + rand(i, 40)
                let d = (20 + 50 * rand(i, 41)) * since / 0.9
                let p = CGPoint(x: target.x + cos(a) * d, y: target.y + sin(a) * d * 0.7 + 30 * since * since)
                let s = 3 + 4 * rand(i, 42)
                var shard = Path()
                shard.move(to: CGPoint(x: 0, y: -s))
                shard.addLine(to: CGPoint(x: s, y: s))
                shard.addLine(to: CGPoint(x: -s, y: s))
                shard.closeSubpath()
                var piece = ctx
                piece.translateBy(x: p.x, y: p.y)
                piece.rotate(by: .radians(a + since * 8))
                piece.fill(shard, with: .color(Color(hex: 0xB8C8FF).opacity(1 - since / 0.9)))
            }
        }
        // Light rains down where Deoxys is coming.
        if t < BirthIslandTimeline.landing + 0.3 {
            let fade = min(1, (BirthIslandTimeline.landing + 0.3 - t) / 0.5)
            var glow = ctx
            glow.addFilter(.blur(radius: 6))
            let beam = CGRect(x: foot.x - 16, y: 0, width: 32, height: foot.y)
            glow.fill(Path(beam), with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFFB45A).opacity(0.4 * fade), .clear]),
                                                        startPoint: CGPoint(x: beam.minX, y: 0), endPoint: CGPoint(x: beam.maxX, y: 0)))
        }
    }
}
