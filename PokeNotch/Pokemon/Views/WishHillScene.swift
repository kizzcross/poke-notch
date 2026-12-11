//
//  WishHillScene.swift
//  PokeNotch
//
//  Wish Hill on a night of the Star Festival (MythicalEvents.wishHill): the Milky Way
//  over a dark hill, with Vega and Altair on either side of it, bamboo at the edges,
//  and a crystal sleeping on the hilltop. A wishing star twinkles in the sky; touch it
//  and your wish is tied to the bamboo as a paper strip, as at Tanabata. After the
//  seventh wish the Millennium Comet crosses the sky, its light falls on the crystal,
//  the crystal opens, and Jirachi wakes up.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum WishHillTimeline {
    /// The Millennium Comet crosses the sky…
    static let cometEnd = 2.2
    /// …and its light falls on the crystal…
    static let beamStart = 0.8
    static let beamEnd = 2.2
    /// …which opens.
    static let open = 2.0
    /// Jirachi rises out of it.
    static let riseEnd = 2.9
    static let end = 3.4
}

/// Where things stand on the hill, for a scene of `size`.
struct WishHillLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.72 }
    /// The crystal's foot, on top of the hill.
    var hillTop: CGPoint { CGPoint(x: size.width * 0.5, y: size.height * 0.64) }
    /// The crystal's height.
    var crystal: CGFloat { max(18, size.height * 0.24) }
    /// The wishing star's size.
    var starSize: CGFloat { max(18, size.height * 0.2) }

    /// The wishing star at a spot.
    func star(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: size.width * (0.14 + 0.72 * s.x), y: size.height * (0.12 + 0.42 * s.y))
    }

    /// Where the wishes hang on the bamboo, in the order they're made.
    func strip(_ i: Int) -> CGPoint {
        let spots: [(CGFloat, CGFloat)] = [(0.115, 0.34), (0.885, 0.3), (0.165, 0.56), (0.835, 0.52),
                                           (0.075, 0.2), (0.925, 0.66), (0.13, 0.74)]
        let s = spots[i % spots.count]
        return CGPoint(x: size.width * s.0, y: size.height * s.1)
    }
}

struct WishHillScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = WishHillLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = WishHillPainter(ctx: ctx, layout: layout, now: now, t: t,
                                               wishes: scene.phase.touches(scene.ritual), progress: scene.progress,
                                               reduced: scene.reduced)
                    draw.night()
                    draw.comet()
                    draw.hill()
                    draw.bamboo()
                    draw.crystal()
                }
                star(layout, now: now)
                jirachi(layout, now: now, t: t)
                Canvas { ctx, _ in
                    WishHillPainter(ctx: ctx, layout: layout, now: now, t: t, wishes: scene.phase.touches(scene.ritual),
                                    progress: scene.progress, reduced: scene.reduced).opening()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// The wishing star in the sky.
    @ViewBuilder private func star(_ layout: WishHillLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.starSize
            RitualTouch(scene: scene, at: layout.star(scene.spot), size: CGSize(width: size * 1.5, height: size * 1.5),
                        name: "Wishing star") {
                WishingStar(now: now)
            }
        }
    }

    /// Jirachi rising out of the crystal and floating over the hill.
    @ViewBuilder private func jirachi(_ layout: WishHillLayout, now: Double, t: Double) -> some View {
        if t >= WishHillTimeline.open || scene.phase == .appeared {
            let size = layout.size.height * 0.66
            let rise = SceneNoise.progress(t, WishHillTimeline.open, WishHillTimeline.riseEnd)
            let eased = 1 - pow(1 - rise, 2)
            let from = layout.hillTop.y - layout.crystal * 0.5
            let to = layout.hillTop.y - layout.size.height * 0.3
            let bob = sin(now * 1.8) * 2.5 * rise
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFE27A).opacity(0.55), Color(hex: 0xFFE27A).opacity(0.12), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.1, height: size * 1.1)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(0.5 + 0.5 * eased)
            }
            .frame(width: size, height: size)
            .position(x: layout.hillTop.x, y: from + (to - from) * eased + bob)
            .opacity(SceneNoise.progress(t, WishHillTimeline.open, WishHillTimeline.open + 0.3))
            .allowsHitTesting(false)
        }
    }
}

/// A star to wish on: a golden sparkle that turns slowly and breathes.
private struct WishingStar: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.36
            let breath = 0.85 + 0.15 * sin(now * 4)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.3, y: c.y - r * 1.3, width: r * 2.6, height: r * 2.6)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE9A0).opacity(0.7), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 1.3))
            var star = ctx
            star.translateBy(x: c.x, y: c.y)
            star.rotate(by: .radians(now * 0.6))
            star.fill(SceneNoise.sparkle(r * breath, thin: 0.22), with: .color(Color(hex: 0xFFF3C0)))
            star.rotate(by: .degrees(45))
            star.fill(SceneNoise.sparkle(r * 0.55 * breath, thin: 0.25), with: .color(.white.opacity(0.9)))
        }
    }
}

/// Draws the night, the Milky Way, the comet, the hill, the bamboo and the crystal.
private struct WishHillPainter {
    let ctx: GraphicsContext
    let layout: WishHillLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// Wishes tied to the bamboo so far.
    let wishes: Int
    /// 0…1: how close the crystal is to waking.
    let progress: Double
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }

    /// The Milky Way runs from the bottom left to the top right.
    private func milkyWay(_ u: CGFloat) -> CGPoint { CGPoint(x: w * u, y: h * (0.78 - 0.8 * u)) }

    func night() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x060A22), Color(hex: 0x131A48), Color(hex: 0x2E2A68)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        // The Milky Way: a soft band, thick with stars.
        var band = ctx
        band.addFilter(.blur(radius: h * 0.06))
        var line = Path()
        line.move(to: milkyWay(-0.05))
        line.addLine(to: milkyWay(1.05))
        band.stroke(line, with: .color(Color(hex: 0xB9B4F0).opacity(0.22)), lineWidth: h * 0.22)
        band.stroke(line, with: .color(Color(hex: 0xFFF0E0).opacity(0.12)), lineWidth: h * 0.08)
        for i in 0..<150 {
            let u = CGFloat(rand(i, 1))
            let along = milkyWay(u)
            let off = CGFloat(rand(i, 2) + rand(i, 3) - 1) * h * 0.16
            let twinkle = 0.35 + 0.5 * (0.5 + 0.5 * sin(now * (1.5 + rand(i, 4) * 2) + rand(i, 5) * 6))
            ctx.fill(Path(CGRect(x: along.x + off * 0.6, y: along.y + off, width: 1, height: 1)),
                     with: .color(.white.opacity(twinkle)))
        }
        for i in 0..<40 {
            let x = w * rand(i, 6), y = layout.horizon * rand(i, 7)
            let twinkle = 0.3 + 0.6 * (0.5 + 0.5 * sin(now * 2 + rand(i, 8) * 6))
            let s: CGFloat = rand(i, 9) > 0.85 ? 2 : 1
            ctx.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(twinkle)))
        }
        // Vega and Altair, on either side of the river of stars.
        for (p, color) in [(CGPoint(x: w * 0.64, y: h * 0.12), Color(hex: 0xDDEBFF)), (CGPoint(x: w * 0.33, y: h * 0.44), Color(hex: 0xFFF4DC))] {
            let glint = 0.8 + 0.2 * sin(now * 3 + Double(p.x))
            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 7, y: p.y - 7, width: 14, height: 14)),
                     with: .radialGradient(Gradient(colors: [color.opacity(0.6), .clear]), center: p, startRadius: 0, endRadius: 7))
            var star = ctx
            star.translateBy(x: p.x, y: p.y)
            star.fill(SceneNoise.sparkle(5 * glint, thin: 0.15), with: .color(color))
        }
    }

    /// The Millennium Comet crossing the sky.
    func comet() {
        guard t > 0, t < WishHillTimeline.cometEnd, !reduced else { return }
        let p = SceneNoise.progress(t, 0, WishHillTimeline.cometEnd)
        let head = CGPoint(x: -w * 0.1 + w * 1.2 * p, y: h * (0.08 + 0.1 * sin(p * .pi)))
        let tail = CGPoint(x: head.x - w * 0.4, y: head.y - h * 0.06)
        var glow = ctx
        glow.addFilter(.blur(radius: 4))
        var streak = Path()
        streak.move(to: tail)
        streak.addLine(to: head)
        glow.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0x9FD8FF).opacity(0.6), Color(hex: 0xFFF0C0)]),
                                                  startPoint: tail, endPoint: head), style: StrokeStyle(lineWidth: 12, lineCap: .round))
        ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.9)]), startPoint: tail, endPoint: head),
                   style: StrokeStyle(lineWidth: 3, lineCap: .round))
        let r: CGFloat = 7
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r * 3, y: head.y - r * 3, width: r * 6, height: r * 6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF0C0).opacity(0.8), .clear]),
                                       center: head, startRadius: r * 0.5, endRadius: r * 3))
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(.white))
        // Sparkles left in its wake.
        for i in 0..<8 {
            let back = CGFloat(i + 1) * w * 0.04
            let x = head.x - back, y = head.y - back * 0.15 + CGFloat(rand(i, 30) - 0.5) * 10
            let fade = 1 - Double(i) / 8
            var star = ctx
            star.translateBy(x: x, y: y)
            star.fill(SceneNoise.sparkle(2.5), with: .color(Color(hex: 0xFFF0C0).opacity(fade)))
        }
        // Its light falls on the crystal.
        if t >= WishHillTimeline.beamStart, t < WishHillTimeline.beamEnd {
            let on = SceneNoise.progress(t, WishHillTimeline.beamStart, WishHillTimeline.beamStart + 0.4)
            let off = 1 - SceneNoise.progress(t, WishHillTimeline.beamEnd - 0.3, WishHillTimeline.beamEnd)
            var beam = ctx
            beam.addFilter(.blur(radius: 8))
            let x = layout.hillTop.x
            beam.fill(Path(CGRect(x: x - 14, y: 0, width: 28, height: layout.hillTop.y)),
                      with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFFE27A).opacity(0.5 * on * off), .clear]),
                                            startPoint: CGPoint(x: x - 14, y: 0), endPoint: CGPoint(x: x + 14, y: 0)))
        }
    }

    func hill() {
        // Far hills, then Wish Hill itself.
        var far = Path()
        far.move(to: CGPoint(x: 0, y: h))
        for s in 0...16 {
            let x = w * CGFloat(s) / 16
            far.addLine(to: CGPoint(x: x, y: layout.horizon - h * 0.04 * CGFloat(sin(Double(s) * 0.9) + 1)))
        }
        far.addLine(to: CGPoint(x: w, y: h))
        far.closeSubpath()
        ctx.fill(far, with: .color(Color(hex: 0x15183E)))
        let top = layout.hillTop
        var hill = Path()
        hill.move(to: CGPoint(x: w * 0.16, y: h + 2))
        hill.addQuadCurve(to: CGPoint(x: top.x, y: top.y), control: CGPoint(x: w * 0.3, y: top.y - h * 0.02))
        hill.addQuadCurve(to: CGPoint(x: w * 0.84, y: h + 2), control: CGPoint(x: w * 0.7, y: top.y - h * 0.02))
        hill.closeSubpath()
        ctx.fill(hill, with: .linearGradient(Gradient(colors: [Color(hex: 0x262C62), Color(hex: 0x0C0F28)]),
                                             startPoint: CGPoint(x: 0, y: top.y), endPoint: CGPoint(x: 0, y: h)))
        ctx.stroke(hill, with: .color(Color(hex: 0x4A52A0).opacity(0.6)), lineWidth: 1.5)
        // Grass on the ridge.
        for i in 0..<14 {
            let x = top.x + CGFloat(rand(i, 40) - 0.5) * w * 0.3
            let dx = abs(x - top.x) / (w * 0.34)
            let y = top.y + dx * dx * h * 0.32
            var blade = Path()
            blade.move(to: CGPoint(x: x, y: y))
            blade.addLine(to: CGPoint(x: x + 2 + CGFloat(sin(now * 1.5 + Double(i))) * 1.5, y: y - 5))
            ctx.stroke(blade, with: .color(Color(hex: 0x4A7A6A).opacity(0.8)), lineWidth: 1.2)
        }
    }

    /// Bamboo at both edges, with the wishes tied to it.
    func bamboo() {
        for (x0, n) in [(w * 0.03, 0), (w * 0.12, 1), (w * 0.88, 2), (w * 0.97, 3)] as [(CGFloat, Int)] {
            let sway = CGFloat(sin(now * 0.9 + Double(n))) * 3
            var stalk = Path()
            stalk.move(to: CGPoint(x: x0, y: h))
            stalk.addQuadCurve(to: CGPoint(x: x0 + sway, y: -4), control: CGPoint(x: x0, y: h * 0.4))
            ctx.stroke(stalk, with: .color(Color(hex: 0x2E6A4A)), lineWidth: 5)
            ctx.stroke(stalk, with: .color(Color(hex: 0x4E9A6A).opacity(0.7)), lineWidth: 1.5)
            for k in 0..<5 {
                let y = h * (0.12 + 0.19 * CGFloat(k))
                let x = x0 + sway * (1 - y / h)
                ctx.fill(Path(CGRect(x: x - 3.5, y: y, width: 7, height: 1.5)), with: .color(Color(hex: 0x1A3E2C)))
                // A spray of leaves at every node.
                for leaf in 0..<3 {
                    let side: CGFloat = (k + leaf + n) % 2 == 0 ? 1 : -1
                    let a = Double(side) * (0.4 + 0.35 * Double(leaf)) + sin(now * 1.4 + Double(k)) * 0.1
                    var l = ctx
                    l.translateBy(x: x, y: y)
                    l.rotate(by: .radians(a + (side > 0 ? 0 : .pi)))
                    l.fill(Path(ellipseIn: CGRect(x: 0, y: -1.8, width: h * 0.13, height: 3.6)), with: .color(Color(hex: 0x3C8058)))
                }
            }
        }
        // The wishes: paper strips in every color, swaying from their strings.
        let colors: [UInt] = [0xE8505B, 0xF5D547, 0x4F8FE8, 0x5CC97A, 0xB07FE0, 0xF48FB1, 0xF5A04A]
        for i in 0..<min(wishes, 7) {
            let p = layout.strip(i)
            var strip = ctx
            strip.translateBy(x: p.x, y: p.y)
            strip.rotate(by: .radians(sin(now * 1.6 + Double(i) * 1.3) * 0.18))
            strip.stroke(Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 0, y: 4)) }, with: .color(.white.opacity(0.6)), lineWidth: 0.8)
            strip.fill(Path(CGRect(x: -2.5, y: 4, width: 5, height: h * 0.1)), with: .color(Color(hex: colors[i])))
        }
    }

    /// The crystal Jirachi sleeps in, brighter with every wish.
    func crystal() {
        guard t < WishHillTimeline.open else { return }
        let foot = layout.hillTop, ch = layout.crystal, cw = ch * 0.6
        let lit = t > 0 ? min(1, progress + SceneNoise.progress(t, WishHillTimeline.beamStart, WishHillTimeline.open)) : progress
        let pulse = 0.5 + 0.5 * sin(now * (2 + lit * 4))
        let c = CGPoint(x: foot.x, y: foot.y - ch * 0.5)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - ch * 1.1, y: c.y - ch * 1.1, width: ch * 2.2, height: ch * 2.2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE27A).opacity(0.15 + 0.5 * lit + 0.1 * pulse), .clear]),
                                       center: c, startRadius: 0, endRadius: ch * 1.1))
        var gem = Path()
        gem.move(to: CGPoint(x: c.x, y: foot.y - ch))
        gem.addLine(to: CGPoint(x: c.x + cw / 2, y: foot.y - ch * 0.62))
        gem.addLine(to: CGPoint(x: c.x + cw / 2, y: foot.y - ch * 0.25))
        gem.addLine(to: CGPoint(x: c.x, y: foot.y))
        gem.addLine(to: CGPoint(x: c.x - cw / 2, y: foot.y - ch * 0.25))
        gem.addLine(to: CGPoint(x: c.x - cw / 2, y: foot.y - ch * 0.62))
        gem.closeSubpath()
        ctx.fill(gem, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFFBE0), Color(hex: 0xF2C94C), Color(hex: 0xC7922A)]),
                                            startPoint: CGPoint(x: c.x - cw / 2, y: foot.y - ch), endPoint: CGPoint(x: c.x + cw / 2, y: foot.y)))
        var facets = Path()
        facets.move(to: CGPoint(x: c.x, y: foot.y - ch))
        facets.addLine(to: CGPoint(x: c.x, y: foot.y))
        facets.move(to: CGPoint(x: c.x - cw / 2, y: foot.y - ch * 0.62))
        facets.addLine(to: CGPoint(x: c.x, y: foot.y - ch * 0.45))
        facets.addLine(to: CGPoint(x: c.x + cw / 2, y: foot.y - ch * 0.62))
        ctx.stroke(facets, with: .color(.white.opacity(0.5)), lineWidth: 1)
        ctx.stroke(gem, with: .color(Color(hex: 0x6E4A14)), lineWidth: 1.5)
        ctx.fill(gem, with: .color(.white.opacity(0.6 * SceneNoise.progress(t, WishHillTimeline.beamStart + 0.4, WishHillTimeline.open))))
    }

    /// The crystal opening: a burst of golden light and its halves falling away, then
    /// sparkles around Jirachi.
    func opening() {
        let since = t - WishHillTimeline.open
        guard since >= 0 else { return }
        let foot = layout.hillTop, ch = layout.crystal
        let c = CGPoint(x: foot.x, y: foot.y - ch * 0.5)
        if since < 0.7, !reduced {
            let p = since / 0.7
            let ring = ch * (0.6 + 2.4 * p)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring * 0.6, width: ring * 2, height: ring * 1.2)),
                       with: .color(Color(hex: 0xFFE27A).opacity(1 - p)), lineWidth: 3)
            for i in 0..<12 {
                let a = Double(i) / 12 * 2 * .pi
                let len = ch * (1 + 1.5 * p)
                var ray = Path()
                ray.move(to: c)
                ray.addLine(to: CGPoint(x: c.x + cos(a) * len, y: c.y + sin(a) * len * 0.7))
                ctx.stroke(ray, with: .color(Color(hex: 0xFFF3C0).opacity(0.7 * (1 - p))), lineWidth: 2)
            }
            for side in [-1.0, 1.0] {
                var half = ctx
                half.translateBy(x: c.x + side * ch * 0.6 * p, y: c.y + ch * 0.8 * p * p)
                half.rotate(by: .radians(side * p * 1.2))
                var shell = Path()
                shell.move(to: CGPoint(x: 0, y: -ch * 0.5))
                shell.addLine(to: CGPoint(x: side * ch * 0.3, y: -ch * 0.12))
                shell.addLine(to: CGPoint(x: side * ch * 0.3, y: ch * 0.25))
                shell.addLine(to: CGPoint(x: 0, y: ch * 0.5))
                shell.closeSubpath()
                half.fill(shell, with: .color(Color(hex: 0xF2C94C).opacity(1 - p)))
            }
        }
        // Golden sparkles around Jirachi.
        let rise = 1 - pow(1 - SceneNoise.progress(t, WishHillTimeline.open, WishHillTimeline.riseEnd), 2)
        let center = CGPoint(x: foot.x, y: foot.y - ch * 0.5 + (ch * 0.5 - h * 0.3) * rise + CGFloat(sin(now * 1.8)) * 2.5 * rise)
        for i in 0..<8 {
            let a = Double(i) / 8 * 2 * .pi - now * 0.5
            let d = h * (0.22 + 0.05 * CGFloat(rand(i, 50)))
            let twinkle = 0.5 + 0.5 * sin(now * 3.5 + Double(i) * 1.9)
            var star = ctx
            star.translateBy(x: center.x + CGFloat(cos(a)) * d * 1.2, y: center.y + CGFloat(sin(a)) * d * 0.8)
            star.fill(SceneNoise.sparkle(2.5 + 2.5 * CGFloat(twinkle)), with: .color(Color(hex: 0xFFE9A0).opacity((0.4 + 0.6 * twinkle) * rise)))
        }
    }
}
