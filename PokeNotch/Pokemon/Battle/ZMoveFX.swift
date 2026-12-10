//
//  ZMoveFX.swift
//  PokeNotch
//
//  How Z-Moves look, as in Sun & Moon. First the Z-Power: the arena goes dark, a
//  Z-Crystal in the move's type lights up over the Pokémon and breaks into streams
//  of light that pour into it, then a golden aura bursts out round it with a ring
//  of rays behind. It keeps glowing gold until it moves. Then the Z-Move itself, a
//  big move animation (MoveFX recipes) that ends in the games' dome of light
//  swallowing the target. The Z on a Pokémon's HP box says its Z-Move is still to come.
//
//  The timing is pure value logic (ZPowerTimeline, unit tested); the views only draw
//  it, on a TimelineView that runs only while it plays.
//

import SwiftUI

/// One Z-Power sequence playing on screen.
nonisolated struct ZPowerScene: Equatable, Sendable {
    let start: Date
    let side: BattleSide
    /// The Z-Crystal's type (the move's).
    let type: String
    /// Reduce Motion: twice as fast, without particles or the flash.
    var reduced = false

    func time(at date: Date) -> Double { max(0, date.timeIntervalSince(start)) * (reduced ? 2 : 1) }
}

nonisolated enum ZPowerTimeline {
    /// The Z-Crystal shines over the Pokémon…
    static let crystalEnd = 0.85
    /// …breaks into light that pours into it…
    static let pourStart = 0.6
    /// …and the golden aura bursts out round it.
    static let surround = 1.25
    static let end = 2.4

    static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }

    /// How dark the arena goes (opacity of the night blue).
    static func dim(_ t: Double) -> Double {
        guard t >= 0, t < end else { return 0 }
        return 0.55 * min(clamp01(t / 0.3), clamp01((end - t) / 0.45))
    }

    /// The white flash when the aura bursts out.
    static func flash(_ t: Double) -> Double {
        guard t >= surround else { return 0 }
        let k = 1 - clamp01((t - surround) / 0.35)
        return 0.5 * k * k
    }

    /// How bright the Pokémon is drawn while the light pours in (0 = itself).
    static func glow(_ t: Double) -> Double {
        switch t {
        case ..<pourStart: return 0
        case ..<surround: return 0.55 * clamp01((t - pourStart) / (surround - pourStart))
        case ..<(surround + 0.5): return 0.55 - 0.4 * clamp01((t - surround) / 0.5)
        case ..<end: return 0.15
        default: return 0
        }
    }

    /// The crystal: its size (0…1), how far it has turned, and how visible it is.
    static func crystal(_ t: Double) -> (scale: Double, spin: Double, alpha: Double) {
        guard t >= 0, t < crystalEnd else { return (0, 0, 0) }
        let grow = 1 - pow(1 - clamp01(t / 0.3), 3)
        // It spins in fast, slows down to face you, then flares and is gone.
        let spin = (1 - clamp01(t / 0.55)) * 3 * .pi
        let alpha = t < crystalEnd - 0.2 ? 1 : clamp01((crystalEnd - t) / 0.2)
        return (grow * (1 + 0.25 * clamp01((t - 0.55) / 0.3)), spin, alpha)
    }
}

enum ZColors {
    static let gold = Color(hex: 0xFFD54A)
    static let amber = Color(hex: 0xFF9A1F)
    static let night = Color(hex: 0x0A0620)
}

/// Gives `content` the sequence's time while it plays (nil otherwise). The
/// TimelineView is always there, paused when idle, so nothing changes identity.
struct ZPowerClock<Content: View>: View {
    let scene: ZPowerScene?
    @ViewBuilder let content: (Double?) -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: scene == nil)) { timeline in
            content(scene.flatMap { scene -> Double? in
                let t = scene.time(at: timeline.date)
                return t < ZPowerTimeline.end ? t : nil
            })
        }
    }
}

/// The arena going dark, and the flash when the aura bursts out.
struct ZPowerLight: View {
    enum Layer { case dim, flash }

    let scene: ZPowerScene?
    let layer: Layer

    var body: some View {
        ZPowerClock(scene: scene) { t in
            if layer == .dim {
                ZColors.night.opacity(t.map(ZPowerTimeline.dim) ?? 0)
            } else {
                Color.white.opacity(scene?.reduced == false ? (t.map(ZPowerTimeline.flash) ?? 0) : 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The Z-Power round the Pokémon, over the whole arena: the rays behind it, or
/// the crystal, the streams of light and the golden aura in front.
struct ZPowerEffect: View {
    enum Layer { case behind, front }

    let scene: ZPowerScene?
    let layer: Layer
    let stage: FXStage

    var body: some View {
        ZPowerClock(scene: scene) { t in
            if let t, let scene {
                Canvas { ctx, _ in
                    let sides = stage.sides(user: scene.side)
                    let painter = ZPowerPainter(ctx: ctx, c: sides.user, size: sides.userSize, feet: sides.userFeet,
                                                crystal: TypePalette.color(scene.type), t: t, reduced: scene.reduced)
                    if layer == .behind { painter.drawBehind() } else { painter.drawFront() }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The Pokémon lit up while the light pours into it.
struct ZPowerSpriteLook: ViewModifier {
    let scene: ZPowerScene?

    func body(content: Content) -> some View {
        ZPowerClock(scene: scene) { t in
            content.brightness(t.map(ZPowerTimeline.glow) ?? 0)
        }
    }
}

/// How a Pokémon looks with Z-Power: lit up while it pours in, then glowing gold
/// until it moves.
struct ZSpriteLook: ViewModifier {
    let charged: Bool
    let scene: ZPowerScene?
    let reduced: Bool

    func body(content: Content) -> some View {
        content
            .modifier(ZChargedGlow(on: charged, reduced: reduced))
            .modifier(ZPowerSpriteLook(scene: scene))
    }
}

/// A Pokémon full of Z-Power, until it moves: a golden outline and a soft glow
/// that breathes.
struct ZChargedGlow: ViewModifier {
    let on: Bool
    let reduced: Bool

    func body(content: Content) -> some View {
        if on {
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduced)) { timeline in
                let pulse = reduced ? 0.5 : 0.5 + 0.5 * sin(timeline.date.timeIntervalSinceReferenceDate * 5)
                content
                    .shadow(color: ZColors.gold, radius: 0, x: 1.5, y: 0)
                    .shadow(color: ZColors.gold, radius: 0, x: -1.5, y: 0)
                    .shadow(color: ZColors.gold, radius: 0, x: 0, y: -1.5)
                    .shadow(color: ZColors.amber.opacity(0.55 + 0.35 * pulse), radius: 4 + 4 * pulse)
            }
        } else {
            content
        }
    }
}

/// Draws one frame of the Z-Power. Light is added (`plusLighter`), like the games'.
struct ZPowerPainter {
    let ctx: GraphicsContext
    /// The Pokémon's center, drawn height and feet.
    let c: CGPoint
    let size: CGFloat
    let feet: CGFloat
    /// The Z-Crystal's color (its type's).
    let crystal: Color
    let t: Double
    let reduced: Bool

    private typealias T = ZPowerTimeline

    var light: GraphicsContext {
        var c = ctx
        c.blendMode = .plusLighter
        return c
    }

    func noise(_ i: Int, _ salt: Double) -> Double { MegaFX.noise(i, salt) }

    func glow(_ p: CGPoint, _ r: CGFloat, _ color: Color, _ alpha: Double) {
        guard r > 0, alpha > 0 else { return }
        light.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)),
                   with: .radialGradient(Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                                         center: p, startRadius: 0, endRadius: r))
    }

    /// Where the crystal hangs: over the Pokémon's head, below the top of the arena.
    var crystalPoint: CGPoint { CGPoint(x: c.x, y: max(26, c.y - size * 0.5 - 24)) }

    // MARK: Behind the Pokémon

    func drawBehind() {
        let d = t - T.surround
        guard d >= -0.2 else { return }
        let fade = T.clamp01((d + 0.2) / 0.3) * T.clamp01((T.end - t) / 0.4)
        // A wide golden glow.
        glow(c, size * 1.35, ZColors.amber, 0.45 * fade)
        // A ring of rays turning slowly behind it, like the games' Z-Power burst.
        let count = 14
        let spin = t * 0.7
        let length = size * CGFloat(1.0 + 0.35 * T.clamp01(d / 0.4))
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi + spin
            let w = 0.09 + 0.04 * noise(i, 50)
            var ray = Path()
            ray.move(to: MegaFX.point(c, a - w, size * 0.2))
            ray.addLine(to: MegaFX.point(c, a, length * CGFloat(0.75 + 0.35 * noise(i, 51))))
            ray.addLine(to: MegaFX.point(c, a + w, size * 0.2))
            ray.closeSubpath()
            let color = i % 2 == 0 ? ZColors.gold : crystal
            light.fill(ray, with: .color(color.opacity(0.42 * fade)))
        }
    }

    // MARK: In front of it

    func drawFront() {
        drawCrystal()
        drawStreams()
        drawAura()
        drawBurstRing()
    }

    /// The Z-Crystal: a diamond in the type's color with a golden rim and a Z cut
    /// into it, spinning in over the Pokémon's head.
    private func drawCrystal() {
        let look = T.crystal(t)
        guard look.alpha > 0, look.scale > 0 else { return }
        let p = crystalPoint
        let r = CGFloat(16 * look.scale)
        glow(p, r * 3.2, crystal, 0.6 * look.alpha)
        glow(p, r * 2, ZColors.gold, 0.5 * look.alpha)
        var g = ctx
        g.translateBy(x: p.x, y: p.y)
        // Turning round its vertical axis: squeezed sideways.
        g.scaleBy(x: max(0.08, abs(CGFloat(cos(look.spin)))), y: 1)
        var gem = Path()
        gem.move(to: CGPoint(x: 0, y: -r * 1.3))
        gem.addLine(to: CGPoint(x: r, y: 0))
        gem.addLine(to: CGPoint(x: 0, y: r * 1.3))
        gem.addLine(to: CGPoint(x: -r, y: 0))
        gem.closeSubpath()
        g.fill(gem, with: .linearGradient(Gradient(colors: [Color.white.opacity(look.alpha), crystal.opacity(look.alpha),
                                                            crystal.opacity(0.8 * look.alpha)]),
                                          startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
        g.stroke(gem, with: .color(ZColors.gold.opacity(look.alpha)), lineWidth: 2)
        // The Z.
        var z = Path()
        z.move(to: CGPoint(x: -r * 0.42, y: -r * 0.42))
        z.addLine(to: CGPoint(x: r * 0.42, y: -r * 0.42))
        z.addLine(to: CGPoint(x: -r * 0.42, y: r * 0.42))
        z.addLine(to: CGPoint(x: r * 0.42, y: r * 0.42))
        g.stroke(z, with: .color(Color.white.opacity(look.alpha)), style: StrokeStyle(lineWidth: 2.5, lineCap: .square, lineJoin: .miter))
        // A glint as it comes to face you.
        if t > 0.45 {
            let k = T.clamp01((t - 0.45) / 0.3)
            light.fill(MegaFX.twinkle(CGPoint(x: p.x + r * 0.4, y: p.y - r * 0.6), arm: r * 1.4 * CGFloat(sin(k * .pi))),
                       with: .color(Color.white.opacity(look.alpha)))
        }
    }

    /// The crystal's light pouring down into the Pokémon in winding streams.
    private func drawStreams() {
        let start = T.pourStart, stop = T.surround + 0.05
        guard t >= start, t < stop else { return }
        let p = (t - start) / (stop - start)
        let from = crystalPoint
        let strands = reduced ? 3 : 6
        let perStrand = reduced ? 4 : 9
        for s in 0..<strands {
            for k in 0..<perStrand {
                let q = (p * 1.6 - Double(k) * 0.06 + noise(s, 52) * 0.2)
                guard q > 0, q < 1 else { continue }
                // Out and round, then into its middle.
                let a = Double(s) / Double(strands) * 2 * .pi + q * 3
                let swing = CGFloat(sin(q * .pi)) * size * 0.75
                let along = CGPoint(x: from.x + (c.x - from.x) * CGFloat(q), y: from.y + (c.y - from.y) * CGFloat(q))
                let point = CGPoint(x: along.x + CGFloat(cos(a)) * swing, y: along.y + CGFloat(sin(a)) * swing * 0.45)
                let color = (s + k) % 3 == 0 ? Color.white : (s % 2 == 0 ? ZColors.gold : crystal)
                let side: CGFloat = k == 0 ? 4 : 3
                light.fill(MegaFX.pixel(point, side), with: .color(color.opacity(1 - q * 0.3)))
                if k == 0 { glow(point, 7, color, 0.6) }
            }
        }
    }

    /// The golden aura: tongues of light rising round it, the type's color inside.
    private func drawAura() {
        let d = t - T.surround
        guard d >= -0.15 else { return }
        let fade = T.clamp01((d + 0.15) / 0.25) * T.clamp01((T.end - t) / 0.4)
        glow(c, size * 0.75, ZColors.gold, 0.35 * fade)
        // Thin tongues licking up its outline, from its feet to over its head.
        let count = reduced ? 14 : 30
        for i in 0..<count {
            let cycle = (t * 2.2 + noise(i, 53)).truncatingRemainder(dividingBy: 1)
            let height = noise(i, 54)
            let side: CGFloat = i % 2 == 0 ? 1 : -1
            // Hugging its sides: wider at the middle of its body, narrow at the head.
            let width = size * CGFloat(0.42 * sin(.pi * (0.25 + 0.75 * (1 - height))) + 0.08)
            let x = c.x + side * width * CGFloat(0.75 + 0.3 * noise(i, 55))
            let y = feet - CGFloat(height) * size * 1.05 - CGFloat(cycle) * size * 0.45
            let r = size * 0.055 * CGFloat(1 - cycle * 0.5)
            let inner = i % 4 == 0
            flame(at: CGPoint(x: x, y: y), r: r, color: inner ? crystal : (i % 3 == 0 ? ZColors.amber : ZColors.gold),
                  alpha: 0.85 * fade * sin(cycle * .pi))
        }
        // Sparks rising off it.
        guard !reduced else { return }
        for i in 0..<12 {
            let cycle = (t * 1.2 + noise(i, 56)).truncatingRemainder(dividingBy: 1)
            let x = c.x + CGFloat(noise(i, 57) - 0.5) * size * 1.3
            let y = feet - CGFloat(cycle) * size * 1.8
            light.fill(MegaFX.pixel(CGPoint(x: x, y: y), noise(i, 58) > 0.5 ? 3 : 2),
                       with: .color((i % 3 == 0 ? Color.white : ZColors.gold).opacity(fade * (1 - cycle))))
        }
    }

    /// A tongue of light pointing up.
    private func flame(at p: CGPoint, r: CGFloat, color: Color, alpha: Double) {
        guard r > 0, alpha > 0 else { return }
        var g = light
        g.translateBy(x: p.x, y: p.y)
        g.rotate(by: .radians(-.pi / 2))
        var path = Path()
        path.move(to: CGPoint(x: r, y: 0))
        path.addQuadCurve(to: CGPoint(x: -r * 4, y: 0), control: CGPoint(x: -r * 0.8, y: r * 1.2))
        path.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: -r * 0.8, y: -r * 1.2))
        g.fill(path, with: .linearGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha), color.opacity(0)]),
                                           startPoint: CGPoint(x: r, y: 0), endPoint: CGPoint(x: -r * 4, y: 0)))
    }

    /// The ring that bursts out as the aura flares up.
    private func drawBurstRing() {
        let d = t - T.surround
        guard d >= 0, d < 0.6 else { return }
        let k = d / 0.6
        let r = size * CGFloat(0.3 + 1.4 * (1 - pow(1 - k, 2)))
        let ring = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.8, width: 2 * r, height: 1.6 * r))
        ctx.stroke(ring, with: .color(ZColors.gold.opacity(1 - k)), lineWidth: CGFloat(5 * (1 - k) + 1))
        light.stroke(ring, with: .color(Color.white.opacity(0.8 * (1 - k))), lineWidth: 1.5)
    }
}

/// The Z on a Pokémon's HP box while its Z-Move is still to come: a small golden
/// diamond, like the Z-Ring's.
struct ZBadge: View {
    var body: some View {
        ZStack {
            Rectangle()
                .fill(LinearGradient(colors: [Color(hex: 0xFFF2B3), ZColors.gold, ZColors.amber],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(Rectangle().strokeBorder(Color(hex: 0x8A4B00), lineWidth: 1))
                .frame(width: 9, height: 9)
                .rotationEffect(.degrees(45))
            Text("Z")
                .font(.poke(7))
                .foregroundStyle(Color(hex: 0x5A2E00))
        }
        .frame(width: 14, height: 14)
        .accessibilityLabel("Z-Move ready")
    }
}

// MARK: - The Z-Moves' own pieces

extension MoveFXDraw.Painter {
    /// The end of every Z-Move: a dome of light swells over the target from the
    /// ground, with a shock ring along the ground and pieces thrown up, then fades.
    func zdome(_ at: Double, _ size: Double) {
        let d = t - at
        guard d >= 0, d < 1.0 else { return }
        let c = CGPoint(x: s.target.x, y: s.targetFeet)
        let sc = s.targetSize * CGFloat(size)
        let grow = FXCurve.easeOut(d / 0.28)
        let fade = 1 - FXCurve.clamp01((d - 0.35) / 0.65)
        let rx = sc * CGFloat(0.35 + 0.95 * grow), ry = rx * 1.05
        // The dome: a half ellipse standing on the ground.
        var dome = Path()
        dome.move(to: CGPoint(x: c.x - rx, y: c.y))
        dome.addCurve(to: CGPoint(x: c.x, y: c.y - ry), control1: CGPoint(x: c.x - rx, y: c.y - ry * 0.55),
                      control2: CGPoint(x: c.x - rx * 0.55, y: c.y - ry))
        dome.addCurve(to: CGPoint(x: c.x + rx, y: c.y), control1: CGPoint(x: c.x + rx * 0.55, y: c.y - ry),
                      control2: CGPoint(x: c.x + rx, y: c.y - ry * 0.55))
        dome.closeSubpath()
        let mid = CGPoint(x: c.x, y: c.y - ry * 0.35)
        light.fill(dome, with: .radialGradient(Gradient(colors: [Color.white.opacity(fade), core.opacity(fade),
                                                                 main.opacity(0.85 * fade), deep.opacity(0.5 * fade)]),
                                               center: mid, startRadius: 0, endRadius: rx * 1.05))
        ctx.stroke(dome, with: .color(main.opacity(0.9 * fade)), lineWidth: 3)
        light.stroke(dome, with: .color(Color.white.opacity(0.8 * fade)), lineWidth: 1.2)
        // Bands of light running up it.
        if !reduced {
            for k in 0..<3 {
                let u = ((d * 2.2) + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let y = c.y - ry * CGFloat(u)
                let half = rx * CGFloat(sqrt(max(0, 1 - u * u)))
                var band = Path()
                band.move(to: CGPoint(x: c.x - half, y: y))
                band.addLine(to: CGPoint(x: c.x + half, y: y))
                light.stroke(band, with: .color(core.opacity(0.6 * fade * (1 - u))), lineWidth: 2)
            }
        }
        // The shock ring along the ground.
        let k = FXCurve.clamp01(d / 0.7)
        let gr = sc * CGFloat(0.6 + 2.0 * FXCurve.easeOut(k))
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - gr, y: c.y - gr * 0.18, width: 2 * gr, height: gr * 0.36)),
                   with: .color(edge.opacity(1 - k)), lineWidth: CGFloat(4 * (1 - k) + 1))
        // A pillar of light up its middle at first.
        let pillar = 1 - FXCurve.clamp01(d / 0.35)
        if pillar > 0 {
            let w = sc * 0.35 * CGFloat(pillar)
            light.fill(Path(CGRect(x: c.x - w / 2, y: 0, width: w, height: c.y)),
                       with: .linearGradient(Gradient(colors: [core.opacity(0), Color.white.opacity(pillar)]),
                                             startPoint: CGPoint(x: c.x, y: 0), endPoint: CGPoint(x: c.x, y: c.y)))
        }
        guard !reduced else { return }
        // Pieces thrown up and out, falling back.
        for i in 0..<20 {
            let a = -.pi * (0.1 + 0.8 * noise(i, 60))
            let v = sc * CGFloat(2.0 + noise(i, 61) * 1.6)
            let pos = CGPoint(x: c.x + CGFloat(cos(a)) * v * CGFloat(d),
                              y: c.y - ry * 0.2 + CGFloat(sin(a)) * v * CGFloat(d) + sc * 2.6 * CGFloat(d * d))
            shape(.pixel, at: pos, angle: 0, r: noise(i, 62) > 0.5 ? 3 : 2,
                  color: i % 3 == 0 ? .white : color(i), alpha: 1 - FXCurve.clamp01(d / 0.95))
        }
    }

    /// Black Hole Eclipse: a black hole opens over the target, light spiralling into
    /// its ring, and drops onto it.
    func blackhole(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let open = FXCurve.easeOut(p / 0.35)
        let drop = FXCurve.easeIn(FXCurve.clamp01((p - 0.7) / 0.3))
        let high = CGPoint(x: s.target.x, y: s.target.y - s.targetSize * 0.9)
        let c = lerp(high, s.target, drop)
        let r = s.targetSize * CGFloat(0.55 * open + 0.25 * drop)
        let fade = 1 - FXCurve.clamp01((p - 0.9) / 0.1)
        // The ring of light round it.
        glow(c, r * 2.4, deep, 0.6 * fade)
        let disk = Path(ellipseIn: CGRect(x: c.x - r * 1.7, y: c.y - r * 0.45, width: r * 3.4, height: r * 0.9))
        light.stroke(disk, with: .color(main.opacity(0.9 * fade)), lineWidth: 3)
        light.stroke(disk, with: .color(core.opacity(0.7 * fade)), lineWidth: 1)
        // Light spiralling in.
        if !reduced {
            for i in 0..<24 {
                let q = (p * 2.2 + noise(i, 63)).truncatingRemainder(dividingBy: 1)
                let a = noise(i, 64) * 2 * .pi + q * 5
                let rr = r * CGFloat(3.2 * (1 - q) + 0.8)
                let point = CGPoint(x: c.x + CGFloat(cos(a)) * rr, y: c.y + CGFloat(sin(a)) * rr * 0.45)
                shape(.pixel, at: point, angle: 0, r: q > 0.6 ? 3 : 2, color: color(i), alpha: fade * q)
            }
        }
        // The hole itself: darker than anything on the arena.
        ctx.fill(circle(c, r), with: .radialGradient(Gradient(colors: [Color.black.opacity(fade), Color.black.opacity(fade),
                                                                       edge.opacity(0.6 * fade)]),
                                                   center: c, startRadius: 0, endRadius: r))
        light.stroke(circle(c, r), with: .color(core.opacity(0.8 * fade)), lineWidth: 1.5)
    }
}

// MARK: - The Z-Moves' animations

/// One for each type's Z-Move and each Pokémon's own, built from MoveFX's blocks:
/// longer and bigger than any other move, and all of them end in the dome of light.
nonisolated enum ZMoveFXLibrary {
    private typealias W = FXWindow
    private typealias L = MoveFXLibrary

    private static let normal: [UInt] = [0xFFFFFF, 0xFFF6DA, 0xE8D9A8, 0x9C8F6E]
    private static let flying: [UInt] = [0xFFFFFF, 0xE3F1FF, 0x9FC8FF, 0x5B7BD6]
    private static let bug: [UInt] = [0xFBFFE6, 0xD9F26B, 0x9BC72F, 0x4E7A1E]
    private static let rock: [UInt] = [0xFFF6E6, 0xE0C58F, 0xA8834A, 0x5E4424]
    private static let ground: [UInt] = [0xFFF3DB, 0xF2C46B, 0xC78A2E, 0x6B4A1E]

    static let recipes: [String: MoveFXRecipe] = [
        // Each type's Z-Move.
        "breakneck-blitz": MoveFXRecipe(
            palette: normal, duration: 2.1, impact: 1.1,
            elements: [.aura(.user, W(0, 0.6)), .streaks(.user, W(0.35, 0.85)), .trail(W(0.5, 1.1)),
                       .burst(.target, at: 1.1, size: 1.3), .zdome(at: 1.1, size: 1.0)],
            tint: 0x14100A, tintAmount: 0.45, flash: 1.1, shake: 1.1, pose: .dash, poseWindow: W(0.5, 1.36)),
        "all-out-pummeling": MoveFXRecipe(
            palette: L.fighting, duration: 2.1, impact: 1.2,
            elements: [.charge(.user, W(0, 0.5), size: 1.2), .volley(W(0.4, 1.1), count: 9, shape: .orb, path: .straight, size: 1.4),
                       .rings(.target, W(0.5, 1.15), count: 3, inward: false, travel: false, size: 0.9),
                       .zdome(at: 1.2, size: 1.0)],
            tint: 0x1E0A05, tintAmount: 0.45, flash: 1.2, shake: 1.2),
        "supersonic-skystrike": MoveFXRecipe(
            palette: flying, duration: 2.2, impact: 1.25,
            elements: [.streaks(.user, W(0, 0.4)), .rings(.target, W(0.3, 1.15), count: 3, inward: true, travel: false, size: 1.2),
                       .volley(W(0.9, 1.25), count: 1, shape: .lance, path: .sky, size: 4.5), .zdome(at: 1.25, size: 1.0)],
            tint: 0x05102A, tintAmount: 0.4, flash: 1.25, shake: 1.25, pose: .ascend, poseWindow: W(0.05, 2.1)),
        "acid-downpour": MoveFXRecipe(
            palette: L.poison, duration: 2.2, impact: 1.2,
            elements: [.vortex(.target, W(0.05, 1.3), shape: .orb), .volley(W(0.2, 1.15), count: 14, shape: .orb, path: .sky, size: 1.0),
                       .zdome(at: 1.2, size: 1.0)],
            tint: 0x14051E, tintAmount: 0.5, flash: 1.2),
        "tectonic-rage": MoveFXRecipe(
            palette: ground, duration: 2.2, impact: 1.1,
            elements: [.rings(.target, W(0.1, 0.8), count: 2, inward: false, travel: false, size: 1.3),
                       .pillars(.target, W(0.3, 1.6), count: 7, kind: .rock, height: 2.0), .zdome(at: 1.1, size: 1.05)],
            tint: 0x1E1005, tintAmount: 0.45, flash: 1.1, shake: 1.1),
        "continental-crush": MoveFXRecipe(
            palette: rock, duration: 2.3, impact: 1.25,
            elements: [.rings(.target, W(0.1, 1.0), count: 2, inward: true, travel: false, size: 1.1),
                       .volley(W(0.3, 1.25), count: 1, shape: .boulder, path: .sky, size: 5.5), .zdome(at: 1.25, size: 1.1),
                       .pillars(.target, W(1.25, 2.2), count: 4, kind: .rock, height: 1.0)],
            tint: 0x140F05, tintAmount: 0.4, flash: 1.25, shake: 1.25),
        "savage-spin-out": MoveFXRecipe(
            palette: bug, duration: 2.1, impact: 1.1,
            elements: [.volley(W(0, 0.7), count: 8, shape: .streak, path: .spiral, size: 1.0),
                       .vortex(.target, W(0.4, 1.4), shape: .streak), .zdome(at: 1.1, size: 0.95)],
            tint: 0x0F1405, tintAmount: 0.4, flash: 1.1),
        "never-ending-nightmare": MoveFXRecipe(
            palette: L.ghost, duration: 2.3, impact: 1.2,
            elements: [.rings(.target, W(0, 0.8), count: 3, inward: true, travel: false, size: 1.2),
                       .vortex(.target, W(0.2, 1.3), shape: .wisp), .volley(W(0.3, 1.1), count: 10, shape: .wisp, path: .sky, size: 1.2),
                       .zdome(at: 1.2, size: 1.0)],
            tint: 0x000000, tintAmount: 0.6, flash: 1.2),
        "corkscrew-crash": MoveFXRecipe(
            palette: L.steel, duration: 2.1, impact: 1.1,
            elements: [.orbit(.user, W(0, 0.6), count: 6, shape: .blade), .streaks(.user, W(0.4, 0.9)), .trail(W(0.5, 1.1)),
                       .slashes(W(1.0, 1.5), kind: .cross), .zdome(at: 1.1, size: 1.0)],
            tint: 0x0A0F1A, tintAmount: 0.4, flash: 1.1, shake: 1.1, pose: .dash, poseWindow: W(0.5, 1.36)),
        "inferno-overdrive": MoveFXRecipe(
            palette: L.fire, duration: 2.3, impact: 1.25,
            elements: [.charge(.user, W(0, 0.75), size: 1.7), .volley(W(0.7, 1.25), count: 1, shape: .orb, path: .straight, size: 3.8),
                       .zdome(at: 1.25, size: 1.15), .pillars(.target, W(1.2, 2.2), count: 5, kind: .flame, height: 1.6)],
            tint: 0x2A0A02, tintAmount: 0.5, flash: 1.25, shake: 1.25),
        "hydro-vortex": MoveFXRecipe(
            palette: L.water, duration: 2.3, impact: 1.2,
            elements: [.rings(.target, W(0.05, 1.0), count: 3, inward: true, travel: false, size: 1.2),
                       .vortex(.target, W(0.1, 1.6), shape: .orb), .pillars(.target, W(0.5, 1.4), count: 4, kind: .steam, height: 1.6),
                       .zdome(at: 1.2, size: 1.05)],
            tint: 0x021030, tintAmount: 0.5, flash: 1.2),
        "bloom-doom": MoveFXRecipe(
            palette: L.grass, duration: 2.3, impact: 1.25,
            elements: [.orbit(.user, W(0, 0.8), count: 10, shape: .leaf), .charge(.user, W(0.2, 0.8), size: 1.4),
                       .beam(W(0.75, 1.5), width: 1.8, style: .solid), .zdome(at: 1.25, size: 1.1)],
            tint: 0x061A05, tintAmount: 0.45, flash: 1.25),
        "gigavolt-havoc": MoveFXRecipe(
            palette: L.electric, duration: 2.3, impact: 1.25,
            elements: [.charge(.user, W(0, 0.7), size: 1.6), .volley(W(0.65, 1.25), count: 1, shape: .orb, path: .straight, size: 3.4),
                       .bolts(W(1.15, 1.75), count: 3), .zdome(at: 1.25, size: 1.1)],
            tint: 0x05081E, tintAmount: 0.55, flash: 1.25, shake: 1.25),
        "shattered-psyche": MoveFXRecipe(
            palette: L.psychic, duration: 2.2, impact: 1.2,
            elements: [.rings(.target, W(0, 0.9), count: 4, inward: true, travel: false, size: 1.1),
                       .volley(W(0.3, 1.15), count: 8, shape: .orb, path: .arc, size: 1.2), .zdome(at: 1.2, size: 1.0)],
            tint: 0x1A0528, tintAmount: 0.5, flash: 1.2, shake: 1.2),
        "subzero-slammer": MoveFXRecipe(
            palette: L.ice, duration: 2.2, impact: 1.1,
            elements: [.beam(W(0.1, 0.8), width: 1.2, style: .spiral), .pillars(.target, W(0.5, 1.7), count: 7, kind: .ice, height: 1.7),
                       .zdome(at: 1.1, size: 1.0)],
            tint: 0x0A1E2E, tintAmount: 0.45, flash: 1.1),
        "devastating-drake": MoveFXRecipe(
            palette: L.dragon, duration: 2.2, impact: 1.15,
            elements: [.aura(.user, W(0, 0.7)), .streaks(.user, W(0.4, 0.9)), .trail(W(0.55, 1.15)),
                       .burst(.target, at: 1.15, size: 1.3), .zdome(at: 1.15, size: 1.1)],
            tint: 0x0A0520, tintAmount: 0.5, flash: 1.15, shake: 1.15, pose: .dash, poseWindow: W(0.55, 1.41)),
        "black-hole-eclipse": MoveFXRecipe(
            palette: [0xFFE9F6, 0xD96BE0, 0x6A1B9A, 0x1A0520], duration: 2.3, impact: 1.35,
            elements: [.blackhole(W(0.05, 1.4)), .zdome(at: 1.35, size: 1.0)],
            tint: 0x000000, tintAmount: 0.6, flash: 1.35, shake: 1.35),
        "twinkle-tackle": MoveFXRecipe(
            palette: L.fairy, duration: 2.2, impact: 1.15,
            elements: [.orbit(.target, W(0, 0.9), count: 10, shape: .star), .volley(W(0.2, 0.9), count: 8, shape: .star, path: .sky, size: 1.1),
                       .trail(W(0.6, 1.15)), .zdome(at: 1.15, size: 1.0)],
            tint: 0x2A0A1E, tintAmount: 0.35, flash: 1.15, pose: .dash, poseWindow: W(0.6, 1.39)),

        // Each Pokémon's own.
        "catastropika": MoveFXRecipe(
            palette: L.electric, duration: 2.3, impact: 1.15,
            elements: [.aura(.user, W(0, 0.6)), .bolts(W(0, 0.5), count: 2), .trail(W(0.55, 1.15)),
                       .bolts(W(1.1, 1.8), count: 4), .zdome(at: 1.15, size: 1.15)],
            tint: 0x05081E, tintAmount: 0.55, flash: 1.15, shake: 1.15, pose: .dash, poseWindow: W(0.55, 1.41)),
        "10000000-volt-thunderbolt": MoveFXRecipe(
            palette: [0xFFFFF2, 0xFFF36B, 0xFF5FA2, 0x3FD5FF, 0x5BE37D, 0xB47BFF], duration: 2.3, impact: 1.2,
            elements: [.charge(.user, W(0, 0.65), size: 1.4), .beam(W(0.6, 1.6), width: 1.7, style: .pulse),
                       .bolts(W(1.05, 1.75), count: 5), .zdome(at: 1.2, size: 1.05)],
            tint: 0x05081E, tintAmount: 0.55, flash: 1.2, shake: 1.2),
        "stoked-sparksurfer": MoveFXRecipe(
            palette: [0xFFFFF2, 0xFFE36B, 0xFF9A3C, 0x4FC3FF], duration: 2.2, impact: 1.1,
            elements: [.streaks(.user, W(0, 0.6)), .trail(W(0.45, 1.1)), .bolts(W(0.95, 1.5), count: 3),
                       .zdome(at: 1.1, size: 1.0)],
            tint: 0x0A0A1E, tintAmount: 0.45, flash: 1.1, pose: .dash, poseWindow: W(0.5, 1.36)),
        "pulverizing-pancake": MoveFXRecipe(
            palette: normal, duration: 2.3, impact: 1.3,
            elements: [.rings(.target, W(0.4, 1.3), count: 3, inward: true, travel: false, size: 1.3),
                       .burst(.target, at: 1.3, size: 1.5), .zdome(at: 1.3, size: 1.3)],
            tint: 0x14100A, tintAmount: 0.4, flash: 1.3, shake: 1.3, pose: .ascend, poseWindow: W(0.05, 2.2)),
        "genesis-supernova": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFC2EA, 0xFF7AD9, 0x9B4DFF, 0x5FD8FF], duration: 2.3, impact: 1.25,
            elements: [.charge(.user, W(0, 0.7), size: 1.5), .rings(.user, W(0.4, 1.0), count: 3, inward: false, travel: false, size: 1.2),
                       .beam(W(0.75, 1.6), width: 1.9, style: .pulse), .zdome(at: 1.25, size: 1.25)],
            tint: 0x1A0528, tintAmount: 0.55, flash: 1.25, shake: 1.25),
        "sinister-arrow-raid": MoveFXRecipe(
            palette: [0xFFFFFF, 0xB8FFCF, 0x4FA86B, 0x2E1A57], duration: 2.2, impact: 1.2,
            elements: [.streaks(.user, W(0, 0.4)), .volley(W(0.3, 1.2), count: 14, shape: .arrow, path: .sky, size: 1.3),
                       .zdome(at: 1.2, size: 1.0)],
            tint: 0x0A0514, tintAmount: 0.55, flash: 1.2, pose: .ascend, poseWindow: W(0.05, 2.1)),
        "malicious-moonsault": MoveFXRecipe(
            palette: [0xFFF0D6, 0xFF7A1A, 0x9E1B3A, 0x2A0A14], duration: 2.3, impact: 1.3,
            elements: [.aura(.user, W(0, 0.5)), .rings(.target, W(0.4, 1.3), count: 3, inward: true, travel: false, size: 1.2),
                       .burst(.target, at: 1.3, size: 1.4), .zdome(at: 1.3, size: 1.15)],
            tint: 0x14050A, tintAmount: 0.5, flash: 1.3, shake: 1.3, pose: .ascend, poseWindow: W(0.25, 2.2)),
        "oceanic-operetta": MoveFXRecipe(
            palette: [0xFFFFFF, 0xBDF2FF, 0x4FB8FF, 0xFF8AD8], duration: 2.3, impact: 1.25,
            elements: [.orbit(.user, W(0, 0.7), count: 8, shape: .star), .charge(.target, W(0.15, 1.25), size: 2.4),
                       .rings(.target, W(0.6, 1.25), count: 3, inward: true, travel: false, size: 1.0), .zdome(at: 1.25, size: 1.15)],
            tint: 0x021030, tintAmount: 0.45, flash: 1.25),
        "splintered-stormshards": MoveFXRecipe(
            palette: [0xFFF6E6, 0xFFC27A, 0xC7742E, 0x5E3424], duration: 2.2, impact: 1.05,
            elements: [.aura(.user, W(0, 0.5)), .pillars(.target, W(0.25, 1.7), count: 7, kind: .rock, height: 2.1),
                       .zdome(at: 1.05, size: 1.05)],
            tint: 0x1E0F05, tintAmount: 0.45, flash: 1.05, shake: 1.05),
        "lets-snuggle-forever": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE36B, 0xB8862E, 0x2A1A0A], duration: 2.2, impact: 1.2,
            elements: [.charge(.target, W(0, 0.6), size: 1.6), .vortex(.target, W(0.3, 1.25), shape: .star),
                       .burst(.target, at: 1.2, size: 1.2), .zdome(at: 1.2, size: 1.0)],
            tint: 0x000000, tintAmount: 0.55, flash: 1.2, shake: 1.2),
        "clangorous-soulblaze": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE38A, 0xFF9A3C, 0x6A4BFF], duration: 2.2, impact: 1.2,
            elements: [.aura(.user, W(0, 0.9)), .rings(.user, W(0.2, 0.8), count: 3, inward: false, travel: false, size: 1.2),
                       .rings(.user, W(0.55, 1.2), count: 5, inward: false, travel: true, size: 1.0), .zdome(at: 1.2, size: 1.1)],
            tint: 0x0A0520, tintAmount: 0.5, flash: 1.2, shake: 1.2),
        "guardian-of-alola": MoveFXRecipe(
            palette: L.holy, duration: 2.3, impact: 1.3,
            elements: [.aura(.user, W(0, 0.8)), .rings(.target, W(0.3, 1.2), count: 3, inward: true, travel: false, size: 1.3),
                       .volley(W(0.6, 1.3), count: 1, shape: .orb, path: .sky, size: 4.5), .zdome(at: 1.3, size: 1.3)],
            tint: 0x14100A, tintAmount: 0.45, flash: 1.3, shake: 1.3),
        "soul-stealing-7-star-strike": MoveFXRecipe(
            palette: [0xFFFFFF, 0xB8FFCF, 0x4FCF8A, 0x1A0A1E], duration: 2.3, impact: 1.25,
            elements: [.rings(.target, W(0, 0.6), count: 2, inward: true, travel: false, size: 1.2),
                       .volley(W(0.25, 1.15), count: 7, shape: .star, path: .straight, size: 1.4),
                       .slashes(W(1.0, 1.5), kind: .claw), .zdome(at: 1.25, size: 1.1)],
            tint: 0x000000, tintAmount: 0.6, flash: 1.25, shake: 1.25),
        "searing-sunraze-smash": MoveFXRecipe(
            palette: L.sun, duration: 2.3, impact: 1.2,
            elements: [.charge(.user, W(0, 0.6), size: 1.5), .aura(.user, W(0.2, 0.8)), .trail(W(0.6, 1.2)),
                       .zdome(at: 1.2, size: 1.2)],
            tint: 0x1E0F02, tintAmount: 0.5, flash: 1.2, shake: 1.2, pose: .dash, poseWindow: W(0.6, 1.46)),
        "menacing-moonraze-maelstrom": MoveFXRecipe(
            palette: L.moon, duration: 2.3, impact: 1.25,
            elements: [.charge(.user, W(0, 0.7), size: 1.5), .beam(W(0.7, 1.65), width: 2.0, style: .pulse),
                       .zdome(at: 1.25, size: 1.2)],
            tint: 0x05051E, tintAmount: 0.6, flash: 1.25, shake: 1.25),
        "light-that-burns-the-sky": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFF4C2, 0xFFD24A, 0x5FD8FF, 0xB47BFF], duration: 2.4, impact: 1.3,
            elements: [.rings(.user, W(0, 0.8), count: 4, inward: true, travel: false, size: 1.4), .charge(.user, W(0.1, 0.85), size: 2.0),
                       .beam(W(0.8, 1.75), width: 2.2, style: .solid), .zdome(at: 1.3, size: 1.35)],
            tint: 0x05051E, tintAmount: 0.6, flash: 1.3, shake: 1.3),
    ]
}
