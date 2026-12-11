//
//  MythicalEventView.swift
//  PokeNotch
//
//  A Mythical's place during its event (MythicalEvents): the place's name and ticket,
//  its scene, and the DS text box. The scene has something to touch that moves after
//  every touch; after the last one the Mythical awakens, and Fight starts the wild
//  battle (Ultra Balls). Each place draws its own scene: BirthIslandScene,
//  NewmoonIslandScene, FarawayIslandScene, WishHillScene, FlowerParadiseScene,
//  LibertyGardenScene, SpearPillarScene, IlexForestScene, SamiyaScene, PledgeGroveScene
//  DaharaCityScene and P2LaboratoryScene.
//

import SwiftUI

struct MythicalEventView: View {
    let event: MythicalEvent
    let loadSprite: (Int) async -> String?
    let onLater: () -> Void
    let onMeet: () async -> Void
    let onCry: () -> Void

    @State private var phase: MythicalPhase
    @State private var awakenedAt: Date?
    @State private var spritePath: String?
    @State private var finishing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `phase`, `awakenedAt` and `spritePath` start somewhere else only for previews
    /// and snapshots.
    init(event: MythicalEvent, phase: MythicalPhase = .arrive(0), awakenedAt: Date? = nil, spritePath: String? = nil,
         loadSprite: @escaping (Int) async -> String?, onLater: @escaping () -> Void,
         onMeet: @escaping () async -> Void, onCry: @escaping () -> Void) {
        self.event = event
        self.loadSprite = loadSprite
        self.onLater = onLater
        self.onMeet = onMeet
        self.onCry = onCry
        _phase = State(initialValue: phase)
        _awakenedAt = State(initialValue: awakenedAt)
        _spritePath = State(initialValue: spritePath)
    }

    private var ritual: MythicalRitual { event.ritual }

    var body: some View {
        VStack(spacing: 6) {
            header
            scene
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(accent, lineWidth: 2))
                .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2)
                    .strokeBorder(Color.white.opacity(0.3), lineWidth: 1))

            PokeCommandRow(height: 44) {
                PokeDialogBox(text: phase.text(ritual), hasMore: phase.advanced(ritual) != phase, light: true,
                              onAdvance: advance)
            } commands: {
                commands
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .task {
            if spritePath == nil { spritePath = await loadSprite(event.speciesID) }
            await SpriteImage.measureGround(spritePath)
        }
        .task(id: awakenedAt) { await awaken() }
    }

    @ViewBuilder private var scene: some View {
        let scene = RitualScene(ritual: ritual, phase: phase, awakenedAt: awakenedAt, spritePath: spritePath,
                                reduced: reduceMotion, onTouch: touch)
        switch event.id {
        case MythicalEvents.newmoonIsland.id: NewmoonIslandScene(scene: scene)
        case MythicalEvents.farawayIsland.id: FarawayIslandScene(scene: scene)
        case MythicalEvents.wishHill.id: WishHillScene(scene: scene)
        case MythicalEvents.flowerParadise.id: FlowerParadiseScene(scene: scene)
        case MythicalEvents.libertyGarden.id: LibertyGardenScene(scene: scene)
        case MythicalEvents.spearPillar.id: SpearPillarScene(scene: scene)
        case MythicalEvents.ilexForest.id: IlexForestScene(scene: scene)
        case MythicalEvents.samiya.id: SamiyaScene(scene: scene)
        case MythicalEvents.pledgeGrove.id: PledgeGroveScene(scene: scene)
        case MythicalEvents.daharaCity.id: DaharaCityScene(scene: scene)
        case MythicalEvents.p2Laboratory.id: P2LaboratoryScene(scene: scene)
        default: BirthIslandScene(scene: scene)
        }
    }

    /// The scene's frame.
    private var accent: Color {
        switch event.id {
        case MythicalEvents.newmoonIsland.id: Color(hex: 0x9C7BE8)
        case MythicalEvents.farawayIsland.id: Color(hex: 0xF59AC4)
        case MythicalEvents.wishHill.id: Color(hex: 0xF2CF5B)
        case MythicalEvents.flowerParadise.id: Color(hex: 0x7CCF7A)
        case MythicalEvents.libertyGarden.id: Color(hex: 0xFF8A3D)
        case MythicalEvents.spearPillar.id: Color(hex: 0xE9D28A)
        case MythicalEvents.ilexForest.id: Color(hex: 0x9BD85E)
        case MythicalEvents.samiya.id: Color(hex: 0x4FC3F7)
        case MythicalEvents.pledgeGrove.id: Color(hex: 0x8AB4F8)
        case MythicalEvents.daharaCity.id: Color(hex: 0xF2C14E)
        case MythicalEvents.p2Laboratory.id: Color(hex: 0xC04AE8)
        default: Color(hex: 0x7FA3FF)
        }
    }

    private var header: some View {
        HStack(spacing: 5) {
            PokeArrow(size: 6)
            Text(event.place.uppercased())
                .font(.poke(10)).tracking(0.3)
                .foregroundStyle(PokeUI.gold)
                .pokeTextShadow()
            Text(KeyItems.item(event.ticket)?.name ?? "")
                .font(.poke(10))
                .foregroundStyle(PokeUI.text)
                .pokeTextShadow()
            Spacer(minLength: 0)
        }
        .frame(height: 14)
    }

    @ViewBuilder private var commands: some View {
        switch phase {
        case .arrive:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("\(event.place) waits for you today")
            Button("Next", action: advance)
                .buttonStyle(.gameSecondary(compact: true))
        case .puzzle:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("\(event.place) waits for you today")
        case .awaken:
            Button("Next", action: {})
                .buttonStyle(.gameSecondary(compact: true))
                .disabled(true)
        case .appeared:
            Button("Fight", action: advance)
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
                .disabled(finishing)
        }
    }

    private func touch() {
        guard phase.isPuzzle else { return }
        let next = phase.touched(ritual)
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.6)) { phase = next }
        if next == .awaken { awakenedAt = Date() }
    }

    private func advance() {
        guard !finishing else { return }
        if let next = phase.advanced(ritual) {
            phase = next
        } else {
            finishing = true
            Task { await onMeet() }
        }
    }

    /// The awakening plays; the Mythical cries and waits.
    private func awaken() async {
        guard let start = awakenedAt, phase == .awaken else { return }
        let end = reduceMotion ? 0.8 : ritual.awakening
        let left = end - Date().timeIntervalSince(start)
        if left > 0 { try? await Task.sleep(for: .milliseconds(Int(left * 1000))) }
        guard !Task.isCancelled, phase == .awaken else { return }
        onCry()
        phase = .appeared
    }
}

// MARK: - What every scene shares

/// What a scene draws from.
struct RitualScene {
    let ritual: MythicalRitual
    let phase: MythicalPhase
    let awakenedAt: Date?
    let spritePath: String?
    let reduced: Bool
    let onTouch: () -> Void

    /// Touches so far, 0…1 (1 once it awakens).
    var progress: Double { Double(phase.touches(ritual)) / Double(max(1, ritual.touches)) }
    /// Where the thing to touch stands now.
    var spot: RitualSpot { ritual.spots[phase.spot(ritual)] }
    /// Where the Mythical comes out.
    var last: RitualSpot { ritual.spots[ritual.touches - 1] }
    /// The thing to touch is out (before the awakening).
    var showsTouch: Bool {
        switch phase {
        case .arrive, .puzzle: true
        case .awaken, .appeared: false
        }
    }
}

/// The scene's clock: its size, the time for things that move (0 = still, with
/// Reduce Motion), and the seconds since the awakening (negative before it; far past
/// its end once the Mythical stands there, or at once with Reduce Motion).
struct RitualClock<Content: View>: View {
    let scene: RitualScene
    @ViewBuilder let content: (_ size: CGSize, _ now: Double, _ t: Double) -> Content

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: scene.reduced && scene.phase != .awaken)) { context in
                let real = context.date.timeIntervalSinceReferenceDate
                let raw = scene.awakenedAt.map { context.date.timeIntervalSince($0) } ?? (scene.phase == .appeared ? 99 : -1)
                content(geo.size, scene.reduced ? 0 : real, scene.reduced && raw >= 0 ? 99 : raw)
            }
        }
    }
}

/// The thing to touch: it pops up at its spot and moves after every touch.
struct RitualTouch<Label: View>: View {
    let scene: RitualScene
    let at: CGPoint
    let size: CGSize
    let name: String
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: scene.onTouch) {
            label()
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(scene.phase.isPuzzle)
        .id(scene.phase.spot(scene.ritual))
        .transition(.scale(scale: 0.2).combined(with: .opacity))
        .position(at)
        .accessibilityLabel(name)
        .accessibilityHint(scene.phase.isPuzzle ? "Touch it" : "")
    }
}

/// A painted place under a scene: one of Pokémon Showdown's battle backgrounds (the
/// same art as the gym rooms, see GymBackdropArt), filling the scene's width with
/// the band at `focus` showing (0 = the image's top, 1 = its bottom). Until it's
/// downloaded, or offline, it draws nothing and the scene's own drawing shows.
struct SceneBackdrop: View {
    let art: String
    var focus: CGFloat = 0.5
    /// How much wider than the scene the image is drawn (1 = just the width).
    var zoom: CGFloat = 1

    @State private var loaded: String?

    var body: some View {
        GeometryReader { geo in
            if let path = loaded ?? GymBackdropArt.cachedPath(art), let image = GymBackdropImages.image(at: path) {
                let width = geo.size.width * zoom
                let height = max(geo.size.height, width * image.size.height / max(1, image.size.width))
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: height)
                    .offset(x: (geo.size.width - width) / 2, y: -(height - geo.size.height) * focus)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .task(id: art) {
            guard GymBackdropArt.cachedPath(art) == nil else { return }
            loaded = await GymBackdropArt.ensure(art)
        }
    }
}

/// A Mythical standing on the ground: the sprite's lowest pixel on `feet`, with a
/// soft shadow under it, so it never hovers over the scene. It grows from its feet.
struct StandingSprite: View {
    let path: String?
    let size: CGFloat
    let feet: CGPoint
    /// How wide its shadow is, as a fraction of `size`.
    var shadowWidth: CGFloat = 0.5
    var shadow: Double = 0.4
    var scale: CGFloat = 1

    var body: some View {
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(RadialGradient(colors: [Color.black.opacity(shadow), Color.black.opacity(shadow * 0.4), .clear],
                                     center: .center, startRadius: 0, endRadius: size * shadowWidth * 0.5))
                .frame(width: size * shadowWidth, height: size * shadowWidth * 0.22)
                .offset(y: size * shadowWidth * 0.08)
            SpriteImage(path: path, size: size, grounded: true)
        }
        .frame(width: size, height: size, alignment: .bottom)
        .scaleEffect(scale, anchor: .bottom)
        .position(x: feet.x, y: feet.y - size / 2)
    }
}

/// Steady pseudo-random numbers for the scenes' painters.
enum SceneNoise {
    /// A steady number in 0..<1 for `i`.
    static func rand(_ i: Int, _ salt: Int = 0) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 2_654_435_761 &+ salt &* 40_503 &+ 12_345)
        x ^= x >> 13; x = x &* 0x5851_F42D_4C95_7F2D; x ^= x >> 29
        return Double(x % 10_000) / 10_000
    }

    /// 0…1 between `start` and `end`.
    static func progress(_ t: Double, _ start: Double, _ end: Double) -> Double {
        min(1, max(0, (t - start) / (end - start)))
    }

    /// A four-pointed sparkle centered on zero.
    static func sparkle(_ r: CGFloat, thin: CGFloat = 0.28) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: -r))
        p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: r * thin, y: -r * thin))
        p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * thin, y: r * thin))
        p.addQuadCurve(to: CGPoint(x: -r, y: 0), control: CGPoint(x: -r * thin, y: r * thin))
        p.addQuadCurve(to: CGPoint(x: 0, y: -r), control: CGPoint(x: -r * thin, y: -r * thin))
        p.closeSubpath()
        return p
    }
}
