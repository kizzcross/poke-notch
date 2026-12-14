//
//  RotationViews.swift
//  PokeNotch
//
//  The current rotation on the Party screen: a rules board (each rule and what it
//  does to YOUR party), the text box with the verdict and the next rotation, the
//  small +/− tag on each party card, and the stat bars of the Summary.
//

import SwiftUI

/// Party ▸ Rotation: opens in place of the party, like the Summary.
struct RotationScreen: View {
    @EnvironmentObject var game: GameStore
    let onBack: () -> Void

    var body: some View {
        let now = Date()
        let rotation = game.currentRotation(now: now)
        let verdict = RotationRules.judge(game.rotationMembers(game.teamMembers()), under: rotation)
        let next = RotationCalendar.rotation(number: rotation.number + 1)
        VStack(spacing: 5) {
            RotationBoard(rotation: rotation, verdict: verdict,
                          daysLeft: RotationCalendar.daysLeft(rotation, at: now))
            PokeCommandRow {
                PokeTextBox(text: RotationRules.summary(verdict)) {
                    Text("\(Self.span(rotation)) · Next: \(next.name), \(RotationRules.listed(next.featured.map(\.capitalized), joiner: "&")) featured")
                }
            } commands: {
                Button("Back", action: onBack)
                    .buttonStyle(.game(PokeGameColors.run, compact: true))
                    .keyboardShortcut(.cancelAction)
            }
        }
    }

    /// "Dec 7 – Dec 20".
    static func span(_ rotation: Rotation) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.setLocalizedDateFormatFromTemplate("MMM d")
        let last = Calendar.current.date(byAdding: .day, value: -1, to: rotation.end) ?? rotation.end
        return "\(f.string(from: rotation.start)) – \(f.string(from: last))"
    }
}

/// The rules window: the cup's name, then one striped row per rule.
struct RotationBoard: View {
    let rotation: Rotation
    let verdict: RotationVerdict
    let daysLeft: Int

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 10)
                .frame(height: 34)
            Rectangle().fill(PokeUI.keyline).frame(height: 1).padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach(Array(verdict.effects.enumerated()), id: \.offset) { i, effect in
                    RotationRuleRow(effect: effect)
                        .background(i % 2 == 0 ? PokeUI.panel : PokeUI.panelAlt)
                }
            }
            .padding(.horizontal, 4)
            .padding(.top, 2)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.vertical, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pokeWindow()
    }

    private var header: some View {
        HStack(spacing: 8) {
            CupEmblem()
            VStack(alignment: .leading, spacing: 1) {
                Text("ROTATION · \(daysLeft) DAY\(daysLeft == 1 ? "" : "S") LEFT")
                    .font(.poke(8.5)).tracking(0.6)
                    .foregroundStyle(PokeUI.gold)
                Text(rotation.name.uppercased())
                    .font(.poke(14))
                    .foregroundStyle(PokeUI.text)
                    .pokeTextShadow()
            }
            .fixedSize()
            Spacer(minLength: 10)
            Text(rotation.ruleSet.pitch)
                .font(.poke(9))
                .foregroundStyle(PokeUI.dim)
                .multilineTextAlignment(.trailing)
                .lineLimit(2).minimumScaleFactor(0.8)
                .frame(maxWidth: 230, alignment: .trailing)
        }
    }
}

/// One rule: its icon, title and sentence on the left; what it does to your party
/// on the right.
struct RotationRuleRow: View {
    let effect: RotationEffect

    var body: some View {
        HStack(spacing: 7) {
            RotationClauseIcon(clause: effect.clause)
                .frame(width: 22, height: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(RotationRules.title(effect.clause).uppercased())
                    .font(.poke(9.5))
                    .foregroundStyle(PokeUI.text)
                    .pokeTextShadow()
                Text(RotationRules.rule(effect.clause))
                    .font(.poke(8.5))
                    .foregroundStyle(PokeUI.dim)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 1) {
                Text(Self.amount(effect))
                    .font(.poke(10))
                    .foregroundStyle(Self.color(effect.status))
                    .pokeTextShadow()
                Text(effect.partyLine)
                    .font(.poke(8.5))
                    .foregroundStyle(Self.color(effect.status).opacity(effect.status == .missed ? 1 : 0.85))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: 200, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        // Four rules spread out a little; five fill the window.
        .frame(minHeight: 22, maxHeight: 27)
        .help(effect.partyLine)
    }

    static func color(_ status: RotationEffect.Status) -> Color {
        switch status {
        case .bonus: PokeUI.green
        case .penalty: PokeUI.red
        case .clear: PokeUI.text
        case .missed: PokeUI.dim
        }
    }

    /// "+8%", "−15%", "OK" or "—".
    static func amount(_ effect: RotationEffect) -> String {
        switch effect.status {
        case .clear: return "OK"
        case .missed: return "—"
        case .bonus, .penalty:
            switch effect.clause {
            case let .limit(_, _, penalty): return RotationRules.signed(-penalty)
            case let .boost(_, bonus), let .legendFree(bonus), let .featured(_, bonus, _),
                 let .typeUnion(bonus), let .variety(_, bonus), let .risingStars(bonus):
                return RotationRules.signed(bonus)
            }
        }
    }
}

/// A small mark per kind of rule.
struct RotationClauseIcon: View {
    let clause: RotationClause

    var body: some View {
        switch clause {
        case let .limit(group, _, _), let .boost(group, _):
            groupIcon(group)
        case .legendFree:
            ZStack {
                Image(systemName: "crown.fill").font(.system(size: 10)).foregroundStyle(PokeUI.dim)
                Rectangle().fill(PokeUI.red).frame(width: 15, height: 2).rotationEffect(.degrees(-35))
            }
        case let .featured(types, _, _):
            HStack(spacing: -4) { ForEach(types, id: \.self) { TypeIcon(type: $0, size: 13) } }
        case .typeUnion:
            HStack(spacing: -5) {
                ForEach(0..<3, id: \.self) { _ in Circle().fill(TypeArt.color("water")).frame(width: 8, height: 8)
                    .overlay(Circle().strokeBorder(PokeUI.ink, lineWidth: 0.8)) }
            }
        case .variety:
            HStack(spacing: -3) {
                ForEach(["fire", "water", "grass"], id: \.self) { t in
                    Circle().fill(TypeArt.color(t)).frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(PokeUI.ink, lineWidth: 0.8))
                }
            }
        case .risingStars:
            Image(systemName: "chevron.up.2").font(.system(size: 10, weight: .heavy)).foregroundStyle(PokeUI.gold)
        }
    }

    @ViewBuilder private func groupIcon(_ group: RotationGroup) -> some View {
        switch group {
        case .legendary:
            Image(systemName: "crown.fill").font(.system(size: 10)).foregroundStyle(PokeUI.gold)
        case .mythical:
            Image(systemName: "sparkles").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(hex: 0xF29BD4))
        case .starter:
            PokeballView(size: 13)
        }
    }
}

/// The cup's emblem: a gold trophy on a red plate.
struct CupEmblem: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        Image(systemName: "trophy.fill")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(PokeUI.gold)
            .shadow(color: PokeUI.ink.opacity(0.8), radius: 0, x: 1, y: 1)
            .frame(width: 26, height: 26)
            .background(shape.fill(PokeUI.red))
            .overlay(shape.strokeBorder(PokeUI.gold, lineWidth: 1.5))
    }
}

/// The small "+8%" / "−15%" plate on a party card: what the rotation does to it.
struct RotationTag: View {
    let modifier: Double

    var body: some View {
        Text(RotationRules.signed(modifier))
            .font(.poke(8.5).monospacedDigit())
            .foregroundStyle(.white)
            .shadow(color: PartyColors.cardOutline, radius: 0, x: 0.5, y: 0.5)
            .padding(.horizontal, 4)
            .frame(height: 12)
            .background(RoundedRectangle(cornerRadius: 3).fill(modifier > 0 ? Color(hex: 0x2F8F48) : Color(hex: 0xC0392B)))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(PartyColors.cardOutline, lineWidth: 1))
            .fixedSize()
            .help(modifier > 0 ? "This rotation makes it \(RotationRules.pct(modifier)) stronger in trainer battles"
                               : "This rotation makes it \(RotationRules.pct(modifier)) weaker in trainer battles")
    }
}

/// The colors the rotation's change is shown in on the Summary: gold for a boost
/// (it stands out from the white numbers and the blue and green bars), red for a cut.
enum RotationColors {
    static func change(_ modifier: Double) -> Color { modifier > 0 ? PokeUI.gold : PokeUI.red }
}

/// A Summary stat bar with the rotation's change: the plain stat in its usual color,
/// then the boost in gold past it, or the part a penalty takes away in red.
struct RotatedStatBar: View {
    /// The plain stat and the stat with the rotation, as fractions of the longest bar.
    let base: Double
    let rotated: Double
    var color: Color = PokeUI.blue
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let low = min(base, rotated), high = max(base, rotated)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2).fill(PokeUI.ink.opacity(0.85))
                if high > low {
                    fill(RotationColors.change(rotated - base)).frame(width: max(0, w * min(1, high)))
                }
                fill(color).frame(width: max(0, w * min(1, low)))
                if high > low {
                    // A dark notch where the change starts, so the two colors don't blur.
                    Rectangle().fill(PokeUI.ink).frame(width: 1, height: height).offset(x: max(0, w * min(1, low) - 0.5))
                }
            }
        }
        .frame(height: height)
        .padding(1)
        .background(RoundedRectangle(cornerRadius: height / 2 + 1).fill(PokeUI.ink))
        .overlay(RoundedRectangle(cornerRadius: height / 2 + 1).strokeBorder(PokeUI.frame.opacity(0.35), lineWidth: 0.75))
    }

    private func fill(_ c: Color) -> some View {
        RoundedRectangle(cornerRadius: height / 2)
            .fill(c)
            .overlay(alignment: .top) {
                Rectangle().fill(Color.white.opacity(0.28)).frame(height: max(1, height * 0.35))
            }
            .clipShape(RoundedRectangle(cornerRadius: height / 2))
    }
}
