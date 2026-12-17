//
//  DefenseSOSView.swift
//  PokeNotch
//
//  A call for help, on the open notch: the town drawn on its battle background,
//  dark and tinted by the evil team's color while it's in danger (alarm lights,
//  smoke), the grunts, admin or boss standing in the street, the scared townsfolk,
//  the one who came to your gym asking for help, and you with your partner. Win and
//  the smoke clears, the villains are gone and the town cheers. A Pokémon out of
//  control stands there instead, in its aura, until it's calm (and you may try to
//  catch it).
//

import SwiftUI

/// What the scene draws, its lines already filled in (GameStore.sosInfo).
struct DefenseSOSInfo {
    let incident: DefenseIncident
    let team: VillainTeam?
    /// The story the call is part of, and which of its chapters.
    var story: ThreatArc? = nil
    var chapter: Int? = nil
    let rogue: RogueThreat?
    let caller: DefenseCaller
    let plea: [String]
    let thanks: [String]
    let mission: String
    /// Who stands there for each battle.
    let foeSprites: [String]
    /// Your trainer sprite and your partner's.
    let you: String
    let partnerPath: String?
    let townsfolk: [String]

    var threatened: Bool { !incident.isCleared }

    /// "The Silph Co. takeover · Part 1 of 3", "… · Finale".
    var storyLine: String? {
        guard let story, let chapter else { return nil }
        let part = chapter == story.chapters.count - 1 ? "Finale" : "Part \(chapter + 1) of \(story.chapters.count)"
        return "\(story.title) · \(part)"
    }

    /// The team's color, or the Pokémon's aura.
    var color: Color {
        if let rogue { return Color(hex: rogue.kind.aura) }
        return Color(hex: team?.color ?? 0xD8343C)
    }
}

/// Where the call is.
enum SOSPhase: Equatable {
    /// The caller tells you what happened.
    case plea(Int)
    /// Battle or later.
    case mission
    /// Safe again: the thanks.
    case thanks(Int)
    /// A calmed Pokémon: catch it or let it go.
    case choice
}

struct DefenseSOSView: View {
    let info: DefenseSOSInfo
    let loadRogueSprite: () async -> String?
    let onAnswer: () -> Void
    let onLater: () -> Void
    let onBattle: () async -> Void
    let onClose: (_ catching: Bool) async -> Void

    @State private var phase: SOSPhase
    @State private var rogueSprite: String?
    @State private var busy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(info: DefenseSOSInfo, phase: SOSPhase? = nil, rogueSprite: String? = nil,
         loadRogueSprite: @escaping () async -> String?, onAnswer: @escaping () -> Void, onLater: @escaping () -> Void,
         onBattle: @escaping () async -> Void, onClose: @escaping (_ catching: Bool) async -> Void) {
        self.info = info
        self.loadRogueSprite = loadRogueSprite
        self.onAnswer = onAnswer
        self.onLater = onLater
        self.onBattle = onBattle
        self.onClose = onClose
        let start: SOSPhase = info.incident.isCleared ? .thanks(0)
            : (info.incident.answered || info.plea.isEmpty ? .mission : .plea(0))
        _phase = State(initialValue: phase ?? start)
        _rogueSprite = State(initialValue: rogueSprite)
    }

    var body: some View {
        VStack(spacing: 6) {
            header
            DefenseScene(info: info, phase: phase, rogueSprite: rogueSprite, reduced: reduceMotion)
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(frame, lineWidth: 2))
                .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2)
                    .strokeBorder(Color.white.opacity(0.3), lineWidth: 1))

            PokeCommandRow(height: 44) {
                PokeDialogBox(text: text, hasMore: hasMore, light: true, onAdvance: advance)
            } commands: {
                commands
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .task {
            guard info.rogue != nil, rogueSprite == nil else { return }
            rogueSprite = await loadRogueSprite()
        }
    }

    private var frame: Color { info.threatened ? info.color : PokeUI.gold }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 5) {
            PokeArrow(size: 6)
            Text(info.incident.place.uppercased())
                .font(.poke(10)).tracking(0.3)
                .foregroundStyle(PokeUI.gold)
                .pokeTextShadow()
                .lineLimit(1)
            tag(info.rogue.map { $0.kind == .rogueMega ? "Out of control" : $0.kind.label } ?? info.team?.name ?? "",
                color: info.color)
            if let story = info.storyLine {
                Text(story)
                    .font(.poke(8)).foregroundStyle(PokeUI.dim)
                    .lineLimit(1).truncationMode(.tail)
                    .layoutPriority(-1)
            }
            Spacer(minLength: 0)
            if info.rogue == nil, info.incident.foes.count > 1 {
                // The battles of the call, as the opponent's balls in a DS battle.
                DSTeamBalls(alive: info.incident.foes.indices.map { $0 >= info.incident.won })
            }
            if info.threatened {
                SirenTag(text: "SOS " + timeLeft, reduced: reduceMotion)
            } else {
                tag(info.rogue == nil ? "Safe" : "Calm", color: PokeGameColors.pokemon)
            }
        }
        .frame(height: 14)
    }

    private func tag(_ text: String, color: Color) -> some View {
        Text(text.uppercased())
            .font(.poke(7.5)).tracking(0.6)
            .foregroundStyle(.white)
            .padding(.horizontal, 8).padding(.vertical, 1.5)
            .background(SlantedShape(slant: 0.5).fill(color))
            .fixedSize()
    }

    /// "41H", "50MIN".
    private var timeLeft: String {
        let left = max(0, info.incident.deadline.timeIntervalSinceNow)
        return left >= 3600 ? "\(Int(left / 3600))H" : "\(max(1, Int(left / 60)))MIN"
    }

    // MARK: The text box

    private var text: String {
        switch phase {
        case let .plea(i): info.plea.indices.contains(i) ? info.plea[i] : ""
        case .mission: info.mission
        case let .thanks(i): info.thanks.indices.contains(i) ? info.thanks[i] : ""
        case .choice: "Will you try to catch \(info.rogue?.species ?? "it")? It seems to trust you now."
        }
    }

    private var hasMore: Bool {
        switch phase {
        case .plea: true
        case .mission, .choice: false
        case let .thanks(i): i + 1 < info.thanks.count || info.rogue != nil
        }
    }

    private func advance() {
        switch phase {
        case let .plea(i):
            if i + 1 < info.plea.count {
                phase = .plea(i + 1)
            } else {
                onAnswer()
                phase = .mission
            }
        case .mission, .choice: break
        case let .thanks(i):
            if i + 1 < info.thanks.count { phase = .thanks(i + 1) } else if info.rogue != nil { phase = .choice }
        }
    }

    @ViewBuilder private var commands: some View {
        switch phase {
        case .plea:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("They wait for you until \(DefenseRules.day(info.incident.deadline, now: Date()))")
            Button("Next", action: advance)
                .buttonStyle(.gameSecondary(compact: true))
        case .mission:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("They wait for you until \(DefenseRules.day(info.incident.deadline, now: Date()))")
            Button(info.rogue == nil ? "Battle" : "Calm it") { act { await onBattle() } }
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
                .disabled(busy)
        case let .thanks(i):
            if i + 1 < info.thanks.count || info.rogue != nil {
                Button("Next", action: advance)
                    .buttonStyle(.gameSecondary(compact: true))
            } else {
                Button("Close") { act { await onClose(false) } }
                    .buttonStyle(.game(PokeGameColors.pokemon, compact: true))
                    .disabled(busy)
            }
        case .choice:
            Button("Let go") { act { await onClose(false) } }
                .buttonStyle(.gameSecondary(compact: true))
                .disabled(busy)
            Button("Catch") { act { await onClose(true) } }
                .buttonStyle(.game(PokeGameColors.pokemon, compact: true))
                .disabled(busy)
        }
    }

    private func act(_ work: @escaping () async -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            await work()
            busy = false
        }
    }
}

/// "SOS 41H", flashing red and blue like a siren.
private struct SirenTag: View {
    let text: String
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: 1.2, curve: .linear, active: !reduced) { p in
            Text(text)
                .font(.poke(7.5)).tracking(0.6)
                .foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 1.5)
                .background(SlantedShape(slant: 0.5).fill(p < 0.5 ? PokeGameColors.fight : PokeGameColors.run))
                .fixedSize()
        }
    }
}

// MARK: - The scene

struct DefenseScene: View {
    let info: DefenseSOSInfo
    let phase: SOSPhase
    let rogueSprite: String?
    let reduced: Bool

    private var threatened: Bool { info.threatened }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let ground = h * 0.93
            ZStack(alignment: .topLeading) {
                DSBackdrop(art: info.incident.art, focus: info.incident.focus)
                    .colorMultiply(info.incident.night ? Color(hex: 0x6E7ACC) : .white)
                    .saturation(threatened ? 0.75 : 1)
                    .brightness(threatened ? -0.1 : 0.03)
                    .animation(.easeInOut(duration: 1.2), value: threatened)

                if threatened {
                    ThreatSky(color: info.color, smoke: info.rogue == nil, reduced: reduced)
                        .transition(.opacity)
                }

                // The townsfolk, further back: scared, then cheering.
                ForEach(Array(info.townsfolk.enumerated()), id: \.offset) { i, sprite in
                    townsperson(sprite, x: w * (i == 0 ? 0.475 : 0.535), feet: h * 0.74, height: h * 0.27, index: i)
                }

                // The threat, on the right.
                if let rogue = info.rogue {
                    roguePokemon(rogue, w: w, h: h, ground: ground)
                } else if threatened {
                    villains(w: w, h: h, ground: ground)
                }

                // The one who came to your gym.
                caller(x: w * 0.37, feet: ground, height: h * 0.48)

                // You and your partner.
                figure(TrainerSprite(id: info.you, figureHeight: h * 0.52), x: w * 0.12, feet: ground, shadow: 30)
                if let partner = info.partnerPath {
                    figure(HeightSprite(path: partner, height: h * 0.3, maxWidth: h * 0.42, flipped: true)
                        .pokemonIdle(amplitude: 1, period: 1.6),
                           x: w * 0.24, feet: ground, shadow: 26)
                    MoodBubble(mood: threatened ? (phase == .mission ? .angry : .exclaim) : .joy, size: 13,
                               animated: !reduced)
                        .position(x: w * 0.24 + 14, y: ground - h * 0.3 - 10)
                }

                if !threatened {
                    DSConfetti(reduced: reduced)
                        .transition(.opacity)
                }
            }
            .frame(width: w, height: h)
            .animation(.easeInOut(duration: 0.8), value: threatened)
        }
        .allowsHitTesting(false)
    }

    // MARK: People

    /// A figure standing with its feet on `feet`, on a small shadow.
    private func figure<V: View>(_ view: V, x: CGFloat, feet: CGFloat, shadow: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Ellipse().fill(Color.black.opacity(0.28))
                .frame(width: shadow, height: shadow * 0.22)
                .offset(y: shadow * 0.08)
            view
        }
        .frame(width: 140, height: 200, alignment: .bottom)
        .position(x: x, y: feet - 100)
    }

    private func townsperson(_ sprite: String, x: CGFloat, feet: CGFloat, height: CGFloat, index: Int) -> some View {
        LoopingPhase(period: 0.7 + Double(index) * 0.13, curve: .linear, active: !threatened && !reduced) { p in
            let hop = threatened ? 0 : abs(sin(p * .pi)) * 6
            ZStack {
                figure(TrainerSprite(id: sprite, flipped: index == 1, figureHeight: height), x: x, feet: feet - hop,
                       shadow: 18)
                MoodBubble(mood: threatened ? .sweat : (index == 0 ? .joy : .music), size: 11, animated: !reduced)
                    .position(x: x + 9, y: feet - height - 8 - hop)
            }
        }
        .brightness(threatened ? -0.22 : 0)
    }

    private func caller(x: CGFloat, feet: CGFloat, height: CGFloat) -> some View {
        let pleading: Bool = if case .plea = phase { true } else { false }
        let mood: EmoteKind = !threatened ? (phase == .choice ? .happy : .heart) : (pleading ? .exclaim : .sweat)
        return ZStack {
            // Facing you while they talk, the danger while you get ready.
            figure(TrainerSprite(id: info.caller.sprite, flipped: pleading || !threatened, figureHeight: height),
                   x: x, feet: feet, shadow: 24)
            MoodBubble(mood: mood, size: 13, animated: !reduced)
                .position(x: x + 12, y: feet - height - 10)
            if pleading || !threatened {
                NameTag(text: info.caller.name)
                    .position(x: x, y: feet - height - 26)
            }
        }
    }

    // MARK: The threat

    /// The ones still standing: the next one in front, the others behind.
    private func villains(w: CGFloat, h: CGFloat, ground: CGFloat) -> some View {
        let foes = info.incident.foes
        let left = Array(foes.indices.filter { $0 >= info.incident.won })
        return ZStack {
            // Back to front: the last one stands furthest.
            ForEach(Array(left.enumerated().reversed()), id: \.element) { order, index in
                let boss = foes[index] == .boss
                let depth = CGFloat(order)
                let height = h * (boss ? 0.58 : 0.5) * (1 - depth * 0.1)
                let x = w * (0.66 + 0.12 * depth)
                let feet = ground - depth * h * 0.07
                ZStack {
                    if boss {
                        // The boss's own dark presence.
                        RogueAura(color: info.color, reduced: reduced)
                            .frame(width: height * 1.1, height: height * 1.1)
                            .position(x: x, y: feet - height * 0.5)
                    }
                    figure(TrainerSprite(id: info.foeSprites[index], flipped: true, figureHeight: height),
                           x: x, feet: feet, shadow: 26)
                    if order == 0, phase == .mission {
                        MoodBubble(mood: .exclaim, size: 13, animated: !reduced)
                            .position(x: x - 12, y: feet - height - 10)
                    }
                }
                .brightness(order == 0 ? 0 : -0.12)
            }
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    @ViewBuilder
    private func roguePokemon(_ rogue: RogueThreat, w: CGFloat, h: CGFloat, ground: CGFloat) -> some View {
        let giant = rogue.kind == .dynamax || rogue.kind == .titan
        let height = h * (giant ? 0.82 : 0.64)
        let x = w * 0.77
        let feet = ground - h * 0.02
        let asleep = rogue.kind == .blocking && threatened
        ZStack {
            // Dynamax: the sky over it turns dark red, as in Galar.
            if threatened, rogue.kind == .dynamax {
                DynamaxClouds(reduced: reduced)
                    .frame(width: w, height: 40)
                    .position(x: w / 2, y: 20)
            }
            if threatened {
                RogueAura(color: info.color, reduced: reduced || asleep)
                    .frame(width: height * 1.35, height: height * 1.35)
                    .position(x: x, y: feet - height * 0.48)
                    .opacity(asleep ? 0.45 : 1)
            }
            figure(HeightSprite(path: rogueSprite, height: height, maxWidth: w * 0.36)
                .pokemonIdle(amplitude: threatened && !asleep ? 2 : 1, period: threatened && !asleep ? 0.8 : 1.8),
                   x: x, feet: feet, shadow: height * 0.8)
            MoodBubble(mood: threatened ? (asleep ? .sleep : .angry) : .happy, size: 15, animated: !reduced)
                .position(x: x - height * 0.32, y: max(14, feet - height - 6))
        }
    }
}

/// The speaker's name, as the later games show it over the text box.
private struct NameTag: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.poke(8))
            .foregroundStyle(DSBattleColors.text)
            .padding(.horizontal, 6).padding(.vertical, 1.5)
            .background(RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color(hex: 0x5A6B8C), lineWidth: 1))
            .fixedSize()
    }
}

/// A town in danger: the team's color in the air, alarm lights sweeping from the
/// top corners, smoke rising behind the villains.
private struct ThreatSky: View {
    let color: Color
    let smoke: Bool
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: reduced ? 40 : 4, curve: .linear) { p in
            Canvas { ctx, size in
                let w = size.width, h = size.height
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [color.opacity(0.32), color.opacity(0.05), .clear]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                // The alarm: one beam, then the other.
                for side in 0..<2 {
                    let on = side == 0 ? p < 0.5 : p >= 0.5
                    let k = (p.truncatingRemainder(dividingBy: 0.5)) / 0.5
                    let origin = CGPoint(x: side == 0 ? 0 : w, y: 0)
                    let swing = (side == 0 ? 1.0 : -1.0) * (0.35 + 0.5 * sin(k * .pi))
                    let angle = .pi / 2 - swing
                    let length = h * 1.3, spread = 0.16
                    var beam = Path()
                    beam.move(to: origin)
                    beam.addLine(to: CGPoint(x: origin.x + cos(angle - spread) * length, y: origin.y + sin(angle - spread) * length))
                    beam.addLine(to: CGPoint(x: origin.x + cos(angle + spread) * length, y: origin.y + sin(angle + spread) * length))
                    beam.closeSubpath()
                    ctx.fill(beam, with: .linearGradient(Gradient(colors: [color.opacity(on ? 0.38 : 0.08), .clear]),
                                                         startPoint: origin,
                                                         endPoint: CGPoint(x: origin.x + cos(angle) * length,
                                                                           y: origin.y + sin(angle) * length)))
                }
                guard smoke else { return }
                // Pixel smoke: round puffs on the pixel grid, rising behind the
                // villains, growing and fading. Lit a little on top.
                let px: CGFloat = max(2, (h / 70).rounded())
                for i in 0..<6 {
                    let t = (p * 0.5 + SceneNoise.rand(i, 3)).truncatingRemainder(dividingBy: 1)
                    let cx = w * (0.6 + 0.36 * SceneNoise.rand(i, 7)) + CGFloat(sin(t * 4 + Double(i))) * 5
                    let cy = h * (0.72 - 0.7 * t)
                    let cells = Int(3 + 4 * t)
                    let fade = 0.5 * (1 - t) * min(1, t * 6)
                    for gx in -cells...cells {
                        for gy in -cells...cells {
                            let d = sqrt(Double(gx * gx + gy * gy)) / Double(cells)
                            // A ragged edge.
                            guard d < 0.85 + 0.25 * SceneNoise.rand(gx * 31 + gy * 7 + i * 101, 5) else { continue }
                            let rect = CGRect(x: (cx / px).rounded() * px + CGFloat(gx) * px,
                                              y: (cy / px).rounded() * px + CGFloat(gy) * px, width: px, height: px)
                            let lit = gy < 0 && gx < 0 && d > 0.45
                            ctx.fill(Path(rect), with: .color(Color(white: lit ? 0.42 : 0.2).opacity(fade)))
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// A celebration: confetti falling (a saved town, a new World Champion).
struct DSConfetti: View {
    let reduced: Bool

    private static let colors: [Color] = [Color(hex: 0xF0C04A), Color(hex: 0xE5432D), Color(hex: 0x3D9BE9),
                                          Color(hex: 0x4CC764), Color.white, Color(hex: 0xF59AC4)]

    var body: some View {
        LoopingPhase(period: reduced ? 30 : 3.5, curve: .linear) { p in
            Canvas { ctx, size in
                for i in 0..<34 {
                    let t = (p + SceneNoise.rand(i, 1)).truncatingRemainder(dividingBy: 1)
                    let x = size.width * SceneNoise.rand(i, 2) + CGFloat(sin(t * 8 + Double(i))) * 5
                    let y = size.height * (t * 1.1 - 0.05)
                    let wide = sin(t * 12 + Double(i)) > 0
                    let rect = CGRect(x: x, y: y, width: wide ? 4 : 2, height: wide ? 2 : 4)
                    ctx.fill(Path(rect), with: .color(Self.colors[i % Self.colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
