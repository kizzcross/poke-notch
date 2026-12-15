//
//  BattleSession.swift
//  PokeNotch
//
//  Drives one trainer battle on screen: steps the pure BattleEngine and narrates
//  each event like the DS games ("The foe's Onix used Rock Throw!", "A critical
//  hit!", "It's super effective!"), with the hit Pokémon blinking, HP bars draining,
//  status tags, faints and send-outs. The battle plays itself; the player can switch
//  Pokémon ("Pokémon"), fast-forward ("Skip") or run.
//
//  EXP like X & Y (BattleEXP): each foe that faints pays the party right then —
//  "Pikachu gained 120 Exp. Points!" with the bar filling, "The rest of your team
//  gained Exp. Points thanks to the Exp. Share!", "Pikachu grew to Lv. 12!" — and
//  after the battle a window shows what everyone earned.
//

import Combine
import SwiftUI

/// What happens after a gym battle, as in-game dialog pages.
struct GymBattleOutcome: Equatable {
    var pages: [String]
    /// The page where the badge is handed over (shows the badge ceremony).
    var badgePage: Int?
    /// Show the League trophy instead of the badge (Champion).
    var trophy = false
    /// The page with the party's EXP window (what each one earned).
    var expPage: Int?
}

@MainActor
final class BattleSession: ObservableObject, Identifiable {
    enum Phase: Equatable { case intro, fighting, finished(won: Bool) }

    let id = UUID()
    let gym: Gym
    private(set) var engine: BattleEngine

    @Published private(set) var phase: Phase = .intro
    @Published private(set) var shownIndex: [BattleSide: Int] = [.player: 0, .opponent: 0]
    /// Displayed HP fraction per combatant id (animated separately from the engine).
    @Published private(set) var displayHP: [String: Double] = [:]
    /// Status tag per combatant id (follows the narration, not the engine).
    @Published private(set) var displayStatus: [String: MajorStatus] = [:]
    @Published private(set) var lunge: BattleSide?
    @Published private(set) var hitSide: BattleSide?
    /// The side whose Pokémon is blinking after a hit (hidden on the "off" frames).
    @Published private(set) var blinkHidden: BattleSide?
    @Published private(set) var hitColor: Color = .white
    @Published private(set) var burstTicks: [BattleSide: Int] = [.player: 0, .opponent: 0]
    /// The last hit was a critical hit (bigger burst).
    @Published private(set) var burstCritical = false
    /// The Mega Evolution playing now (MegaEvolutionFX), and whose it is.
    @Published private(set) var megaScene: MegaScene?
    @Published private(set) var megaSide: BattleSide?
    /// Combatants that have Mega Evolved in the engine but still look like their
    /// old selves on screen, until their sequence reaches the burst.
    @Published private(set) var megaUnrevealed: Set<String> = []
    /// Combatants the screen shows giant (it follows the narration, not the engine).
    @Published private(set) var giants: Set<String> = []
    /// The Dynamax playing now (DynamaxFX).
    @Published private(set) var dynamaxScene: DynamaxScene?
    /// The Z-Power playing now (ZMoveFX), and the side glowing gold with it until
    /// its Z-Move is done.
    @Published private(set) var zPowerScene: ZPowerScene?
    @Published private(set) var zCharged: BattleSide?
    /// Sides whose Z-Move the narration has shown (their Z leaves the HP box).
    @Published private(set) var zSpent: Set<BattleSide> = []
    /// Weather and terrain as the narration has told them.
    @Published private(set) var shownWeather: BattleWeather?
    @Published private(set) var shownTerrain: BattleTerrain?
    /// The move animation playing now (MoveFX: legendaries' own moves, status moves).
    @Published private(set) var moveFX: MoveFXScene?
    /// Stat stripes playing on a side's Pokémon (a stat rose or fell).
    @Published private(set) var statFX: [BattleSide: StatFXScene] = [:]
    @Published private(set) var fainting: BattleSide?
    /// Big moments (a huge hit, a Mega Evolution, the announcer shouting): the
    /// World Championship's crowd jumps.
    @Published private(set) var cheers = 0
    /// Pokémon knocked out so far: camera flashes in the stands.
    @Published private(set) var faints = 0
    /// Sides whose Pokémon is out of sight (flying up high, underground…).
    @Published private(set) var offField: Set<BattleSide> = []
    @Published private(set) var message = ""
    /// Post-battle dialog pages (game-style), and which page hands over the badge.
    @Published private(set) var outcome = GymBattleOutcome(pages: [], badgePage: nil)
    /// Party slot the player asked to switch to (happens at the start of the next turn).
    @Published private(set) var pendingSwitch: Int?
    /// The player picks who comes out next (after a faint or U-turn).
    @Published private(set) var choosingReplacement = false
    /// When the pick falls back to the next Pokémon in order.
    @Published private(set) var replacementDeadline: Date?
    /// The side whose Pokémon is being called back into its ball.
    @Published private(set) var recalling: BattleSide?

    /// Applies rewards when the battle ends; returns the dialog to show.
    var onFinish: ((Bool) -> GymBattleOutcome)?

    /// Your party's EXP for this battle (nil: this battle gives none, like the
    /// Tower and friends' battles — X & Y's Battle Maison and link battles).
    private(set) var expLedger: BattleEXPLedger?
    /// Each member's level bar as the screen shows it (it follows the narration).
    @Published private(set) var expShown: [String: EXPStanding] = [:]
    /// The window after the battle: what each member earned.
    @Published private(set) var expResults: [BattleEXPResult] = []
    /// Saves the battle's EXP at the end, every batch in order.
    var onEXP: (([EXPBatch]) -> Void)?
    /// What each foe's faint paid, waiting for its narration (nil: nobody gained).
    private var expToTell: [EXPBatch?] = []

    /// Seconds to pick the next Pokémon after a faint before the next in order goes.
    static let replacementWindow: TimeInterval = 8

    /// Knockouts by each of your Pokémon (by team index), for the fight record.
    private(set) var knockouts: [Int: Int] = [:]
    private var lastAttacker: Int?
    /// The other side's, for a World Championship box score.
    private(set) var foeKnockouts: [Int: Int] = [:]
    private var lastFoeAttacker: Int?

    private var runTask: Task<Void, Never>?
    /// This action's move animation already played (a multi-hit move plays it once).
    private var fxPlayed = false
    /// The move being narrated and who used it (Dark Void plays when it lands).
    private var lastUsed: (move: BattleMove, side: BattleSide)?
    private var replacementChoice: Int?
    /// The type of each side's coming Z-Move (its Z-Crystal's color).
    private var zTypes: [BattleSide: String] = [:]
    private var skipRequested = false
    /// The World Championship's announcer.
    private var commentary = WorldsCommentary()
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Extra intro lines before "You are challenged by…" (League entrances).
    private let intro: [String]
    /// A battle you only watch (the World Championship): the two trainers' names,
    /// your side's first. Nobody waits for you to pick, and the text names both.
    let watching: (left: String, right: String)?

    /// League battle (Elite Four / Champion)? Drives the special arena look.
    var isLeague: Bool { gym.title != "Gym Leader" && !gym.isTower }
    var isChampion: Bool { gym.title == "Champion" }

    /// "Gym Leader Roark", "Elite Four Aaron", "Ace Trainer Rex"…
    private var trainer: String { gym.title.isEmpty ? gym.leader : "\(gym.title) \(gym.leader)" }

    init(gym: Gym, player: [Combatant], opponent: [Combatant], seed: UInt64,
         opponentVariety: Double = BattleEngine.secondChoiceChance, intro: [String] = [],
         mechanics: [BattleSide: Set<BattleMechanic>] = [.player: [.mega], .opponent: [.mega]], partnerID: String? = nil,
         watching: (left: String, right: String)? = nil) {
        self.gym = gym
        self.intro = intro
        self.watching = watching
        self.engine = BattleEngine(player: player, opponent: opponent, seed: seed, opponentVariety: opponentVariety,
                                   playerVariety: watching == nil ? BattleEngine.secondChoiceChance : opponentVariety,
                                   mechanics: mechanics, partnerID: partnerID)
        for c in player + opponent {
            displayHP[c.id] = c.hpFraction
            if let status = c.status { displayStatus[c.id] = status }
        }
    }

    func active(_ side: BattleSide) -> Combatant? {
        let team = engine.team(side)
        let index = shownIndex[side] ?? 0
        return team.indices.contains(index) ? team[index] : nil
    }

    func team(_ side: BattleSide) -> [Combatant] { engine.team(side) }

    /// This battle gives your party EXP (`roster`: the party at home, in order).
    func giveEXP(to roster: [BattleEXPMember]) {
        let team = engine.team(.player)
        let ledger = BattleEXPLedger(roster: roster, fighters: team.map(\.id),
                                     playerOut: engine.activeIndex(.player), foeOut: engine.activeIndex(.opponent),
                                     fainted: Set(team.indices.filter { team[$0].isFainted }))
        expLedger = ledger
        expShown = ledger.standing
    }

    /// Its level as the screen shows it: up as soon as the narration says so.
    func shownLevel(_ c: Combatant) -> Int {
        guard let shown = expShown[c.id], let start = expLedger?.start(of: c.id) else { return c.level }
        return c.level + shown.level - start.level
    }

    /// How full its EXP bar looks now (nil when this battle doesn't follow it).
    func shownEXP(_ c: Combatant) -> Double? { expShown[c.id]?.fraction() }

    /// Its name and sprite as the screen shows them: the old form until its Mega
    /// Evolution bursts out.
    func shownName(_ c: Combatant) -> String {
        megaUnrevealed.contains(c.id) ? (c.preMega?.name ?? c.name) : c.name
    }

    func shownSpritePath(_ c: Combatant) -> String? {
        if megaUnrevealed.contains(c.id) { return c.preMega?.spritePath ?? c.spritePath }
        // Gigantamax: its own sprite from the moment it grows until it shrinks back.
        if giants.contains(c.id), let gigantamax = c.gigantamax?.spritePath { return gigantamax }
        return c.isDynamaxed ? (c.preDynamaxSpritePath ?? c.spritePath) : c.spritePath
    }

    /// Its sprite at its normal size (what the arena scales the pair by).
    func normalSpritePath(_ c: Combatant) -> String? {
        if megaUnrevealed.contains(c.id) { return c.preMega?.spritePath ?? c.spritePath }
        return c.isDynamaxed ? (c.preDynamaxSpritePath ?? c.spritePath) : c.spritePath
    }

    /// Drawn giant right now.
    func isGiant(_ c: Combatant) -> Bool { giants.contains(c.id) }


    /// The Mega Evolution playing on `side`, if any.
    func megaScene(on side: BattleSide) -> MegaScene? { megaSide == side ? megaScene : nil }

    /// The Z-Power playing on `side`, if any.
    func zPowerScene(on side: BattleSide) -> ZPowerScene? { zPowerScene?.side == side ? zPowerScene : nil }

    /// Whether `c` still has its Z-Move to come, as the screen tells it (the Z on its
    /// HP box): your partner, or the foe's last Pokémon standing.
    func zReady(_ c: Combatant, side: BattleSide) -> Bool {
        guard engine.allows(.zMove, side), !zSpent.contains(side) else { return false }
        if side == .player { return engine.partnerID.map { c.id == $0 } ?? false }
        return engine.team(side).allSatisfy { $0.id == c.id || (displayHP[$0.id] ?? 1) <= 0 }
    }

    // MARK: Player input

    /// Party slot on screen for the player (lags the engine while events animate).
    var shownPlayerIndex: Int { shownIndex[.player] ?? 0 }

    /// Can the player pick this party member now (switch, or the pick after a faint)?
    func canSwitch(to index: Int) -> Bool {
        guard phase == .fighting else { return false }
        if choosingReplacement { return engine.canSwitch(to: index) }
        return index != shownPlayerIndex && engine.canSwitch(to: index)
    }

    /// Any healthy party member left to switch to?
    var hasSwitchTarget: Bool { engine.team(.player).indices.contains { canSwitch(to: $0) } }

    /// Why switching is off right now (bound, trapped, or mid-Outrage/recharge).
    var switchBlockedReason: String? {
        guard phase == .fighting, !choosingReplacement, engine.playerSwitchBlock != nil else { return nil }
        return "\(engine.active(.player).name) can't be switched out!"
    }

    /// "Pokémon" menu pick: after a faint it's sent out right away; otherwise it's
    /// queued and swaps in at the start of the next turn (tap it again to cancel).
    func requestSwitch(to index: Int) {
        guard phase == .fighting else { return }
        if choosingReplacement {
            guard engine.canSwitch(to: index) else { return }
            replacementChoice = index
            choosingReplacement = false
            return
        }
        if pendingSwitch == index {
            pendingSwitch = nil
            return
        }
        guard canSwitch(to: index) else { return }
        pendingSwitch = index
        message = "\(engine.team(.player)[index].name) will go in on your next turn."
    }

    func cancelSwitch() { pendingSwitch = nil }


    func skip() { skipRequested = true }

    func forfeit() {
        guard phase != .finished(won: true), phase != .finished(won: false) else { return }
        runTask?.cancel()
        choosingReplacement = false
        finish(won: false)
        message = "You ran from the battle."
    }

    func cancel() { runTask?.cancel() }

    // MARK: Loop

    func start() {
        runTask = Task { await loop() }
    }

    private func pause(_ ms: Int) async {
        guard !skipRequested else { return }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? ms / 2 : ms))
    }

    private func loop() async {
        for line in intro {
            message = line
            // Long enough to type it out and read it.
            await pause(max(1900, 1000 + line.count * 34))
        }
        if let stage = gym.stage, stage.isWild {
            // No trainer: the Pokémon itself comes at you.
            if let o = active(.opponent) { message = stage.wildLine(o.name) }
            await pause(1500)
        } else {
            if watching == nil {
                message = "You are challenged by \(trainer)!"
                await pause(1500)
            }
            if let o = active(.opponent) { message = "\(trainer) sent out \(o.name)!" }
            await pause(1000)
        }
        if let p = active(.player) { message = watching.map { "\($0.left) sent out \(p.name)!" } ?? "Go! \(p.name)!" }
        await pause(900)
        phase = .fighting

        while !engine.isOver, !Task.isCancelled {
            if skipRequested {
                tally(engine.runToEnd())
                syncAfterSkip()
                break
            }
            if engine.awaitingPlayerReplacement {
                let pick = await chooseReplacement()
                guard !Task.isCancelled else { return }
                let events = pick.map { engine.sendReplacement($0) } ?? engine.step()
                tally(events)
                for event in events { await animate(event) }
                await comment(on: events)
                continue
            }
            let events = engine.step(playerSwitch: pendingSwitch)
            tally(events)
            if events.contains(where: { if case .recall(.player, _) = $0 { true } else { false } }) {
                pendingSwitch = nil
            }
            for event in events { await animate(event) }
            await comment(on: events)
            // Drop a queued switch that can no longer happen (it's out already, or trapped).
            if let queued = pendingSwitch, !engine.awaitingPlayerReplacement, !engine.canSwitch(to: queued) {
                pendingSwitch = nil
            }
        }
        guard !Task.isCancelled else { return }
        finish(won: engine.winner == .player)
    }

    /// After a faint (or U-turn): a queued switch goes in right away; otherwise the
    /// party menu opens and waits for a pick (the next in order goes after a while).
    private func chooseReplacement() async -> Int? {
        // Watching: the trainer picks on their own.
        guard watching == nil else { return nil }
        if let queued = pendingSwitch, engine.canSwitch(to: queued) {
            pendingSwitch = nil
            return queued
        }
        pendingSwitch = nil
        guard !skipRequested else { return nil }
        replacementChoice = nil
        message = "Choose the Pokémon to send out next!"
        let deadline = Date().addingTimeInterval(Self.replacementWindow)
        replacementDeadline = deadline
        choosingReplacement = true
        while choosingReplacement, !skipRequested, !Task.isCancelled, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(100))
        }
        choosingReplacement = false
        replacementDeadline = nil
        return replacementChoice
    }

    /// A foe's faint counts for whoever of yours hit it last, and pays the party its
    /// EXP (told when its faint plays).
    private func tally(_ events: [BattleEvent]) {
        for (i, event) in events.enumerated() {
            if case let .zPower(side, _) = event {
                let used = events[(i + 1)...].lazy.compactMap { e -> BattleMove? in
                    if case let .useMove(s, _, move) = e, s == side { return move } else { return nil }
                }.first
                if let used { zTypes[side] = used.type }
            }
            switch event {
            case let .attack(side: .player, attacker: index, target: _, move: _, damage: _, effectiveness: _, critical: _, hp: _):
                lastAttacker = index
            case let .attack(side: .opponent, attacker: index, target: _, move: _, damage: _, effectiveness: _, critical: _, hp: _):
                lastFoeAttacker = index
            case let .switchIn(side, index), let .dragged(side, index):
                if side == .player { expLedger?.playerSent(index) } else { expLedger?.foeSent(index) }
            case let .faint(side: .player, index: index):
                expLedger?.playerFainted(index)
                if let lastFoeAttacker { foeKnockouts[lastFoeAttacker, default: 0] += 1 }
            case let .faint(side: .opponent, index: index):
                if let lastAttacker { knockouts[lastAttacker, default: 0] += 1 }
                let foes = engine.team(.opponent)
                if expLedger != nil, foes.indices.contains(index) {
                    let foe = foes[index]
                    expToTell.append(expLedger?.foeFainted(index, name: foe.name,
                                                           yield: ExpYield.baseYield(pokemonID: foe.pokemonID ?? 0),
                                                           level: foe.level))
                }
            case let .megaEvolve(side, index, _, _):
                // Right after the engine's step, before the screen draws again: it
                // keeps its old look until the sequence gets to the burst.
                if engine.team(side).indices.contains(index) { megaUnrevealed.insert(engine.team(side)[index].id) }
            default: break
            }
        }
    }

    private func syncAfterSkip() {
        for side in [BattleSide.player, .opponent] {
            for c in engine.team(side) {
                displayHP[c.id] = c.hpFraction
                displayStatus[c.id] = c.status
            }
            shownIndex[side] = engine.activeIndex(side)
        }
        // The loser's last Pokémon stays down, as if the faint had played out.
        if let winner = engine.winner {
            fainting = winner.other
        } else {
            fainting = nil
        }
        lunge = nil
        hitSide = nil
        blinkHidden = nil
        recalling = nil
        offField = []
        megaScene = nil
        megaSide = nil
        megaUnrevealed = []
        giants = Set([BattleSide.player, .opponent].map { engine.active($0) }.filter(\.isDynamaxed).map(\.id))
        dynamaxScene = nil
        zPowerScene = nil
        zCharged = nil
        zSpent = engine.zMoveUsed
        shownWeather = engine.field.weather
        shownTerrain = engine.field.terrain
        moveFX = nil
        statFX = [:]
        // Skipped narration: the bars jump to where they ended up.
        expToTell = []
        if let expLedger { expShown = expLedger.standing }
    }

    private func finish(won: Bool) {
        guard phase != .finished(won: won) else { return }
        pendingSwitch = nil
        choosingReplacement = false
        replacementDeadline = nil
        // The EXP is saved first, so the results (and evolutions) see the new levels.
        if let expLedger, !expLedger.batches.isEmpty {
            onEXP?(expLedger.batches)
            expResults = BattleEXPResult.rows(expLedger)
            expShown = expLedger.standing
        }
        onEXP = nil
        expToTell = []
        outcome = onFinish?(won) ?? GymBattleOutcome(pages: [], badgePage: nil)
        onFinish = nil
        if !expResults.isEmpty {
            // First, like the games: the EXP, then the trainer's words and the prize.
            outcome.pages.insert(won ? "Your party earned Exp. Points in this battle!"
                                     : "Your party still earned Exp. Points in this battle.", at: 0)
            outcome.badgePage = outcome.badgePage.map { $0 + 1 }
            outcome.expPage = 0
        }
        if let watching {
            message = "\(won ? watching.left : watching.right) won the battle!"
        } else {
            message = won ? "You defeated \(trainer)!" : "You're out of usable Pokémon!"
        }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { phase = .finished(won: won) }
    }

    // MARK: Narration

    /// "Sceptile" / "The foe's Onix" (lowercase "the" mid-sentence).
    private func who(_ side: BattleSide, _ index: Int, start: Bool = true) -> String {
        let team = engine.team(side)
        let name = team.indices.contains(index) ? team[index].name : "?"
        // Watching: "Cynthia's Garchomp", "Lance's Dragonite".
        if let watching { return "\(side == .player ? watching.left : watching.right)'s \(name)" }
        guard side == .opponent else { return name }
        return (start ? "The foe's " : "the foe's ") + name
    }

    /// "Your team" / "The foe's team".
    private func teamName(_ side: BattleSide, start: Bool = true) -> String {
        if let watching { return "\(side == .player ? watching.left : watching.right)'s team" }
        return side == .player ? (start ? "Your team" : "your team") : (start ? "The foe's team" : "the foe's team")
    }

    /// Dynamax: the trainer's band overflows, red energy surges up, the Pokémon grows
    /// giant (its Gigantamax form, if it has one).
    private func playDynamax(_ side: BattleSide, _ index: Int, gigantamax: Bool) async {
        let team = engine.team(side)
        guard team.indices.contains(index) else { return }
        let c = team[index]
        if side == .opponent, let line = DynamaxRules.callout(trainer: gym.leader, pokemon: c.name, gigantamax: gigantamax) {
            await say(line, max(1900, 1000 + line.count * 34))
        }
        message = side == .player
            ? (watching.map { "\($0.left)'s Dynamax Band is overflowing with energy!" } ?? "Your Dynamax Band is overflowing with energy!")
            : "\(gym.leader)'s Dynamax Band is overflowing with energy!"
        let scene = DynamaxScene(start: Date(), side: side, reduced: reduceMotion)
        dynamaxScene = scene
        await pause(Int(DynamaxTimeline.grow * 1000))
        withAnimation(.spring(response: 0.7, dampingFraction: 0.62)) { _ = giants.insert(c.id) }
        await pause(800)
        message = "\(who(side, index)) \(gigantamax ? "Gigantamaxed" : "Dynamaxed")!"
        await pause(1300)
        if dynamaxScene == scene { dynamaxScene = nil }
    }

    /// Sun & Moon's Z-Power: the Z-Crystal lights up over the Pokémon and pours into
    /// it, the golden aura bursts out, and it keeps glowing until its Z-Move is done.
    private func playZPower(_ side: BattleSide, _ index: Int) async {
        guard engine.team(side).indices.contains(index) else { return }
        zSpent.insert(side)
        message = side == .player ? (watching.map { "\($0.left)'s Z-Ring is shining!" } ?? "Your Z-Ring is shining!")
            : "\(gym.leader)'s Z-Ring is shining!"
        let scene = ZPowerScene(start: Date(), side: side, type: zTypes[side] ?? "normal", reduced: reduceMotion)
        zPowerScene = scene
        let speed = scene.reduced ? 2.0 : 1.0
        await pause(Int(ZPowerTimeline.surround / speed * 1000))
        zCharged = side
        await say("\(who(side, index)) surrounded itself with its Z-Power!", Int((ZPowerTimeline.end - ZPowerTimeline.surround) / speed * 1000) + 300)
        if zPowerScene == scene { zPowerScene = nil }
        await say("\(who(side, index)) unleashes its full-force Z-Move!", 1100)
    }

    private func setHP(_ side: BattleSide, _ index: Int, _ fraction: Double) {
        let team = engine.team(side)
        guard team.indices.contains(index) else { return }
        withAnimation(.linear(duration: 0.5)) { displayHP[team[index].id] = fraction }
    }

    private func setStatus(_ side: BattleSide, _ index: Int, _ status: MajorStatus?) {
        let team = engine.team(side)
        guard team.indices.contains(index) else { return }
        displayStatus[team[index].id] = status
    }

    /// The hit Pokémon blinks a few times, like the games.
    private func blink(_ side: BattleSide) async {
        for _ in 0..<3 {
            blinkHidden = side
            await pause(70)
            blinkHidden = nil
            await pause(70)
        }
    }

    /// At the World Championship, the announcer calls the big moments of a turn.
    private func comment(on events: [BattleEvent]) async {
        guard case .worlds = gym.stage, !skipRequested, !engine.isOver,
              let line = commentary.line(after: events, player: engine.team(.player), opponent: engine.team(.opponent),
                                         left: watching?.left, right: watching?.right ?? gym.leader) else { return }
        cheers &+= 1
        let text = "\(WorldsShow.announcer): \(line)"
        await say(text, max(1500, 900 + text.count * 28))
    }

    private func say(_ text: String, _ ms: Int = 1000) async {
        message = text
        await pause(ms)
    }

    private func animate(_ event: BattleEvent) async {
        // The gold glow of Z-Power lasts until its Z-Move is done.
        if let charged = zCharged {
            switch event {
            case .zPower: break
            case let .useMove(side, _, _) where side == charged: break
            case let .attack(side, _, _, _, _, _, _, _) where side == charged: break
            default: zCharged = nil
            }
        }
        switch event {
        case let .useMove(side, index, move):
            if offField.contains(side) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { _ = offField.remove(side) }
            }
            await say("\(who(side, index)) used \(move.displayName)!", 650)
            fxPlayed = false
            lastUsed = (move, side)
            if MoveFXLibrary.trigger(for: move.id) == .onUse { await playFX(move, by: side) }

        case let .attack(side, _, target, move, _, effectiveness, critical, hp):
            var rushed = false
            if !fxPlayed, MoveFXLibrary.trigger(for: move.id) == .onHit {
                let pose = await playFX(move, by: side)
                rushed = pose == .dash || pose == .ascend
            }
            if !rushed {
                withAnimation(.easeOut(duration: 0.14)) { lunge = side }
                await pause(170)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { lunge = nil }
            }
            let targetSide = side.other
            hitColor = TypePalette.color(move.type)
            burstCritical = critical
            if critical || effectiveness > 1 { cheers &+= 1 }
            burstTicks[targetSide, default: 0] &+= 1
            hitSide = targetSide
            await blink(targetSide)
            hitSide = nil
            setHP(targetSide, target, hp)
            if zCharged == side { zCharged = nil }
            await pause(550)
            if critical { await say("A critical hit!", 850) }

        case let .multiHit(count):
            await say("Hit \(count) time(s)!", 900)

        case let .effective(multiplier):
            await say(multiplier > 1 ? "It's super effective!" : "It's not very effective…", 950)

        case let .noEffect(side, index):
            await say("It doesn't affect \(who(side, index, start: false))…", 1100)

        case let .miss(side, index):
            await say("\(who(side, index))'s attack missed!", 1100)

        case let .avoided(side, index):
            await say("\(who(side, index)) avoided the attack!", 1100)

        case .failed:
            await say("But it failed!", 1100)

        case let .cantMove(side, index, reason):
            if offField.contains(side) {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { _ = offField.remove(side) }
            }
            let name = who(side, index)
            let text = switch reason {
            case .paralysis: "\(name) is paralyzed! It can't move!"
            case .frozen: "\(name) is frozen solid!"
            case .flinch: "\(name) flinched and couldn't move!"
            case .recharge: "\(name) must recharge!"
            case .asleep: "\(name) is fast asleep."
            }
            if reason == .asleep { await playFX(MoveFXLibrary.asleep, by: side) }
            await say(text, 1150)

        case let .wokeUp(side, index):
            setStatus(side, index, nil)
            await say("\(who(side, index)) woke up!")

        case let .thawed(side, index):
            setStatus(side, index, nil)
            await say("\(who(side, index)) thawed out!")

        case let .status(side, index, status):
            if !fxPlayed, let used = lastUsed, MoveFXLibrary.trigger(for: used.move.id) == .onStatus {
                await playFX(used.move, by: used.side)
            }
            setStatus(side, index, status)
            hitColor = TypePalette.color(status.colorType)
            burstCritical = false
            burstTicks[side, default: 0] &+= 1
            let name = who(side, index)
            let text = switch status {
            case .burn: "\(name) was burned!"
            case .paralysis: "\(name) is paralyzed! It may be unable to move!"
            case .poison: "\(name) was poisoned!"
            case .badPoison: "\(name) was badly poisoned!"
            case .freeze: "\(name) was frozen solid!"
            case .sleep: "\(name) fell asleep!"
            }
            await say(text, 1250)

        case let .statusDamage(side, index, status, hp):
            message = status == .burn ? "\(who(side, index)) is hurt by its burn!" : "\(who(side, index)) is hurt by poison!"
            hitColor = TypePalette.color(status.colorType)
            burstCritical = false
            burstTicks[side, default: 0] &+= 1
            setHP(side, index, hp)
            await pause(1100)

        case let .stat(side, index, stat, stages):
            let stripes = StatFXScene(stat: stat, up: stages > 0, start: Date(), reduced: reduceMotion)
            statFX[side] = stripes
            defer { if statFX[side] == stripes { statFX[side] = nil } }
            let change = switch stages {
            case 3...: "rose drastically!"
            case 2: "sharply rose!"
            case 1: "rose!"
            case -1: "fell!"
            case -2: "harshly fell!"
            default: "severely fell!"
            }
            await say("\(who(side, index))'s \(stat.displayName) \(change)")

        case let .statLimit(side, index, stat, up):
            await say("\(who(side, index))'s \(stat.displayName) won't go any \(up ? "higher" : "lower")!", 1100)

        case let .boostsStolen(side, index):
            await say("\(who(side, index)) stole the target's boosted stats!", 1100)

        case let .statsReset(side, index):
            await say("\(who(side, index))'s stat changes were removed!")

        case let .recoil(side, index, hp):
            message = "\(who(side, index)) is damaged by the recoil!"
            setHP(side, index, hp)
            await pause(1050)

        case let .drain(side, index, target, hp):
            message = "\(who(side.other, target)) had its energy drained!"
            setHP(side, index, hp)
            await pause(1050)

        case let .selfDamage(side, index, hp):
            setHP(side, index, hp)
            await pause(600)

        case let .crash(side, index, hp):
            message = "\(who(side, index)) kept going and crashed!"
            await blink(side)
            setHP(side, index, hp)
            await pause(1000)

        case let .confused(side, index, fatigue):
            await say(fatigue ? "\(who(side, index)) became confused due to fatigue!" : "\(who(side, index)) became confused!")

        case let .isConfused(side, index):
            await say("\(who(side, index)) is confused!", 900)

        case let .confusionHit(side, index, hp):
            message = "It hurt itself in its confusion!"
            await blink(side)
            setHP(side, index, hp)
            await pause(1000)

        case let .confusionEnded(side, index):
            await say("\(who(side, index)) snapped out of its confusion!")

        case let .charging(side, index, move):
            let name = who(side, index)
            let text = switch move.id {
            case "solar-beam", "solar-blade": "\(name) absorbed light!"
            case "sky-attack": "\(name) became cloaked in a harsh light!"
            case "fly": "\(name) flew up high!"
            case "dig": "\(name) burrowed its way under the ground!"
            case "bounce": "\(name) sprang up!"
            case "phantom-force", "shadow-force": "\(name) vanished instantly!"
            case "meteor-beam": "\(name) is overflowing with space power!"
            case "freeze-shock": "\(name) became cloaked in a freezing light!"
            case "ice-burn": "\(name) became cloaked in freezing air!"
            case "geomancy": "\(name) is absorbing power!"
            default: "\(name) is charging up!"
            }
            if case .charge(true, _) = move.rules.special {
                withAnimation(.easeIn(duration: 0.3)) { _ = offField.insert(side) }
            }
            message = text
            if MoveFXLibrary.trigger(for: move.id) == .onCharge { await playFX(move, by: side) }
            await pause(1150)

        case let .bound(side, index, move):
            let text = switch move.id {
            case "fire-spin": "\(who(side, index)) was trapped in the vortex!"
            case "magma-storm": "\(who(side, index)) became trapped by swirling magma!"
            default: "\(who(side, index)) was trapped by \(move.displayName)!"
            }
            await say(text)

        case let .boundDamage(side, index, move, hp):
            message = "\(who(side, index)) is hurt by \(move.displayName)!"
            setHP(side, index, hp)
            await pause(1050)

        case let .boundEnded(side, index, move):
            await say("\(who(side, index)) was freed from \(move.displayName)!")

        case let .trapped(side, index):
            await say("\(who(side, index)) can no longer escape!")

        case let .faint(side, index):
            message = "\(who(side, index)) fainted!"
            faints &+= 1
            offField.remove(side)
            withAnimation(.easeIn(duration: 0.45)) { fainting = side }
            await pause(1100)
            if engine.team(side).indices.contains(index) { giants.remove(engine.team(side)[index].id) }
            if side == .opponent, !expToTell.isEmpty, let batch = expToTell.removeFirst() {
                await tell(batch)
            }

        case let .recall(side, index):
            let name = engine.team(side)[index].name
            message = side == .player ? (watching.map { "\($0.left) withdrew \(name)!" } ?? "\(name), come back!")
                : "\(trainer) withdrew \(name)!"
            offField.remove(side)
            giants.remove(engine.team(side)[index].id)
            withAnimation(.easeIn(duration: 0.35)) { recalling = side }
            await pause(700)

        case let .switchIn(side, index):
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                fainting = nil
                recalling = nil
                shownIndex[side] = index
            }
            let name = engine.team(side)[index].name
            await say(side == .player ? (watching.map { "\($0.left) sent out \(name)!" } ?? "Go! \(name)!")
                                      : "\(trainer) sent out \(name)!", 900)

        case let .dragged(side, index):
            withAnimation(.spring(response: 0.45, dampingFraction: 0.65)) {
                fainting = nil
                recalling = nil
                shownIndex[side] = index
            }
            await say("\(who(side, index)) was dragged out!")

        case let .megaEvolve(side, index, from, into):
            message = side == .player
                ? (watching.map { "\($0.left)'s \(from) is reacting to the Key Stone!" } ?? "\(from) is reacting to your Mega Ring!")
                : "\(gym.leader)'s \(from) is reacting to the Key Stone!"
            // The whole sequence plays (MegaEvolutionFX); the sprite changes at the burst.
            let scene = MegaScene(start: Date(), reduced: reduceMotion)
            megaSide = side
            megaScene = scene
            await pause(Int(MegaTimeline.reveal * 1000))
            if engine.team(side).indices.contains(index) { megaUnrevealed.remove(engine.team(side)[index].id) }
            await pause(300)
            message = "\(from) has Mega Evolved into \(into)!"
            await pause(1400)
            if megaScene == scene {
                megaScene = nil
                megaSide = nil
            }

        case let .dynamax(side, index, gigantamax):
            await playDynamax(side, index, gigantamax: gigantamax)

        case let .zPower(side, index):
            await playZPower(side, index)

        case let .dynamaxEnded(side, index):
            if engine.team(side).indices.contains(index) {
                let id = engine.team(side)[index].id
                withAnimation(.easeInOut(duration: 0.6)) { _ = giants.remove(id) }
            }
            await say("\(who(side, index)) returned to its normal size!", 1300)

        case let .weather(weather):
            withAnimation(.easeIn(duration: 0.5)) { shownWeather = weather }
            let text = switch weather {
            case .sun: "The sunlight turned harsh!"
            case .rain: "It started to rain!"
            case .sand: "A sandstorm kicked up!"
            case .hail: "It started to hail!"
            }
            await say(text, 1200)

        case let .weatherEnded(weather):
            withAnimation(.easeOut(duration: 0.6)) { shownWeather = nil }
            let text = switch weather {
            case .sun: "The harsh sunlight faded."
            case .rain: "The rain stopped."
            case .sand: "The sandstorm subsided."
            case .hail: "The hail stopped."
            }
            await say(text, 1100)

        case let .weatherDamage(side, index, weather, hp):
            message = weather == .sand ? "\(who(side, index)) is buffeted by the sandstorm!" : "\(who(side, index)) is pelted by hail!"
            await blink(side)
            setHP(side, index, hp)
            await pause(900)

        case let .terrain(terrain):
            withAnimation(.easeIn(duration: 0.5)) { shownTerrain = terrain }
            let text = switch terrain {
            case .electric: "An electric current ran across the battlefield!"
            case .grassy: "Grass grew to cover the battlefield!"
            case .psychic: "The battlefield got weird!"
            case .misty: "Mist swirled around the battlefield!"
            }
            await say(text, 1200)

        case let .terrainEnded(terrain):
            withAnimation(.easeOut(duration: 0.6)) { shownTerrain = nil }
            let text = switch terrain {
            case .electric: "The electricity disappeared from the battlefield."
            case .grassy: "The grass disappeared from the battlefield."
            case .psychic: "The weirdness disappeared from the battlefield!"
            case .misty: "The mist disappeared from the battlefield."
            }
            await say(text, 1100)

        case let .terrainHeal(side, index, hp):
            message = "\(who(side, index))'s HP was restored by the grass."
            setHP(side, index, hp)
            await pause(900)

        case let .residual(side, move):
            await say("\(teamName(side)) is caught in \(move.displayName)!", 1200)

        case let .residualDamage(side, index, move, hp):
            message = "\(who(side, index)) is hurt by \(move.displayName)!"
            hitColor = TypePalette.color(move.type)
            burstCritical = false
            burstTicks[side, default: 0] &+= 1
            await blink(side)
            setHP(side, index, hp)
            await pause(900)

        case let .residualEnded(side, move):
            await say("\(teamName(side)) is free of \(move.displayName)!", 1100)

        case let .veil(side):
            await say("Aurora Veil made \(teamName(side, start: false)) stronger against attacks!", 1200)

        case let .veilEnded(side):
            await say("\(teamName(side))'s Aurora Veil wore off!", 1100)

        case let .pumped(side, index):
            await say("\(who(side, index)) is getting pumped!", 1100)

        case let .drowsy(side, index):
            await say("\(who(side, index)) grew drowsy!", 1100)

        case let .healed(side, index, hp):
            setHP(side, index, hp)
            await say("\(who(side, index))'s HP was restored.", 1100)

        case let .cured(side, index):
            setStatus(side, index, nil)
            await say("\(who(side, index)) was cured of its status condition!", 1100)

        case .victory:
            break
        }
    }

    // MARK: Move animations

    /// Plays the move's own animation (if it has one) and waits until it lands;
    /// the rest plays on while the hit is narrated. Returns how the user moves.
    @discardableResult
    private func playFX(_ move: BattleMove, by side: BattleSide) async -> FXPose? {
        guard let recipe = MoveFXLibrary.recipe(for: move.id), !skipRequested else { return nil }
        fxPlayed = true
        let scene = MoveFXScene(move: move.id, type: move.type, user: side, start: Date(), reduced: reduceMotion)
        if offField.contains(side) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { _ = offField.remove(side) }
        }
        moveFX = scene
        // Off when it's done, so its clock stops.
        let left = recipe.duration / (scene.reduced ? 2 : 1) + 0.05
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(left))
            if self?.moveFX == scene { self?.moveFX = nil }
        }
        await pause(Int(recipe.impact * 1000))
        return recipe.pose
    }

    // MARK: EXP narration

    /// X & Y's lines for one fainted foe: each fighter's points with its bar filling,
    /// then the Exp. Share line for the rest, and every level gained.
    private func tell(_ batch: EXPBatch) async {
        let names = Dictionary((expLedger?.roster ?? []).map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        for gain in batch.gains where gain.fought {
            let name = names[gain.id] ?? "?"
            message = "\(name) gained \(gain.points) Exp. Points!"
            await fill(gain)
            if gain.levelsGained > 0 { await say("\(name) grew to Lv. \(gain.to.level)!", 1150) }
        }
        let shared = batch.gains.filter { !$0.fought }
        guard !shared.isEmpty else { return }
        for gain in shared { expShown[gain.id] = gain.to }
        await say("The rest of your team gained Exp. Points thanks to the Exp. Share!", 1500)
        for gain in shared where gain.levelsGained > 0 {
            await say("\(names[gain.id] ?? "?") grew to Lv. \(gain.to.level)!", 1050)
        }
    }

    /// The bar fills up to the end of each level gained, then to where it ends.
    private func fill(_ gain: EXPBatch.Gain) async {
        let levels = LevelService()
        let step = min(450, 1300 / max(1, gain.levelsGained))
        var level = gain.from.level
        while level < gain.to.level {
            withAnimation(.linear(duration: Double(step) / 1000)) {
                expShown[gain.id] = EXPStanding(level: level, currentXP: levels.xpToNext(level: level))
            }
            await pause(step + 40)
            level += 1
            expShown[gain.id] = EXPStanding(level: level, currentXP: 0)
        }
        withAnimation(.linear(duration: 0.5)) { expShown[gain.id] = gain.to }
        await pause(gain.levelsGained > 0 ? 600 : 1150)
    }
}
