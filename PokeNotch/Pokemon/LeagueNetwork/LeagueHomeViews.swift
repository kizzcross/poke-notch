//
//  LeagueHomeViews.swift
//  PokeNotch
//
//  The League's home scene: you, your partner and some of your team walking
//  around your room, to scale (RealSize). Click anyone and they answer (see
//  RoomReactions); your partner's answer is a pet, like on the Partner screen.
//  Positions come from the clock (a step every few seconds, walked linearly by
//  SwiftUI) — no timers of its own.
//

import SwiftUI

/// Where a walker stands, from the clock alone: each one strolls along its own
/// slow wave (short steps at a calm pace) and now and then stops for a while.
nonisolated enum Wander {
    /// Seconds between steps (the walk between them is animated, linearly).
    static let step: TimeInterval = 3.2
    /// In every block of steps, a walker stands still for a few in a row.
    static let block: Int64 = 10
    static let restLength: Int64 = 3
    /// Smaller moves than this count as standing (no stride, no turning).
    static let stillness = 0.004

    /// Its path: two slow waves around its own part of the room (`home`, 0…1),
    /// phases and speeds its own (short steps).
    /// `reach` shortens its strolls (1 = the usual).
    static func path(seed: Int, at v: Double, home: Double = 0.5, reach: Double = 1) -> Double {
        let p1 = unit(seed, 0, salt: 7) * 2 * .pi, p2 = unit(seed, 0, salt: 8) * 2 * .pi
        let f1 = 0.22 + 0.1 * unit(seed, 0, salt: 9), f2 = 0.47 + 0.15 * unit(seed, 0, salt: 10)
        let x = home + reach * (0.16 * sin(f1 * v + p1) + 0.08 * sin(f2 * v + p2))
        return min(0.94, max(0.06, x))
    }

    /// Steps walked so far: the clock, minus the resting steps — so a pause just
    /// stops it on its path, and it carries on from there (never a jump).
    static func walked(seed: Int, tick: Int64) -> Double {
        let b = tick / block, i = tick - b * block
        let restStart = Int64(unit(seed, b, salt: 0) * Double(block - restLength + 1))
        let inBlock = i < restStart ? i : (i < restStart + restLength ? restStart : i - restLength)
        return Double(b * (block - restLength) + inBlock)
    }

    /// Horizontal spot (0…1) at step `tick`.
    static func spot(seed: Int, tick: Int64, home: Double = 0.5, reach: Double = 1) -> Double {
        path(seed: seed, at: walked(seed: seed, tick: tick), home: home, reach: reach)
    }

    /// Everyone's own part of the room (its middle, 0…1), left to right: wide ones
    /// get more of it, so they don't end up in a pile.
    static func lanes(_ widths: [Double]) -> [Double] {
        let total = widths.reduce(0, +)
        guard total > 0 else { return widths.map { _ in 0.5 } }
        var left = 0.0
        return widths.map { width in
            defer { left += width }
            return (left + width / 2) / total
        }
    }

    /// How far back it stands (0 = front, 1 = back), drifting slowly as it walks.
    static func depth(seed: Int, tick: Int64) -> Double {
        0.5 + 0.5 * sin(0.17 * walked(seed: seed, tick: tick) + unit(seed, 0, salt: 11) * 2 * .pi)
    }

    /// You and your partner keep to the front half of the room, the rest of your
    /// team to the back half: nobody ever stands in front of you two.
    static func depth(seed: Int, tick: Int64, inFront: Bool) -> Double {
        depth(seed: seed, tick: tick) * 0.45 + (inFront ? 0 : 0.55)
    }

    /// Walking during this step (vs. standing).
    static func isWalking(seed: Int, tick: Int64, home: Double = 0.5, reach: Double = 1) -> Bool {
        abs(spot(seed: seed, tick: tick, home: home, reach: reach)
            - spot(seed: seed, tick: tick - 1, home: home, reach: reach)) > stillness
    }

    /// Facing the way of its latest walk — standing still never turns it around.
    static func facesRight(seed: Int, tick: Int64, home: Double = 0.5, reach: Double = 1) -> Bool {
        var t = tick
        for _ in 0..<16 {
            let now = spot(seed: seed, tick: t, home: home, reach: reach)
            let before = spot(seed: seed, tick: t - 1, home: home, reach: reach)
            if abs(now - before) > stillness { return now > before }
            t -= 1
        }
        return false
    }

    /// A stable number in [0, 1) (SplitMix64 over the seed, the step and a salt).
    static func unit(_ seed: Int, _ tick: Int64, salt: UInt64) -> Double {
        var z = UInt64(bitPattern: tick) &* 0x9E3779B97F4A7C15 &+ UInt64(bitPattern: Int64(seed)) &* 0xD1B54A32D192ED03 &+ salt
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53)
    }
}

/// A little stride while walking, the usual breath while standing (one clock, so
/// switching between them never rebuilds the sprite or its bubble).
private struct Stride: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let walking: Bool
    let seed: Int

    func body(content: Content) -> some View {
        LoopingPhase(period: walking ? 0.36 : 1.3 + Double(seed % 5) * 0.1, curve: walking ? .linear : .pulse,
                     active: !reduceMotion) { p in
            content
                .offset(y: walking ? -abs(sin(p * .pi)) * 2 : 0)
                .scaleEffect(x: walking ? 1 : 1 - 0.006 * p, y: walking ? 1 : 1 + 0.012 * p, anchor: .bottom)
        }
    }
}

/// Someone who came for help: runs in from the door, then waits hopping with
/// worry, a "!" over their head.
private struct RunningCaller: View {
    let caller: DefenseCaller
    let height: CGFloat
    /// From the door to their spot.
    let distance: CGFloat
    let reduced: Bool
    @State private var arrived: Bool

    init(caller: DefenseCaller, height: CGFloat, distance: CGFloat, reduced: Bool) {
        self.caller = caller
        self.height = height
        self.distance = distance
        self.reduced = reduced
        // With Reduce Motion they're simply there.
        _arrived = State(initialValue: reduced)
    }

    var body: some View {
        // Running: quick strides; then a little hop now and then.
        LoopingPhase(period: arrived ? 1.1 : 0.3, curve: .linear, active: !reduced) { p in
            TrainerSprite(id: caller.sprite, flipped: true, figureHeight: height)
                .offset(y: arrived ? (p < 0.22 ? -sin(p / 0.22 * .pi) * 3 : 0) : -abs(sin(p * .pi)) * 2.5)
        }
        .overlay(alignment: .top) {
            MoodBubble(reaction: nil, mood: .exclaim, size: 18).offset(y: -20)
                .opacity(arrived ? 1 : 0)
        }
        .frame(width: 60, height: height, alignment: .bottom)
        .background(alignment: .bottom) {
            ZStack {
                // A red glow on the floor where they stand: this one is about you.
                LoopingPhase(period: 1.4, curve: .pulse, active: !reduced) { p in
                    Ellipse()
                        .fill(RadialGradient(colors: [Color(hex: 0xFF3B3B).opacity(0.75 - 0.3 * p), .clear],
                                             center: .center, startRadius: 0, endRadius: 30))
                        .frame(width: 62, height: 14)
                }
                .opacity(arrived ? 1 : 0)
                Ellipse().fill(.black.opacity(0.34)).frame(width: min(40, height * 0.6), height: 6)
            }
            .offset(y: 3)
        }
        .offset(x: arrived ? 0 : distance)
        .onAppear {
            guard !arrived else { return }
            withAnimation(.easeOut(duration: 1.1)) { arrived = true }
        }
    }
}

/// The gym when someone comes for help: the lights go down and a siren turns, red
/// from one side and blue from the other. `.room` lights the room behind everyone,
/// `.wash` tints the whole scene a little.
private struct GymAlarmLight: View {
    enum Layer { case room, wash }
    let layer: Layer
    let reduced: Bool

    var body: some View {
        LoopingPhase(period: 1.4, curve: .linear, active: !reduced) { p in
            let wave = sin(p * 2 * .pi)
            let red = reduced ? 0.6 : max(0, wave)
            let blue = reduced ? 0.6 : max(0, -wave)
            let strength = layer == .room ? 0.85 : 0.25
            ZStack {
                if layer == .room { Color.black.opacity(0.3) }
                RadialGradient(colors: [Color(hex: 0xFF2E2E).opacity(strength * red), .clear],
                               center: UnitPoint(x: 0.08, y: 0.05), startRadius: 0, endRadius: 190)
                    .blendMode(.screen)
                RadialGradient(colors: [Color(hex: 0x2E6BFF).opacity(strength * blue), .clear],
                               center: UnitPoint(x: 0.92, y: 0.05), startRadius: 0, endRadius: 190)
                    .blendMode(.screen)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A five-pointed star.
struct RatingStar: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.05), r = min(rect.width, rect.height) / 2 * 1.08
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2, k = i.isMultiple(of: 2) ? r : r * 0.48
            let point = CGPoint(x: c.x + cos(a) * k, y: c.y + sin(a) * k)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

/// A gym's stars, out of five.
struct GymStars: View {
    let count: Int
    var size: CGFloat = 8
    /// Hide the ones you don't have.
    var filledOnly = false

    var body: some View {
        HStack(spacing: max(1, size * 0.15)) {
            ForEach(0..<(filledOnly ? count : 5), id: \.self) { i in
                RatingStar().fill(i < count ? PokeUI.gold : PokeUI.keyline).frame(width: size, height: size)
            }
        }
        .help("\(GymBuilding.grade(count)) · \(count) of 5 stars")
    }
}

/// Your room, alive: the backdrop, your gym's name, and everyone walking around.
struct GymScene: View {
    @EnvironmentObject var game: GameStore
    let gym: PlayerGym
    let rank: LeagueRank
    let team: [OwnedPokemon]
    let region: GymRegion
    let build: GymBuild
    var reputation = 0
    /// A rival visiting your gym.
    var visitor: LeagueRival?
    /// Someone asking for help (DefenseSOSView), by the door.
    var caller: DefenseCaller?
    var onCaller: () -> Void = {}
    var onTalk: () -> Void = {}
    var onBuild: () -> Void = {}
    var onPhoto: () -> Void = {}
    /// A line for the text box under the room (someone you clicked answering).
    var onSay: (String) -> Void = { _ in }
    let onEdit: () -> Void
    /// "+2" over the garden, right after you pick it.
    @State private var picked = 0
    /// The Mega Evolution playing after Mega Evolve is pressed here (MegaEvolutionFX).
    @State private var megaScene: MegaScene?
    /// Until the sequence bursts, the old form stays on screen.
    @State private var megaRevealed = true
    /// The room's menu (Build, Edit, Photo), open over the room like the games' X menu.
    @State private var menuOpen = false
    /// Whoever you clicked, answering (by their uuid).
    @State private var pokes: [UUID: RoomPoke] = [:]
    /// You, when you click yourself.
    @State private var yourPoke: RoomPoke?
    /// You look at the one you clicked.
    @State private var lookingAt: UUID?
    @State private var pokeSerial = 0
    /// A spar you started from the Menu (GymSpar; the clock starts the others).
    @State private var manualSpar: GymSpar.Plan?
    /// Everyone's moves, for sparring.
    @State private var sparMoves: [UUID: [BattleMove]] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The footer's margin on each side.
    static let footerInset: CGFloat = 8
    /// Tallest figure, in points (the scene's free height).
    private static let budget: CGFloat = 64
    /// Short strolls: everyone stays around their own part of the room.
    private static let reach = 0.4

    var body: some View {
        let partner = game.activePokemon()
        let walkers = Self.walkers(partner: partner, team: team)
        let looks = walkers.map { game.gymLook(of: $0, revealed: megaRevealed) }
        // To scale: you (1.8 m) and everyone's real height (a Mega form's own); unknown
        // ones count as 1 m until fetched.
        let meters = [RealSize.trainerMeters] + looks.map { game.heightMeters(pokemonID: $0.pokemonID) ?? 1 }
        let heights = RealSize.heights(meters, budget: Self.budget)
        let homes = Self.homes(walkers: walkers, looks: looks, heights: heights)
        ZStack {
            LeagueRoomBackdrop(rank: rank, room: gym.room(for: rank), color: TypeArt.color(gym.type))
            // Someone came for help: the lights go down and the siren turns.
            if caller != nil { GymAlarmLight(layer: .room, reduced: reduceMotion) }
            // The room darkens while your partner gathers Mega power (it stays lit).
            MegaSceneLight(scene: megaScene, layer: .dim)
            VStack(spacing: 0) {
                header
                stage(walkers: walkers, looks: looks, partner: partner, heights: heights, homes: homes)
                GymFooter(gym: gym, build: build)
                    .padding(.horizontal, Self.footerInset).padding(.bottom, 5)
            }
            if caller != nil { GymAlarmLight(layer: .wash, reduced: reduceMotion) }
            MegaSceneLight(scene: megaScene, layer: .flash)
            if menuOpen {
                // A click anywhere else closes it.
                Color.clear.contentShape(Rectangle()).onTapGesture { closeMenu() }
                roomMenu(spar: nextSpar(walkers: walkers, looks: looks, homes: homes, partner: partner))
                    .padding(.top, 25).padding(.trailing, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(.opacity)
            }
        }
        .modifier(MegaShake(scene: megaScene))
        .pokeWindow()
        .task(id: looks.map(\.pokemonID)) { await game.ensureHeights(looks.map(\.pokemonID)) }
        // Their moves, for sparring.
        .task(id: walkers.map(\.uuid)) {
            for mon in walkers { sparMoves[mon.uuid] = await game.battleMoves(for: mon) }
        }
        // Mega Evolve pressed in the footer: the same sequence as on the Partner screen.
        .onChange(of: game.megaFlashTick) { _, _ in
            megaRevealed = false
            megaScene = MegaScene(start: Date(), reduced: reduceMotion)
        }
        .task(id: megaScene?.start) {
            guard let scene = megaScene else { return }
            try? await Task.sleep(for: .seconds(MegaTimeline.revealDelay(reduced: scene.reduced)))
            megaRevealed = true
            try? await Task.sleep(for: .seconds(MegaTimeline.endDelay(reduced: scene.reduced)
                - MegaTimeline.revealDelay(reduced: scene.reduced)))
            if megaScene == scene { megaScene = nil }
        }
    }

    /// Your partner first, then up to three of your team.
    static func walkers(partner: OwnedPokemon?, team: [OwnedPokemon]) -> [OwnedPokemon] {
        var out = partner.map { [$0] } ?? []
        for mon in team where out.count < 4 && !out.contains(where: { $0.uuid == mon.uuid }) {
            out.append(mon)
        }
        return out
    }

    private var header: some View {
        HStack(spacing: 4) {
            LeagueBadgeIcon(art: gym.badgeArt, tint: gym.badgeTint, size: 18).help(gym.badgeName)
            VStack(alignment: .leading, spacing: 0) {
                Text(rank == .gymLeader ? gym.name : "\(game.trainerName)'s room")
                    .font(.poke(11)).foregroundStyle(PokeUI.text).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(gym.title.isEmpty ? GymBuilding.grade(build.stars) : "\(game.trainerName), \(gym.title)")
                    .font(.poke(8)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 2)
            Button {
                withAnimation(.easeOut(duration: 0.12)) { menuOpen.toggle() }
            } label: {
                HStack(spacing: 3) {
                    // Something to build waits inside.
                    if GymBuilding.canBuild(build) { Circle().fill(PokeUI.gold).frame(width: 5, height: 5) }
                    Text("Menu")
                }
            }
            .buttonStyle(PokeMiniButtonStyle())
            .help("Build, edit or take a picture of your gym")
        }
        .padding(.horizontal, 8).padding(.top, 6)
    }

    /// Build, Spar, Edit and Photo in a small window over the room, with the ▶ cursor.
    /// `spar`: the spar Spar would start (nil: not now).
    private func roomMenu(spar: SparRun?) -> some View {
        VStack(spacing: 0) {
            Button { closeMenu(); onBuild() } label: {
                HStack(spacing: 4) {
                    Text("Build")
                    Spacer(minLength: 2)
                    if GymBuilding.canBuild(build) { Circle().fill(PokeUI.gold).frame(width: 5, height: 5) }
                    Text(GymBuilding.money(build.funds)).font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.dim)
                }
            }
            .buttonStyle(PokeMenuItemStyle(size: 10))
            .help("\(GymBuilding.money(build.funds)) of prize money to spend on your gym")
            Button("Spar") { closeMenu(); if let spar { startSpar(spar) } }
                .buttonStyle(PokeMenuItemStyle(size: 10))
                .disabled(spar == nil)
                .help(spar.map { "Ask \($0.leftName) and \($0.rightName) for a sparring match" }
                    ?? "Two of your team can spar when the room is calm")
            Button("Edit") { closeMenu(); onEdit() }
                .buttonStyle(PokeMenuItemStyle(size: 10))
                .help("Change your gym")
            Button { closeMenu(); onPhoto() } label: {
                HStack(spacing: 4) {
                    Text("Photo")
                    Spacer(minLength: 2)
                    PixelArtView(art: GymArt.camera, scale: 1)
                }
            }
            .buttonStyle(PokeMenuItemStyle(size: 10))
            .help("Take a picture of your gym")
        }
        .padding(4)
        .frame(width: 118)
        .pokeWindow()
    }

    private func closeMenu() {
        withAnimation(.easeOut(duration: 0.12)) { menuOpen = false }
    }

    private func stage(walkers: [OwnedPokemon], looks: [(spritePath: String?, pokemonID: Int)],
                       partner: OwnedPokemon?, heights: [CGFloat], homes strolls: [Double]) -> some View {
        // On the clock's own beat, so a spar's walk-in starts on time.
        TimelineView(.periodic(from: Wander.stepStart(.now), by: Wander.step)) { timeline in
            let tick = Wander.tick(at: timeline.date)
            GeometryReader { geo in
                // Two of them sparring: everyone takes their place (GymSpar).
                let run = sparRun(plan: GymSpar.current(at: tick, manual: manualSpar), walkers: walkers, looks: looks,
                                  homes: strolls, partner: partner, now: timeline.date)
                let walkingIn = run?.walking(at: tick) ?? false
                let width = max(1, geo.size.width - 36)
                ZStack {
                    GymBackProps(build: build, type: gym.type, region: region, reputation: reputation,
                                 trophy: game.showsTrophy, crystal: game.showsCrystal, personHeight: heights[0], size: geo.size, tick: tick)
                        .zIndex(-1)
                    let ready = GymBuilding.gardenReady(build, now: timeline.date)
                    GymCandy(size: geo.size, ready: ready, onPick: pick)
                        .zIndex(1.5)
                    if picked > 0 {
                        Text("+\(picked)").font(.poke(11)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                            .position(x: GymBack.gardenX, y: geo.size.height - GymBack.line - 21)
                            .zIndex(1.5)
                            .transition(.offset(y: 8).combined(with: .opacity))
                    }
                    // Someone came for help: everyone makes room for them on the right.
                    let homes = strolls.map { caller == nil ? $0 : Self.makeRoom($0) }
                    // Where someone is headed (0 = you, then the walkers), in points.
                    let xAt: (Int) -> CGFloat = { k in
                        if let place = run?.places[k] { return 18 + CGFloat(place.x) * width }
                        return spotX(seed: k == 0 ? 1 : 101 + (k - 1) * 37, home: homes[k], tick: tick, width: geo.size.width)
                    }
                    // A visitor waits by the door, facing you, until you talk.
                    if let visitor {
                        TrainerSprite(id: visitor.look, figureHeight: heights[0])
                            .overlay(alignment: .top) {
                                MoodBubble(reaction: nil, mood: .exclaim, size: 18).offset(y: -20)
                            }
                            .frame(width: 60, height: heights[0], alignment: .bottom)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: onTalk)
                            .help("Talk to \(visitor.name)")
                            .position(x: geo.size.width - 24, y: geo.size.height - 2 - heights[0] / 2)
                            .zIndex(2)
                    }
                    // Someone came for help: they run in from the door to the middle of the
                    // room, hopping with worry, until you hear them out.
                    let callerX = geo.size.width * Self.callerSpot
                    if let caller {
                        RunningCaller(caller: caller, height: heights[0], distance: geo.size.width - callerX + 30,
                                      reduced: reduceMotion)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: onCaller)
                            .help("\(caller.name) needs your help")
                            .position(x: callerX, y: geo.size.height - 1 - heights[0] / 2)
                            .zIndex(3)
                    }
                    // You turn to whoever came for help, or to the one you clicked.
                    let youX = xAt(0)
                    let looked = lookingAt.flatMap { id in walkers.firstIndex { $0.uuid == id } }
                    walker(seed: 1, home: homes[0], tick: tick, in: geo.size, height: heights[0], inFront: true,
                           place: run?.places[0], walkingIn: walkingIn) { right in
                        TrainerSprite(id: game.trainerSpriteID,
                                      flipped: caller != nil ? youX < callerX : looked.map { youX < xAt($0 + 1) } ?? right,
                                      figureHeight: heights[0])
                            .transaction { $0.animation = nil }
                            .modifier(RoomPokeMotion(poke: yourPoke, reduced: reduceMotion))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                rollCall(walkers, partner: partner, looks: looks, busy: run.map { [$0.left, $0.right] } ?? [])
                            }
                            .help("Call your team")
                    }
                    ForEach(Array(walkers.enumerated()), id: \.element.uuid) { i, mon in
                        let isPartner = mon.uuid == partner?.uuid
                        let poke = pokes[mon.uuid]
                        let fighting = run?.fighting(mon.uuid) == true
                        walker(seed: 101 + i * 37, home: homes[i + 1], tick: tick, in: geo.size, height: heights[i + 1],
                               inFront: isPartner, place: run?.places[i + 1], walkingIn: walkingIn) { right in
                            let scene = isPartner ? megaScene : nil
                            let x = xAt(i + 1)
                            // Your partner looks at whoever came for help, alarmed; anyone
                            // you click turns to you; the two sparring keep their eyes on each other.
                            let faces = fighting ? right
                                : isPartner && caller != nil ? x < callerX : (poke != nil ? x < youX : right)
                            HeightSprite(path: looks[i].spritePath, height: heights[i + 1], maxWidth: 90, flipped: faces)
                                // Turning around is instant (an animated flip squashed the sprite).
                                .transaction { $0.animation = nil }
                                .modifier(MegaSpriteLook(scene: scene))
                                .background { MegaEvolutionEffect(scene: scene, layer: .behind, creature: heights[i + 1]) }
                                .overlay { MegaEvolutionEffect(scene: scene, layer: .front, creature: heights[i + 1]) }
                                .overlay(alignment: .top) {
                                    if isPartner {
                                        MoodBubble(reaction: game.partnerReaction,
                                                   mood: caller != nil ? .exclaim
                                                       : EmoteKind.for(game.companionActivity(now: timeline.date)),
                                                   size: 18)
                                            .offset(y: -20)
                                    } else if let poke {
                                        MoodBubble(reaction: poke.bubble, size: 18).offset(y: -20)
                                    }
                                }
                                .modifier(RoomPokeMotion(poke: poke, reduced: reduceMotion))
                                .overlay { RoomPuffView(poke: poke, reduced: reduceMotion).padding(-18) }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if fighting {
                                        onSay("\(mon.displayName) is too focused on the match to notice you.")
                                    } else {
                                        self.poke(mon, isPartner: isPartner, cry: looks[i].pokemonID)
                                    }
                                }
                                .help(isPartner ? "Pet \(mon.displayName)" : "Talk to \(mon.displayName)")
                        }
                        // Rushing in, the little lunge, the blinking when hit.
                        .modifier(SparPose(run: fighting ? run : nil, isLeft: run?.left == mon.uuid,
                                           distance: CGFloat(GymSpar.rightSpot - GymSpar.leftSpot) * width))
                    }
                    // The moves' light, over everyone.
                    SparFXLayer(run: run, stage: Self.sparStage(run, walkers: walkers, heights: heights, size: geo.size),
                                reduced: reduceMotion)
                        .zIndex(2.5)
                }
                .task(id: run) { await narrate(run, partner: partner) }
            }
        }
    }

    /// Where the two sparring stand, for the moves' light: the left one as the player.
    private static func sparStage(_ run: SparRun?, walkers: [OwnedPokemon], heights: [CGFloat], size: CGSize) -> FXStage {
        let width = max(1, size.width - 36)
        let foot = size.height - 3 - CGFloat(GymSpar.fighterDepth) * 12
        let height = { (id: UUID?) -> CGFloat in
            id.flatMap { id in walkers.firstIndex { $0.uuid == id } }.map { heights[$0 + 1] } ?? 40
        }
        let lh = height(run?.left), rh = height(run?.right)
        return FXStage(player: CGPoint(x: 18 + CGFloat(GymSpar.leftSpot) * width, y: foot - lh / 2),
                       opponent: CGPoint(x: 18 + CGFloat(GymSpar.rightSpot) * width, y: foot - rh / 2),
                       playerSize: GymSpar.fxSize(height: lh), opponentSize: GymSpar.fxSize(height: rh),
                       playerFeet: foot, opponentFeet: foot)
    }

    /// When nobody has moves yet (still loading, or none found): a Tackle.
    private static let tackle = BattleMove(id: "tackle", type: "normal", power: 40, physical: true)

    /// The spar `plan` with your team as it is now, ready to draw (nil: no plan,
    /// someone at the door, a Mega Evolution playing, or no two who can fight; a
    /// sleeping partner sits it out).
    private func sparRun(plan: GymSpar.Plan?, walkers: [OwnedPokemon], looks: [(spritePath: String?, pokemonID: Int)],
                         homes: [Double], partner: OwnedPokemon?, now: Date) -> SparRun? {
        guard let plan, caller == nil, visitor == nil, megaScene == nil else { return nil }
        let resting = game.companionActivity(now: now).isResting
        let able = walkers.indices.filter { i in
            !(walkers[i].uuid == partner?.uuid && resting) && sparMoves[walkers[i].uuid] != nil
        }
        let fighters = able.map { i in
            GymSpar.Fighter(name: walkers[i].displayName, types: walkers[i].types,
                            moves: sparMoves[walkers[i].uuid].map { $0.isEmpty ? [Self.tackle] : $0 } ?? [Self.tackle])
        }
        guard let match = GymSpar.match(seed: plan.seed, fighters: fighters, homes: able.map { homes[$0 + 1] }) else { return nil }
        let l = able[match.left], r = able[match.right]
        return SparRun(plan: plan, left: walkers[l].uuid, right: walkers[r].uuid,
                       leftName: walkers[l].displayName, rightName: walkers[r].displayName,
                       leftCry: looks[l].pokemonID, rightCry: looks[r].pokemonID,
                       attacks: match.attacks, recipes: match.attacks.map { GymSpar.recipe(for: $0.move) },
                       places: GymSpar.places(homes: homes, left: l + 1, right: r + 1))
    }

    /// The spar the Menu's Spar would start: on the next step (nil while one is on
    /// or about to start).
    private func nextSpar(walkers: [OwnedPokemon], looks: [(spritePath: String?, pokemonID: Int)],
                          homes: [Double], partner: OwnedPokemon?) -> SparRun? {
        let now = Date(), tick = Wander.tick(at: now)
        guard GymSpar.current(at: tick, manual: manualSpar) == nil,
              GymSpar.current(at: tick + 1, manual: manualSpar) == nil else { return nil }
        return sparRun(plan: GymSpar.Plan(start: tick + 1, seed: tick, loud: true), walkers: walkers, looks: looks,
                       homes: homes, partner: partner, now: now)
    }

    /// Spar from the Menu: you call the two out, and they start on the next step.
    private func startSpar(_ run: SparRun) {
        // From the step after the click (the menu may have been open a while): same
        // seed, so the same two.
        manualSpar = GymSpar.Plan(start: Wander.tick(at: Date()) + 1, seed: run.plan.seed, loud: true)
        pokeSerial += 1
        let serial = pokeSerial
        yourPoke = RoomPoke(serial: serial, at: Date(), reaction: RoomReaction(emote: .exclaim, motion: .hop, line: ""), streak: 0)
        onSay("\(run.leftName) and \(run.rightName), let's see a sparring match!")
        Task {
            try? await Task.sleep(for: .seconds(RoomReactions.bubbleDuration))
            if yourPoke?.serial == serial { yourPoke = nil }
        }
    }

    /// The text box calls the spar as it goes (from where it is, if you open the
    /// notch in the middle of it); the cries come with one you started; at the end
    /// both of them react.
    private func narrate(_ run: SparRun?, partner: OwnedPokemon?) async {
        guard let run else { return }
        let lines = run.narration
        var events: [(at: Double, act: () -> Void)] = lines.map { line in (line.at, { onSay(line.text) }) }
        if run.plan.loud {
            for attack in run.attacks {
                let cry = attack.fromLeft ? run.leftCry : run.rightCry
                events.append((attack.at, { game.playCry(pokemonID: cry, volume: 0.2, clicked: true) }))
            }
        }
        events.append((GymSpar.closing, { finishSpar(run, partner: partner) }))
        events.sort { $0.at < $1.at }
        let elapsed = Date().timeIntervalSince(run.start)
        if let current = lines.last(where: { $0.at <= elapsed }), elapsed - current.at < 2.5 { onSay(current.text) }
        for event in events where event.at > elapsed {
            let wait = event.at - Date().timeIntervalSince(run.start)
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            event.act()
        }
    }

    /// The match is over: the one who hit last is all smiles, the other one wipes
    /// its brow.
    private func finishSpar(_ run: SparRun, partner: OwnedPokemon?) {
        pokeSerial += 1
        let serial = pokeSerial, now = Date()
        let ends: [(UUID, EmoteKind, RoomMotion)] = [(run.left, .joy, .bounce), (run.right, .sweat, .hop)]
        for (id, emote, motion) in ends {
            pokes[id] = RoomPoke(serial: serial, at: now, reaction: RoomReaction(emote: emote, motion: motion, line: ""), streak: 0)
            if id == partner?.uuid { game.react(emote, duration: RoomReactions.bubbleDuration, now: now) }
        }
        Task {
            try? await Task.sleep(for: .seconds(RoomReactions.bubbleDuration + 0.3))
            for (id, poke) in pokes where poke.serial == serial { pokes[id] = nil }
        }
    }

    /// Where someone asking for help stops: in the room, on the right, with space
    /// around them (everyone else steps to the left, see makeRoom).
    private static let callerSpot: CGFloat = 0.82

    /// A stroll's home while someone asks for help: squeezed into the left of the room.
    private static func makeRoom(_ home: Double) -> Double { 0.05 + home * 0.48 }

    /// Where a walker is headed this step, in points across the room (to face
    /// someone: sprites face left, so "x < theirs" = flipped, facing right).
    private func spotX(seed: Int, home: Double, tick: Int64, width: CGFloat) -> CGFloat {
        18 + CGFloat(Wander.spot(seed: seed, tick: tick, home: home, reach: Self.reach)) * max(1, width - 36)
    }

    /// You clicked one of them: it turns to you and answers (RoomReactions); your
    /// partner's answer is a pet (friendship, like on the Partner screen).
    private func poke(_ mon: OwnedPokemon, isPartner: Bool, cry: Int) {
        let now = Date()
        let streak = pokes[mon.uuid].map { now.timeIntervalSince($0.at) < RoomReactions.streakWindow ? $0.streak + 1 : 1 } ?? 1
        if isPartner { game.pet(now: now) } else { game.playCry(pokemonID: cry, volume: 0.3, clicked: true) }
        let context = RoomPokeContext(name: mon.displayName, types: mon.types, affection: game.affection(of: mon),
                                      resting: isPartner && game.companionActivity(now: now).isResting,
                                      night: TimeOfDay.at(now).isNight, shiny: mon.isShiny, streak: streak)
        let reaction = RoomReactions.react(context, rolls: (.random(in: 0..<1), .random(in: 0..<1), .random(in: 0..<1)))
        if isPartner { game.react(reaction.emote, duration: RoomReactions.bubbleDuration, now: now) }
        pokeSerial += 1
        let serial = pokeSerial
        pokes[mon.uuid] = RoomPoke(serial: serial, at: now, reaction: reaction, streak: streak)
        lookingAt = mon.uuid
        onSay(reaction.line)
        Task {
            try? await Task.sleep(for: .seconds(RoomReactions.bubbleDuration + 0.3))
            if pokes[mon.uuid]?.serial == serial { pokes[mon.uuid] = nil }
            if lookingAt == mon.uuid, pokes[mon.uuid] == nil { lookingAt = nil }
        }
    }

    /// You clicked yourself: you hop, and everyone turns to look at you, one after
    /// the other, with a bubble each (your partner calls out).
    /// `busy`: the two sparring, who don't look.
    private func rollCall(_ walkers: [OwnedPokemon], partner: OwnedPokemon?,
                          looks: [(spritePath: String?, pokemonID: Int)], busy: Set<UUID> = []) {
        let now = Date()
        pokeSerial += 1
        let serial = pokeSerial
        yourPoke = RoomPoke(serial: serial, at: now, reaction: RoomReaction(emote: .happy, motion: .hop, line: ""), streak: 0)
        lookingAt = nil
        let resting = game.companionActivity(now: now).isResting
        for (i, mon) in walkers.enumerated() where !busy.contains(mon.uuid) {
            let isPartner = mon.uuid == partner?.uuid
            let context = RoomPokeContext(name: mon.displayName, types: mon.types, affection: game.affection(of: mon),
                                          resting: isPartner && resting)
            let reaction = RoomReactions.rollCall(context, emoteRoll: .random(in: 0..<1))
            pokes[mon.uuid] = RoomPoke(serial: serial, at: now, reaction: reaction, streak: 0, delay: 0.2 + Double(i) * 0.12)
            if isPartner {
                game.react(reaction.emote, duration: RoomReactions.bubbleDuration, now: now)
                if !resting { game.playCry(pokemonID: looks[i].pokemonID, volume: 0.3, clicked: true) }
            }
        }
        onSay(RoomReactions.rollCallLine(names: walkers.filter { !busy.contains($0.uuid) }.map(\.displayName)))
        Task {
            try? await Task.sleep(for: .seconds(RoomReactions.bubbleDuration + 0.8))
            for (id, poke) in pokes where poke.serial == serial { pokes[id] = nil }
            if yourPoke?.serial == serial { yourPoke = nil }
        }
    }

    /// Where everyone strolls: you and your partner in the middle of the room, your
    /// team on both sides. You first, then the walkers in their order.
    private static func homes(walkers: [OwnedPokemon], looks: [(spritePath: String?, pokemonID: Int)],
                              heights: [CGFloat]) -> [Double] {
        // Left to right, as places in `walkers` (-1 is you; 0 is your partner).
        let order = (walkers.count > 1 ? [1] : []) + [-1] + (walkers.isEmpty ? [] : [0]) + Array(walkers.indices.dropFirst(2))
        let widths = order.map { i -> Double in
            guard i >= 0 else { return Double(heights[0]) * 0.75 }
            let image = looks[i].spritePath.flatMap(SpriteImage.cachedTrimmed)
            let aspect = image.map { $0.size.width / max(1, $0.size.height) } ?? 1
            return Double(min(90, max(30, heights[i + 1] * aspect)))
        }
        var out = Array(repeating: 0.5, count: walkers.count + 1)
        for (i, lane) in zip(order, Wander.lanes(widths)) { out[i + 1] = lane }
        return out
    }

    /// Picks the garden's candy; the number floats up for a moment.
    private func pick() {
        let candy = game.pickGarden()
        guard candy > 0 else { return }
        game.react(.heart)
        withAnimation(.easeOut(duration: 0.25)) { picked = candy }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeIn(duration: 0.3)) { picked = 0 }
        }
    }

    /// Someone walking: strolls to its next spot at a steady pace with a little
    /// stride, facing where it last walked; nearer walkers stand lower, in front.
    /// `place`: where it stands while two spar (walking there on the spar's first step).
    private func walker<Content: View>(seed: Int, home: Double, tick: Int64, in size: CGSize, height: CGFloat,
                                       inFront: Bool = false, place: GymSpar.Place? = nil, walkingIn: Bool = false,
                                       @ViewBuilder _ content: (Bool) -> Content) -> some View {
        let x = place?.x ?? Wander.spot(seed: seed, tick: tick, home: home, reach: Self.reach)
        let depth = place?.depth ?? Wander.depth(seed: seed, tick: tick, inFront: inFront)
        let foot = size.height - 3 - CGFloat(depth) * 12
        let walking = place == nil ? Wander.isWalking(seed: seed, tick: tick, home: home, reach: Self.reach) : walkingIn
        // Sprites face left: flipped = facing right.
        return content(place?.facesRight ?? Wander.facesRight(seed: seed, tick: tick, home: home, reach: Self.reach))
            .modifier(Stride(walking: walking, seed: seed))
            .frame(width: 96, height: height, alignment: .bottom)
            // Its shadow on the floor lifts it off the room behind.
            .background(alignment: .bottom) {
                Ellipse().fill(.black.opacity(0.34)).frame(width: min(64, max(14, height * 0.62)), height: 6).offset(y: 3)
            }
            .position(x: 18 + CGFloat(x) * max(1, size.width - 36), y: foot - height / 2)
            .zIndex(1 - depth)
            .animation(.linear(duration: Wander.step * 0.95), value: x)
            .animation(.linear(duration: Wander.step * 0.95), value: depth)
    }
}

/// The line under your room: the gym's own things, its type, level and stars (your
/// partner's hearts and Mega slot are in the standing next to it, the Bond row).
struct GymFooter: View {
    let gym: PlayerGym
    let build: GymBuild

    var body: some View {
        HStack(spacing: 5) {
            TypeChip(type: gym.type, height: 12)
            Text("LV \(build.gymLevel)")
                .font(.poke(8.5)).foregroundStyle(PokeUI.text.opacity(0.9))
                .pokeTextShadow()
                .fixedSize()
                .help("Gym level \(build.gymLevel) of \(GymBuilding.maxGymLevel)")
            GymStars(count: build.stars, size: 7)
            Spacer(minLength: 0)
        }
        .frame(height: 18)
    }
}
