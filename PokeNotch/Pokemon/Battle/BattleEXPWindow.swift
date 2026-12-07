//
//  BattleEXPWindow.swift
//  PokeNotch
//
//  After a battle: the whole party on the party screen's green cards, each with
//  what it earned ("+3471"), its EXP bar filling level by level and "LV UP!" when
//  it grows: how the battle's Exp. Points were shared, at a glance, like the games'
//  Exp. Share screen. Fainted ones are grey and earned nothing after they fell.
//

import SwiftUI

struct BattleEXPWindow: View {
    let results: [BattleEXPResult]

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            column(from: 0)
            column(from: 1)
                .offset(y: PartyScreen.stagger)
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PartyBackdrop())
    }

    private func column(from start: Int) -> some View {
        VStack(spacing: PartyScreen.rowSpacing) {
            ForEach(Array(stride(from: start, to: results.count, by: 2)), id: \.self) { index in
                EXPCard(result: results[index], delay: 0.35 + Double(index) * 0.12)
                    .frame(height: PartyScreen.cardHeight)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// One member: icon, name, EXP bar, level ("LV UP!" when it grew) and "+N".
private struct EXPCard: View {
    let result: BattleEXPResult
    /// Seconds before its bar starts filling (the cards go one after another).
    let delay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: EXPStanding?
    @State private var counted = 0

    var body: some View {
        let now = shown ?? result.from
        let grew = now.level > result.from.level
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                PartyCardShape(selected: grew)

                PokeballView(size: 22, lidOpen: 0)
                    .position(x: 15, y: 15)
                PokemonIcon(pokemonID: result.pokemonID, spritePath: result.spritePath)
                    .position(x: 33, y: 15)

                HStack(spacing: 3) {
                    Text(result.name.uppercased())
                        .font(.poke(11.5))
                        .foregroundStyle(.white)
                        .shadow(color: PartyColors.cardOutline, radius: 0, x: 1, y: 1)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 2)
                    if result.fainted { tag("FNT", PokeGameColors.fight) }
                }
                .frame(width: max(0, w - 66 - 8), alignment: .leading)
                .position(x: 66 + (w - 66 - 8) / 2, y: 11)

                PartyEXPBar(fraction: now.fraction())
                    .frame(width: max(0, w - 66 - 10), height: 7)
                    .position(x: 66 + (w - 66 - 10) / 2, y: 24)

                Text("Lv.\(now.level)")
                    .font(.poke(10.5))
                    .foregroundStyle(.white)
                    .shadow(color: PartyColors.cardOutline, radius: 0, x: 1, y: 1)
                    .contentTransition(.numericText(value: Double(now.level)))
                    .position(x: 30, y: h - 8)

                if grew {
                    tag("LV UP!", PokeUI.blue)
                        .position(x: 84, y: h - 8)
                        .transition(.scale.combined(with: .opacity))
                }

                Text("+\(counted)")
                    .font(.poke(10.5).monospacedDigit())
                    .foregroundStyle(result.points > 0 ? PokeUI.gold : .white.opacity(0.8))
                    .shadow(color: PartyColors.cardOutline, radius: 0, x: 1, y: 1)
                    .contentTransition(.numericText(value: Double(counted)))
                    .frame(width: 90, alignment: .trailing)
                    .position(x: w - 10 - 45, y: h - 8)
            }
        }
        .saturation(result.fainted ? 0 : 1)
        .opacity(result.fainted ? 0.6 : 1)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: grew)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(result.name) gained \(result.points) Exp. Points"
                            + (result.levelsGained > 0 ? " and grew to level \(result.to.level)" : ""))
        .task { await play() }
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text).font(.poke(8)).foregroundStyle(.white)
            .padding(.horizontal, 4).frame(height: 12)
            .background(RoundedRectangle(cornerRadius: 3).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(PartyColors.cardOutline, lineWidth: 1))
            .fixedSize()
    }

    /// The points count up while the bar fills to the end of each level gained.
    private func play() async {
        guard !reduceMotion else {
            counted = result.points
            shown = result.to
            return
        }
        try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
        guard result.points > 0 else { return }
        withAnimation(.easeOut(duration: 0.9)) { counted = result.points }
        let levels = LevelService()
        let step = min(0.45, 1.3 / Double(max(1, result.levelsGained)))
        var level = result.from.level
        while level < result.to.level {
            withAnimation(.linear(duration: step)) {
                shown = EXPStanding(level: level, currentXP: levels.xpToNext(level: level))
            }
            try? await Task.sleep(for: .milliseconds(Int(step * 1000) + 40))
            guard !Task.isCancelled else { return }
            level += 1
            shown = EXPStanding(level: level, currentXP: 0)
        }
        withAnimation(.linear(duration: 0.5)) { shown = result.to }
    }
}

/// "EXP" tag + the blue bar in the party card's dark frame.
struct PartyEXPBar: View {
    var fraction: Double

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            HStack(spacing: 0) {
                Text("EXP")
                    .font(.system(size: h * 0.95, weight: .black, design: .rounded))
                    .foregroundStyle(DSBattleColors.exp)
                    .padding(.horizontal, 2.5)
                    .frame(height: h)
                    .fixedSize()
                GeometryReader { bar in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color(hex: 0x506858))
                        Rectangle()
                            .fill(LinearGradient(colors: [Color(hex: 0x88D0F8), DSBattleColors.exp],
                                                 startPoint: .top, endPoint: .bottom))
                            .frame(width: bar.size.width * min(1, max(0, fraction)))
                    }
                }
                .padding(1.5)
            }
            .background(RoundedRectangle(cornerRadius: 2).fill(PartyColors.barFrame))
        }
    }
}
