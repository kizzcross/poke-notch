//
//  BattleStage.swift
//  PokeNotch
//
//  Where a battle happens, when it isn't a gym: a town under attack by an evil team,
//  a Pokémon out of control, the World Championship's stadium. The arena dresses up
//  for it (BattleStageLayer) and a wild Pokémon attacks instead of a trainer
//  challenging you.
//

import SwiftUI

nonisolated enum BattleStage: Sendable, Equatable {
    /// Saving a town from an evil team (its name and color).
    case villains(team: String, color: UInt)
    /// A Pokémon out of control.
    case rogue(RogueKind)
    /// The World Championship (and its qualifier), shown like a TV broadcast.
    case worlds(WorldsBroadcast)

    /// No trainer: the Pokémon attacks you.
    var isWild: Bool {
        if case .rogue = self { return true }
        return false
    }

    /// "The raging Gyarados attacked!"
    func wildLine(_ name: String) -> String {
        guard case let .rogue(kind) = self else { return "\(name) attacked!" }
        return "The \(kind.label) \(name) attacked!"
    }
}

/// What a World Championship broadcast shows: the round, the city, and the two
/// trainers on the scoreboard (your side first).
nonisolated struct WorldsBroadcast: Sendable, Equatable {
    nonisolated struct Side: Sendable, Equatable {
        let name: String
        let sprite: String
        /// Their seed (1 = the best), 0 when it doesn't matter.
        let seed: Int
        var isYou = false
    }

    /// "Quarterfinals", "Qualifier · Round 2".
    let round: String
    /// "Mesagoza".
    let venue: String
    let final: Bool
    /// Your side (bottom-left) and the other (top-right).
    let left: Side
    let right: Side
}

// MARK: - The arena, dressed for it

/// Drawn over the battle background, under the Pokémon.
struct BattleStageLayer: View {
    let stage: BattleStage
    /// Where the opponent stands (its aura).
    let opponent: CGPoint
    let reduced: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                switch stage {
                case let .villains(_, color):
                    VillainHaze(color: Color(hex: color), reduced: reduced)
                case let .rogue(kind):
                    RogueAura(color: Color(hex: kind.aura), reduced: reduced)
                        .frame(width: 150, height: 150)
                        .position(opponent)
                case let .worlds(show):
                    StadiumFlashes(final: show.final, reduced: reduced)
                        .frame(width: w, height: h * 0.5)
                        .position(x: w / 2, y: h * 0.25)
                }
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
    }
}

/// The plate in the arena's corner: "TEAM ROCKET", "RAGING", "WORLDS · FINAL".
struct BattleStagePlate: View {
    let stage: BattleStage

    var body: some View {
        Text(label.uppercased())
            .font(.poke(8)).tracking(0.8)
            .foregroundStyle(.white)
            .pokeTextShadow()
            .padding(.horizontal, 12).padding(.vertical, 3)
            .background(SlantedShape(slant: 0.5).fill(color))
            .allowsHitTesting(false)
    }

    private var label: String {
        switch stage {
        case let .villains(team, _): team
        case let .rogue(kind): kind == .rogueMega ? "Out of control" : kind.label
        case let .worlds(show): "Worlds \(show.venue) · \(show.round)"
        }
    }

    private var color: Color {
        switch stage {
        case let .villains(_, color): Color(hex: color)
        case let .rogue(kind): Color(hex: kind.aura).opacity(0.95)
        case .worlds: Color(hex: 0x1D4ED8)
        }
    }
}

/// An evil team in town: smoke drifting at the edges, their color in the air.
private struct VillainHaze: View {
    let color: Color
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: reduced ? 60 : 9, curve: .linear) { p in
            Canvas { ctx, size in
                // Their color at the edges, like an alarm light.
                let pulse = 0.5 + 0.5 * sin(p * .pi * 4)
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .radialGradient(Gradient(colors: [.clear, color.opacity(0.16 + 0.1 * pulse)]),
                                               center: CGPoint(x: size.width / 2, y: size.height * 0.45),
                                               startRadius: size.width * 0.25, endRadius: size.width * 0.75))
                // Smoke rising from the ground, left and right: soft, not blobs.
                ctx.addFilter(.blur(radius: 7))
                for i in 0..<9 {
                    let seed = Double(i) * 0.37
                    let t = (p + seed).truncatingRemainder(dividingBy: 1)
                    let left = i % 2 == 0
                    let x = left ? size.width * (0.02 + 0.05 * Double(i % 3)) : size.width * (0.98 - 0.05 * Double(i % 3))
                    let y = size.height * (1.0 - 0.75 * t)
                    let r = 10 + 22 * t
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(Color(white: 0.16).opacity(0.3 * (1 - t))))
                }
            }
        }
    }
}

/// A Pokémon out of control: its color pulsing around it, sparks rising.
struct RogueAura: View {
    let color: Color
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: reduced ? 8 : 1.6, curve: .linear) { p in
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let pulse = 0.5 + 0.5 * sin(p * .pi * 2)
                let r = size.width * (0.36 + 0.06 * pulse)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                         with: .radialGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0.18), .clear]),
                                               center: c, startRadius: 4, endRadius: r))
                // Square sparks, like the DS.
                for i in 0..<10 {
                    let t = (p + Double(i) / 10).truncatingRemainder(dividingBy: 1)
                    let angle = Double(i) * 2.4
                    let x = c.x + CGFloat(cos(angle)) * size.width * 0.3
                    let y = c.y + size.height * 0.3 - CGFloat(t) * size.height * 0.6
                    let s: CGFloat = i % 3 == 0 ? 4 : 3
                    ctx.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(color.opacity(1 - t)))
                }
            }
        }
    }
}

/// The stadium's stands: camera flashes going off in the dark.
struct StadiumFlashes: View {
    let final: Bool
    let reduced: Bool

    var body: some View {
        // Loops every few seconds: a new set of flashes each quarter second.
        LoopingPhase(period: reduced ? 24 : 6, curve: .linear) { p in
            let tick = Int(p * 24)
            Canvas { ctx, size in
                let count = final ? 7 : 4
                for i in 0..<count {
                    var rng = SeededGenerator(seed: UInt64(tick &* 31 &+ i &* 977))
                    let x = CGFloat(rng.next() % 1000) / 1000 * size.width
                    let y = CGFloat(rng.next() % 1000) / 1000 * size.height * 0.7
                    let s: CGFloat = rng.next() % 3 == 0 ? 3 : 2
                    ctx.fill(Path(ellipseIn: CGRect(x: x - s * 2, y: y - s * 2, width: s * 4, height: s * 4)),
                             with: .color(.white.opacity(0.18)))
                    ctx.fill(Path(CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s)), with: .color(.white.opacity(0.9)))
                }
            }
        }
    }
}
