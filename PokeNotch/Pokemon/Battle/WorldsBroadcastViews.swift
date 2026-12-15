//
//  WorldsBroadcastViews.swift
//  PokeNotch
//
//  A World Championship battle looks like it's on TV: the scoreboard at the top
//  (LIVE, the city and the round, both trainers' faces and seeds, how many Pokémon
//  each has left), the front rows of the stands along the bottom jumping at the
//  big moments, and camera flashes going off at every knockout.
//

import SwiftUI

/// The TV scoreboard.
struct WorldsScoreBug: View {
    let show: WorldsBroadcast
    /// Pokémon still standing on each side.
    let left: Int
    let right: Int
    let reduced: Bool

    static let width: CGFloat = 206

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                LoopingPhase(period: 1.2, curve: .linear, active: !reduced) { p in
                    HStack(spacing: 2) {
                        Rectangle().fill(.white).frame(width: 3, height: 3).opacity(p < 0.5 || reduced ? 1 : 0.25)
                        Text("LIVE").font(.poke(6.5)).tracking(0.5).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 4).frame(height: 9)
                    .background(SlantedShape(slant: 0.4).fill(PokeGameColors.fight))
                }
                Text("\(show.venue) · \(show.round)".uppercased())
                    .font(.poke(6.5)).tracking(0.5).foregroundStyle(show.final ? PokeUI.gold : Color(hex: 0xBFD3FF))
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text("WORLDS").font(.poke(6.5)).tracking(0.6).foregroundStyle(PokeUI.gold)
            }
            .padding(.horizontal, 4)
            .frame(height: 11)
            .background(Color(hex: 0x081026).opacity(0.92))
            HStack(spacing: 0) {
                side(show.left, trailing: false)
                score
                side(show.right, trailing: true)
            }
            .frame(height: 20)
            .background(LinearGradient(colors: [Color(hex: 0x1B2C63), Color(hex: 0x111C44)], startPoint: .top, endPoint: .bottom)
                .opacity(0.94))
        }
        .frame(width: Self.width)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 0, x: 1.5, y: 1.5)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(show.left.name) \(left), \(show.right.name) \(right). \(show.round), \(show.venue)")
    }

    private func side(_ s: WorldsBroadcast.Side, trailing: Bool) -> some View {
        HStack(spacing: 3) {
            if !trailing { face(s) }
            VStack(alignment: trailing ? .trailing : .leading, spacing: -1) {
                Text(s.isYou ? "YOU" : s.name.uppercased())
                    .font(.poke(8)).foregroundStyle(s.isYou ? PokeUI.gold : .white)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if s.seed > 0 {
                    Text("#\(s.seed)").font(.poke(6.5).monospacedDigit()).foregroundStyle(Color(hex: 0x9FB2E0))
                }
            }
            if trailing { face(s) }
        }
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)
    }

    /// The trainer's head, cut from their sprite like a TV graphic.
    private func face(_ s: WorldsBroadcast.Side) -> some View {
        TrainerSprite(id: s.sprite, flipped: false, figureHeight: 46)
            .frame(width: 18, height: 46, alignment: .top)
            .frame(width: 18, height: 17, alignment: .top)
            .clipped()
            .background(Color(hex: 0x2A3D7E))
            .overlay(Rectangle().strokeBorder(s.isYou ? PokeUI.gold : Color.white.opacity(0.35), lineWidth: 1))
    }

    private var score: some View {
        HStack(spacing: 3) {
            number(left)
            Text("–").font(.poke(9)).foregroundStyle(.white.opacity(0.7))
            number(right)
        }
        .padding(.horizontal, 5)
        .frame(height: 20)
        .background(Color(hex: 0x0A1230))
        .help("Pokémon each trainer has left")
    }

    private func number(_ n: Int) -> some View {
        Text("\(n)").font(.poke(12).monospacedDigit()).foregroundStyle(.white)
            .contentTransition(.numericText(value: Double(n)))
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: n)
    }
}

/// The front rows along the bottom of the arena: dark heads and shoulders that jump
/// when something big happens.
struct ArenaCrowd: View {
    let cheers: Int
    let knockouts: Int
    let reduced: Bool

    @State private var cheering = false

    private static let people = ["youngster-gen4", "lass-gen4", "pokefan", "beauty", "schoolkid", "gentleman",
                                 "pokefanf", "backpacker", "pokekid", "lady", "worker", "youngster-gen4", "lass-gen4",
                                 "pokefan", "beauty", "schoolkid"]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            LoopingPhase(period: 0.7, curve: .linear, active: cheering && !reduced) { p in
                ZStack {
                    ForEach(Array(Self.people.enumerated()), id: \.offset) { i, sprite in
                        let jump = cheering && !reduced ? max(0, sin((p + SceneNoise.rand(i, 7)) * .pi * 2)) * 4 : 0
                        TrainerSprite(id: sprite, flipped: i % 2 == 1, figureHeight: h * 2.4)
                            .colorMultiply(Color(hex: 0x0E1226))
                            .frame(width: 44, height: h * 2.4, alignment: .bottom)
                            .position(x: w * (CGFloat(i) + 0.5) / CGFloat(Self.people.count) + CGFloat(i % 2) * 3,
                                      y: h * 1.25 + (i % 2 == 0 ? 0 : h * 0.18) - jump)
                    }
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: cheers &+ knockouts &* 1_000) {
            guard cheers + knockouts > 0 else { return }
            cheering = true
            try? await Task.sleep(for: .milliseconds(1300))
            cheering = false
        }
    }
}

/// At a knockout: a burst of camera flashes all over the stands.
struct KnockoutFlashes: View {
    let knockouts: Int
    let reduced: Bool

    @State private var bursting = false

    var body: some View {
        ZStack {
            if bursting && !reduced {
                StadiumFlashes(final: true, reduced: false)
                StadiumFlashes(final: true, reduced: false).scaleEffect(x: -1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: knockouts) {
            guard knockouts > 0 else { return }
            bursting = true
            try? await Task.sleep(for: .milliseconds(1100))
            bursting = false
        }
    }
}
