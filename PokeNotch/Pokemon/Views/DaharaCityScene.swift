//
//  DaharaCityScene.swift
//  PokeNotch
//
//  Dahara City (MythicalEvents.daharaCity), the desert city of Hoopa's movie, at
//  sunset: sandstone houses, a palace with a turquoise dome and two minarets, palms,
//  pennants strung over the roofs, and the Prison Bottle on the terrace wall. Golden
//  rings keep popping up in the sky with something peeking out of them; touch one and
//  it giggles and spins away. After the last one the rings fly together into one big
//  ring, a purple portal swirls open in it, and Hoopa pops out in a shower of little
//  rings and confetti.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum DaharaCityTimeline {
    /// The rings fly together…
    static let gatherEnd = 1.0
    /// …into one big ring with a portal swirling in it…
    static let ringEnd = 1.5
    /// …and Hoopa pops out of it.
    static let hoopaStart = 1.5
    static let hoopaEnd = 2.2
    static let end = 3.4
}

/// Where things stand in the city, for a scene of `size`.
struct DaharaCityLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// Where the city stands on the sand.
    var skyline: CGFloat { h * 0.64 }
    /// A golden ring at a spot.
    func ring(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.08 + 0.84 * CGFloat(s.x)), y: h * (0.14 + 0.5 * CGFloat(s.y)))
    }

    var ringSize: CGFloat { max(18, h * 0.2) }
    /// The big ring the rings join into, and how big it is.
    var portal: CGPoint { CGPoint(x: w * 0.5, y: h * 0.4) }
    var portalRadius: CGFloat { h * 0.27 }
    /// The Prison Bottle, standing on the terrace wall.
    var bottle: CGPoint { CGPoint(x: w * 0.5, y: h * 0.875) }
    var bottleHeight: CGFloat { h * 0.2 }
    /// The terrace wall's top.
    var wall: CGFloat { h * 0.875 }

    /// A ring you touched, flying into the big ring at `t`.
    func flying(_ s: RitualSpot, t: Double) -> CGPoint {
        let p = SceneNoise.progress(t, 0, DaharaCityTimeline.gatherEnd)
        let from = ring(s)
        if p <= 0 { return from }
        if p >= 1 { return portal }
        let u = CGFloat(p * p)
        let swirl = CGFloat(sin(p * .pi)) * h * 0.12
        return CGPoint(x: from.x + (portal.x - from.x) * u + swirl, y: from.y + (portal.y - from.y) * u - swirl * 0.5)
    }
}

struct DaharaCityScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = DaharaCityLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.sky()
                    draw.dunes()
                    draw.city()
                    draw.plaza()
                    draw.pennants()
                    draw.palms()
                    draw.terrace()
                    draw.bottle()
                    draw.touchedRings()
                    draw.portal()
                }
                ring(layout, now: now)
                hoopa(layout, now: now, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.burst()
                    draw.sand()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: DaharaCityLayout, now: Double, t: Double) -> DaharaCityPainter {
        let count = scene.phase.isPuzzle ? scene.phase.touches(scene.ritual) : (t >= 0 ? scene.ritual.touches : 0)
        return DaharaCityPainter(ctx: ctx, layout: layout, now: now, t: t, touched: Array(scene.ritual.spots.prefix(count)),
                                 progress: scene.progress, reduced: scene.reduced)
    }

    /// The golden ring floating over the city.
    @ViewBuilder private func ring(_ layout: DaharaCityLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.ringSize
            RitualTouch(scene: scene, at: layout.ring(scene.spot), size: CGSize(width: size * 1.3, height: size * 1.3),
                        name: "Golden ring") {
                GoldenRing(now: now)
            }
        }
    }

    /// Hoopa popping out of the big ring.
    @ViewBuilder private func hoopa(_ layout: DaharaCityLayout, now: Double, t: Double) -> some View {
        if t >= DaharaCityTimeline.hoopaStart || scene.phase == .appeared {
            let size = layout.size.height * 0.8
            let p = SceneNoise.progress(t, DaharaCityTimeline.hoopaStart, DaharaCityTimeline.hoopaEnd)
            // It overshoots a little and settles, like a jack-in-the-box.
            let back = 1.70158, q = p - 1
            let pop = p >= 1 ? 1 : 1 + (back + 1) * q * q * q + back * q * q
            let bob = sin(now * 2.2) * 2.5 * p
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFE89A).opacity(0.5), Color(hex: 0xB06AE8).opacity(0.18), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.1, height: size * 1.1)
                SpriteImage(path: scene.spritePath, size: size)
                    .scaleEffect(0.1 + 0.9 * pop)
            }
            .frame(width: size, height: size)
            .position(x: layout.portal.x, y: layout.portal.y + bob)
            .opacity(SceneNoise.progress(t, DaharaCityTimeline.hoopaStart, DaharaCityTimeline.hoopaStart + 0.15))
            .allowsHitTesting(false)
        }
    }
}

/// A golden ring with a purple swirl in it, and something peeking out now and then.
private struct GoldenRing: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2 + CGFloat(sin(now * 2)) * size.height * 0.04)
            let r = min(size.width, size.height) * 0.36
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.4, y: c.y - r * 1.4, width: r * 2.8, height: r * 2.8)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE89A).opacity(0.45), .clear]),
                                           center: c, startRadius: r * 0.8, endRadius: r * 1.4))
            daharaPortal(ctx, c, r * 0.86, now: now, open: 1)
            // Two eyes peeking out of the swirl, then hiding.
            let peek = (now * 0.45).truncatingRemainder(dividingBy: 1)
            let shown = peek < 0.45 ? sin(peek / 0.45 * .pi) : 0
            if shown > 0.05 {
                for side in [-1.0, 1.0] {
                    let e = CGPoint(x: c.x + CGFloat(side) * r * 0.28, y: c.y - r * 0.05)
                    let ew = r * 0.2, eh = r * 0.28 * CGFloat(shown)
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - ew / 2, y: e.y - eh / 2, width: ew, height: eh)), with: .color(.white))
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - ew * 0.25 + ew * 0.1, y: e.y - eh * 0.2, width: ew * 0.5, height: eh * 0.5)),
                             with: .color(Color(hex: 0x2E8A3A)))
                }
            }
            daharaRing(ctx, c, r, tilt: 1)
        }
    }
}

/// A gold ring centered on `c`, squashed by `tilt` as it spins.
private func daharaRing(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, tilt: CGFloat) {
    let rect = CGRect(x: c.x - r * tilt, y: c.y - r, width: r * 2 * tilt, height: r * 2)
    let ring = Path(ellipseIn: rect)
    ctx.stroke(ring, with: .color(Color(hex: 0x6A4810)), lineWidth: r * 0.32)
    ctx.stroke(ring, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFF2B0), Color(hex: 0xF2C14E), Color(hex: 0xB8862A)]),
                                           startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)),
               lineWidth: r * 0.22)
    var shine = Path()
    shine.addArc(center: c, radius: r, startAngle: .degrees(200), endAngle: .degrees(240), clockwise: false)
    var squash = ctx
    squash.translateBy(x: c.x, y: c.y)
    squash.scaleBy(x: tilt, y: 1)
    squash.translateBy(x: -c.x, y: -c.y)
    squash.stroke(shine, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: r * 0.07, lineCap: .round))
}

/// The purple swirl inside a ring, `open` 0…1.
private func daharaPortal(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, now: Double, open: Double) {
    guard open > 0 else { return }
    let rr = r * CGFloat(open)
    ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)),
             with: .radialGradient(Gradient(colors: [Color(hex: 0xF0D0FF), Color(hex: 0x9A4AD8), Color(hex: 0x3A1060)]),
                                   center: c, startRadius: 0, endRadius: rr))
    var arms = Path()
    for k in 0..<4 {
        let start = Double(k) / 4 * 2 * .pi + now * 2.2
        arms.move(to: c)
        for s in 1...10 {
            let u = Double(s) / 10
            let a = start + u * 2.4
            arms.addLine(to: CGPoint(x: c.x + CGFloat(cos(a)) * rr * CGFloat(u), y: c.y + CGFloat(sin(a)) * rr * CGFloat(u)))
        }
    }
    ctx.stroke(arms, with: .color(Color(hex: 0xF6E2FF).opacity(0.55)), lineWidth: max(1, rr * 0.06))
}

/// Draws the city at sunset, the rings, the portal and the prank's confetti.
private struct DaharaCityPainter {
    let ctx: GraphicsContext
    let layout: DaharaCityLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// The spots of the rings touched so far.
    let touched: [RitualSpot]
    let progress: Double
    let reduced: Bool

    private typealias T = DaharaCityTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private let stoneLight = Color(hex: 0xF2CF9A)
    private let stoneDark = Color(hex: 0xC08A54)
    private let ink = Color(hex: 0x4A2A14)

    func sky() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(stops: [.init(color: Color(hex: 0x3E5FA8), location: 0),
                                                        .init(color: Color(hex: 0xB07AA8), location: 0.3),
                                                        .init(color: Color(hex: 0xF29A5A), location: 0.52),
                                                        .init(color: Color(hex: 0xFFD89A), location: 0.66)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // The setting sun.
        let sun = CGPoint(x: w * 0.8, y: h * 0.52), r = h * 0.12
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r * 3, y: sun.y - r * 3, width: r * 6, height: r * 6)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE8A8).opacity(0.7), .clear]), center: sun, startRadius: r, endRadius: r * 3))
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF2C8)))
        // A few thin clouds.
        var clouds = Path()
        for i in 0..<5 {
            let x = w * CGFloat(rand(i, 1)), y = h * (0.12 + 0.25 * CGFloat(rand(i, 2)))
            let len = w * (0.08 + 0.08 * CGFloat(rand(i, 3)))
            clouds.addRoundedRect(in: CGRect(x: x, y: y, width: len, height: h * 0.018), cornerSize: CGSize(width: 3, height: 3))
        }
        ctx.fill(clouds, with: .color(Color(hex: 0xFFD2B0).opacity(0.5)))
    }

    /// Dunes rolling off behind the city.
    func dunes() {
        for (k, color) in [Color(hex: 0xE8A868), Color(hex: 0xD89050)].enumerated() {
            var dune = Path()
            let base = layout.skyline - h * (0.08 - 0.05 * CGFloat(k))
            dune.move(to: CGPoint(x: 0, y: layout.skyline + 2))
            for s in 0...10 {
                let x = w * CGFloat(s) / 10
                dune.addLine(to: CGPoint(x: x, y: base - h * 0.05 * CGFloat(sin(Double(s) * 1.1 + Double(k) * 2) + 1)))
            }
            dune.addLine(to: CGPoint(x: w, y: layout.skyline + 2))
            dune.closeSubpath()
            ctx.fill(dune, with: .color(color))
        }
    }

    /// A dome on a drum at `c`, `r` wide.
    private func dome(_ c: CGPoint, _ r: CGFloat, color: Color, onion: Bool) {
        var d = Path()
        d.move(to: CGPoint(x: c.x - r, y: c.y))
        if onion {
            d.addCurve(to: CGPoint(x: c.x, y: c.y - r * 2), control1: CGPoint(x: c.x - r * 1.5, y: c.y - r * 0.9),
                       control2: CGPoint(x: c.x - r * 0.15, y: c.y - r * 1.4))
            d.addCurve(to: CGPoint(x: c.x + r, y: c.y), control1: CGPoint(x: c.x + r * 0.15, y: c.y - r * 1.4),
                       control2: CGPoint(x: c.x + r * 1.5, y: c.y - r * 0.9))
        } else {
            d.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x, y: c.y - r * 1.5))
        }
        d.closeSubpath()
        ctx.fill(d, with: .linearGradient(Gradient(colors: [color.opacity(0.95), color]),
                                          startPoint: CGPoint(x: c.x - r, y: c.y), endPoint: CGPoint(x: c.x + r, y: c.y)))
        ctx.fill(d, with: .linearGradient(Gradient(colors: [.white.opacity(0.35), .clear]),
                                          startPoint: CGPoint(x: c.x - r * 0.8, y: c.y - r), endPoint: CGPoint(x: c.x + r * 0.3, y: c.y)))
        ctx.stroke(d, with: .color(ink.opacity(0.6)), lineWidth: 0.8)
        if onion {
            var spike = Path()
            spike.move(to: CGPoint(x: c.x, y: c.y - r * 2))
            spike.addLine(to: CGPoint(x: c.x, y: c.y - r * 2.5))
            ctx.stroke(spike, with: .color(Color(hex: 0xF2C14E)), lineWidth: 1.2)
        }
    }

    /// A sandstone block with arched windows, some of them lit.
    private func house(_ rect: CGRect, seed: Int) {
        ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: [stoneLight, stoneDark]),
                                                   startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
        ctx.stroke(Path(rect), with: .color(ink.opacity(0.5)), lineWidth: 0.8)
        // The parapet.
        ctx.fill(Path(CGRect(x: rect.minX - 1, y: rect.minY - 2, width: rect.width + 2, height: 3)), with: .color(Color(hex: 0xE0B47A)))
        let cols = max(1, Int(rect.width / (h * 0.07)))
        let rows = max(1, Int(rect.height / (h * 0.11)))
        var dark = Path(), lit = Path()
        for row in 0..<rows {
            for col in 0..<cols {
                let x = rect.minX + rect.width * (CGFloat(col) + 0.5) / CGFloat(cols)
                let y = rect.minY + rect.height * (CGFloat(row) + 0.4) / CGFloat(rows)
                let ww = h * 0.022, wh = h * 0.045
                var win = Path()
                win.move(to: CGPoint(x: x - ww / 2, y: y + wh / 2))
                win.addLine(to: CGPoint(x: x - ww / 2, y: y - wh / 6))
                win.addQuadCurve(to: CGPoint(x: x + ww / 2, y: y - wh / 6), control: CGPoint(x: x, y: y - wh / 2 - 2))
                win.addLine(to: CGPoint(x: x + ww / 2, y: y + wh / 2))
                win.closeSubpath()
                if rand(seed * 31 + row * 7 + col, 4) > 0.55 { lit.addPath(win) } else { dark.addPath(win) }
            }
        }
        ctx.fill(dark, with: .color(Color(hex: 0x5A3420)))
        ctx.fill(lit, with: .color(Color(hex: 0xFFD86A)))
    }

    /// The city: far roofs in the haze, houses, and the palace with its dome and
    /// minarets in the middle.
    func city() {
        let foot = layout.skyline
        // Far roofs and domes, hazy.
        var far = Path()
        for i in 0..<16 {
            let x = w * CGFloat(i) / 15, bw = w * 0.07, bh = h * (0.08 + 0.1 * CGFloat(rand(i, 5)))
            far.addRect(CGRect(x: x - bw / 2, y: foot - bh, width: bw, height: bh))
            if rand(i, 6) > 0.5 {
                far.addEllipse(in: CGRect(x: x - bw * 0.25, y: foot - bh - bw * 0.3, width: bw * 0.5, height: bw * 0.6))
            }
        }
        ctx.fill(far, with: .color(Color(hex: 0xD89A7A).opacity(0.75)))
        // Houses on either side.
        let houses: [(CGFloat, CGFloat, CGFloat)] = [(0.02, 0.1, 0.22), (0.11, 0.09, 0.3), (0.19, 0.08, 0.2), (0.26, 0.09, 0.27),
                                                     (0.65, 0.09, 0.25), (0.73, 0.08, 0.32), (0.81, 0.1, 0.22), (0.9, 0.09, 0.28)]
        for (i, house) in houses.enumerated() {
            let rect = CGRect(x: w * house.0, y: foot - h * house.2, width: w * house.1, height: h * house.2)
            self.house(rect, seed: i)
            if i % 3 == 1 {
                dome(CGPoint(x: rect.midX, y: rect.minY - 1), rect.width * 0.3,
                     color: Color(hex: i % 2 == 0 ? 0x3EB8B0 : 0xF2F2E8), onion: false)
            }
        }
        // The palace.
        let hall = CGRect(x: w * 0.37, y: foot - h * 0.3, width: w * 0.26, height: h * 0.3)
        house(hall, seed: 40)
        // Its great arch, glowing.
        var arch = Path()
        let aw = hall.width * 0.22
        arch.move(to: CGPoint(x: hall.midX - aw / 2, y: hall.maxY))
        arch.addLine(to: CGPoint(x: hall.midX - aw / 2, y: hall.maxY - h * 0.1))
        arch.addQuadCurve(to: CGPoint(x: hall.midX + aw / 2, y: hall.maxY - h * 0.1), control: CGPoint(x: hall.midX, y: hall.maxY - h * 0.19))
        arch.addLine(to: CGPoint(x: hall.midX + aw / 2, y: hall.maxY))
        arch.closeSubpath()
        ctx.fill(arch, with: .color(Color(hex: 0xFFCF70)))
        ctx.stroke(arch, with: .color(ink.opacity(0.6)), lineWidth: 0.8)
        // The minarets.
        for side in [-1.0, 1.0] {
            let x = hall.midX + CGFloat(side) * hall.width * 0.56
            let tower = CGRect(x: x - w * 0.012, y: foot - h * 0.52, width: w * 0.024, height: h * 0.52)
            ctx.fill(Path(tower), with: .linearGradient(Gradient(colors: [stoneLight, stoneDark]),
                                                        startPoint: CGPoint(x: tower.minX, y: 0), endPoint: CGPoint(x: tower.maxX, y: 0)))
            ctx.stroke(Path(tower), with: .color(ink.opacity(0.5)), lineWidth: 0.8)
            ctx.fill(Path(CGRect(x: tower.minX - 2, y: tower.minY + h * 0.08, width: tower.width + 4, height: 2.5)), with: .color(Color(hex: 0xE0B47A)))
            dome(CGPoint(x: x, y: tower.minY), tower.width * 0.75, color: Color(hex: 0xF2C14E), onion: true)
        }
        // The great dome.
        dome(CGPoint(x: hall.midX, y: hall.minY - 1), hall.width * 0.21, color: Color(hex: 0x2EA8A0), onion: true)
    }

    /// The paved plaza between the houses and the terrace, with long evening shadows.
    func plaza() {
        let top = layout.skyline, bottom = layout.wall
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: bottom - top)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0xE8B880), Color(hex: 0xF2CF9A)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        var tiles = Path()
        for k in 1...3 {
            let y = top + (bottom - top) * pow(CGFloat(k) / 4, 1.4)
            tiles.move(to: CGPoint(x: 0, y: y))
            tiles.addLine(to: CGPoint(x: w, y: y))
        }
        for k in -8...8 {
            let x = w * 0.5 + CGFloat(k) * w * 0.035
            tiles.move(to: CGPoint(x: x, y: top))
            tiles.addLine(to: CGPoint(x: w * 0.5 + (x - w * 0.5) * 2.6, y: bottom))
        }
        ctx.stroke(tiles, with: .color(Color(hex: 0xB88050).opacity(0.35)), lineWidth: 0.7)
        // The houses' shadows stretching toward you.
        var shade = Path()
        for x in [w * 0.15, w * 0.3, w * 0.7, w * 0.86] {
            shade.move(to: CGPoint(x: x - w * 0.04, y: top))
            shade.addLine(to: CGPoint(x: x + w * 0.04, y: top))
            shade.addLine(to: CGPoint(x: x - w * 0.02, y: bottom))
            shade.addLine(to: CGPoint(x: x - w * 0.12, y: bottom))
            shade.closeSubpath()
        }
        ctx.fill(shade, with: .color(Color(hex: 0x8A5A34).opacity(0.16)))
        // A rug and pots from the market.
        for (x, color) in [(w * 0.2, 0xC83A3A), (w * 0.79, 0x3A6AC8)] as [(CGFloat, UInt)] {
            let y = top + (bottom - top) * 0.55
            var rug = Path()
            rug.move(to: CGPoint(x: x - w * 0.05, y: y))
            rug.addLine(to: CGPoint(x: x + w * 0.04, y: y))
            rug.addLine(to: CGPoint(x: x + w * 0.06, y: y + h * 0.06))
            rug.addLine(to: CGPoint(x: x - w * 0.07, y: y + h * 0.06))
            rug.closeSubpath()
            ctx.fill(rug, with: .color(Color(hex: color)))
            ctx.stroke(rug, with: .color(Color(hex: 0xF2C14E)), lineWidth: 1)
            for k in 0..<2 {
                let px = x + w * (0.07 + 0.025 * CGFloat(k)), py = y + h * 0.03
                ctx.fill(Path(ellipseIn: CGRect(x: px - h * 0.022, y: py - h * 0.045, width: h * 0.044, height: h * 0.05)),
                         with: .color(Color(hex: 0xB86A3A)))
            }
        }
    }

    /// Pennants strung over the roofs.
    func pennants() {
        for (k, y) in [h * 0.36, h * 0.44].enumerated() {
            let from = CGPoint(x: k == 0 ? w * 0.06 : w * 0.66, y: y), to = CGPoint(x: k == 0 ? w * 0.34 : w * 0.95, y: y - h * 0.03)
            let sag = h * 0.07
            var line = Path()
            line.move(to: from)
            line.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2 + sag * 2))
            ctx.stroke(line, with: .color(Color(hex: 0x5A3420).opacity(0.7)), lineWidth: 0.8)
            let colors: [UInt] = [0xE84A4A, 0xF2C14E, 0x3EB8B0, 0x8A5AD8, 0xF27AA6]
            for i in 0..<9 {
                let u = (CGFloat(i) + 0.5) / 9
                let x = from.x + (to.x - from.x) * u
                let y = from.y + (to.y - from.y) * u + sag * 4 * u * (1 - u)
                let flutter = CGFloat(sin(now * 3 + Double(i))) * 1
                var flag = Path()
                flag.move(to: CGPoint(x: x - 3, y: y))
                flag.addLine(to: CGPoint(x: x + 3, y: y))
                flag.addLine(to: CGPoint(x: x + flutter, y: y + h * 0.05))
                flag.closeSubpath()
                ctx.fill(flag, with: .color(Color(hex: colors[(i + k) % colors.count])))
            }
        }
    }

    /// Palms at the edges of the terrace.
    func palms() {
        for (x, lean) in [(w * 0.05, 0.15), (w * 0.95, -0.15), (w * 0.3, 0.08), (w * 0.7, -0.08)] as [(CGFloat, Double)] {
            let small = abs(lean) < 0.1
            let foot = CGPoint(x: x, y: layout.wall)
            let tall = h * (small ? 0.42 : 0.58)
            let top = CGPoint(x: foot.x + CGFloat(lean) * tall, y: foot.y - tall)
            var trunk = Path()
            trunk.move(to: foot)
            trunk.addQuadCurve(to: top, control: CGPoint(x: foot.x, y: foot.y - tall * 0.5))
            ctx.stroke(trunk, with: .color(Color(hex: 0x7A5230)), lineWidth: small ? 3 : 4)
            for k in 0..<7 {
                let a = -Double.pi / 2 + (Double(k) - 3) * 0.5 + sin(now * 0.8 + Double(k)) * 0.04
                let len = h * (small ? 0.13 : 0.18)
                let tip = CGPoint(x: top.x + CGFloat(cos(a)) * len, y: top.y + CGFloat(sin(a)) * len * 0.55 + len * 0.35)
                var frond = Path()
                frond.move(to: top)
                frond.addQuadCurve(to: tip, control: CGPoint(x: top.x + (tip.x - top.x) * 0.5, y: top.y - len * 0.25))
                ctx.stroke(frond, with: .color(Color(hex: k % 2 == 0 ? 0x2E7A3A : 0x3E8A44)),
                           style: StrokeStyle(lineWidth: small ? 2.5 : 3.5, lineCap: .round))
            }
        }
    }

    /// The terrace wall in front, with its balusters.
    func terrace() {
        let top = layout.wall
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top + 2)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0xF2CF9A), Color(hex: 0xB88050)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        ctx.fill(Path(CGRect(x: 0, y: top - 2, width: w, height: 3)), with: .color(Color(hex: 0xFFE2B0)))
        var holes = Path()
        let count = 26
        for i in 0..<count {
            let x = w * (CGFloat(i) + 0.5) / CGFloat(count)
            if abs(x - w * 0.5) < w * 0.05 { continue }
            holes.addRoundedRect(in: CGRect(x: x - 3, y: top + h * 0.035, width: 6, height: h * 0.07), cornerSize: CGSize(width: 3, height: 3))
        }
        ctx.fill(holes, with: .color(Color(hex: 0x8A5A34)))
    }

    /// The Prison Bottle on the wall: it shakes as the rings are touched and glows
    /// purple when they join.
    func bottle() {
        let foot = layout.bottle, tall = layout.bottleHeight
        let close = max(0, (progress - 0.55) / 0.45)
        let awake = t >= 0 ? SceneNoise.progress(t, 0, T.hoopaStart) : 0
        let calm = t >= T.hoopaStart
        let shake = reduced || calm ? 0 : sin(now * 26) * (0.06 * close + 0.18 * awake)
        let glow = calm ? 0.35 : 0.15 + 0.4 * progress + 0.4 * awake
        let c = CGPoint(x: foot.x, y: foot.y - tall * 0.5)
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - tall, y: c.y - tall, width: tall * 2, height: tall * 2)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xC07AF2).opacity(glow), .clear]), center: c, startRadius: 0, endRadius: tall))
        var b = ctx
        b.translateBy(x: foot.x, y: foot.y)
        b.rotate(by: .radians(shake))
        let r = tall * 0.32
        // The round body, the neck and the lip.
        var body = Path()
        body.move(to: CGPoint(x: -r * 0.5, y: 0))
        body.addCurve(to: CGPoint(x: -r * 0.35, y: -tall * 0.66), control1: CGPoint(x: -r * 1.4, y: -tall * 0.05), control2: CGPoint(x: -r * 1.3, y: -tall * 0.55))
        body.addLine(to: CGPoint(x: -r * 0.3, y: -tall * 0.86))
        body.addLine(to: CGPoint(x: -r * 0.55, y: -tall * 0.95))
        body.addLine(to: CGPoint(x: r * 0.55, y: -tall * 0.95))
        body.addLine(to: CGPoint(x: r * 0.3, y: -tall * 0.86))
        body.addLine(to: CGPoint(x: r * 0.35, y: -tall * 0.66))
        body.addCurve(to: CGPoint(x: r * 0.5, y: 0), control1: CGPoint(x: r * 1.3, y: -tall * 0.55), control2: CGPoint(x: r * 1.4, y: -tall * 0.05))
        body.closeSubpath()
        b.fill(body, with: .linearGradient(Gradient(colors: [Color(hex: 0xFFE68A), Color(hex: 0xD8A43A), Color(hex: 0x8A5A1A)]),
                                           startPoint: CGPoint(x: -r, y: -tall * 0.6), endPoint: CGPoint(x: r, y: 0)))
        b.stroke(body, with: .color(ink), lineWidth: 0.9)
        // A purple band with three little rings on it.
        let band = CGRect(x: -r * 0.98, y: -tall * 0.42, width: r * 1.96, height: tall * 0.13)
        b.fill(Path(band), with: .color(Color(hex: 0x6A2A9A)))
        for k in -1...1 {
            let rc = CGPoint(x: CGFloat(k) * r * 0.55, y: band.midY)
            b.stroke(Path(ellipseIn: CGRect(x: rc.x - tall * 0.04, y: rc.y - tall * 0.04, width: tall * 0.08, height: tall * 0.08)),
                     with: .color(Color(hex: 0xFFE68A)), lineWidth: 1)
        }
        // Its stopper.
        b.fill(Path(ellipseIn: CGRect(x: -r * 0.3, y: -tall * 1.08, width: r * 0.6, height: tall * 0.16)), with: .color(Color(hex: 0x8A4AC8)))
        b.fill(Path(ellipseIn: CGRect(x: -r * 0.7, y: -tall * 0.55, width: r * 0.3, height: tall * 0.1)), with: .color(.white.opacity(0.6)))
    }

    /// The rings already touched, spinning in the sky; at the awakening they fly
    /// together into the big ring.
    func touchedRings() {
        guard !touched.isEmpty, t < T.gatherEnd else { return }
        let r = layout.ringSize * 0.26
        for (i, spot) in touched.enumerated() {
            let p = layout.flying(spot, t: t)
            let tilt = reduced ? 0.6 : max(0.15, abs(cos(now * 1.6 + Double(i))))
            let grow = t >= 0 ? 1 + CGFloat(SceneNoise.progress(t, 0, T.gatherEnd)) * 0.6 : 1
            daharaRing(ctx, p, r * grow, tilt: CGFloat(tilt))
        }
    }

    /// The big ring with the portal swirling in it.
    func portal() {
        guard t >= T.gatherEnd - 0.1 else { return }
        let c = layout.portal, R = layout.portalRadius
        let p = SceneNoise.progress(t, T.gatherEnd - 0.1, T.ringEnd)
        let back = 1.70158, q = p - 1
        let size = p >= 1 ? 1 : max(0, 1 + (back + 1) * q * q * q + back * q * q)
        let settle = 1 - 0.18 * SceneNoise.progress(t, T.hoopaEnd, T.end)
        let r = R * CGFloat(size * settle)
        if t < T.gatherEnd + 0.3 {
            let f = SceneNoise.progress(t, T.gatherEnd, T.gatherEnd + 0.3)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xFFF2C8).opacity(0.6 * (1 - f))))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE89A).opacity(0.5), .clear]), center: c, startRadius: r * 0.9, endRadius: r * 1.5))
        daharaPortal(ctx, c, r * 0.86, now: now, open: SceneNoise.progress(t, T.gatherEnd, T.ringEnd))
        daharaRing(ctx, c, r, tilt: 1)
        // Jewels around it.
        var jewels = Path()
        for k in 0..<6 {
            let a = Double(k) / 6 * 2 * .pi + now * 0.4
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            jewels.addEllipse(in: CGRect(x: p.x - r * 0.07, y: p.y - r * 0.07, width: r * 0.14, height: r * 0.14))
        }
        ctx.fill(jewels, with: .color(Color(hex: 0xE84AA6)))
    }

    /// Little rings and confetti bursting out as Hoopa pops through.
    func burst() {
        guard t >= T.hoopaStart, t < T.hoopaStart + 1.6 else { return }
        let p = SceneNoise.progress(t, T.hoopaStart, T.hoopaStart + 1.6)
        let c = layout.portal
        for i in 0..<10 {
            let a = Double(i) / 10 * 2 * .pi + rand(i, 70)
            let d = h * (0.35 + 0.25 * CGFloat(rand(i, 71))) * CGFloat(1 - pow(1 - p, 2))
            let at = CGPoint(x: c.x + CGFloat(cos(a)) * d * 1.8, y: c.y + CGFloat(sin(a)) * d + h * 0.2 * CGFloat(p * p))
            var faded = ctx
            faded.opacity = 1 - p * p
            daharaRing(faded, at, h * 0.035, tilt: CGFloat(max(0.2, abs(cos(now * 4 + Double(i))))))
        }
        let colors: [UInt] = [0xE84A4A, 0xF2C14E, 0x3EB8B0, 0x8A5AD8, 0xF27AA6, 0xFFFFFF]
        for i in 0..<36 {
            let a = rand(i, 72) * 2 * .pi
            let speed = h * (0.3 + 0.5 * CGFloat(rand(i, 73)))
            let at = CGPoint(x: c.x + CGFloat(cos(a)) * speed * CGFloat(p) * 1.6,
                             y: c.y + CGFloat(sin(a)) * speed * CGFloat(p) + h * 0.6 * CGFloat(p * p))
            var bit = ctx
            bit.translateBy(x: at.x, y: at.y)
            bit.rotate(by: .radians(now * 6 + Double(i)))
            bit.fill(Path(CGRect(x: -2, y: -1, width: 4, height: 2)), with: .color(Color(hex: colors[i % colors.count]).opacity(1 - p)))
        }
    }

    /// Sand blowing over the terrace now and then.
    func sand() {
        var grains = Path()
        for i in 0..<24 {
            let u = reduced ? rand(i, 80) : (now * (0.12 + 0.08 * rand(i, 81)) + rand(i, 80)).truncatingRemainder(dividingBy: 1)
            let x = w * CGFloat(u) * 1.1 - w * 0.05
            let y = h * (0.82 + 0.16 * CGFloat(rand(i, 82))) + CGFloat(sin(now * 3 + Double(i))) * 1.5
            grains.addEllipse(in: CGRect(x: x, y: y, width: 1.6, height: 1.6))
        }
        ctx.fill(grains, with: .color(Color(hex: 0xFFE2B0).opacity(0.6)))
    }
}
