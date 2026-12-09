//
//  DynamaxFX.swift
//  PokeNotch
//
//  How Dynamax looks in the arena: red energy surging up from the Pokémon while it
//  grows, dark red clouds over the field while a giant is out, a red outline on the
//  giant itself — plus the weather and terrain that Max Moves leave behind. Drawn
//  with Canvas on a TimelineView (no repeating animations).
//

import SwiftUI

nonisolated struct DynamaxScene: Equatable, Sendable {
    let start: Date
    let side: BattleSide
    /// Reduce Motion: twice as fast, fewer sparks.
    var reduced = false

    func time(at date: Date) -> Double { max(0, date.timeIntervalSince(start)) * (reduced ? 2 : 1) }
}

nonisolated enum DynamaxTimeline {
    /// Seconds of red energy before the Pokémon grows.
    static let grow = 1.1
    static let end = 2.6

    static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
}

enum DynamaxColors {
    static let energy = Color(hex: 0xFF2D55)
    static let deep = Color(hex: 0xBE123C)
    static let cloud = Color(hex: 0x4C0519)
}

/// The red energy column while a Pokémon Dynamaxes: it rises from its feet, sparks
/// spiral up, and a ring bursts out when it grows.
struct DynamaxEnergy: View {
    let scene: DynamaxScene?
    /// Where its feet are, and how tall the column gets.
    let feet: CGPoint
    let height: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: scene == nil)) { timeline in
            Canvas { ctx, _ in
                guard let scene else { return }
                let t = scene.time(at: timeline.date)
                guard t < DynamaxTimeline.end else { return }
                draw(ctx, t: t, reduced: scene.reduced)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: GraphicsContext, t: Double, reduced: Bool) {
        let rise = DynamaxTimeline.clamp01(t / 0.6)
        let fade = 1 - DynamaxTimeline.clamp01((t - 1.9) / 0.7)
        let top = feet.y - height * rise
        // The column: a wide soft band and a bright core.
        for (width, color, alpha) in [(height * 0.55, DynamaxColors.deep, 0.35), (height * 0.22, DynamaxColors.energy, 0.7),
                                      (height * 0.07, Color.white, 0.8)] {
            let rect = CGRect(x: feet.x - width / 2, y: top, width: width, height: feet.y - top)
            ctx.fill(Path(roundedRect: rect, cornerRadius: width / 2), with: .color(color.opacity(alpha * fade)))
        }
        // Sparks spiraling up.
        let count = reduced ? 8 : 22
        for i in 0..<count {
            let seed = Double(i) * 0.6180339
            let phase = (t * 0.9 + seed).truncatingRemainder(dividingBy: 1)
            let angle = (seed * 6.283) + t * 5
            let x = feet.x + CGFloat(cos(angle)) * height * 0.22 * CGFloat(1 - phase * 0.5)
            let y = feet.y - height * CGFloat(phase)
            let size = CGFloat(2 + (i % 3))
            ctx.fill(Path(CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size)),
                     with: .color((i % 4 == 0 ? Color.white : DynamaxColors.energy).opacity(fade)))
        }
        // The burst when it grows.
        let burst = t - DynamaxTimeline.grow
        if burst > 0, burst < 0.8 {
            let r = height * 0.3 + height * 0.9 * CGFloat(burst / 0.8)
            let center = CGPoint(x: feet.x, y: feet.y - height * 0.45)
            let ring = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r * 0.8, width: r * 2, height: r * 1.6))
            ctx.stroke(ring, with: .color(DynamaxColors.energy.opacity(1 - burst / 0.8)), lineWidth: 4)
        }
    }
}

/// Dark red clouds rolling over the field while a giant is out (Sword & Shield's
/// Dynamax sky): puffs of dark crimson with a red-lit underside.
struct DynamaxClouds: View {
    let reduced: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: reduced)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let span = Double(size.width + 160)
                for i in 0..<7 {
                    let x = CGFloat((t * (5 + FXNoise.value(i, 1) * 4) + FXNoise.value(i, 2) * span)
                        .truncatingRemainder(dividingBy: span)) - 80
                    let y = CGFloat(FXNoise.value(i, 3)) * size.height * 0.35
                    let scale = CGFloat(0.7 + FXNoise.value(i, 4) * 0.5)
                    cloud(ctx, at: CGPoint(x: x, y: y), scale: scale)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One cloud: three puffs, a red rim underneath, a dark body on top.
    private func cloud(_ ctx: GraphicsContext, at p: CGPoint, scale s: CGFloat) {
        let puffs: [(dx: CGFloat, dy: CGFloat, r: CGFloat)] = [(-18, 2, 10), (0, -3, 14), (19, 3, 9)]
        for puff in puffs {
            let r = puff.r * s
            let rim = CGRect(x: p.x + puff.dx * s - r, y: p.y + puff.dy * s - r + 2.5, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: rim), with: .color(DynamaxColors.energy.opacity(0.55)))
        }
        for puff in puffs {
            let r = puff.r * s
            let body = CGRect(x: p.x + puff.dx * s - r, y: p.y + puff.dy * s - r, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: body), with: .color(DynamaxColors.cloud.opacity(0.92)))
        }
    }
}

/// Cheap repeatable noise for particles (no lines or patterns).
enum FXNoise {
    static func value(_ i: Int, _ k: Int) -> Double {
        let x = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453
        return x - x.rounded(.down)
    }
}

/// The giant's red outline and glow.
struct DynamaxOutline: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content
                .shadow(color: DynamaxColors.energy, radius: 0, x: 1.5, y: 0)
                .shadow(color: DynamaxColors.energy, radius: 0, x: -1.5, y: 0)
                .shadow(color: DynamaxColors.energy, radius: 0, x: 0, y: -1.5)
                .shadow(color: DynamaxColors.deep.opacity(0.8), radius: 6)
        } else {
            content
        }
    }
}

/// Rain, harsh sun, sandstorm or hail over the arena, and the terrain's sparkles on
/// the ground.
struct BattleFieldLayer: View {
    let weather: BattleWeather?
    let terrain: BattleTerrain?
    let reduced: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduced || (weather == nil && terrain == nil))) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                if let weather { draw(weather, ctx, size: size, t: t) }
                if let terrain { draw(terrain, ctx, size: size, t: t) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ weather: BattleWeather, _ ctx: GraphicsContext, size: CGSize, t: Double) {
        switch weather {
        case .sun:
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xFDBA74).opacity(0.14)))
            for i in 0..<4 {
                var ray = Path()
                let x = CGFloat(i) * size.width * 0.22 + 10
                ray.move(to: CGPoint(x: x, y: 0))
                ray.addLine(to: CGPoint(x: x + 26, y: 0))
                ray.addLine(to: CGPoint(x: x + 70, y: size.height))
                ray.addLine(to: CGPoint(x: x + 50, y: size.height))
                ray.closeSubpath()
                ctx.fill(ray, with: .color(Color(hex: 0xFEF3C7).opacity(0.10 + 0.04 * sin(t * 2 + Double(i)))))
            }
        case .rain:
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x1E3A8A).opacity(0.12)))
            for i in 0..<46 {
                let y = CGFloat(((t * (1.4 + FXNoise.value(i, 1) * 0.5) + FXNoise.value(i, 2)).truncatingRemainder(dividingBy: 1)))
                    * (size.height + 20) - 10
                let x = CGFloat(FXNoise.value(i, 3)) * (size.width + 40) - 20 + (size.height - y) * 0.25
                var drop = Path()
                drop.move(to: CGPoint(x: x, y: y))
                drop.addLine(to: CGPoint(x: x - 3, y: y + 10))
                ctx.stroke(drop, with: .color(Color(hex: 0xBFDBFE).opacity(0.55)), lineWidth: 1)
            }
        case .sand:
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xD6B27C).opacity(0.18)))
            for i in 0..<40 {
                let seed = FXNoise.value(i, 4) * 6
                let x = CGFloat(((t * (0.7 + FXNoise.value(i, 1) * 0.4) + FXNoise.value(i, 2)).truncatingRemainder(dividingBy: 1)))
                    * (size.width + 20) - 10
                let y = CGFloat(FXNoise.value(i, 3)) * size.height
                ctx.fill(Path(CGRect(x: x, y: y + CGFloat(sin(t * 3 + seed * 9)) * 4, width: 2, height: 2)),
                         with: .color(Color(hex: 0xFDE68A).opacity(0.7)))
            }
        case .hail:
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0xE0F2FE).opacity(0.10)))
            for i in 0..<26 {
                let y = CGFloat(((t * (0.7 + FXNoise.value(i, 1) * 0.3) + FXNoise.value(i, 2)).truncatingRemainder(dividingBy: 1)))
                    * (size.height + 10) - 5
                let x = CGFloat(FXNoise.value(i, 3)) * size.width
                ctx.fill(Path(CGRect(x: x, y: y, width: 3, height: 3)), with: .color(.white.opacity(0.85)))
            }
        }
    }

    private func draw(_ terrain: BattleTerrain, _ ctx: GraphicsContext, size: CGSize, t: Double) {
        let color: Color = switch terrain {
        case .electric: Color(hex: 0xFACC15)
        case .grassy: Color(hex: 0x4ADE80)
        case .psychic: Color(hex: 0xF472B6)
        case .misty: Color(hex: 0xFBCFE8)
        }
        let ground = size.height * 0.7
        ctx.fill(Path(CGRect(x: 0, y: ground, width: size.width, height: size.height - ground)), with: .color(color.opacity(0.12)))
        for i in 0..<18 {
            let seed = FXNoise.value(i, 4) * 6
            let x = CGFloat(FXNoise.value(i, 1)) * size.width
            let y = ground + CGFloat(FXNoise.value(i, 2)) * (size.height - ground)
            let twinkle = 0.3 + 0.7 * abs(sin(t * 2.5 + seed * 11))
            ctx.fill(Path(CGRect(x: x, y: y, width: 2, height: 2)), with: .color(color.opacity(twinkle)))
        }
    }
}
