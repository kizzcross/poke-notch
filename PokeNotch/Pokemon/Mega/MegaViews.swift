//
//  MegaViews.swift
//  PokeNotch
//
//  Mega Evolution UI: the compact controls under the partner (gauge + MEGA EVOLVE),
//  the rainbow burst when it transforms, and the stone icon.
//

import SwiftUI

/// Under the partner's hearts: Mega Gauge and the MEGA EVOLVE button (only once the
/// Mega Ring is yours and the partner has a Mega form — the Pokémon stays the star).
struct PartnerExtrasView: View {
    @EnvironmentObject var game: GameStore
    /// For a crowded row (the League's Bond row): a shorter gauge, a small "Mega"
    /// button that fits the row, only the minutes on the chip.
    var compact = false

    private static let megaTint = Color(hex: 0xC084FC)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { timeline in
            content(now: timeline.date)
        }
        .task(id: game.activePokemonID) {
            if let partner = game.activePokemon() {
                let forms = await game.loadMegaForms(for: partner)
                // Rayquaza's Mega depends on its moves: load them once.
                if forms.contains(where: { MegaRules.requiredMove(forForm: $0.formName) != nil }) {
                    _ = await game.learnset(pokemonID: partner.pokemonID)
                }
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if game.hasMegaRing, let partner = game.activePokemon(), let form = game.megaForm(for: partner) {
            if let active = game.activeMega(now: now), active.pokemonUUID == partner.uuid {
                let minutes = max(1, Int((active.endsAt.timeIntervalSince(now) / 60).rounded(.up)))
                GameChip(text: compact ? "\(minutes) MIN" : "MEGA · \(minutes) MIN", icon: "circle.hexagongrid.fill", color: PokeColors.megaGlow, filled: true)
                    .help("Mega Surge: +\(Int((game.megaXPBonus(now: now) * 100).rounded()))% XP, 1.5× raid damage, Pokémon of its types appear more often")
            } else if !game.hasMegaKey(form, for: partner) {
                let byMove = MegaRules.requiredMove(forForm: form.formName) != nil
                HStack(spacing: 3) {
                    MegaStoneIcon(slug: form.stoneSlug, size: 10).opacity(0.5)
                    Text(byMove ? "Must know \(form.stoneName)" : "Needs \(form.stoneName)")
                        .font(.poke(7)).foregroundStyle(.secondary).lineLimit(1)
                }
                .help(byMove ? "Pick \(form.stoneName) as one of its four moves on the Party screen"
                             : "Win Mega Raids, win 7 League battles in a row, or max out your friendship to find it")
            } else if let block = game.megaBlock(for: partner, now: now) {
                VStack(spacing: 2) {
                    MegaGaugeBar(fraction: game.megaGauge, width: compact ? 56 : 84)
                    if case .weakBond = block, !compact {
                        Text("Bond 4 hearts to Mega Evolve").font(.poke(7)).foregroundStyle(.secondary)
                    }
                }
                .help(block.message + " The gauge fills as you type, commit and merge PRs.")
                .onTapGesture(count: 2) { game.cycleHeldStone(partner) }
            } else if compact {
                // The row's own small button (a big one sticks out of a 17 pt row).
                Button { game.activateMega() } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "circle.hexagongrid.fill").font(.system(size: 7, weight: .bold))
                        Text("Mega")
                    }
                }
                .buttonStyle(PokeMiniButtonStyle(tint: Self.megaTint))
                .help("\(partner.displayName) is reacting to your Mega Ring! Click to Mega Evolve.")
            } else {
                Button { game.activateMega() } label: {
                    Label("Mega Evolve", systemImage: "circle.hexagongrid.fill")
                }
                .buttonStyle(GameButtonStyle(tint: Self.megaTint, prominent: true, compact: true))
                .help("\(partner.displayName) is reacting to your Mega Ring!")
            }
        }
    }
}

struct MegaGaugeBar: View {
    let fraction: Double
    var width: CGFloat = 84

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "circle.hexagongrid.fill").font(.system(size: 7)).foregroundStyle(PokeColors.megaGlow.opacity(0.8))
            GameBar(fraction: fraction, colors: PokeColors.mega, height: 4)
                .frame(width: width)
        }
        .accessibilityElement()
        .accessibilityLabel("Mega Gauge \(Int((fraction * 100).rounded())) percent")
    }
}

/// Expanding rainbow rings when a Pokémon Mega Evolves.
struct MegaBurst: View {
    let tick: Int
    var size: CGFloat = 80
    @State private var progress: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .strokeBorder(AngularGradient(colors: PokeColors.mega + [PokeColors.mega[0]], center: .center),
                                  lineWidth: 3)
                    .frame(width: size * (0.4 + progress * (0.9 + CGFloat(i) * 0.3)),
                           height: size * (0.4 + progress * (0.9 + CGFloat(i) * 0.3)))
                    .opacity(Double(1 - progress) * 0.9)
            }
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.9), PokeColors.megaGlow.opacity(0.4), .clear],
                                     center: .center, startRadius: 1, endRadius: size * 0.6))
                .frame(width: size * 1.2, height: size * 1.2)
                .opacity(Double(1 - progress))
        }
        .onChange(of: tick) { _, _ in
            progress = 0
            withAnimation(.easeOut(duration: reduceMotion ? 0.3 : 1.1)) { progress = 1 }
        }
    }
}

/// The stone's PokéAPI item sprite (downloaded once), or a generic gem.
struct MegaStoneIcon: View {
    let slug: String?
    var size: CGFloat = 14

    var body: some View {
        if let slug, let url = MegaRules.stoneSpriteURL(slug) {
            AsyncImage(url: url) { image in
                image.interpolation(.none).resizable().scaledToFit()
            } placeholder: {
                fallback
            }
            .frame(width: size, height: size)
        } else {
            fallback
        }
    }

    private var fallback: some View {
        Image(systemName: "suit.diamond.fill")
            .font(.system(size: size * 0.7))
            .foregroundStyle(LinearGradient(colors: PokeColors.mega, startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
    }
}
