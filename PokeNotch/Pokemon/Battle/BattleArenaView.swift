//
//  BattleArenaView.swift
//  PokeNotch
//
//  The trainer battle stage, like the DS games: a real battle background, the
//  opponent top-right, your Pokémon bottom-left seen from behind, the light HP
//  boxes (yours with HP numbers and EXP), the hit Pokémon blinking, type-colored
//  impact bursts and the white text box. The battle plays itself; the "Pokémon" command opens
//  your party to switch (and it opens by itself after a faint so you pick who's
//  next). Takes over the Pokémon home card while it runs.
//

import SwiftUI

struct BattleArenaView: View {
    @EnvironmentObject var game: GameStore
    @ObservedObject var session: BattleSession
    /// Post-battle dialog page.
    @State private var page: Int
    /// The "Pokémon" command's party menu is open.
    @State private var showParty = false
    /// Your battlers' EXP toward their next level, for battles that give none (read
    /// once). The others follow the battle's own EXP (session.shownEXP).
    @State private var expByID: [String: Double] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: BattleSession, initialPage: Int = 0) {
        self.session = session
        _page = State(initialValue: initialPage)
    }

    var body: some View {
        VStack(spacing: 6) {
            arena
            controlBar
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 10)
        // The pick after a faint ended (chosen or timed out): close the menu with it.
        .onChange(of: session.choosingReplacement) { _, choosing in
            if !choosing { showParty = false }
        }
        .onAppear { expByID = game.expFractions(ids: session.team(.player).map(\.id)) }
    }

    // MARK: Arena

    private var arena: some View {
        arenaScene
            .task(id: spritePaths.compactMap { $0 }.joined()) {
                await game.ensureHeights(spritePaths: spritePaths)
            }
    }

    /// Everyone's sprite, Gigantamax forms included (their heights size the giants) and
    /// the Mega forms still to come: with one height missing, both Pokémon lost their
    /// scale in the middle of the fight.
    private var spritePaths: [String?] {
        let all = session.team(.player) + session.team(.opponent)
        return all.map(\.spritePath) + all.map { $0.mega?.spritePath }
            + all.map { $0.gigantamax?.spritePath } + all.map(\.preDynamaxSpritePath)
    }

    /// How tall a giant is drawn: above everything, its Gigantamax form's real height
    /// deciding among giants, never past the top of the arena.
    private func giantHeight(_ c: Combatant?, feet: CGFloat) -> CGFloat? {
        guard let c, session.isGiant(c) else { return nil }
        let meters = c.gigantamax != nil ? game.heightMeters(spritePath: session.shownSpritePath(c)) : nil
        return min(DynamaxRules.giantHeight(budget: 82, meters: meters), feet - 4)
    }

    private var arenaScene: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let opponent = session.active(.opponent)
            let player = session.active(.player)
            // Both fighters to scale (real heights), the far one a bit smaller for depth.
            // A Dynamaxed one is drawn giant on top of that (its normal size still
            // sets the other's).
            // A giant foe steps forward a little, so it can stand taller under the top.
            let foeStep: CGFloat = opponent.map(session.isGiant) == true ? 18 : 0
            let opponentFeet = h * 0.36 + 36 + foeStep, playerFeet = h * 0.74 + 43
            let scaled: [CGFloat]? = {
                guard let p = game.heightMeters(spritePath: player.flatMap(session.normalSpritePath)),
                      let o = game.heightMeters(spritePath: opponent.flatMap(session.normalSpritePath)) else { return nil }
                var heights = RealSize.heights([p, o * 0.85], budget: 82)
                if let giant = giantHeight(player, feet: playerFeet) { heights[0] = giant }
                if let giant = giantHeight(opponent, feet: opponentFeet) { heights[1] = giant }
                return heights
            }()
            let giants = (giantHeight(player, feet: playerFeet), giantHeight(opponent, feet: opponentFeet))
            let stage = fxStage(w: w, h: h, scaled: scaled)
            ZStack {
                background(player: player, opponent: opponent)
                    .frame(width: w, height: h)
                    .clipped()
                    // Decorative only: the tall rotated light beams overflow the arena
                    // and `.clipped()` doesn't clip hit-testing — without this they sat
                    // invisibly over the tab bar and swallowed every click.
                    .allowsHitTesting(false)
                // What Max Moves left on the field: rain, harsh sun, a terrain…
                BattleFieldLayer(weather: session.shownWeather, terrain: session.shownTerrain, reduced: reduceMotion)
                    .frame(width: w, height: h)
                    .clipped()
                // Dynamax: the sky turns dark red while a giant is out.
                if giants.0 != nil || giants.1 != nil {
                    DynamaxClouds(reduced: reduceMotion)
                        .frame(width: w, height: 34)
                        .position(x: w / 2, y: 17)
                        .transition(.opacity)
                }
                // The arena darkens while a Pokémon gathers Mega power (it stays lit).
                MegaSceneLight(scene: session.megaScene, layer: .dim)
                    .zIndex(1)
                // The arena darkens under a legendary's move (the Pokémon stay lit).
                MoveFXTint(scene: session.moveFX)
                // Z-Power: the arena goes dark, rays of light turn behind the Pokémon.
                ZPowerLight(scene: session.zPowerScene, layer: .dim)
                ZPowerEffect(scene: session.zPowerScene, layer: .behind, stage: stage)
                    .frame(width: w, height: h)

                // A town under attack, a Pokémon out of control, the Worlds stadium.
                if let stage = session.gym.stage {
                    BattleStageLayer(stage: stage, opponent: CGPoint(x: w * 0.74, y: h * 0.36), reduced: reduceMotion)
                        .frame(width: w, height: h)
                    if case .worlds = stage {
                        // On TV: the front rows of the stands, and flashes at every knockout.
                        ArenaCrowd(cheers: session.cheers, knockouts: session.faints, reduced: reduceMotion)
                            .frame(width: w, height: h * 0.2)
                            .position(x: w / 2, y: h - h * 0.1)
                        KnockoutFlashes(knockouts: session.faints, reduced: reduceMotion)
                            .frame(width: w, height: h * 0.55)
                            .position(x: w / 2, y: h * 0.275)
                    } else {
                        BattleStagePlate(stage: stage)
                            .padding(.top, 7).padding(.trailing, 8)
                            .frame(width: w, height: h, alignment: .topTrailing)
                    }
                }
                if session.isChampion {
                    ChampionAura().position(x: w * 0.74, y: h * 0.4)
                }
                if session.isLeague {
                    LeaguePlate(title: session.gym.title, champion: session.isChampion)
                        .position(x: w - 60, y: 14)
                }

                // Opponent (top-right).
                GroundBase(width: 124)
                    .position(x: w * 0.74, y: opponentFeet)
                fighter(opponent, side: .opponent, size: 72, visibleHeight: giants.1 ?? scaled?[1], stage: stage)
                    .position(x: w * 0.74, y: h * 0.36 + foeStep)
                    .animation(.spring(response: 0.7, dampingFraction: 0.62), value: foeStep)
                    .zIndex(session.megaSide == .opponent ? 2 : 0)
                HitBurst(tick: session.burstTicks[.opponent] ?? 0,
                         color: session.hitColor, special: session.burstCritical)
                    .position(x: w * 0.74, y: h * 0.36)
                hpCard(opponent, side: .opponent)
                    .frame(width: 176)
                    .position(x: 96, y: 30)

                // You (bottom-left), seen from behind, standing low like the DS.
                GroundBase(width: 160)
                    .position(x: w * 0.25, y: playerFeet)
                fighter(player, side: .player, size: 86, visibleHeight: giants.0 ?? scaled?[0], stage: stage)
                    .position(x: w * 0.25, y: h * 0.74)
                    .zIndex(session.megaSide == .player ? 2 : 0)
                HitBurst(tick: session.burstTicks[.player] ?? 0,
                         color: session.hitColor, special: session.burstCritical)
                    .position(x: w * 0.25, y: h * 0.74)
                hpCard(player, side: .player)
                    .frame(width: 196)
                    .position(x: w - 106, y: h - 34)
                if let next = session.pendingSwitch, session.team(.player).indices.contains(next) {
                    switchingTag(session.team(.player)[next].name)
                        .position(x: w - 106, y: h - 74)
                        .transition(.opacity)
                }

                // Red energy surging up while a Pokémon Dynamaxes.
                if let scene = session.dynamaxScene {
                    DynamaxEnergy(scene: scene,
                                  feet: scene.side == .player ? CGPoint(x: w * 0.25, y: playerFeet)
                                                              : CGPoint(x: w * 0.74, y: opponentFeet),
                                  height: scene.side == .player ? min(140, playerFeet - 4) : min(120, opponentFeet - 4))
                        .frame(width: w, height: h)
                        .zIndex(1.4)
                }

                // Z-Power: the Z-Crystal, its light pouring in, the golden aura.
                ZPowerEffect(scene: session.zPowerScene, layer: .front, stage: stage)
                    .frame(width: w, height: h)
                    .zIndex(1.45)

                // The move's own animation (legendaries' moves, Swords Dance…).
                MoveFXLayer(scene: session.moveFX, stage: stage)
                    .frame(width: w, height: h)
                    .zIndex(1.5)

                // The white flash of the burst.
                MegaSceneLight(scene: session.megaScene, layer: .flash)
                    .zIndex(3)
                ZPowerLight(scene: session.zPowerScene, layer: .flash)
                    .zIndex(3)

                // The World Championship's scoreboard, like on TV.
                if case let .worlds(show) = session.gym.stage {
                    WorldsScoreBug(show: show, left: standing(.player), right: standing(.opponent), reduced: reduceMotion)
                        .position(x: 190 + WorldsScoreBug.width / 2, y: 5 + 15.5)
                        .zIndex(1.6)
                }

                if session.phase == .fighting, showParty || session.choosingReplacement {
                    BattlePartyMenu(session: session) { index in
                        session.requestSwitch(to: index)
                        showParty = false
                    }
                    .transition(.opacity)
                    .zIndex(4)
                }

                if case let .finished(won) = session.phase {
                    resultOverlay(won: won)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                        .zIndex(4)
                }
            }
            .modifier(MegaShake(scene: session.megaScene))
            .modifier(MoveFXShake(scene: session.moveFX))
            .frame(width: w, height: h)
            // The same white window frame as every screen; gold for the League.
            .pokeStage()
            .overlay {
                if session.isLeague {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(LinearGradient(colors: [Color(hex: 0xFDE68A), Color(hex: 0xB45309)],
                                                     startPoint: .top, endPoint: .bottom),
                                      lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.18), value: showParty || session.choosingReplacement)
            .animation(.easeOut(duration: 0.18), value: session.pendingSwitch)
        }
    }

    /// Pokémon still standing on a side, as the screen shows it.
    private func standing(_ side: BattleSide) -> Int {
        session.team(side).filter { (session.displayHP[$0.id] ?? 1) > 0 }.count
    }

    /// "SWITCHING TO X" over your HP card while a switch waits for your turn.
    private func switchingTag(_ name: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 7, weight: .black))
            Text("NEXT TURN: GO, \(name.uppercased())!").font(.poke(7.5)).tracking(0.4)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10).padding(.vertical, 3)
        .background(SlantedShape(slant: 0.5).fill(PokeGameColors.pokemon))
        .allowsHitTesting(false)
    }

    private func typeColor(_ c: Combatant?) -> Color { TypePalette.color(c?.types.first ?? "normal") }

    private func background(player: Combatant?, opponent: Combatant?) -> some View {
        BattleBackdrop(art: BattleScenery.art(for: session),
                       fallbackLeft: typeColor(player), fallbackRight: typeColor(opponent))
    }

    /// Where the two creatures stand, for the move animations: the sprites sit on the
    /// bottom of their square frames (see `fighter`).
    private func fxStage(w: CGFloat, h: CGFloat, scaled: [CGFloat]?) -> FXStage {
        let opponentFrame: CGFloat = 72, playerFrame: CGFloat = 86
        let opponentBody = max(34, scaled?[1] ?? opponentFrame * 0.8)
        let playerBody = max(34, scaled?[0] ?? playerFrame * 0.8)
        return FXStage(player: CGPoint(x: w * 0.25, y: h * 0.74 + (playerFrame - playerBody) / 2),
                       opponent: CGPoint(x: w * 0.74, y: h * 0.36 + (opponentFrame - opponentBody) / 2),
                       playerSize: playerBody, opponentSize: opponentBody,
                       playerFeet: h * 0.74 + playerFrame / 2, opponentFeet: h * 0.36 + opponentFrame / 2)
    }

    @ViewBuilder
    /// `visibleHeight`: the creature drawn to scale (see RealSize); nil = its sprite at `size`.
    private func fighter(_ c: Combatant?, side: BattleSide, size: CGFloat, visibleHeight: CGFloat? = nil,
                         stage: FXStage) -> some View {
        let isHit = session.hitSide == side
        let lunging = session.lunge == side
        let fainting = session.fainting == side
        let recalling = session.recalling == side
        // Blinking after a hit, or out of sight (Fly, Dig…).
        let hidden = session.blinkHidden == side || session.offField.contains(side)
        let dir: CGFloat = side == .player ? 1 : -1
        if let c {
            let mega = session.megaScene(on: side)
            // The Mega Evolution's light is sized to the creature and centered on it.
            let creature = max(34, visibleHeight ?? size * 0.8)
            let toBody = (size - creature) / 2
            let giant = session.isGiant(c)
            let zLook = ZSpriteLook(charged: session.zCharged == side, scene: session.zPowerScene(on: side), reduced: reduceMotion)
            let shift = CGSize(width: (lunging ? 26 * dir : 0) + (isHit ? -5 * dir : 0),
                               height: (lunging ? -14 * dir : 0) + (fainting ? 36 : 0))
            BattleSprite(frontPath: session.shownSpritePath(c), back: side == .player, size: size, visibleHeight: visibleHeight,
                         maxWidth: giant ? size * 3.2 : nil)
                .modifier(DynamaxOutline(on: giant))
                .modifier(zLook)
                // A stat rising or falling: stripes inside the sprite only.
                .overlay { StatFXOverlay(scene: session.statFX[side]).blendMode(.sourceAtop) }
                .compositingGroup()
                .pokemonIdle(amplitude: 1.5, period: side == .player ? 1.4 : 1.7)
                .modifier(MoveFXPose(scene: session.moveFX, side: side, stage: stage))
                .modifier(MegaSpriteLook(scene: mega))
                .brightness(recalling ? 0.8 : 0)
                // Called back: shrinks into the Poké Ball's red beam.
                .scaleEffect(recalling ? 0.12 : 1, anchor: .bottom)
                .background { MegaEvolutionEffect(scene: mega, layer: .behind, creature: creature).offset(y: toBody) }
                .overlay { MegaEvolutionEffect(scene: mega, layer: .front, creature: creature).offset(y: toBody) }
                .offset(shift)
                .opacity(fainting || recalling || hidden ? 0 : 1)
                .id(c.id)
                .transition(.scale(scale: 0.2, anchor: .bottom).combined(with: .opacity))
        }
    }

    /// The DS HP box: the opponent's top-left (name, Lv, HP, its team's balls),
    /// yours bottom-right (plus HP numbers and EXP).
    private func hpCard(_ c: Combatant?, side: BattleSide) -> some View {
        let fraction = c.map { session.displayHP[$0.id] ?? 1 } ?? 0
        let alive = session.team(side).map { (session.displayHP[$0.id] ?? 1) > 0 }
        return DSHPBox(side: side == .player ? .player : .opponent, name: c.map(session.shownName) ?? "—",
                      level: c.map(session.shownLevel), hp: fraction) {
            EmptyView()
        } footer: {
            HStack(spacing: 4) {
                DSTeamBalls(alive: alive)
                if let c, let status = session.displayStatus[c.id] { StatusTag(status: status) }
                // Its Z-Move is still to come.
                if let c, session.zReady(c, side: side) { ZBadge().transition(.scale.combined(with: .opacity)) }
                Spacer(minLength: 2)
                if side == .player, let c {
                    // Its max HP as the narration has it (doubled once it's shown giant).
                    let maxHP = session.isGiant(c) ? c.normalMaxHP * DynamaxRules.hpMultiplier : c.normalMaxHP
                    Text("\(Int((fraction * Double(maxHP)).rounded()))/ \(maxHP)")
                        .font(.poke(10).monospacedDigit())
                        .foregroundStyle(DSBattleColors.text)
                        .shadow(color: DSBattleColors.textShadow, radius: 0, x: 1, y: 1)
                }
            }
            // Not when you only watch: it's someone else's Pokémon.
            if side == .player, session.watching == nil, let c {
                DSExpBar(fraction: session.shownEXP(c) ?? expByID[c.id] ?? 0)
            }
        }
    }

    /// After the battle: the arena dims; the EXP page shows what everyone earned; on
    /// the badge page the badge rises in.
    private func resultOverlay(won: Bool) -> some View {
        let showEXP = session.outcome.expPage == page && !session.expResults.isEmpty
        let badgePage = session.outcome.badgePage
        let showParade = won && session.outcome.trophy && badgePage.map { page > $0 } == true
        let showBadge = won && !showParade && badgePage.map { page >= $0 } == true
        return ZStack {
            Color.black.opacity(won ? 0.35 : 0.55)
            if showEXP {
                BattleEXPWindow(results: session.expResults)
                    .transition(.opacity)
            }
            if showParade {
                HallOfFameParade(team: session.team(.player), region: session.gym.region.name)
                    .transition(.opacity)
            }
            if showBadge {
                BadgeCeremony(color: session.outcome.trophy ? Color(hex: 0xF59E0B) : TypePalette.color(session.gym.type), size: 52) {
                    if session.outcome.trophy {
                        TrophyEmblem(size: 52)
                    } else {
                        BadgeIcon(gym: session.gym, size: 52)
                    }
                }
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: showBadge)
        .animation(.easeOut(duration: 0.25), value: showEXP)
        .animation(.easeInOut(duration: 0.6), value: showParade)
        .allowsHitTesting(false)
    }

    // MARK: Controls

    /// The battle's text box with its commands on the right, like every Battle
    /// screen: Pokémon / Skip / Run while fighting; Cancel (or the pick countdown)
    /// while the party is open; Next / Close through the results.
    private var controlBar: some View {
        let partyOpen = session.phase == .fighting && (showParty || session.choosingReplacement)
        return PokeCommandRow(height: 44) {
            if case .finished = session.phase {
                let pages = session.outcome.pages.isEmpty ? [session.message] : session.outcome.pages
                let current = min(page, pages.count - 1)
                PokeDialogBox(text: pages[current], hasMore: current < pages.count - 1, light: true) { advance(pages.count) }
            } else if partyOpen {
                PokeDialogBox(text: session.choosingReplacement
                              ? "Which Pokémon will you send out? (Or the next in your order goes.)"
                              : session.switchBlockedReason ?? "Choose a Pokémon. It switches in on your next turn.",
                              light: true)
            } else {
                PokeDialogBox(text: session.message, light: true)
            }
        } commands: {
            if case .finished = session.phase {
                let count = session.outcome.pages.isEmpty ? 1 : session.outcome.pages.count
                Button(min(page, count - 1) < count - 1 ? "Next" : "Close") { advance(count) }
                    .buttonStyle(.game(PokeGameColors.pokemon, compact: true))
            } else if partyOpen {
                if session.choosingReplacement, let deadline = session.replacementDeadline {
                    ReplacementCountdown(deadline: deadline, window: BattleSession.replacementWindow)
                        .padding(.horizontal, 4)
                } else {
                    Button("Cancel") { showParty = false }
                        .buttonStyle(.gameSecondary(compact: true))
                        .help("Back to the battle")
                }
            } else if session.phase == .fighting, session.watching != nil {
                // Only watching: speed it up, or go (the battle is decided later).
                Button("Skip") { session.skip() }
                    .buttonStyle(.gameSecondary(compact: true))
                    .help("Fast-forward to the end of the battle")
                Button("Leave") { game.closeBattle() }
                    .buttonStyle(.game(PokeGameColors.run, compact: true))
                    .help("Stop watching. The battle's result comes in with the rest of the round.")
            } else if session.phase == .fighting {
                Button("Pokémon") { showParty.toggle() }
                    .buttonStyle(.game(PokeGameColors.pokemon, compact: true))
                    .disabled(!session.hasSwitchTarget && session.pendingSwitch == nil)
                    .help(session.switchBlockedReason
                          ?? (session.hasSwitchTarget ? "Switch Pokémon (uses your turn)" : "No other Pokémon can battle"))
                Button("Skip") { session.skip() }
                    .buttonStyle(.gameSecondary(compact: true))
                    .help("Fast-forward to the end of the battle")
                Button("Run") { session.forfeit() }
                    .buttonStyle(.game(PokeGameColors.run, compact: true))
                    .help("Give up this battle")
            }
        }
    }

    /// Next result page, or close the battle after the last one.
    private func advance(_ count: Int) {
        if page < count - 1 { page += 1 } else { game.closeBattle() }
    }
}

/// Status condition tag on the HP box (BRN, PAR, PSN, FRZ), like the games.
private struct StatusTag: View {
    let status: MajorStatus

    var body: some View {
        Text(status.tag)
            .font(.poke(7.5))
            .foregroundStyle(.white)
            .pokeTextShadow()
            .padding(.horizontal, 4)
            .frame(height: 13)
            .background(RoundedRectangle(cornerRadius: 3).fill(TypePalette.color(status.colorType)))
            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(PokeUI.ink.opacity(0.75), lineWidth: 1))
            .fixedSize()
    }
}

// MARK: - League flourishes

/// "ELITE FOUR" / "CHAMPION" plate in the arena's corner.
private struct LeaguePlate: View {
    let title: String
    let champion: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: champion ? "crown.fill" : "star.fill").font(.system(size: 8, weight: .black))
            Text(title.uppercased()).font(.poke(8)).tracking(0.8)
        }
        .foregroundStyle(Color(hex: 0x1C1405))
        .padding(.horizontal, 12).padding(.vertical, 3)
        .background(SlantedShape(slant: 0.5).fill(LinearGradient(colors: [Color(hex: 0xFDE68A), Color(hex: 0xF59E0B)],
                                                                  startPoint: .top, endPoint: .bottom)))
        .allowsHitTesting(false)
    }
}

/// Slow golden rays behind the Champion.
private struct ChampionAura: View {
    var body: some View {
        LoopingPhase(period: 14, curve: .linear) { p in
            ZStack {
                ForEach(0..<10, id: \.self) { i in
                    Capsule()
                        .fill(LinearGradient(colors: [Color(hex: 0xFDE68A).opacity(0.22), .clear],
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: 90, height: 8)
                        .offset(x: 45)
                        .rotationEffect(.degrees(Double(i) * 36 + p * 360))
                }
                Circle().fill(RadialGradient(colors: [Color(hex: 0xF59E0B).opacity(0.25), .clear],
                                             center: .center, startRadius: 2, endRadius: 70))
                    .frame(width: 140, height: 140)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The Hall of Fame: your champion team steps into the spotlight one by one.
private struct HallOfFameParade: View {
    let team: [Combatant]
    let region: String

    @State private var shown = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x1C1405), Color.black], startPoint: .top, endPoint: .bottom)
                .opacity(0.92)
            LoopingPhase(period: 2.2) { p in
                ZStack {
                    ForEach(0..<14, id: \.self) { i in
                        Image(systemName: "sparkle")
                            .font(.system(size: CGFloat(5 + (i * 7) % 8)))
                            .foregroundStyle(Color(hex: 0xFDE68A).opacity(0.25 + 0.6 * ((Double(i) / 14 + p).truncatingRemainder(dividingBy: 1))))
                            .offset(x: CGFloat((i * 97) % 480) - 240, y: CGFloat((i * 53) % 150) - 75)
                    }
                }
            }
            VStack(spacing: 6) {
                VStack(spacing: 0) {
                    Text("HALL OF FAME")
                        .font(.poke(20))
                        .foregroundStyle(LinearGradient(colors: [Color(hex: 0xFDE68A), Color(hex: 0xD97706)],
                                                        startPoint: .top, endPoint: .bottom))
                        .shadow(color: Color(hex: 0xF59E0B).opacity(0.6), radius: 6)
                    Text("\(region.uppercased()) CHAMPION · \(Date().formatted(date: .abbreviated, time: .omitted))")
                        .font(.poke(8)).tracking(1).foregroundStyle(.white.opacity(0.7))
                }
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(team.enumerated()), id: \.element.id) { index, mon in
                        VStack(spacing: 2) {
                            ZStack(alignment: .bottom) {
                                // Spotlight.
                                Path { p in
                                    p.move(to: CGPoint(x: 18, y: 0))
                                    p.addLine(to: CGPoint(x: 36, y: 56))
                                    p.addLine(to: CGPoint(x: 0, y: 56))
                                    p.closeSubpath()
                                }
                                .fill(LinearGradient(colors: [Color.white.opacity(0.0), Color(hex: 0xFDE68A).opacity(0.25)],
                                                     startPoint: .top, endPoint: .bottom))
                                .frame(width: 36, height: 56)
                                BattlePlatform(color: Color(hex: 0xF59E0B), width: 40).underFeet()
                                SpriteImage(path: mon.spritePath, size: 40, trimmed: true, grounded: true)
                            }
                            Text(mon.name).font(.poke(8)).foregroundStyle(.white).lineLimit(1)
                            Text("Lv \(mon.level)").font(.poke(7)).foregroundStyle(Color(hex: 0xFDE68A))
                        }
                        .frame(width: 52)
                        .opacity(index < shown ? 1 : 0)
                        .offset(y: index < shown ? 0 : 12)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .task {
            for i in 1...max(1, team.count) {
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { shown = i }
            }
        }
    }
}
