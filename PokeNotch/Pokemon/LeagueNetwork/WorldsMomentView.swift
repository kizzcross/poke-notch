//
//  WorldsMomentView.swift
//  PokeNotch
//
//  The World Championship's big moments on the open notch, in the host city at
//  night: spotlights sweeping, camera flashes in the stands, the crowd in front.
//  The opening ceremony (the sixteen walk out), your battle (you and your partner
//  facing your opponent and their ace across the trophy), the final you watch, and
//  the new World Champion under the lights with the trophy and confetti. The
//  announcer calls it all in the text box.
//

import SwiftUI

struct WorldsMomentView: View {
    let info: WorldsMomentInfo
    /// Each trainer's best Pokémon, by entrant id (loaded when the card opens).
    let loadAces: () async -> [String: String]
    /// Seen: it won't open again.
    let onSeen: () -> Void
    let onClose: () -> Void
    /// Battle (your match) or watch (the final).
    let onAction: () async -> Void

    @State private var page = 0
    @State private var aces: [String: String]
    @State private var busy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(info: WorldsMomentInfo, aces: [String: String] = [:], page: Int = 0,
         loadAces: @escaping () async -> [String: String], onSeen: @escaping () -> Void,
         onClose: @escaping () -> Void, onAction: @escaping () async -> Void) {
        self.info = info
        self.loadAces = loadAces
        self.onSeen = onSeen
        self.onClose = onClose
        self.onAction = onAction
        _aces = State(initialValue: aces)
        _page = State(initialValue: page)
    }

    var body: some View {
        VStack(spacing: 6) {
            header
            WorldsStage(info: info, aces: aces, reduced: reduceMotion)
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PokeUI.gold, lineWidth: 2))
                .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))

            PokeCommandRow(height: 44) {
                PokeDialogBox(text: text, hasMore: !isLast, light: true) { next() }
            } commands: {
                commands
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .task {
            guard aces.isEmpty else { return }
            aces = await loadAces()
        }
    }

    private var text: String { info.pages.indices.contains(page) ? info.pages[page] : "" }
    private var isLast: Bool { page >= info.pages.count - 1 }

    private func next() {
        if !isLast { page += 1 }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 5) {
            PokeArrow(size: 6)
            Text("WORLD CHAMPIONSHIP")
                .font(.poke(10)).tracking(0.3)
                .foregroundStyle(PokeUI.gold)
                .pokeTextShadow()
                .lineLimit(1)
            tag(info.venue.city, color: Color(hex: 0x1D4ED8))
            if let round = round { tag(round, color: round == "Final" ? Color(hex: 0xB45309) : PokeUI.panelAlt) }
            Spacer(minLength: 0)
            if live {
                LiveTag(reduced: reduceMotion)
            } else {
                Text(WorldsRules.name(info.edition.id).uppercased())
                    .font(.poke(8)).tracking(0.4).foregroundStyle(PokeUI.dim)
            }
        }
        .frame(height: 14)
    }

    private var round: String? {
        switch info.moment {
        case .opening: "Opening"
        case let .yourMatch(match): match.round.name
        case .final: "Final"
        case .crowned: "Champion"
        }
    }

    private var live: Bool {
        switch info.moment {
        case .yourMatch, .final: true
        case .opening, .crowned: false
        }
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text.uppercased())
            .font(.poke(7.5)).tracking(0.6)
            .foregroundStyle(.white)
            .padding(.horizontal, 8).padding(.vertical, 1.5)
            .background(SlantedShape(slant: 0.5).fill(color))
            .fixedSize()
    }

    // MARK: Commands

    @ViewBuilder private var commands: some View {
        switch info.moment {
        case .yourMatch, .final:
            Button("Later") { onSeen(); onClose() }
                .buttonStyle(.gameSecondary(compact: true))
                .help("It's on the League's Worlds page too")
            if isLast {
                Button(info.moment.isYours ? "Battle" : "Watch") {
                    guard !busy else { return }
                    busy = true
                    onSeen()
                    Task { await onAction(); busy = false }
                }
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
                .disabled(busy)
            } else {
                Button("Next", action: next).buttonStyle(.gameSecondary(compact: true))
            }
        case .opening, .crowned:
            if isLast {
                Button("Close") { onSeen(); onClose() }
                    .buttonStyle(.game(PokeGameColors.pokemon, compact: true))
            } else {
                Button("Next", action: next).buttonStyle(.gameSecondary(compact: true))
            }
        }
    }
}

extension WorldsMoment {
    /// Your own battle.
    var isYours: Bool {
        if case .yourMatch = self { return true }
        return false
    }
}

/// "LIVE", blinking.
private struct LiveTag: View {
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: 1.2, curve: .linear, active: !reduced) { p in
            HStack(spacing: 3) {
                Rectangle().fill(.white).frame(width: 4, height: 4).opacity(p < 0.5 || reduced ? 1 : 0.2)
                Text("LIVE").font(.poke(7.5)).tracking(0.6).foregroundStyle(.white)
            }
            .padding(.horizontal, 8).padding(.vertical, 1.5)
            .background(SlantedShape(slant: 0.5).fill(PokeGameColors.fight))
            .fixedSize()
        }
    }
}

// MARK: - The stadium

struct WorldsStage: View {
    let info: WorldsMomentInfo
    let aces: [String: String]
    let reduced: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let ground = h * 0.86
            ZStack(alignment: .topLeading) {
                DSBackdrop(art: info.venue.art, focus: info.venue.focus)
                    .colorMultiply(info.venue.night ? Color(hex: 0x6E7ACC) : Color(hex: 0xB8BEE0))
                    .brightness(-0.08)
                // The lights of the show.
                SpotlightBeams(gold: info.moment == .crowned, reduced: reduced)
                StadiumFlashes(final: info.moment == .crowned || isFinal, reduced: reduced)
                    .frame(width: w, height: h * 0.5)

                switch info.moment {
                case .opening:
                    lineup(w: w, h: h)
                case .yourMatch, .final:
                    faceOff(w: w, h: h, ground: ground)
                case .crowned:
                    crowning(w: w, h: h, ground: ground)
                }

                // You and your partner, in the stands unless it's your battle or your title.
                if showsYouInFront {
                    you(x: w * 0.08, feet: h + h * 0.06, height: h * 0.5, w: w, h: h)
                }

                Crowd(reduced: reduced, cheering: info.moment == .crowned || info.moment == .opening)
                    .frame(width: w, height: h * 0.2)
                    .position(x: w / 2, y: h - h * 0.08)

                if info.moment == .crowned {
                    DSConfetti(reduced: reduced)
                }
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
    }

    private var isFinal: Bool {
        switch info.moment {
        case let .yourMatch(match): match.round == .final
        case .final: true
        default: false
        }
    }

    /// Watching from the front row.
    private var showsYouInFront: Bool {
        switch info.moment {
        case .yourMatch: false
        case .crowned: info.left?.isYou != true
        case .opening, .final: true
        }
    }

    // MARK: People

    /// A figure standing with its feet on `feet`, on a small shadow.
    private func figure<V: View>(_ view: V, x: CGFloat, feet: CGFloat, shadow: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Ellipse().fill(Color.black.opacity(0.3))
                .frame(width: shadow, height: shadow * 0.22)
                .offset(y: shadow * 0.08)
            view
        }
        .frame(width: 140, height: 200, alignment: .bottom)
        .position(x: x, y: feet - 100)
    }

    private func you(x: CGFloat, feet: CGFloat, height: CGFloat, w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            figure(TrainerSprite(id: info.you, figureHeight: height), x: x, feet: feet, shadow: 0)
            if let partner = info.partnerPath {
                figure(HeightSprite(path: partner, height: height * 0.58, maxWidth: height * 0.8, flipped: true)
                    .pokemonIdle(amplitude: 1, period: 1.6),
                       x: x + w * 0.1, feet: feet - h * 0.06, shadow: 0)
                MoodBubble(mood: mood, size: 13, animated: !reduced)
                    .position(x: x + w * 0.1 + 12, y: feet - h * 0.06 - height * 0.58 - 10)
            }
        }
    }

    /// How your partner feels about it.
    private var mood: EmoteKind {
        switch info.moment {
        case .opening: info.youPlay ? .exclaim : .music
        case .yourMatch: .angry
        case .final: .exclaim
        case .crowned: info.left?.isYou == true ? .joy : .happy
        }
    }

    /// The opening: the sixteen in two rows, the best seeds in front.
    private func lineup(w: CGFloat, h: CGFloat) -> some View {
        let others = info.edition.entrants.filter { !$0.isYou }
        let back = Array(others.dropFirst(8)), front = Array(others.prefix(8))
        let start = w * 0.27, span = w * 0.7
        return ZStack {
            ForEach(Array(back.enumerated()), id: \.element.id) { i, e in
                let x = start + span * (CGFloat(i) + 0.5) / CGFloat(max(1, back.count))
                figure(TrainerSprite(id: e.sprite, flipped: i >= back.count / 2, figureHeight: h * 0.27),
                       x: x + span / CGFloat(max(1, back.count)) / 2, feet: h * 0.54, shadow: 14)
                    .brightness(-0.14)
            }
            ForEach(Array(front.enumerated()), id: \.element.id) { i, e in
                let x = start + span * (CGFloat(i) + 0.5) / CGFloat(max(1, front.count))
                figure(TrainerSprite(id: e.sprite, flipped: i >= front.count / 2, figureHeight: h * 0.38),
                       x: x, feet: h * 0.78, shadow: 20)
                if i == 0 {
                    // The first seed.
                    WorldsTag(text: "#1 \(e.name)", gold: true)
                        .position(x: x, y: h * 0.78 - h * 0.38 - 9)
                }
            }
            if info.youPlay {
                WorldsTag(text: "#\(info.edition.seedNumber(WorldsEntrant.you)) YOU", gold: true)
                    .position(x: w * 0.08, y: h * 0.42)
            }
        }
    }

    /// Two trainers facing each other across the trophy, each with their ace.
    private func faceOff(w: CGFloat, h: CGFloat, ground: CGFloat) -> some View {
        let yours = info.moment.isYours
        let leftX = w * (yours ? 0.14 : 0.33), rightX = w * 0.86
        let feet = ground - h * 0.06
        let height = h * 0.52
        return ZStack {
            trophy(x: w * 0.595, feet: feet - h * 0.04, scale: 1.5)
            if let left = info.left {
                let sprite = left.isYou ? info.you : left.sprite
                figure(TrainerSprite(id: sprite, figureHeight: height), x: leftX, feet: feet, shadow: 30)
                ace(left.isYou ? info.partnerPath : aces[left.id], x: leftX + w * 0.11, feet: feet + h * 0.02,
                    height: height * 0.62, flipped: true)
                WorldsTag(text: left.isYou ? "YOU" : left.name, gold: left.isYou)
                    .position(x: leftX, y: feet - height - 9)
            }
            if let right = info.right {
                figure(TrainerSprite(id: right.sprite, flipped: true, figureHeight: height), x: rightX, feet: feet, shadow: 30)
                ace(aces[right.id], x: rightX - w * 0.11, feet: feet + h * 0.02, height: height * 0.62, flipped: false)
                WorldsTag(text: right.name, gold: false)
                    .position(x: rightX, y: feet - height - 9)
            }
            // The DS's VS plate.
            Text("VS")
                .font(.poke(14)).foregroundStyle(.white).pokeTextShadow()
                .padding(.horizontal, 12).padding(.vertical, 1)
                .background(SlantedShape(slant: 0.5).fill(PokeGameColors.fight))
                .position(x: w * 0.595, y: h * 0.16)
        }
    }

    /// The new World Champion in the spotlight, the trophy raised; the runner-up behind.
    private func crowning(w: CGFloat, h: CGFloat, ground: CGFloat) -> some View {
        let x = w * 0.56, feet = ground - h * 0.04
        let height = h * 0.58
        return ZStack {
            if let runnerUp = info.right {
                figure(TrainerSprite(id: runnerUp.sprite, flipped: true, figureHeight: h * 0.42),
                       x: w * 0.86, feet: feet - h * 0.08, shadow: 22)
                    .brightness(-0.2)
            }
            // The light on them.
            Ellipse()
                .fill(RadialGradient(colors: [PokeUI.gold.opacity(0.45), .clear], center: .center,
                                     startRadius: 2, endRadius: height * 0.7))
                .frame(width: height * 1.6, height: height * 0.5)
                .position(x: x, y: feet)
            if let champion = info.left {
                let sprite = champion.isYou ? info.you : champion.sprite
                LoopingPhase(period: 0.9, curve: .linear, active: !reduced) { p in
                    let hop = reduced ? 0 : abs(sin(p * .pi)) * 4
                    ZStack {
                        figure(TrainerSprite(id: sprite, figureHeight: height), x: x, feet: feet - hop, shadow: 32)
                        trophy(x: x + height * 0.32, feet: feet - height * 0.55 - hop, scale: 1.3)
                    }
                }
                ace(champion.isYou ? info.partnerPath : aces[champion.id], x: x - w * 0.13, feet: feet + h * 0.02,
                    height: height * 0.6, flipped: true)
                if champion.isYou {
                    MoodBubble(mood: .joy, size: 14, animated: !reduced)
                        .position(x: x - w * 0.13 + 14, y: feet - height * 0.6 - 8)
                }
                WorldsTag(text: "World Champion \(champion.isYou ? "(you)" : champion.name)", gold: true)
                    .position(x: x, y: max(10, feet - height - 10))
            }
        }
    }

    @ViewBuilder
    private func ace(_ path: String?, x: CGFloat, feet: CGFloat, height: CGFloat, flipped: Bool) -> some View {
        if let path {
            figure(HeightSprite(path: path, height: height, maxWidth: height * 1.4, flipped: flipped)
                .pokemonIdle(amplitude: 1, period: 1.4),
                   x: x, feet: feet, shadow: height * 0.7)
        }
    }

    private func trophy(x: CGFloat, feet: CGFloat, scale: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Circle()
                .fill(RadialGradient(colors: [PokeUI.gold.opacity(0.5), .clear], center: .center, startRadius: 1, endRadius: 30))
                .frame(width: 60, height: 60)
                .offset(y: -12)
            PixelArtView(art: GymArt.trophy, tint: 0xF5CB5C, scale: scale)
        }
        .frame(width: 80, height: 100, alignment: .bottom)
        .position(x: x, y: feet - 50)
    }
}

/// A name over a trainer's head.
private struct WorldsTag: View {
    let text: String
    let gold: Bool

    var body: some View {
        Text(text.uppercased())
            .font(.poke(7.5)).tracking(0.4)
            .foregroundStyle(gold ? Color(hex: 0x3A2A06) : .white)
            .lineLimit(1)
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .background(SlantedShape(slant: 0.4).fill(gold ? PokeUI.gold : Color(hex: 0x1D4ED8)))
            .fixedSize()
    }
}

/// Spotlights sweeping over the stadium from above.
private struct SpotlightBeams: View {
    let gold: Bool
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: reduced ? 40 : 7, curve: .linear) { p in
            Canvas { ctx, size in
                let color = gold ? Color(hex: 0xFFE08A) : Color(hex: 0xBFD8FF)
                for i in 0..<4 {
                    let base = CGFloat(i) / 3
                    let swing = CGFloat(sin((p + Double(i) * 0.27) * .pi * 2)) * 0.18
                    let top = CGPoint(x: size.width * (0.08 + base * 0.84), y: -6)
                    let aim = size.width * (0.2 + base * 0.6 + swing)
                    var beam = Path()
                    beam.move(to: CGPoint(x: top.x - 4, y: top.y))
                    beam.addLine(to: CGPoint(x: top.x + 4, y: top.y))
                    beam.addLine(to: CGPoint(x: aim + size.width * 0.07, y: size.height))
                    beam.addLine(to: CGPoint(x: aim - size.width * 0.07, y: size.height))
                    beam.closeSubpath()
                    ctx.fill(beam, with: .linearGradient(Gradient(colors: [color.opacity(0.32), color.opacity(0.0)]),
                                                         startPoint: top, endPoint: CGPoint(x: aim, y: size.height)))
                }
            }
        }
        .blendMode(.screen)
    }
}

/// The front rows of the stands: people's heads and shoulders against the light,
/// jumping when they cheer.
private struct Crowd: View {
    let reduced: Bool
    let cheering: Bool

    private static let people = ["youngster-gen4", "lass-gen4", "pokefan", "beauty", "schoolkid", "gentleman",
                                 "pokefanf", "backpacker", "pokekid", "lady", "worker", "youngster-gen4", "lass-gen4"]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            LoopingPhase(period: 0.8, curve: .linear, active: cheering && !reduced) { p in
                ZStack {
                    ForEach(Array(Self.people.enumerated()), id: \.offset) { i, sprite in
                        let jump = cheering && !reduced ? max(0, sin((p + SceneNoise.rand(i, 4)) * .pi * 2)) * 5 : 0
                        TrainerSprite(id: sprite, flipped: i % 2 == 1, figureHeight: h * 2.2)
                            .colorMultiply(Color(hex: 0x10142A))
                            .frame(width: 60, height: h * 2.2, alignment: .bottom)
                            .position(x: w * (CGFloat(i) + 0.5) / CGFloat(Self.people.count) + CGFloat(i % 2) * 4,
                                      y: h * 1.2 + (i % 2 == 0 ? 0 : h * 0.15) - jump)
                    }
                }
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }
}
