//
//  MegaEvolutionFX.swift
//  PokeNotch
//
//  The Mega Evolution sequence, as in X & Y. The Pokémon reacts to the Key Stone
//  (a rainbow aura, spinning rays, light rising off it). Streams of light pour into
//  it until it glows white. A shell of light closes around it, trembles and cracks.
//  Then it bursts out in its Mega form: a flash, flying shards, a shock wave, the
//  arena shaking and the Mega emblem over its head.
//
//  The timing is pure value logic (MegaTimeline, unit tested); the views only draw
//  it, on a TimelineView that runs only while a sequence plays.
//

import SwiftUI

/// One Mega Evolution playing on screen.
nonisolated struct MegaScene: Equatable, Sendable {
    let start: Date
    /// Reduce Motion: twice as fast, without particles or shaking.
    var reduced = false

    /// Seconds into the sequence, on its own 1× clock.
    func time(at date: Date) -> Double {
        max(0, date.timeIntervalSince(start)) * (reduced ? 2 : 1)
    }
}

nonisolated enum MegaTimeline {
    /// The Pokémon reacts to the Key Stone.
    static let reactEnd = 1.0
    /// Light has poured in and it glows white.
    static let chargeEnd = 1.9
    /// The shell of light starts closing around it.
    static let shellStart = 1.75
    /// The shell cracks.
    static let crackStart = 2.2
    /// It bursts out in its Mega form: the moment the sprite changes.
    static let reveal = 2.5
    static let end = 3.7

    /// Real seconds from the start to the burst.
    static func revealDelay(reduced: Bool) -> Double { reveal / (reduced ? 2 : 1) }
    static func endDelay(reduced: Bool) -> Double { end / (reduced ? 2 : 1) }

    static func isRevealed(_ t: Double) -> Bool { t >= reveal }

    /// How white the Pokémon is drawn: 0 = itself, 1 = a white silhouette.
    static func whiteness(_ t: Double) -> Double {
        switch t {
        case ..<reactEnd:
            // A soft pulse while it reacts.
            return 0.18 * clamp01(t / 0.4) * (0.6 + 0.4 * sin(t * 2 * .pi * 3))
        case ..<chargeEnd:
            return 0.2 + 0.8 * easeInOut((t - reactEnd) / (chargeEnd - reactEnd))
        case ..<reveal:
            return 1
        case ..<(reveal + 0.6):
            // The Mega form comes out glowing and settles into its colors.
            return 1 - easeOut((t - reveal) / 0.6)
        default:
            return 0
        }
    }

    /// The Pokémon's size: it shrinks inside the shell and pops out of it.
    static func scale(_ t: Double) -> Double {
        if t < shellStart { return 1 }
        if t < reveal { return 1 - 0.14 * easeInOut((t - shellStart) / 0.4) }
        let d = t - reveal
        return 1 + 0.24 * exp(-7 * d) * cos(16 * d)
    }

    /// The shell's shiver, sideways, in points (stronger as it cracks).
    static func tremble(_ t: Double) -> Double {
        guard t >= 2.05, t < reveal else { return 0 }
        return sin(t * 75) * (0.8 + 1.6 * clamp01((t - 2.05) / (reveal - 2.05)))
    }

    /// How dark the arena goes around it (opacity of black).
    static func dim(_ t: Double) -> Double {
        if t < reveal { return 0.5 * easeInOut(t / 0.8) }
        return 0.5 * (1 - easeInOut((t - reveal) / 0.9))
    }

    /// The white flash of the burst.
    static func flash(_ t: Double) -> Double {
        guard t >= reveal else { return 0 }
        let k = 1 - clamp01((t - reveal) / 0.55)
        return 0.95 * k * k
    }

    /// The arena's shake at the burst, sideways, in points.
    static func shake(_ t: Double) -> Double {
        guard t >= reveal, t < reveal + 0.35 else { return 0 }
        let d = t - reveal
        return sin(d * 95) * 5 * (1 - d / 0.35)
    }

    // MARK: Curves

    static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
    static func easeInOut(_ x: Double) -> Double { let x = clamp01(x); return x * x * (3 - 2 * x) }
    static func easeOut(_ x: Double) -> Double { let x = clamp01(x); return 1 - (1 - x) * (1 - x) }
    /// Overshoots a little before settling (the shell snapping shut, the emblem popping).
    static func easeOutBack(_ x: Double) -> Double {
        let x = clamp01(x), c = 1.7
        return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2)
    }
}

// MARK: - Drawing

enum MegaFX {
    /// The Key Stone's rainbow.
    static let rainbow: [Color] = [
        Color(hex: 0xFF5FA2), Color(hex: 0xFF9F43), Color(hex: 0xFFE14D), Color(hex: 0x5BE37D),
        Color(hex: 0x3FD5FF), Color(hex: 0x6C8CFF), Color(hex: 0xB47BFF),
    ]

    static func color(_ i: Int) -> Color {
        rainbow[((i % rainbow.count) + rainbow.count) % rainbow.count]
    }

    static var ring: Gradient { Gradient(colors: rainbow + [rainbow[0]]) }

    /// A fixed pseudo-random number in 0..<1 for particle `i` (the same every frame).
    nonisolated static func noise(_ i: Int, _ salt: Double) -> Double {
        let x = sin(Double(i) * 12.9898 + salt * 78.233) * 43758.5453
        return x - x.rounded(.down)
    }

    static func point(_ c: CGPoint, _ angle: Double, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: c.x + CGFloat(cos(angle)) * radius, y: c.y + CGFloat(sin(angle)) * radius)
    }

    /// A pixel: whole points, so it stays crisp like the DS.
    static func pixel(_ p: CGPoint, _ size: CGFloat) -> Path {
        Path(CGRect(x: (p.x - size / 2).rounded(), y: (p.y - size / 2).rounded(), width: size, height: size))
    }

    /// A four-pointed twinkle.
    static func twinkle(_ c: CGPoint, arm: CGFloat) -> Path {
        var p = Path()
        let w = max(1, arm * 0.22)
        p.move(to: CGPoint(x: c.x, y: c.y - arm))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y - w))
        p.addLine(to: CGPoint(x: c.x + arm, y: c.y))
        p.addLine(to: CGPoint(x: c.x + w, y: c.y + w))
        p.addLine(to: CGPoint(x: c.x, y: c.y + arm))
        p.addLine(to: CGPoint(x: c.x - w, y: c.y + w))
        p.addLine(to: CGPoint(x: c.x - arm, y: c.y))
        p.addLine(to: CGPoint(x: c.x - w, y: c.y - w))
        p.closeSubpath()
        return p
    }

    // MARK: Behind the Pokémon: aura and rays

    static func drawBehind(_ ctx: GraphicsContext, size: CGSize, t: Double, creature s: CGFloat, reduced: Bool) {
        typealias T = MegaTimeline
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let aura = t < T.reveal ? T.clamp01(t / 0.5) * (t < T.chargeEnd ? 0.8 : 1) : 1 - T.clamp01((t - T.reveal) / 0.8)
        guard aura > 0 else { return }

        // Rays turning slowly behind it, like the games' light pillars.
        if !reduced {
            let rays = 12
            let length = s * (1.15 + 0.2 * CGFloat(sin(t * 3)))
            for i in 0..<rays {
                let a = t * 0.9 + Double(i) / Double(rays) * 2 * .pi
                var ray = Path()
                ray.move(to: c)
                ray.addLine(to: point(c, a - 0.09, length))
                ray.addLine(to: point(c, a + 0.09, length))
                ray.closeSubpath()
                ctx.fill(ray, with: .radialGradient(Gradient(colors: [color(i).opacity(0.6 * aura), color(i).opacity(0)]),
                                                    center: c, startRadius: s * 0.15, endRadius: length))
            }
        }

        // The aura: white at heart, its edge running through the rainbow.
        var glow = ctx
        glow.addFilter(.blur(radius: max(2, s * 0.08)))
        let r = s * 0.66 * (1 + 0.07 * CGFloat(sin(t * 2 * .pi * 2.2)))
        let hue = color(Int(t * 3))
        glow.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                  with: .radialGradient(Gradient(colors: [.white.opacity(0.85 * aura), hue.opacity(0.6 * aura), hue.opacity(0)]),
                                        center: c, startRadius: 0, endRadius: r))
    }

    // MARK: In front: light, the shell and the burst

    static func drawFront(_ ctx: GraphicsContext, size: CGSize, t: Double, creature s: CGFloat, reduced: Bool) {
        typealias T = MegaTimeline
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var light = ctx
        light.blendMode = .plusLighter

        if !reduced {
            // 1. Light rising off it while it reacts.
            if t < T.chargeEnd {
                let fade = t < T.reactEnd ? T.clamp01(t / 0.3) : 1 - T.clamp01((t - T.reactEnd) / (T.chargeEnd - T.reactEnd))
                for i in 0..<22 {
                    let cycle = (t * (0.6 + noise(i, 1) * 0.8) + noise(i, 2)).truncatingRemainder(dividingBy: 1)
                    let x = c.x + CGFloat(noise(i, 3) - 0.5) * s * 1.1 + CGFloat(sin(t * 3 + Double(i))) * 3
                    let y = c.y + s * 0.5 - CGFloat(cycle) * s * 1.3
                    light.fill(pixel(CGPoint(x: x, y: y), noise(i, 4) > 0.7 ? 3 : 2),
                               with: .color(color(i).opacity(fade * sin(cycle * .pi))))
                }
            }
            // 2. Streams of light spiralling into it: a streak with a bright head.
            if t > 0.85, t < 2.15 {
                for i in 0..<32 {
                    let p = T.clamp01((t - 0.9 - noise(i, 5) * 0.55) / 0.65)
                    guard p > 0, p < 1 else { continue }
                    let a0 = noise(i, 6) * 2 * .pi
                    let r0 = s * CGFloat(1.3 + noise(i, 7) * 0.4)
                    func at(_ q: Double) -> CGPoint {
                        point(c, a0 + q * 2.2, r0 * CGFloat(pow(1 - q, 1.6)) + s * 0.08)
                    }
                    var streak = Path()
                    streak.move(to: at(max(0, p - 0.16)))
                    for k in 1...8 { streak.addLine(to: at(max(0, p - 0.16 + 0.02 * Double(k)))) }
                    let alpha = min(1, p * 4)
                    light.stroke(streak, with: .color(color(i).opacity(0.75 * alpha)),
                                 style: StrokeStyle(lineWidth: 2, lineCap: .square, lineJoin: .miter))
                    light.fill(pixel(at(p), 3), with: .color(Color.white.opacity(alpha)))
                }
            }
        }

        // 3. The shell of light: snaps shut, shivers, cracks.
        if t >= T.shellStart, t < T.reveal {
            let grow = CGFloat(T.easeOutBack((t - T.shellStart) / 0.35))
            let shiver = reduced ? 0 : CGFloat(T.tremble(t)) * 0.6
            let r = max(1, s * 0.6 * grow + shiver)
            let shell = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 1.08, width: 2 * r, height: 2 * r * 1.08))
            ctx.fill(shell, with: .radialGradient(Gradient(colors: [.white, .white.opacity(0.95), PokeColors.megaGlow.opacity(0.9)]),
                                                  center: c, startRadius: 0, endRadius: r))
            ctx.stroke(shell, with: .conicGradient(ring, center: c, angle: .radians(t * 4)), lineWidth: 3)
            if t >= T.crackStart {
                let k = CGFloat(T.clamp01((t - T.crackStart) / (T.reveal - T.crackStart)))
                for i in 0..<6 {
                    var crack = Path()
                    var a = Double(i) / 6 * 2 * .pi + noise(i, 8) * 0.5
                    var p = point(c, a, r * 0.15)
                    crack.move(to: p)
                    for step in 0..<4 {
                        a += (noise(i * 4 + step, 9) - 0.5) * 0.9
                        p = point(p, a, r * 0.22 * k)
                        crack.addLine(to: p)
                    }
                    ctx.stroke(crack, with: .color(color(i)), lineWidth: 1.5)
                }
            }
        }

        // 4. The burst.
        guard t >= T.reveal else { return }
        let d = t - T.reveal
        for i in 0..<3 {
            let p = T.clamp01((d - Double(i) * 0.08) / 0.7)
            guard p > 0, p < 1 else { continue }
            let r = s * CGFloat(0.35 + T.easeOut(p) * (1.25 + 0.35 * Double(i)))
            var ringCtx = ctx
            ringCtx.opacity = 1 - p
            ringCtx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                           with: .conicGradient(ring, center: c, angle: .radians(d * 3 + Double(i))),
                           lineWidth: CGFloat(4 * (1 - p) + 1))
        }
        guard !reduced else { return }
        // The shell's shards, falling as they fly.
        for i in 0..<30 {
            let a = Double(i) / 30 * 2 * .pi + noise(i, 10) * 0.3
            let v = s * CGFloat(1.6 + noise(i, 11) * 1.4)
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * v * CGFloat(d),
                            y: c.y + CGFloat(sin(a)) * v * CGFloat(d) + 1.5 * s * CGFloat(d * d))
            let alpha = 1 - T.clamp01(d / 0.9)
            light.fill(pixel(p, noise(i, 12) > 0.5 ? 4 : 3),
                       with: .color((i % 3 == 0 ? Color.white : color(i)).opacity(alpha)))
        }
        // Twinkles around the new form.
        for i in 0..<9 {
            let life = (d - 0.12 - noise(i, 13) * 0.5) / 0.45
            guard life > 0, life < 1 else { continue }
            let k = sin(life * .pi)
            let p = point(c, noise(i, 14) * 2 * .pi, s * CGFloat(0.5 + noise(i, 15) * 0.6))
            light.fill(twinkle(p, arm: CGFloat(2 + 5 * k)), with: .color(.white.opacity(k)))
        }
    }
}

// MARK: - Views

/// Gives `content` the sequence's time while a scene plays (nil otherwise). The
/// TimelineView is always there, paused when idle, so nothing changes identity.
struct MegaClock<Content: View>: View {
    let scene: MegaScene?
    @ViewBuilder let content: (Double?) -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: scene == nil)) { timeline in
            content(scene.map { $0.time(at: timeline.date) }.flatMap { $0 < MegaTimeline.end ? $0 : nil })
        }
    }
}

/// The Mega Evolution's light, drawn behind or in front of the Pokémon. Sized to
/// `creature` (how tall the Pokémon is drawn) and centered on it.
struct MegaEvolutionEffect: View {
    enum Layer { case behind, front }

    let scene: MegaScene?
    let layer: Layer
    let creature: CGFloat

    var body: some View {
        MegaClock(scene: scene) { t in
            if let t, let scene {
                ZStack {
                    Canvas { ctx, size in
                        switch layer {
                        case .behind: MegaFX.drawBehind(ctx, size: size, t: t, creature: creature, reduced: scene.reduced)
                        case .front: MegaFX.drawFront(ctx, size: size, t: t, creature: creature, reduced: scene.reduced)
                        }
                    }
                    if layer == .front, MegaTimeline.isRevealed(t) { emblem(t - MegaTimeline.reveal) }
                }
                .blendMode(layer == .behind ? .plusLighter : .normal)
            }
        }
        .frame(width: creature * 3.4, height: creature * 3.4)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The Mega emblem rising over its head.
    private func emblem(_ d: Double) -> some View {
        let pop = MegaTimeline.easeOutBack(d / 0.25)
        let fade = 1 - MegaTimeline.clamp01((d - 0.75) / 0.4)
        return MegaEmblem(size: 24, spin: d * 4)
            .shadow(color: .white, radius: 3)
            .shadow(color: PokeColors.megaGlow, radius: 7)
            .scaleEffect(0.3 + 0.7 * pop)
            .opacity(fade)
            .offset(y: -(creature * 0.5 + 18 + 6 * MegaTimeline.easeOut(d / 0.6)))
    }
}

/// The Mega emblem: a sphere of light with a strand of DNA running through it,
/// ringed by the Key Stone's rainbow.
struct MegaEmblem: View {
    var size: CGFloat = 24
    var spin: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [.white, PokeColors.megaGlow, Color(hex: 0xB47BFF)],
                                     center: UnitPoint(x: 0.4, y: 0.35), startRadius: 0, endRadius: size * 0.6))
            Helix()
                .stroke(Color(hex: 0x4C1D95), style: StrokeStyle(lineWidth: max(1.5, size * 0.09), lineCap: .round))
                .frame(width: size * 0.6, height: size * 0.6)
                .rotationEffect(.degrees(-35))
            Circle()
                .strokeBorder(AngularGradient(gradient: MegaFX.ring, center: .center, angle: .radians(spin)),
                              lineWidth: max(2, size * 0.13))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    /// Two strands winding round each other.
    private struct Helix: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            for phase in [0, Double.pi] {
                for i in 0...24 {
                    let u = Double(i) / 24
                    let point = CGPoint(x: rect.minX + rect.width * u,
                                        y: rect.midY + rect.height * 0.3 * CGFloat(sin(u * 2 * .pi + phase)))
                    if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
            }
            return p
        }
    }
}

/// The Pokémon itself during the sequence: it pulses, turns white, shrinks inside
/// the shell and shivers, then pops out.
struct MegaSpriteLook: ViewModifier {
    let scene: MegaScene?

    func body(content: Content) -> some View {
        MegaClock(scene: scene) { t in
            content
                .brightness(t.map(MegaTimeline.whiteness) ?? 0)
                .scaleEffect(CGFloat(t.map(MegaTimeline.scale) ?? 1), anchor: .bottom)
                .offset(x: scene?.reduced == false ? CGFloat(t.map(MegaTimeline.tremble) ?? 0) : 0)
        }
    }
}

/// The whole scene's light: dark while it gathers power, white at the burst.
struct MegaSceneLight: View {
    enum Layer { case dim, flash }

    let scene: MegaScene?
    let layer: Layer

    var body: some View {
        MegaClock(scene: scene) { t in
            let value = t.map { layer == .dim ? MegaTimeline.dim($0) : MegaTimeline.flash($0) } ?? 0
            (layer == .dim ? Color.black : Color.white).opacity(value)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Shakes the whole scene at the burst.
struct MegaShake: ViewModifier {
    let scene: MegaScene?

    func body(content: Content) -> some View {
        MegaClock(scene: scene) { t in
            content.offset(x: scene?.reduced == false ? CGFloat(t.map(MegaTimeline.shake) ?? 0) : 0)
        }
    }
}
