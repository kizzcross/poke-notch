//
//  LegendChoiceView.swift
//  PokeNotch
//
//  The new Champion's legendary, chosen like a starter: the region's dialogue in
//  the DS text box while the legends stand in the dark as silhouettes, then they
//  appear, each in its own home and framed in its version's color (Ho-Oh gold,
//  Lugia silver). Pick one, confirm, and it comes for the Master Ball.
//

import SwiftUI

/// Where the choice is: paging through the dialogue, choosing, confirming, and the
/// legend's answer. Pure value logic.
enum LegendChoicePhase: Equatable {
    case intro(Int)
    case choose
    case confirm
    case answered(Int)

    /// The legends come out of the dark on the line that names them.
    func revealed(in scene: LegendChoiceScene) -> Bool {
        if case let .intro(line) = self { return line >= scene.revealLine }
        return true
    }

    /// The text box for this phase (`chosen` = the selected legend).
    func text(in scene: LegendChoiceScene, chosen: LegendOption?) -> String {
        switch self {
        case let .intro(line): scene.intro[min(line, scene.intro.count - 1)]
        case .choose: chosen.map { scene.isLast ? scene.prompt : LegendChoiceScene.selected($0) } ?? scene.prompt
        case .confirm: chosen.map { scene.confirm($0) } ?? scene.prompt
        case let .answered(line): chosen.map { LegendChoiceScene.answered($0)[min(line, 1)] } ?? ""
        }
    }

    /// The next step from tapping the text box or Next (nil = done: the legend comes).
    func advanced(in scene: LegendChoiceScene) -> LegendChoicePhase? {
        switch self {
        case let .intro(line): line + 1 < scene.intro.count ? .intro(line + 1) : .choose
        case .choose, .confirm: self
        case let .answered(line): line + 1 < 2 ? .answered(line + 1) : nil
        }
    }
}

extension LegendChoiceScene {
    /// The intro line that names the legends.
    var revealLine: Int { isRematch ? 1 : 2 }
}

struct LegendChoiceView: View {
    let scene: LegendChoiceScene
    let loadSprite: (Int) async -> String?
    let onChoose: (Int) async -> Void

    @State private var phase: LegendChoicePhase
    @State private var selected: Int?
    @State private var sprites: [Int: String] = [:]
    @State private var finishing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `phase` and `selected` start somewhere else only for previews and snapshots.
    init(scene: LegendChoiceScene, phase: LegendChoicePhase = .intro(0), selected: Int? = nil,
         loadSprite: @escaping (Int) async -> String?, onChoose: @escaping (Int) async -> Void) {
        self.scene = scene
        self.loadSprite = loadSprite
        self.onChoose = onChoose
        _phase = State(initialValue: phase)
        _selected = State(initialValue: selected)
    }

    private var chosen: LegendOption? {
        let id = scene.isLast ? scene.legends.first?.speciesID : selected
        return scene.legends.first { $0.speciesID == id }
    }

    var body: some View {
        let revealed = phase.revealed(in: scene)
        VStack(spacing: 6) {
            header
            HStack(spacing: 6) {
                ForEach(scene.legends) { legend in
                    let isSelected = chosen?.speciesID == legend.speciesID && revealed
                    LegendPanel(legend: legend, spritePath: sprites[legend.speciesID], revealed: revealed,
                                selected: isSelected && !scene.isLast,
                                dimmed: phase == .confirm || phase.isAnswer ? !isSelected : false)
                        .onTapGesture { pick(legend) }
                }
            }
            .frame(maxHeight: .infinity)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.9), value: revealed)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selected)

            PokeCommandRow(height: 44) {
                PokeDialogBox(text: phase.text(in: scene, chosen: chosen),
                              hasMore: phase.advanced(in: scene) != phase,
                              light: true,
                              onAdvance: advance)
            } commands: {
                commands
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .task {
            for legend in scene.legends where sprites[legend.speciesID] == nil {
                sprites[legend.speciesID] = await loadSprite(legend.speciesID)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            PokeArrow(size: 6)
            Text(scene.region.name.uppercased())
                .font(.poke(10)).tracking(0.3)
                .foregroundStyle(PokeUI.gold)
                .pokeTextShadow()
            Text(scene.isLast ? "The last legend" : scene.isRematch ? "The legends still waiting" : "Choose your legend")
                .font(.poke(10))
                .foregroundStyle(PokeUI.text)
                .pokeTextShadow()
            Spacer(minLength: 0)
        }
        .frame(height: 14)
    }

    @ViewBuilder private var commands: some View {
        switch phase {
        case .intro, .answered:
            Button("Next", action: advance)
                .buttonStyle(.gameSecondary(compact: true))
                .disabled(finishing)
        case .choose:
            Button(scene.isLast ? "Accept" : "Choose") {
                phase = scene.isLast ? .answered(0) : .confirm
            }
            .buttonStyle(.game(PokeGameColors.fight, compact: true))
            .disabled(chosen == nil)
            .help(chosen == nil ? "Click a legend first" : "Take \(chosen?.name ?? "it") with you")
        case .confirm:
            Button("No") { phase = .choose }
                .buttonStyle(.gameSecondary(compact: true))
            Button("Yes") { phase = .answered(0) }
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
        }
    }

    private func pick(_ legend: LegendOption) {
        guard phase == .choose, !scene.isLast else { return }
        selected = legend.speciesID
    }

    private func advance() {
        guard !finishing else { return }
        if let next = phase.advanced(in: scene) {
            phase = next
        } else if let chosen {
            finishing = true
            Task { await onChoose(chosen.speciesID) }
        }
    }
}

private extension LegendChoicePhase {
    var isAnswer: Bool { if case .answered = self { true } else { false } }
}

/// One legend: its home behind it, standing on the ground, its name plate, and a
/// frame in its version's color (white keyline and the ▶ when selected).
private struct LegendPanel: View {
    let legend: LegendOption
    let spritePath: String?
    let revealed: Bool
    let selected: Bool
    let dimmed: Bool

    private var color: Color { Color(hex: UInt(legend.color)) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let size = min(h * 0.66, w * 0.78, 116)
            ZStack(alignment: .bottom) {
                BattleBackdrop(art: legend.art, fallbackLeft: color.opacity(0.7), fallbackRight: color.opacity(0.4))
                // Night, until they come out of the dark.
                Color.black.opacity(revealed ? 0 : 0.3)
                ZStack(alignment: .bottom) {
                    GroundBase(width: size * 1.05)
                        .offset(y: size * 1.05 * 0.1)
                    SpriteImage(path: spritePath, size: size, silhouette: true, grounded: true)
                        .brightness(-0.12)
                        .opacity(revealed ? 0 : 1)
                    SpriteImage(path: spritePath, size: size, grounded: true)
                        .opacity(revealed ? 1 : 0)
                }
                .padding(.bottom, h * 0.1)
                Color.black.opacity(dimmed ? 0.4 : 0)
            }
            .frame(width: w, height: h)
        }
        .overlay(alignment: .topLeading) { plate.padding(6) }
        .overlay(alignment: .bottomTrailing) {
            if revealed { versionTag.padding(6) }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color, lineWidth: selected ? 3 : 2))
        .overlay(RoundedRectangle(cornerRadius: 8).inset(by: selected ? 3 : 2)
            .strokeBorder(Color.white.opacity(selected ? 0.9 : 0.3), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(revealed ? "\(legend.name), \(legend.title)" : "A legend in the dark")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var plate: some View {
        HStack(spacing: 4) {
            if selected { PokeArrow(size: 7) }
            Text(revealed ? legend.name.uppercased() : "???")
                .font(.poke(10))
                .dsText()
                .lineLimit(1)
            if revealed {
                ForEach(legend.types, id: \.self) { TypeIcon(type: $0, size: 12) }
            }
        }
        .padding(.horizontal, 7)
        .frame(height: 19)
        .dsPlate()
    }

    /// The version it's the cover of, on a tag in that version's color.
    private var versionTag: some View {
        Text(legend.version.uppercased())
            .font(.poke(8))
            .foregroundStyle(Self.isLight(legend.color) ? DSBattleColors.text : Color.white)
            .padding(.horizontal, 5)
            .frame(height: 14)
            .background(RoundedRectangle(cornerRadius: 3).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.white.opacity(0.8), lineWidth: 1))
    }

    private static func isLight(_ hex: UInt32) -> Bool {
        let r = Double((hex >> 16) & 0xFF), g = Double((hex >> 8) & 0xFF), b = Double(hex & 0xFF)
        return 0.299 * r + 0.587 * g + 0.114 * b > 170
    }
}
