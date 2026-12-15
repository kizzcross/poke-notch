//
//  BattleCore.swift
//  PokeNotch
//
//  Pure battle rules: the 18-type chart, stat scaling and a deterministic, stepwise
//  3v3 battle engine. The UI only animates the events the engine emits, so every
//  outcome is reproducible from a seed and unit tested.
//

import Foundation

// MARK: - Type chart

nonisolated enum TypeChart {
    static let allTypes = [
        "normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison", "ground",
        "flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy",
    ]

    /// attack type → (defending type → multiplier). Missing entries are 1×.
    private static let chart: [String: [String: Double]] = [
        "normal": ["rock": 0.5, "ghost": 0, "steel": 0.5],
        "fire": ["fire": 0.5, "water": 0.5, "grass": 2, "ice": 2, "bug": 2, "rock": 0.5, "dragon": 0.5, "steel": 2],
        "water": ["fire": 2, "water": 0.5, "grass": 0.5, "ground": 2, "rock": 2, "dragon": 0.5],
        "electric": ["water": 2, "electric": 0.5, "grass": 0.5, "ground": 0, "flying": 2, "dragon": 0.5],
        "grass": ["fire": 0.5, "water": 2, "grass": 0.5, "poison": 0.5, "ground": 2, "flying": 0.5,
                  "bug": 0.5, "rock": 2, "dragon": 0.5, "steel": 0.5],
        "ice": ["fire": 0.5, "water": 0.5, "grass": 2, "ice": 0.5, "ground": 2, "flying": 2, "dragon": 2, "steel": 0.5],
        "fighting": ["normal": 2, "ice": 2, "poison": 0.5, "flying": 0.5, "psychic": 0.5, "bug": 0.5,
                     "rock": 2, "ghost": 0, "dark": 2, "steel": 2, "fairy": 0.5],
        "poison": ["grass": 2, "poison": 0.5, "ground": 0.5, "rock": 0.5, "ghost": 0.5, "steel": 0, "fairy": 2],
        "ground": ["fire": 2, "electric": 2, "grass": 0.5, "poison": 2, "flying": 0, "bug": 0.5, "rock": 2, "steel": 2],
        "flying": ["electric": 0.5, "grass": 2, "fighting": 2, "bug": 2, "rock": 0.5, "steel": 0.5],
        "psychic": ["fighting": 2, "poison": 2, "psychic": 0.5, "dark": 0, "steel": 0.5],
        "bug": ["fire": 0.5, "grass": 2, "fighting": 0.5, "poison": 0.5, "flying": 0.5, "psychic": 2,
                "ghost": 0.5, "dark": 2, "steel": 0.5, "fairy": 0.5],
        "rock": ["fire": 2, "ice": 2, "fighting": 0.5, "ground": 0.5, "flying": 2, "bug": 2, "steel": 0.5],
        "ghost": ["normal": 0, "psychic": 2, "ghost": 2, "dark": 0.5],
        "dragon": ["dragon": 2, "steel": 0.5, "fairy": 0],
        "dark": ["fighting": 0.5, "psychic": 2, "ghost": 2, "dark": 0.5, "fairy": 0.5],
        "steel": ["fire": 0.5, "water": 0.5, "electric": 0.5, "ice": 2, "rock": 2, "steel": 0.5, "fairy": 2],
        "fairy": ["fire": 0.5, "fighting": 2, "poison": 0.5, "dragon": 2, "dark": 2, "steel": 0.5],
    ]

    /// Multiplier of an attack of `attack` type against a defender with `defender` types.
    static func effectiveness(attack: String, defender: [String]) -> Double {
        let row = chart[attack.lowercased()] ?? [:]
        return defender.reduce(1.0) { $0 * (row[$1.lowercased()] ?? 1.0) }
    }

    /// The attacker's best own type against the defender (every Pokémon attacks with
    /// its own types — always STAB). Falls back to "normal" for typeless data.
    static func bestMove(attackerTypes: [String], defender: [String]) -> (type: String, multiplier: Double) {
        let types = attackerTypes.isEmpty ? ["normal"] : attackerTypes
        return types
            .map { ($0, effectiveness(attack: $0, defender: defender)) }
            .max { $0.1 < $1.1 } ?? ("normal", 1)
    }
}

// MARK: - Stats

nonisolated struct BaseStats: Codable, Sendable, Equatable {
    var hp: Int
    var attack: Int
    var defense: Int
    var spAttack: Int
    var spDefense: Int
    var speed: Int

    /// Used when PokéAPI can't be reached — a middle-of-the-road Pokémon.
    static let fallback = BaseStats(hp: 70, attack: 75, defense: 70, spAttack: 75, spDefense: 70, speed: 70)
}

nonisolated struct BattleStats: Sendable, Equatable {
    var maxHP: Int
    var attack: Int
    var defense: Int
    var spAttack: Int
    var spDefense: Int
    var speed: Int

    /// Mainline-style scaling (no IVs/EVs/natures): each prestige star adds +3%;
    /// `training` is an extra multiplier for elite trainers (League: their Pokémon
    /// are fully trained, like EVs/IVs in the games).
    static func compute(base: BaseStats, level: Int, prestige: Int = 0, training: Double = 0) -> BattleStats {
        let l = max(1, level)
        let boost = (1 + 0.03 * Double(max(0, prestige))) * (1 + max(0, training))
        func stat(_ b: Int) -> Int { Int((Double(2 * b * l / 100 + 5) * boost).rounded()) }
        let hp = Int((Double(2 * base.hp * l / 100 + l + 10) * boost).rounded())
        return BattleStats(maxHP: hp, attack: stat(base.attack), defense: stat(base.defense),
                           spAttack: stat(base.spAttack), spDefense: stat(base.spDefense), speed: stat(base.speed))
    }

    /// The stat a battle stage applies to (accuracy/evasion have no base value).
    func value(_ stat: BattleStat) -> Int {
        switch stat {
        case .attack: attack
        case .defense: defense
        case .spAttack: spAttack
        case .spDefense: spDefense
        case .speed: speed
        case .accuracy, .evasion: 1
        }
    }
}

// MARK: - Engine

nonisolated enum BattleSide: String, Sendable, Equatable {
    case player, opponent
    var other: BattleSide { self == .player ? .opponent : .player }
}

/// What a combatant becomes when it Mega Evolves mid-battle.
nonisolated struct MegaTransform: Sendable, Equatable {
    let name: String
    let types: [String]
    let stats: BattleStats
    let spritePath: String?
}


/// Battle-only state that's cleared when a Pokémon leaves the field, like the games.
nonisolated struct VolatileState: Sendable, Equatable {
    var stages: [BattleStat: Int] = [:]
    /// Counts down on each move attempt; while above 1 the Pokémon is confused.
    var confusion = 0
    var flinched = false
    var mustRecharge = false
    /// The first turn of a two-turn move is done.
    var charging: BattleMove?
    /// Out of reach (Fly, Dig…): the move's id.
    var semiInvulnerable: String?
    /// Locked into Outrage / Rollout.
    var locked: BattleMove?
    var lockTurns = 0
    var rolloutHits = 0
    var furyCutterChain = 0
    /// Caught in Fire Spin / Sand Tomb.
    var bound: BattleMove?
    var boundTurns = 0
    /// Can't switch out (Spirit Shackle, Jaw Lock…).
    var trapped = false
    var turnsOut = 0
    var lastMoveFailed = false
    var toxicCounter = 0
    /// G-Max Chi Strike: extra critical-hit stages.
    var critBoost = 0
    /// G-Max Snooze: falls asleep when this reaches 0 (counts down each turn's end).
    var drowsy = 0

    func stage(_ stat: BattleStat) -> Int { stages[stat] ?? 0 }
}

nonisolated struct Combatant: Sendable, Equatable, Identifiable {
    let id: String
    private(set) var name: String
    private(set) var types: [String]
    let level: Int
    private(set) var stats: BattleStats
    private(set) var spritePath: String?
    /// Up to four real moves (see MoveCatalog). Falls back to type-matched moves.
    let moves: [BattleMove]
    var hp: Int
    /// Burn, paralysis… (stays when it switches out, like the games).
    var status: MajorStatus?
    /// Asleep: how many more turns it can't move (stays when it switches out).
    var sleepTurns = 0
    var volatile = VolatileState()
    /// Its Mega form, if it holds the stone (one Mega Evolution per side per battle).
    let mega: MegaTransform?
    /// Its Pokémon number (a form's own), for what it's worth in EXP when it faints
    /// (ExpYield). Nil for ones built without it.
    let pokemonID: Int?
    private(set) var hasMegaEvolved = false
    /// How it looked before Mega Evolving (the screen keeps it until the burst).
    private(set) var preMega: PreMegaLook?
    /// Its Gigantamax form, in a battle with Dynamax (DynamaxRules).
    private(set) var gigantamax: GigantamaxForm?
    /// Dynamaxed: turns left (0 = its normal self).
    private(set) var dynamaxTurns = 0
    /// Its HP and sprite before Dynamaxing.
    private var undynamaxedMaxHP = 0
    private(set) var preDynamaxSpritePath: String?

    nonisolated struct PreMegaLook: Sendable, Equatable {
        let name: String
        let spritePath: String?
    }

    init(id: String, name: String, types: [String], level: Int, stats: BattleStats, spritePath: String?,
         moves: [BattleMove]? = nil, mega: MegaTransform? = nil, pokemonID: Int? = nil) {
        self.id = id
        self.pokemonID = pokemonID
        self.name = name
        self.types = types
        self.level = level
        self.stats = stats
        self.spritePath = spritePath
        let known = moves ?? []
        self.moves = known.isEmpty ? MoveCatalog.fallback(types: types, level: level) : known
        self.hp = stats.maxHP
        self.mega = mega
    }

    /// Becomes its Mega form, keeping its HP fraction (and its status and stat changes).
    mutating func megaEvolve() {
        guard let mega, !hasMegaEvolved else { return }
        let fraction = hpFraction
        preMega = PreMegaLook(name: name, spritePath: spritePath)
        name = mega.name
        types = mega.types
        stats = mega.stats
        spritePath = mega.spritePath ?? spritePath
        hp = max(1, Int((Double(mega.stats.maxHP) * fraction).rounded()))
        hasMegaEvolved = true
    }

    var isDynamaxed: Bool { dynamaxTurns > 0 }
    /// Its max HP without Dynamax: what weather, burns and G-Max Wildfire take a
    /// share of, as in the games.
    var normalMaxHP: Int { isDynamaxed ? undynamaxedMaxHP : stats.maxHP }

    /// The same fighter holding its Mega Stone (a trainer's, set before the battle).
    func withMega(_ form: MegaTransform) -> Combatant {
        Combatant(id: id, name: name, types: types, level: level, stats: stats, spritePath: spritePath,
                  moves: moves, mega: form, pokemonID: pokemonID).withGigantamax(gigantamax)
    }

    /// Ready to Gigantamax instead of Dynamaxing (its own sprite and G-Max Move).
    func withGigantamax(_ form: GigantamaxForm?) -> Combatant {
        var copy = self
        copy.gigantamax = form
        return copy
    }

    /// Not after Mega Evolving, and never Zacian, Zamazenta or Eternatus.
    var canDynamax: Bool {
        !isFainted && !isDynamaxed && !hasMegaEvolved && !DynamaxRules.cannotDynamax.contains(pokemonID ?? 0)
    }

    /// Grows giant for three turns: twice the HP (the same fraction of it), its
    /// Gigantamax sprite if it has one.
    mutating func dynamax() {
        guard !isDynamaxed else { return }
        undynamaxedMaxHP = stats.maxHP
        stats.maxHP *= DynamaxRules.hpMultiplier
        hp *= DynamaxRules.hpMultiplier
        dynamaxTurns = DynamaxRules.turns
        if let sprite = gigantamax?.spritePath {
            preDynamaxSpritePath = spritePath
            spritePath = sprite
        }
    }

    /// Back to its normal size: its HP shrinks back with it (rounded up).
    mutating func endDynamax() {
        guard isDynamaxed else { return }
        dynamaxTurns = 0
        stats.maxHP = undynamaxedMaxHP
        hp = hp > 0 ? max(1, (hp + DynamaxRules.hpMultiplier - 1) / DynamaxRules.hpMultiplier) : 0
        if let before = preDynamaxSpritePath { spritePath = before }
        preDynamaxSpritePath = nil
    }

    /// One turn of Dynamax gone; true when it just ended.
    mutating func tickDynamax() -> Bool {
        guard isDynamaxed else { return false }
        if dynamaxTurns > 1 {
            dynamaxTurns -= 1
            return false
        }
        endDynamax()
        return true
    }

    var isFainted: Bool { hp <= 0 }
    var hpFraction: Double { Double(max(0, hp)) / Double(max(1, stats.maxHP)) }

    /// Speed for turn order: stat stages apply, and paralysis quarters it (DS games).
    var effectiveSpeed: Double {
        Double(stats.speed) * BattleEngine.stageMultiplier(volatile.stage(.speed)) * (status == .paralysis ? 0.25 : 1)
    }
}

nonisolated enum CantMoveReason: Sendable, Equatable {
    case paralysis, frozen, flinch, recharge, asleep
}

/// Why the player's Pokémon can't be switched out right now.
nonisolated enum BattleSwitchBlock: Sendable, Equatable {
    /// Bound or trapped by the foe.
    case trapped
    /// In the middle of Outrage, a two-turn move or a recharge.
    case busy
}

/// Everything the battle screen narrates, in order. `hp` values are the HP fraction
/// left right after that event, so the UI can drain the bars step by step.
nonisolated enum BattleEvent: Sendable, Equatable {
    /// "Sceptile used Leaf Blade!"
    case useMove(side: BattleSide, index: Int, move: BattleMove)
    /// One hit landed on the target.
    case attack(side: BattleSide, attacker: Int, target: Int, move: BattleMove, damage: Int,
                effectiveness: Double, critical: Bool, hp: Double)
    /// "Hit 3 time(s)!"
    case multiHit(count: Int)
    /// "It's super effective!" / "It's not very effective…"
    case effective(Double)
    /// "It doesn't affect the foe's Gengar…" (`side`/`index` = the target).
    case noEffect(side: BattleSide, index: Int)
    /// "Sceptile's attack missed!"
    case miss(side: BattleSide, index: Int)
    /// The target was out of reach — flying, underground… (`side`/`index` = the target).
    case avoided(side: BattleSide, index: Int)
    /// "But it failed!"
    case failed
    case cantMove(side: BattleSide, index: Int, reason: CantMoveReason)
    case thawed(side: BattleSide, index: Int)
    case wokeUp(side: BattleSide, index: Int)
    case status(side: BattleSide, index: Int, status: MajorStatus)
    /// Burn / poison damage at the end of the turn.
    case statusDamage(side: BattleSide, index: Int, status: MajorStatus, hp: Double)
    case stat(side: BattleSide, index: Int, stat: BattleStat, stages: Int)
    /// A status move couldn't change it: "Scyther's Attack won't go any higher!"
    case statLimit(side: BattleSide, index: Int, stat: BattleStat, up: Bool)
    /// Spectral Thief: "Marshadow stole the target's boosted stats!" (the rises follow).
    case boostsStolen(side: BattleSide, index: Int)
    case statsReset(side: BattleSide, index: Int)
    case recoil(side: BattleSide, index: Int, hp: Double)
    /// The user healed by draining `target` (the Pokémon on the other side).
    case drain(side: BattleSide, index: Int, target: Int, hp: Double)
    /// Steel Beam's HP cost.
    case selfDamage(side: BattleSide, index: Int, hp: Double)
    /// Jump Kick missed: "kept going and crashed!"
    case crash(side: BattleSide, index: Int, hp: Double)
    case confused(side: BattleSide, index: Int, fatigue: Bool)
    case isConfused(side: BattleSide, index: Int)
    case confusionHit(side: BattleSide, index: Int, hp: Double)
    case confusionEnded(side: BattleSide, index: Int)
    /// The first turn of a two-turn move ("Sceptile absorbed light!").
    case charging(side: BattleSide, index: Int, move: BattleMove)
    case bound(side: BattleSide, index: Int, move: BattleMove)
    case boundDamage(side: BattleSide, index: Int, move: BattleMove, hp: Double)
    case boundEnded(side: BattleSide, index: Int, move: BattleMove)
    case trapped(side: BattleSide, index: Int)
    case faint(side: BattleSide, index: Int)
    /// The trainer called its Pokémon back (a switch or U-turn; a send-out follows).
    case recall(side: BattleSide, index: Int)
    case switchIn(side: BattleSide, index: Int)
    /// Dragon Tail pulled this Pokémon in.
    case dragged(side: BattleSide, index: Int)
    case megaEvolve(side: BattleSide, index: Int, from: String, into: String)
    /// It grew giant (Gigantamax: into its Gigantamax form).
    case dynamax(side: BattleSide, index: Int, gigantamax: Bool)
    /// It's about to use a Z-Move (its move this turn is the Z-Move).
    case zPower(side: BattleSide, index: Int)
    /// Its three turns are over: back to its normal size.
    case dynamaxEnded(side: BattleSide, index: Int)
    case weather(BattleWeather)
    case weatherEnded(BattleWeather)
    /// Sandstorm / hail damage at the end of the turn.
    case weatherDamage(side: BattleSide, index: Int, weather: BattleWeather, hp: Double)
    case terrain(BattleTerrain)
    case terrainEnded(BattleTerrain)
    /// Grassy Terrain heals a little at the end of the turn.
    case terrainHeal(side: BattleSide, index: Int, hp: Double)
    /// `side`'s Pokémon are caught in G-Max Wildfire & co.
    case residual(side: BattleSide, move: BattleMove)
    case residualDamage(side: BattleSide, index: Int, move: BattleMove, hp: Double)
    case residualEnded(side: BattleSide, move: BattleMove)
    /// Aurora Veil (G-Max Resonance) protects `side`.
    case veil(side: BattleSide)
    case veilEnded(side: BattleSide)
    /// "Machamp is getting pumped!" (G-Max Chi Strike).
    case pumped(side: BattleSide, index: Int)
    /// "The foe's Gengar grew drowsy!" (G-Max Snooze).
    case drowsy(side: BattleSide, index: Int)
    /// G-Max Finale.
    case healed(side: BattleSide, index: Int, hp: Double)
    /// G-Max Sweetness.
    case cured(side: BattleSide, index: Int)
    case victory(BattleSide)
}

/// A single battle played like the DS games, one step at a time. Each turn:
/// switches first, then Mega Evolution, then both Pokémon use a move in order of
/// priority and Speed (ties at random), then burn/poison/binding damage, then
/// fainted Pokémon are replaced. Moves can miss, land critical hits (×2), inflict
/// status, change stats, flinch, confuse, drain, recoil… (see MoveRules).
/// Deterministic for a given seed.
nonisolated struct BattleEngine: Sendable {
    /// Chance to pick the second-best move instead of the best (keeps fights varied).
    static let secondChoiceChance = 0.3
    /// Safety valve: after this many actions the side with more HP left wins.
    static let maxActions = 150

    private(set) var player: [Combatant]
    private(set) var opponent: [Combatant]
    private(set) var playerIndex = 0
    private(set) var opponentIndex = 0
    private(set) var winner: BattleSide?
    /// Who still has to act this turn, in order.
    private var queue: [BattleSide] = []
    private var turnOpen = false
    /// Each side's move for the current turn (picked when the turn starts).
    private var chosen: [BattleSide: BattleMove] = [:]
    private var acted: Set<BattleSide> = []
    private var tookDamage: Set<BattleSide> = []
    private var hitByFoe: Set<BattleSide> = []
    private var statsLowered: Set<BattleSide> = []
    private var announcedFaints: Set<String> = []
    private var actions = 0
    private var rng: SeededGenerator
    /// How often the opponent picks its second-best move (0 = always optimal).
    private let opponentVariety: Double
    /// The same for your side (a battle you only watch is fair to both).
    private let playerVariety: Double
    /// Each side may Mega Evolve once per battle.
    private(set) var megaUsed: Set<BattleSide> = []
    /// The special mechanics each side may use, once each (Dynamax.swift): one on
    /// your side (picked on the Party screen), everything against Leon.
    let mechanics: [BattleSide: Set<BattleMechanic>]
    /// Your partner's combatant id: on your side, only it uses them. Nil: anyone
    /// (only Mega, held stones decide).
    let partnerID: String?
    private(set) var dynamaxUsed: Set<BattleSide> = []
    private(set) var zMoveUsed: Set<BattleSide> = []
    /// Weather, terrain and the rest that Max Moves leave behind.
    private(set) var field = BattleField()
    /// The player picks who comes out next (after a faint with two or more left, or
    /// after U-turn) via `sendReplacement`. `step()` falls back to the next in order.
    private(set) var awaitingPlayerReplacement = false

    init(player: [Combatant], opponent: [Combatant], seed: UInt64, opponentVariety: Double = BattleEngine.secondChoiceChance,
         playerVariety: Double = BattleEngine.secondChoiceChance,
         mechanics: [BattleSide: Set<BattleMechanic>] = [.player: [.mega], .opponent: [.mega]], partnerID: String? = nil) {
        self.player = player
        self.opponent = opponent
        self.opponentVariety = opponentVariety
        self.playerVariety = playerVariety
        self.mechanics = mechanics
        self.partnerID = partnerID
        self.rng = SeededGenerator(seed: seed)
        if player.isEmpty { winner = .opponent } else if opponent.isEmpty { winner = .player }
    }

    func team(_ side: BattleSide) -> [Combatant] { side == .player ? player : opponent }
    func activeIndex(_ side: BattleSide) -> Int { side == .player ? playerIndex : opponentIndex }
    func active(_ side: BattleSide) -> Combatant { team(side)[activeIndex(side)] }
    var isOver: Bool { winner != nil }

    /// Why the player's Pokémon can't switch out right now, if it can't.
    var playerSwitchBlock: BattleSwitchBlock? {
        guard winner == nil, !awaitingPlayerReplacement, player.indices.contains(playerIndex) else { return nil }
        let state = player[playerIndex].volatile
        if state.trapped || state.bound != nil { return .trapped }
        if state.mustRecharge || state.charging != nil || state.locked != nil { return .busy }
        return nil
    }

    /// Can the player send in party member `index` now (a switch, or the pick after
    /// a faint / U-turn)?
    func canSwitch(to index: Int) -> Bool {
        guard winner == nil, player.indices.contains(index), index != playerIndex,
              !player[index].isFainted else { return false }
        return awaitingPlayerReplacement || playerSwitchBlock == nil
    }

    /// Sends out the player's pick after a faint or U-turn. Free — it doesn't use a turn.
    mutating func sendReplacement(_ index: Int) -> [BattleEvent] {
        guard awaitingPlayerReplacement, canSwitch(to: index) else { return [] }
        awaitingPlayerReplacement = false
        bringIn(.player, index)
        return [.switchIn(side: .player, index: index)]
    }

    /// Plays the battle forward by one action (or a turn's opening switches/Mega
    /// Evolution) and returns what happened; the end-of-turn phase rides along with
    /// the turn's last action.
    ///
    /// `playerSwitch` asks to switch to that party member. As in the games, a switch
    /// is the player's action for a turn and goes before any move, so it's only taken
    /// when a turn starts (the opponent then attacks the newcomer).
    mutating func step(playerSwitch: Int? = nil) -> [BattleEvent] {
        guard winner == nil else { return [] }
        if awaitingPlayerReplacement {
            let pick = playerSwitch.flatMap { canSwitch(to: $0) ? $0 : nil }
                ?? player.indices.first { canSwitch(to: $0) }
            guard let pick else {
                awaitingPlayerReplacement = false
                return []
            }
            return sendReplacement(pick)
        }
        if !turnOpen {
            let opening = beginTurn(playerSwitch: playerSwitch)
            if !opening.isEmpty { return opening + endIfTooLong() }
        }
        var events: [BattleEvent] = []
        if !queue.isEmpty { events += act(queue.removeFirst()) }
        if winner == nil, queue.isEmpty, !awaitingPlayerReplacement { events += endTurn() }
        return events + endIfTooLong()
    }

    /// Plays the battle to the end (used by "Skip" and tests).
    mutating func runToEnd() -> [BattleEvent] {
        var all: [BattleEvent] = []
        while winner == nil { all += step() }
        return all
    }

    // MARK: Turn structure

    private mutating func beginTurn(playerSwitch: Int?) -> [BattleEvent] {
        turnOpen = true
        acted = []
        tookDamage = []
        hitByFoe = []
        statsLowered = []
        var events: [BattleEvent] = []
        var movers: [BattleSide] = [.player, .opponent]
        if let target = playerSwitch, canSwitch(to: target) {
            events.append(.recall(side: .player, index: playerIndex))
            bringIn(.player, target)
            events.append(.switchIn(side: .player, index: target))
            movers = [.opponent]
            actions += 1
        }
        // Mega Evolution happens before anyone moves, the faster Pokémon first.
        for side in fasterFirst(movers) where canMegaEvolve(side) {
            let index = activeIndex(side)
            let before = team(side)[index].name
            mutate(side) { $0[index].megaEvolve() }
            megaUsed.insert(side)
            events.append(.megaEvolve(side: side, index: index, from: before, into: team(side)[index].name))
        }
        // Then Dynamax (Max Moves are single-turn: anything it was locked into ends).
        for side in fasterFirst(movers) where shouldDynamax(side) {
            let index = activeIndex(side)
            mutate(side) {
                $0[index].dynamax()
                $0[index].volatile.charging = nil
                $0[index].volatile.semiInvulnerable = nil
                $0[index].volatile.locked = nil
                $0[index].volatile.lockTurns = 0
                $0[index].volatile.rolloutHits = 0
            }
            dynamaxUsed.insert(side)
            events.append(.dynamax(side: side, index: index, gigantamax: team(side)[index].gigantamax != nil))
        }
        for side in movers { chosen[side] = chooseMove(side) }
        // A Z-Move: the move it picked, at full force, when it counts. Its Z-Power
        // shows right before it moves (`act`); if it can't move, it keeps it.
        for side in movers {
            guard let move = chosen[side], let z = zMoveNow(side, instead: move) else { continue }
            chosen[side] = z
        }
        queue = turnOrder(movers)
        return events
    }

    private mutating func endTurn() -> [BattleEvent] {
        var events: [BattleEvent] = weatherAndFieldDamage()
        for side in fasterFirst([.player, .opponent]) {
            let i = activeIndex(side)
            guard !team(side)[i].isFainted else { continue }
            let maxHP = team(side)[i].normalMaxHP
            if let status = team(side)[i].status, [.burn, .poison, .badPoison].contains(status) {
                var damage = max(1, maxHP / 8)
                if status == .badPoison {
                    mutate(side) { $0[i].volatile.toxicCounter += 1 }
                    damage = max(1, maxHP * min(15, team(side)[i].volatile.toxicCounter) / 16)
                }
                hurt(side, i, damage)
                events.append(.statusDamage(side: side, index: i, status: status, hp: team(side)[i].hpFraction))
                events += faintIfDown(side, i)
            }
            if !team(side)[i].isFainted, let move = team(side)[i].volatile.bound {
                mutate(side) { $0[i].volatile.boundTurns -= 1 }
                if team(side)[i].volatile.boundTurns <= 0 {
                    mutate(side) { $0[i].volatile.bound = nil }
                    events.append(.boundEnded(side: side, index: i, move: move))
                } else {
                    hurt(side, i, max(1, maxHP / 16))
                    events.append(.boundDamage(side: side, index: i, move: move, hp: team(side)[i].hpFraction))
                    events += faintIfDown(side, i)
                }
            }
        }
        events += drowsiness()
        // Both sides wiped out at the end of a turn: the player loses, as in the games.
        events += checkVictory(lastActor: .opponent)
        guard winner == nil else { return events }
        events += fieldCountdown()
        // Dynamax lasts three turns.
        for side in fasterFirst([.player, .opponent]) {
            let i = activeIndex(side)
            guard !team(side)[i].isFainted else { continue }
            var ended = false
            mutate(side) { ended = $0[i].tickDynamax() }
            if ended { events.append(.dynamaxEnded(side: side, index: i)) }
        }

        for side in [BattleSide.player, .opponent] {
            let i = activeIndex(side)
            mutate(side) {
                $0[i].volatile.flinched = false
                $0[i].volatile.turnsOut += 1
            }
        }
        turnOpen = false
        queue = []
        // Fainted Pokémon are replaced at the end of the turn.
        if active(.opponent).isFainted, let next = benchable(.opponent).first {
            bringIn(.opponent, next)
            events.append(.switchIn(side: .opponent, index: next))
        }
        if active(.player).isFainted {
            let others = benchable(.player)
            if others.count > 1 {
                awaitingPlayerReplacement = true // the player chooses who's next
            } else if let next = others.first {
                bringIn(.player, next)
                events.append(.switchIn(side: .player, index: next))
            }
        }
        return events
    }

    /// Priority bracket first, then Speed; a Speed tie is a coin flip.
    private mutating func turnOrder(_ sides: [BattleSide]) -> [BattleSide] {
        guard sides.count == 2 else { return sides }
        let p = priority(.player), o = priority(.opponent)
        if p != o { return p > o ? [.player, .opponent] : [.opponent, .player] }
        let ps = active(.player).effectiveSpeed, os = active(.opponent).effectiveSpeed
        if ps != os { return ps > os ? [.player, .opponent] : [.opponent, .player] }
        return rng.next() % 2 == 0 ? [.player, .opponent] : [.opponent, .player]
    }

    private func priority(_ side: BattleSide) -> Int {
        if active(side).volatile.mustRecharge { return 0 }
        return chosen[side]?.rules.priority ?? 0
    }

    private func fasterFirst(_ sides: [BattleSide]) -> [BattleSide] {
        sides.sorted { active($0).effectiveSpeed > active($1).effectiveSpeed }
    }

    func allows(_ mechanic: BattleMechanic, _ side: BattleSide) -> Bool { mechanics[side]?.contains(mechanic) ?? false }

    /// Its turn to use the side's mechanic: your partner (the first time it's out),
    /// a trainer's last Pokémon (its ace, like Sword & Shield's leaders).
    private func isUser(_ side: BattleSide) -> Bool {
        if side == .player { return partnerID.map { active(side).id == $0 } ?? true }
        return benchable(side).isEmpty
    }

    private func canMegaEvolve(_ side: BattleSide) -> Bool {
        let c = active(side)
        guard allows(.mega, side), side == .opponent || partnerID == nil || c.id == partnerID else { return false }
        return !megaUsed.contains(side) && c.mega != nil && !c.hasMegaEvolved && !c.isFainted && !c.isDynamaxed
    }

    private func shouldDynamax(_ side: BattleSide) -> Bool {
        guard allows(.dynamax, side), !dynamaxUsed.contains(side), active(side).canDynamax else { return false }
        if side == .player, partnerID == nil { return benchable(side).isEmpty }
        return isUser(side)
    }

    private func canZMove(_ side: BattleSide) -> Bool {
        guard allows(.zMove, side), !zMoveUsed.contains(side) else { return false }
        let c = active(side)
        guard !c.isFainted, !c.isDynamaxed, !c.volatile.mustRecharge, c.volatile.charging == nil, c.volatile.locked == nil
        else { return false }
        if side == .player, partnerID == nil { return benchable(side).isEmpty }
        return isUser(side)
    }

    /// The Z-Move it uses this turn instead of `move`, if now's the time. Like a good
    /// trainer, it saves it for when it counts: against the foe's last Pokémon or on
    /// its own last stand, or when `move` alone won't knock the foe out and the Z-Move
    /// will, hits it super effectively, or it's down to half its HP.
    private func zMoveNow(_ side: BattleSide, instead move: BattleMove) -> BattleMove? {
        guard canZMove(side) else { return nil }
        let me = active(side), foe = active(side.other)
        guard let z = ZMoveRules.zMove(for: move, pokemonID: me.pokemonID),
              expectedDamage(z, side: side, user: me, foe: foe) > 0 else { return nil }
        if benchable(side.other).isEmpty || benchable(side).isEmpty { return z }
        let hp = Double(foe.hp)
        guard expectedDamage(move, side: side, user: me, foe: foe) < hp else { return nil }
        let knocksOut = expectedDamage(z, side: side, user: me, foe: foe) >= hp
        return knocksOut || Self.effectiveness(z, against: foe) > 1 || me.hpFraction <= 0.5 ? z : nil
    }

    // MARK: Choosing

    /// The trainer's pick: a status move when it's worth a turn (`setupMove`), else the
    /// move with the best expected damage, sometimes the runner-up (seeded) for
    /// variety. Locked/charging moves continue.
    private mutating func chooseMove(_ side: BattleSide) -> BattleMove {
        let me = active(side), foe = active(side.other)
        if let forced = me.volatile.charging ?? me.volatile.locked { return forced }
        if me.volatile.mustRecharge { return chosen[side] ?? me.moves.first ?? .struggle }
        if me.isDynamaxed {
            // Only Max Moves: the best one, now and then the runner-up.
            let maxMoves = me.moves.compactMap { DynamaxRules.maxMove(for: $0, gigantamax: me.gigantamax) }
                .map { (move: $0, score: expectedDamage($0, side: side, user: me, foe: foe)) }
                .sorted { $0.score != $1.score ? $0.score > $1.score : $0.move.id < $1.move.id }
            guard let best = maxMoves.first else { return me.moves.first ?? .struggle }
            let variety = side == .player ? playerVariety : opponentVariety
            if maxMoves.count > 1, maxMoves[1].score > 0, random() < variety { return maxMoves[1].move }
            return best.move
        }
        let ranked = me.moves.filter { !$0.isStatus }
            .map { (move: $0, score: expectedDamage($0, side: side, user: me, foe: foe)) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.move.id < $1.move.id }
        if let sleep = sleepMove(side, best: ranked.first?.score ?? 0) { return sleep }
        if let setup = setupMove(side, best: ranked.first?.score ?? 0) { return setup }
        guard let best = ranked.first else { return me.moves.first ?? .struggle }
        let variety = side == .player ? playerVariety : opponentVariety
        if ranked.count > 1, ranked[1].score > 0, random() < variety { return ranked[1].move }
        return best.move
    }

    /// How high a status move takes the stat that matters before the Pokémon attacks
    /// (Swords Dance once, Dragon Dance twice), like a careful trainer.
    static let setupGoal = 2

    /// A status move worth a turn now, if any. Like the DS games' trainers, a Pokémon
    /// sets up only when it pays: it can't knock the foe out already, it's healthy
    /// (half its HP or more, not badly poisoned, not confused), the foe can't take it
    /// down in two hits (three, for a second boost or a two-turn move), and the move
    /// raises what its attacks use and isn't maxed out yet (`setupGoal`): Attack for
    /// physical moves, Sp. Atk for special ones, Speed when the foe is faster.
    private func setupMove(_ side: BattleSide, best: Double) -> BattleMove? {
        let me = active(side), foe = active(side.other)
        let options = me.moves.filter(\.isStatus)
        guard !options.isEmpty, me.hpFraction >= 0.5, me.status != .badPoison, me.volatile.confusion == 0,
              best < Double(foe.hp) else { return nil }
        let attacks = me.moves.filter { !$0.isStatus && expectedDamage($0, side: side, user: me, foe: foe) > 0 }
        let physical = attacks.contains(where: \.physical) && me.status != .burn
        let special = attacks.contains { !$0.physical }
        let threat = foe.moves.filter { !$0.isStatus }
            .map { expectedDamage($0, side: side.other, user: foe, foe: me) }.max() ?? 0
        let foeFaster = foe.effectiveSpeed >= me.effectiveSpeed
        for move in options {
            let changes = move.rules.selfChanges
            let raised = Set(changes.filter { $0.stages > 0 }.map(\.stat))
            let below = { (stat: BattleStat) in me.volatile.stage(stat) < Self.setupGoal }
            let pays = (raised.contains(.attack) && physical && below(.attack))
                || (raised.contains(.spAttack) && special && below(.spAttack))
                || (raised == [.speed] && foeFaster && below(.speed) && !attacks.isEmpty)
            guard pays else { continue }
            let again = raised.contains { me.volatile.stage($0) > 0 }
            if again, changes.contains(where: { $0.stages < 0 }) { continue } // Shell Smash once
            let twoTurns = if case .charge = move.rules.special { true } else { false }
            // Lowered defenses (Shell Smash) make the foe's hits half again as hard.
            let exposed = changes.contains { $0.stages < 0 } ? 1.5 : 1
            let hits: Double = again || twoTurns ? 3 : 2
            if threat * exposed * hits < Double(me.hp) { return move }
        }
        return nil
    }

    /// Dark Void when it's worth a turn: the foe has no status condition yet, isn't
    /// out of reach, and can't be knocked out with one hit now.
    private func sleepMove(_ side: BattleSide, best: Double) -> BattleMove? {
        let foe = active(side.other)
        guard foe.status == nil, !foe.isFainted, foe.volatile.semiInvulnerable == nil, best < Double(foe.hp) else { return nil }
        return active(side).moves.first { $0.rules.inflicts != nil }
    }

    private func expectedDamage(_ move: BattleMove, side: BattleSide, user: Combatant, foe: Combatant) -> Double {
        let rules = move.rules
        if move.isStatus { return 0 }
        if rules.special == .firstTurnOnly, user.volatile.turnsOut > 0 { return 0 }
        guard Self.effectiveness(move, against: foe) > 0 else { return 0 }
        if rules.special == .halfHP { return Double(max(1, foe.hp / 2)) * Double(rules.accuracy ?? 100) / 100 }
        if rules.special == .threeQuartersHP { return Double(max(1, foe.hp * 3 / 4)) }
        if rules.special == .levelDamage { return Double(min(foe.hp, user.level)) * Double(rules.accuracy ?? 100) / 100 }
        if rules.special == .onlyAsleep, foe.status != .sleep { return 0 }
        let movePower = power(of: move, side: side, user: user, foe: foe)
        var score = Double(Self.damage(attacker: user, defender: foe, move: move, power: movePower, critical: false, roll: 93))
        score *= fieldModifier(move, attacker: user, defender: foe, defenderSide: side.other, critical: false)
        score *= Double(rules.accuracy ?? 100) / 100
        if rules.hits.upperBound > 1 {
            score *= rules.hits.lowerBound == rules.hits.upperBound ? Double(rules.hits.lowerBound) : 3.1
        }
        switch rules.special {
        case .recharge, .charge: score *= 0.5
        case .halfHPCost: score *= 0.6
        default: break
        }
        return score
    }

    // MARK: Acting

    private mutating func act(_ side: BattleSide) -> [BattleEvent] {
        let i = activeIndex(side)
        guard !team(side)[i].isFainted else { return [] }
        acted.insert(side)
        actions += 1
        let move = chosen[side] ?? team(side)[i].moves.first ?? .struggle
        var events: [BattleEvent] = []

        if team(side)[i].volatile.mustRecharge {
            mutate(side) { $0[i].volatile.mustRecharge = false }
            return [.cantMove(side: side, index: i, reason: .recharge)]
        }
        if team(side)[i].status == .sleep {
            if team(side)[i].sleepTurns > 0 {
                mutate(side) { $0[i].sleepTurns -= 1 }
                interrupt(side, i)
                return [.cantMove(side: side, index: i, reason: .asleep)]
            }
            mutate(side) { $0[i].status = nil }
            events.append(.wokeUp(side: side, index: i))
        }
        if team(side)[i].status == .freeze {
            if move.rules.thawsUser || chance(0.2) {
                mutate(side) { $0[i].status = nil }
                events.append(.thawed(side: side, index: i))
            } else {
                interrupt(side, i)
                return [.cantMove(side: side, index: i, reason: .frozen)]
            }
        }
        if team(side)[i].volatile.flinched {
            interrupt(side, i)
            return events + [.cantMove(side: side, index: i, reason: .flinch)]
        }
        if team(side)[i].volatile.confusion > 0 {
            mutate(side) { $0[i].volatile.confusion -= 1 }
            if team(side)[i].volatile.confusion == 0 {
                events.append(.confusionEnded(side: side, index: i))
            } else {
                events.append(.isConfused(side: side, index: i))
                if chance(0.5) {
                    interrupt(side, i)
                    let selfHit = confusionDamage(team(side)[i])
                    hurt(side, i, selfHit)
                    events.append(.confusionHit(side: side, index: i, hp: team(side)[i].hpFraction))
                    events += faintIfDown(side, i)
                    return events + checkVictory(lastActor: side.other)
                }
            }
        }
        if team(side)[i].status == .paralysis, chance(0.25) {
            interrupt(side, i)
            return events + [.cantMove(side: side, index: i, reason: .paralysis)]
        }
        if ZMoveRules.isZMove(move.id) {
            zMoveUsed.insert(side)
            events.append(.zPower(side: side, index: i))
        }
        return events + use(move, side: side, user: i)
    }

    private mutating func use(_ move: BattleMove, side: BattleSide, user i: Int) -> [BattleEvent] {
        let rules = move.rules
        let foeSide = side.other
        let t = activeIndex(foeSide)
        var events: [BattleEvent] = [.useMove(side: side, index: i, move: move)]

        // Two-turn moves: the first turn only charges up.
        if case let .charge(semiInvulnerable, boost) = rules.special, team(side)[i].volatile.charging == nil {
            mutate(side) {
                $0[i].volatile.charging = move
                if semiInvulnerable { $0[i].volatile.semiInvulnerable = move.id }
            }
            events.append(.charging(side: side, index: i, move: move))
            if let boost { events += changeStat(side, i, boost) }
            return events
        }
        mutate(side) {
            $0[i].volatile.charging = nil
            $0[i].volatile.semiInvulnerable = nil
        }

        if move.isStatus, let status = rules.inflicts {
            return events + inflictByMove(move, status, side: side, user: i)
        }

        // Status moves only work on the user: they never miss and still work when
        // the foe is gone. A stat at its limit says so instead.
        if move.isStatus {
            var changed = false
            for change in rules.selfChanges {
                let result = changeStat(side, i, change)
                changed = changed || !result.isEmpty
                events += result.isEmpty ? [.statLimit(side: side, index: i, stat: change.stat, up: change.stages > 0)] : result
            }
            mutate(side) {
                $0[i].volatile.lastMoveFailed = !changed
                $0[i].volatile.furyCutterChain = 0
            }
            return events
        }

        let target = team(foeSide)[t]
        let failed: Bool
        switch rules.special {
        case .firstTurnOnly: failed = team(side)[i].volatile.turnsOut > 0
        case .suckerPunch: failed = acted.contains(foeSide) || target.volatile.mustRecharge
        case .onlyAsleep: failed = target.isFainted || target.status != .sleep
        default: failed = target.isFainted
        }
        // Psychic Terrain: priority moves can't touch a grounded target.
        let shielded = rules.priority > 0 && field.terrain == .psychic && Self.grounded(target)
        if failed || shielded { return events + [.failed] + missed(move, side: side, user: i) }

        // Out of reach (Fly, Dig…) unless the move can hit it there.
        var reachBonus = 1.0
        if let hiding = target.volatile.semiInvulnerable {
            guard let bonus = rules.hitsSemiInvulnerable[hiding] else {
                return events + [.avoided(side: foeSide, index: t)] + missed(move, side: side, user: i)
            }
            reachBonus = bonus
        }
        let effectiveness = Self.effectiveness(move, against: target)
        guard effectiveness > 0 else {
            return events + [.noEffect(side: foeSide, index: t)] + missed(move, side: side, user: i)
        }
        if let accuracy = rules.accuracy {
            let stage = max(-6, min(6, team(side)[i].volatile.stage(.accuracy) - target.volatile.stage(.evasion)))
            if random() * 100 >= Double(accuracy) * Self.accuracyMultiplier(stage) {
                return events + [.miss(side: side, index: i)] + missed(move, side: side, user: i)
            }
        }

        // Spectral Thief takes the target's raised stats first.
        if rules.special == .stealBoosts {
            let raised = target.volatile.stages.filter { $0.value > 0 }.sorted { $0.key.rawValue < $1.key.rawValue }
            if !raised.isEmpty {
                mutate(foeSide) { for (stat, _) in raised { $0[t].volatile.stages[stat] = 0 } }
                events.append(.boostsStolen(side: side, index: i))
                for (stat, stages) in raised { events += changeStat(side, i, StatChange(stat: stat, stages: stages)) }
            }
        }

        // The hit(s).
        let movePower = power(of: move, side: side, user: team(side)[i], foe: target)
        let count = hitCount(rules.hits)
        var landed = 0, total = 0
        while landed < count, !team(foeSide)[t].isFainted {
            if rules.fixedDamage {
                // Half its HP (three quarters for Guardian of Alola), or the user's level,
                // whatever its stats and types (no critical hits).
                let foeHP = team(foeSide)[t].hp
                let amount = switch rules.special {
                case .halfHP: max(1, foeHP / 2)
                case .threeQuartersHP: max(1, foeHP * 3 / 4)
                default: team(side)[i].level
                }
                let dealt = hurt(foeSide, t, amount)
                hitByFoe.insert(foeSide)
                total += dealt
                landed += 1
                events.append(.attack(side: side, attacker: i, target: t, move: move, damage: dealt,
                                      effectiveness: 1, critical: false, hp: team(foeSide)[t].hpFraction))
                continue
            }
            let critical = rules.alwaysCrit
                || random() < Self.critChance(stage: rules.critStage + team(side)[i].volatile.critBoost)
            let damage = Self.damage(attacker: team(side)[i], defender: team(foeSide)[t], move: move, power: movePower,
                                     critical: critical, roll: roll())
            let field = fieldModifier(move, attacker: team(side)[i], defender: team(foeSide)[t],
                                      defenderSide: foeSide, critical: critical)
            let dealt = hurt(foeSide, t, max(1, Int(Double(damage) * reachBonus * field)))
            hitByFoe.insert(foeSide)
            total += dealt
            landed += 1
            events.append(.attack(side: side, attacker: i, target: t, move: move, damage: dealt,
                                  effectiveness: effectiveness, critical: critical, hp: team(foeSide)[t].hpFraction))
        }
        if count > 1 { events.append(.multiHit(count: landed)) }
        if effectiveness != 1, !rules.fixedDamage { events.append(.effective(effectiveness)) }
        mutate(side) {
            $0[i].volatile.lastMoveFailed = false
            $0[i].volatile.furyCutterChain = rules.special == .furyCutter ? min(2, $0[i].volatile.furyCutterChain + 1) : 0
        }

        let targetUp = !team(foeSide)[t].isFainted
        if move.type == "fire", targetUp, team(foeSide)[t].status == .freeze {
            mutate(foeSide) { $0[t].status = nil }
            events.append(.thawed(side: foeSide, index: t))
        }
        if rules.drain > 0, total > 0, !team(side)[i].isFainted, team(side)[i].hp < team(side)[i].stats.maxHP {
            let heal = max(1, Int(Double(total) * rules.drain))
            mutate(side) { $0[i].hp = min($0[i].stats.maxHP, $0[i].hp + heal) }
            events.append(.drain(side: side, index: i, target: t, hp: team(side)[i].hpFraction))
        }
        if rules.recoil > 0, total > 0 {
            hurt(side, i, max(1, Int(Double(total) * rules.recoil)))
            events.append(.recoil(side: side, index: i, hp: team(side)[i].hpFraction))
        }

        // Secondary effects (each rolls on its own).
        for effect in rules.effects where random() * 100 < Double(effect.chance) {
            switch effect.effect {
            case let .status(status) where targetUp:
                events += inflict(status, on: foeSide, t)
            case .flinch where targetUp && !acted.contains(foeSide) && !team(foeSide)[t].isDynamaxed:
                mutate(foeSide) { $0[t].volatile.flinched = true }
            case .confuse where targetUp:
                events += confuse(foeSide, t, fatigue: false)
            case let .lower(stat, stages) where targetUp:
                events += changeStat(foeSide, t, StatChange(stat: stat, stages: -stages))
            case let .raiseSelf(changes) where !team(side)[i].isFainted:
                for change in changes { events += changeStat(side, i, change) }
            default:
                break
            }
        }
        if !team(side)[i].isFainted {
            for change in rules.selfChanges { events += changeStat(side, i, change) }
        }
        if let effect = rules.maxEffect {
            events += applyMaxEffect(effect, move: move, side: side, user: i, targetUp: targetUp)
        }

        // What the move leaves behind.
        switch rules.special {
        case .recharge:
            mutate(side) { $0[i].volatile.mustRecharge = true }
        case .rampage:
            if team(side)[i].volatile.locked == nil {
                let turns = 2 + Int(rng.next() % 2)
                mutate(side) {
                    $0[i].volatile.locked = move
                    $0[i].volatile.lockTurns = turns
                }
            }
            mutate(side) { $0[i].volatile.lockTurns -= 1 }
            if team(side)[i].volatile.lockTurns <= 0 {
                mutate(side) { $0[i].volatile.locked = nil }
                events += confuse(side, i, fatigue: true)
            }
        case .rollout:
            let hits = team(side)[i].volatile.rolloutHits + 1
            mutate(side) {
                $0[i].volatile.rolloutHits = hits >= 5 ? 0 : hits
                $0[i].volatile.locked = hits >= 5 ? nil : move
            }
        case .binding where targetUp && team(foeSide)[t].volatile.bound == nil:
            let turns = 5 + Int(rng.next() % 2)
            mutate(foeSide) {
                $0[t].volatile.bound = move
                $0[t].volatile.boundTurns = turns
            }
            events.append(.bound(side: foeSide, index: t, move: move))
        case .trap where targetUp && !team(foeSide)[t].volatile.trapped:
            mutate(foeSide) { $0[t].volatile.trapped = true }
            events.append(.trapped(side: foeSide, index: t))
        case .jawLock where targetUp && !team(foeSide)[t].volatile.trapped:
            mutate(foeSide) { $0[t].volatile.trapped = true }
            mutate(side) { $0[i].volatile.trapped = true }
            events.append(.trapped(side: foeSide, index: t))
        case .halfHPCost:
            events += payHalfHP(side, i)
        case .clearTargetStats where targetUp && !team(foeSide)[t].volatile.stages.isEmpty:
            mutate(foeSide) { $0[t].volatile.stages = [:] }
            events.append(.statsReset(side: foeSide, index: t))
        default:
            break
        }

        events += faintIfDown(foeSide, t)
        events += faintIfDown(side, i)
        events += checkVictory(lastActor: side)
        guard winner == nil else { return events }

        if rules.special == .uTurn, !team(side)[i].isFainted {
            events += switchOutAfterHit(side, from: i)
        }
        if rules.special == .dragTarget, targetUp, !team(foeSide)[t].isDynamaxed {
            let others = benchable(foeSide)
            if !others.isEmpty {
                let pick = others[Int(rng.next() % UInt64(others.count))]
                bringIn(foeSide, pick)
                queue.removeAll { $0 == foeSide }
                events.append(.dragged(side: foeSide, index: pick))
            }
        }
        return events
    }

    /// A miss / failure: lock-in moves stop; Jump Kick crashes; Steel Beam still costs HP.
    private mutating func missed(_ move: BattleMove, side: BattleSide, user i: Int) -> [BattleEvent] {
        interrupt(side, i)
        mutate(side) { $0[i].volatile.lastMoveFailed = true }
        var events: [BattleEvent] = []
        switch move.rules.special {
        case .crashOnMiss:
            hurt(side, i, max(1, team(side)[i].stats.maxHP / 2))
            events.append(.crash(side: side, index: i, hp: team(side)[i].hpFraction))
        case .halfHPCost:
            events += payHalfHP(side, i)
        default:
            return events
        }
        events += faintIfDown(side, i)
        return events + checkVictory(lastActor: side.other)
    }

    /// U-turn / Volt Switch: back to the trainer; the player picks the replacement
    /// (when there's a choice), the opponent sends its next in order.
    private mutating func switchOutAfterHit(_ side: BattleSide, from index: Int) -> [BattleEvent] {
        let others = benchable(side)
        guard !others.isEmpty else { return [] }
        if side == .player, others.count > 1 {
            awaitingPlayerReplacement = true
            return [.recall(side: side, index: index)]
        }
        bringIn(side, others[0])
        return [.recall(side: side, index: index), .switchIn(side: side, index: others[0])]
    }

    // MARK: Dynamax and the field

    /// A Max Move's effect, after its hit.
    private mutating func applyMaxEffect(_ effect: MaxEffect, move: BattleMove, side: BattleSide, user i: Int,
                                         targetUp: Bool) -> [BattleEvent] {
        let foeSide = side.other, t = activeIndex(foeSide)
        let userUp = !team(side)[i].isFainted
        switch effect {
        case let .foeStat(stat, stages) where targetUp:
            return changeStat(foeSide, t, StatChange(stat: stat, stages: -stages))
        case let .userStat(stat, stages) where userUp:
            return changeStat(side, i, StatChange(stat: stat, stages: stages))
        case let .weather(weather) where field.weather != weather:
            field.weather = weather
            field.weatherTurns = BattleField.weatherTurns
            return [.weather(weather)]
        case let .terrain(terrain) where field.terrain != terrain:
            field.terrain = terrain
            field.terrainTurns = BattleField.terrainTurns
            return [.terrain(terrain)]
        case .residual where field.residual[foeSide] == nil:
            field.residual[foeSide] = SideResidual(move: move, turns: BattleField.residualTurns)
            return [.residual(side: foeSide, move: move)]
        case let .status(options) where targetUp && !options.isEmpty:
            return inflict(options[Int(rng.next() % UInt64(options.count))], on: foeSide, t)
        case .confuse where targetUp:
            return confuse(foeSide, t, fatigue: false)
        case .trap where targetUp && !team(foeSide)[t].volatile.trapped:
            mutate(foeSide) { $0[t].volatile.trapped = true }
            return [.trapped(side: foeSide, index: t)]
        case .bind where targetUp && team(foeSide)[t].volatile.bound == nil:
            let turns = 4 + Int(rng.next() % 2)
            mutate(foeSide) {
                $0[t].volatile.bound = move
                $0[t].volatile.boundTurns = turns
            }
            return [.bound(side: foeSide, index: t, move: move)]
        case .critUp where userUp && team(side)[i].volatile.critBoost < 3:
            mutate(side) { $0[i].volatile.critBoost += 1 }
            return [.pumped(side: side, index: i)]
        case .drowsy where targetUp && team(foeSide)[t].status == nil && team(foeSide)[t].volatile.drowsy == 0:
            guard chance(0.5) else { return [] }
            mutate(foeSide) { $0[t].volatile.drowsy = 2 }
            return [.drowsy(side: foeSide, index: t)]
        case .heal where userUp && team(side)[i].hp < team(side)[i].stats.maxHP:
            let amount = max(1, team(side)[i].stats.maxHP / 6)
            mutate(side) { $0[i].hp = min($0[i].stats.maxHP, $0[i].hp + amount) }
            return [.healed(side: side, index: i, hp: team(side)[i].hpFraction)]
        case .cure where userUp && team(side)[i].status != nil:
            mutate(side) {
                $0[i].status = nil
                $0[i].sleepTurns = 0
            }
            return [.cured(side: side, index: i)]
        case .veil where field.veil[side] == nil:
            field.veil[side] = BattleField.veilTurns
            return [.veil(side: side)]
        case .clearField:
            var events: [BattleEvent] = []
            if field.veil[foeSide] != nil {
                field.veil[foeSide] = nil
                events.append(.veilEnded(side: foeSide))
            }
            if let terrain = field.terrain {
                field.terrain = nil
                field.terrainTurns = 0
                events.append(.terrainEnded(terrain))
            }
            return events
        default:
            return []
        }
    }

    /// End of turn: the weather wears off or hurts (sandstorm, hail), G-Max Wildfire
    /// & co. burn the side caught in them, Grassy Terrain heals.
    private mutating func weatherAndFieldDamage() -> [BattleEvent] {
        var events: [BattleEvent] = []
        if let weather = field.weather {
            field.weatherTurns -= 1
            if field.weatherTurns <= 0 {
                field.weather = nil
                events.append(.weatherEnded(weather))
            } else if weather == .sand || weather == .hail {
                for side in fasterFirst([.player, .opponent]) {
                    let i = activeIndex(side), c = team(side)[i]
                    guard !c.isFainted, !Self.weatherProof(c, weather) else { continue }
                    hurt(side, i, max(1, c.normalMaxHP / 16))
                    events.append(.weatherDamage(side: side, index: i, weather: weather, hp: team(side)[i].hpFraction))
                    events += faintIfDown(side, i)
                }
            }
        }
        for side in fasterFirst([.player, .opponent]) {
            let i = activeIndex(side), c = team(side)[i]
            guard !c.isFainted else { continue }
            if let residual = field.residual[side], !c.types.contains(where: { $0.lowercased() == residual.move.type }) {
                hurt(side, i, max(1, c.normalMaxHP / 6))
                events.append(.residualDamage(side: side, index: i, move: residual.move, hp: team(side)[i].hpFraction))
                events += faintIfDown(side, i)
            }
            let now = team(side)[i]
            if field.terrain == .grassy, !now.isFainted, Self.grounded(now), now.hp < now.stats.maxHP {
                mutate(side) { $0[i].hp = min($0[i].stats.maxHP, $0[i].hp + max(1, now.normalMaxHP / 16)) }
                events.append(.terrainHeal(side: side, index: i, hp: team(side)[i].hpFraction))
            }
        }
        return events
    }

    /// G-Max Snooze: a drowsy Pokémon falls asleep at the end of the next turn.
    private mutating func drowsiness() -> [BattleEvent] {
        var events: [BattleEvent] = []
        for side in fasterFirst([.player, .opponent]) {
            let i = activeIndex(side)
            guard team(side)[i].volatile.drowsy > 0, !team(side)[i].isFainted else { continue }
            mutate(side) { $0[i].volatile.drowsy -= 1 }
            if team(side)[i].volatile.drowsy == 0 { events += inflict(.sleep, on: side, i) }
        }
        return events
    }

    /// Terrain, G-Max Wildfire & co. and Aurora Veil wear off.
    private mutating func fieldCountdown() -> [BattleEvent] {
        var events: [BattleEvent] = []
        if let terrain = field.terrain {
            field.terrainTurns -= 1
            if field.terrainTurns <= 0 {
                field.terrain = nil
                events.append(.terrainEnded(terrain))
            }
        }
        for side in [BattleSide.player, .opponent] {
            if var residual = field.residual[side] {
                residual.turns -= 1
                field.residual[side] = residual.turns > 0 ? residual : nil
                if residual.turns <= 0 { events.append(.residualEnded(side: side, move: residual.move)) }
            }
            if let turns = field.veil[side] {
                field.veil[side] = turns > 1 ? turns - 1 : nil
                if turns <= 1 { events.append(.veilEnded(side: side)) }
            }
        }
        return events
    }

    /// Weather, terrain and Aurora Veil on a hit's damage: sun and rain boost one of
    /// Fire and Water and weaken the other, a sandstorm toughens Rock types' Sp. Def,
    /// a terrain powers up its type for grounded users (×1.3) and Misty Terrain
    /// halves Dragon moves, Aurora Veil halves what isn't a critical hit.
    func fieldModifier(_ move: BattleMove, attacker: Combatant, defender: Combatant, defenderSide: BattleSide,
                       critical: Bool) -> Double {
        var m = 1.0
        let type = move.type.lowercased()
        switch field.weather {
        case .sun?: m *= type == "fire" ? 1.5 : (type == "water" ? 0.5 : 1)
        case .rain?: m *= type == "water" ? 1.5 : (type == "fire" ? 0.5 : 1)
        case .sand?:
            if !move.physical, !move.rules.usesTargetDefense, defender.types.contains(where: { $0.lowercased() == "rock" }) {
                m *= 2.0 / 3
            }
        case .hail?, nil: break
        }
        if let terrain = field.terrain {
            if Self.grounded(attacker) {
                switch (terrain, type) {
                case (.electric, "electric"), (.grassy, "grass"), (.psychic, "psychic"): m *= 1.3
                default: break
                }
            }
            if terrain == .misty, type == "dragon", Self.grounded(defender) { m *= 0.5 }
        }
        if field.veil[defenderSide] != nil, !critical { m *= 0.5 }
        return m
    }

    /// On the ground: terrains reach it (no Levitate in these battles, so: not Flying).
    static func grounded(_ c: Combatant) -> Bool { !c.types.contains { $0.lowercased() == "flying" } }

    /// Sandstorm spares Rock, Ground and Steel types; hail, Ice types.
    static func weatherProof(_ c: Combatant, _ weather: BattleWeather) -> Bool {
        let types = Set(c.types.map { $0.lowercased() })
        switch weather {
        case .sand: return !types.isDisjoint(with: ["rock", "ground", "steel"])
        case .hail: return types.contains("ice")
        case .sun, .rain: return true
        }
    }

    // MARK: Effects

    @discardableResult
    private mutating func hurt(_ side: BattleSide, _ i: Int, _ amount: Int) -> Int {
        let dealt = min(max(0, amount), team(side)[i].hp)
        mutate(side) { $0[i].hp -= dealt }
        if dealt > 0 { tookDamage.insert(side) }
        return dealt
    }

    private mutating func payHalfHP(_ side: BattleSide, _ i: Int) -> [BattleEvent] {
        hurt(side, i, (team(side)[i].stats.maxHP + 1) / 2)
        return [.selfDamage(side: side, index: i, hp: team(side)[i].hpFraction)]
    }

    /// Dark Void: fails on a foe that's gone or already has a condition, can't reach
    /// one that's flying or underground, and can miss.
    private mutating func inflictByMove(_ move: BattleMove, _ status: MajorStatus, side: BattleSide, user i: Int) -> [BattleEvent] {
        let foeSide = side.other, t = activeIndex(foeSide)
        let target = team(foeSide)[t]
        mutate(side) { $0[i].volatile.furyCutterChain = 0 }
        if target.isFainted || target.status != nil { return [.failed] + missed(move, side: side, user: i) }
        if target.volatile.semiInvulnerable != nil {
            return [.avoided(side: foeSide, index: t)] + missed(move, side: side, user: i)
        }
        if let accuracy = move.rules.accuracy {
            let stage = max(-6, min(6, team(side)[i].volatile.stage(.accuracy) - target.volatile.stage(.evasion)))
            if random() * 100 >= Double(accuracy) * Self.accuracyMultiplier(stage) {
                return [.miss(side: side, index: i)] + missed(move, side: side, user: i)
            }
        }
        let result = inflict(status, on: foeSide, t)
        if result.isEmpty { return [.failed] + missed(move, side: side, user: i) }
        mutate(side) { $0[i].volatile.lastMoveFailed = false }
        return result
    }

    private mutating func inflict(_ status: MajorStatus, on side: BattleSide, _ i: Int) -> [BattleEvent] {
        let c = team(side)[i]
        guard c.status == nil, !c.isFainted else { return [] }
        let types = Set(c.types.map { $0.lowercased() })
        switch status {
        case .burn: if types.contains("fire") { return [] }
        case .poison, .badPoison: if types.contains("poison") || types.contains("steel") { return [] }
        case .freeze: if types.contains("ice") { return [] }
        case .paralysis, .sleep: break
        }
        // Misty Terrain keeps grounded Pokémon from any condition, Electric Terrain from sleep.
        if Self.grounded(c), field.terrain == .misty || (field.terrain == .electric && status == .sleep) { return [] }
        // Asleep for 1–3 turns (Gen 5 on).
        let nap = status == .sleep ? 1 + Int(rng.next() % 3) : 0
        mutate(side) {
            $0[i].status = status
            $0[i].sleepTurns = nap
            $0[i].volatile.toxicCounter = 0
        }
        return [.status(side: side, index: i, status: status)]
    }

    private mutating func confuse(_ side: BattleSide, _ i: Int, fatigue: Bool) -> [BattleEvent] {
        guard team(side)[i].volatile.confusion == 0, !team(side)[i].isFainted else { return [] }
        let attempts = 2 + Int(rng.next() % 4) // confused for 1–4 move attempts
        mutate(side) { $0[i].volatile.confusion = attempts }
        return [.confused(side: side, index: i, fatigue: fatigue)]
    }

    private mutating func changeStat(_ side: BattleSide, _ i: Int, _ change: StatChange) -> [BattleEvent] {
        guard !team(side)[i].isFainted else { return [] }
        let current = team(side)[i].volatile.stage(change.stat)
        let next = max(-6, min(6, current + change.stages))
        guard next != current else { return [] }
        mutate(side) { $0[i].volatile.stages[change.stat] = next }
        if next < current { statsLowered.insert(side) }
        return [.stat(side: side, index: i, stat: change.stat, stages: next - current)]
    }

    /// Couldn't move: charging, Outrage and Rollout are cut short.
    private mutating func interrupt(_ side: BattleSide, _ i: Int) {
        mutate(side) {
            $0[i].volatile.charging = nil
            $0[i].volatile.semiInvulnerable = nil
            $0[i].volatile.locked = nil
            $0[i].volatile.lockTurns = 0
            $0[i].volatile.rolloutHits = 0
            $0[i].volatile.furyCutterChain = 0
        }
    }

    private mutating func faintIfDown(_ side: BattleSide, _ i: Int) -> [BattleEvent] {
        let key = "\(side.rawValue)-\(i)"
        guard team(side)[i].isFainted, !announcedFaints.contains(key) else { return [] }
        announcedFaints.insert(key)
        queue.removeAll { $0 == side } // a fainted Pokémon doesn't act this turn
        interrupt(side, i)
        mutate(side) { $0[i].endDynamax() }
        return [.faint(side: side, index: i)]
    }

    /// Ends the battle when a side has no Pokémon left. If both run out at once,
    /// `lastActor` wins (e.g. recoil KOs both, as in Gen 5).
    private mutating func checkVictory(lastActor: BattleSide) -> [BattleEvent] {
        guard winner == nil else { return [] }
        let playerOut = !player.contains { !$0.isFainted }
        let opponentOut = !opponent.contains { !$0.isFainted }
        guard playerOut || opponentOut else { return [] }
        return declare(playerOut && opponentOut ? lastActor : (playerOut ? .opponent : .player))
    }

    private mutating func declare(_ side: BattleSide) -> [BattleEvent] {
        winner = side
        awaitingPlayerReplacement = false
        queue = []
        turnOpen = false
        return [.victory(side)]
    }

    /// Safety valve: past `maxActions`, the side with more HP left wins.
    private mutating func endIfTooLong() -> [BattleEvent] {
        guard actions >= Self.maxActions, winner == nil else { return [] }
        return declare(remainingHP(.player) >= remainingHP(.opponent) ? .player : .opponent)
    }

    /// Puts party member `index` on the field with a clean slate (status stays).
    /// Anything the leaving Pokémon held the foe with ends.
    private mutating func bringIn(_ side: BattleSide, _ index: Int) {
        let leaving = activeIndex(side)
        // Called back, it shrinks to its normal size.
        mutate(side) {
            $0[leaving].endDynamax()
            $0[leaving].volatile = VolatileState()
        }
        if side == .player { playerIndex = index } else { opponentIndex = index }
        mutate(side) { $0[index].volatile = VolatileState() }
        let foe = side.other, f = activeIndex(foe)
        mutate(foe) {
            $0[f].volatile.bound = nil
            $0[f].volatile.boundTurns = 0
            $0[f].volatile.trapped = false
        }
    }

    /// Healthy party members other than the one battling.
    private func benchable(_ side: BattleSide) -> [Int] {
        team(side).indices.filter { $0 != activeIndex(side) && !team(side)[$0].isFainted }
    }

    private func remainingHP(_ side: BattleSide) -> Double {
        let members = team(side)
        return members.reduce(0) { $0 + $1.hpFraction } / Double(max(1, members.count))
    }

    private mutating func mutate(_ side: BattleSide, _ body: (inout [Combatant]) -> Void) {
        if side == .player { body(&player) } else { body(&opponent) }
    }

    // MARK: Numbers

    private mutating func random() -> Double { Double(rng.next() % 10_000) / 10_000 }
    private mutating func chance(_ p: Double) -> Bool { random() < p }
    /// The damage roll, 85–100%.
    private mutating func roll() -> Int { 85 + Int(rng.next() % 16) }

    /// 2–5 hit moves: 2 or 3 hits 35% each, 4 or 5 hits 15% each (Gen 5).
    private mutating func hitCount(_ range: ClosedRange<Int>) -> Int {
        guard range.lowerBound != range.upperBound else { return range.lowerBound }
        let r = random()
        return r < 0.35 ? 2 : (r < 0.7 ? 3 : (r < 0.85 ? 4 : 5))
    }

    private mutating func confusionDamage(_ c: Combatant) -> Int {
        let a = max(1, Int(Double(c.stats.attack) * Self.stageMultiplier(c.volatile.stage(.attack))))
        let d = max(1, Int(Double(c.stats.defense) * Self.stageMultiplier(c.volatile.stage(.defense))))
        var base = (2 * c.level / 5 + 2) * 40 * a / d / 50
        if c.status == .burn { base /= 2 }
        return max(1, (base + 2) * roll() / 100)
    }

    /// The move's power right now (Brine, Hex, Facade, Fury Cutter, Rollout…).
    func power(of move: BattleMove, side: BattleSide, user: Combatant, foe: Combatant) -> Int {
        let base = move.power
        switch move.rules.special {
        case .furyCutter: return min(160, base << user.volatile.furyCutterChain)
        case .rollout: return base << min(4, user.volatile.rolloutHits)
        default: break
        }
        let doubled: Bool
        switch move.rules.powerRule {
        case .normal: doubled = false
        case .brine: doubled = foe.hp * 2 <= foe.stats.maxHP
        case .hex: doubled = foe.status != nil
        case .venoshock: doubled = foe.status == .poison || foe.status == .badPoison
        case .facade: doubled = user.status != nil && user.status != .freeze && user.status != .sleep
        case .acrobatics: doubled = true // no held items in these battles
        case .payback: doubled = acted.contains(side.other)
        case .revenge: doubled = hitByFoe.contains(side)
        case .assurance: doubled = tookDamage.contains(side.other)
        case .lashOut: doubled = statsLowered.contains(side)
        case .stompingTantrum: doubled = user.volatile.lastMoveFailed
        case .hpScaled: return max(1, base * user.hp / max(1, user.stats.maxHP))
        case .targetHPScaled: return max(1, base * foe.hp / max(1, foe.stats.maxHP))
        case .superEffectiveBoost:
            return Self.effectiveness(move, against: foe) > 1 ? base * 4 / 3 : base
        }
        return doubled ? base * 2 : base
    }

    /// −6…+6 stat stage → multiplier (2/8 … 8/2).
    static func stageMultiplier(_ stage: Int) -> Double {
        stage >= 0 ? Double(2 + stage) / 2 : 2 / Double(2 - stage)
    }

    /// Accuracy/evasion stages use thirds (3/9 … 9/3).
    static func accuracyMultiplier(_ stage: Int) -> Double {
        stage >= 0 ? Double(3 + stage) / 3 : 3 / Double(3 - stage)
    }

    /// Gen 4/5 critical-hit chance by stage: 1/16, 1/8, 1/4, 1/3, 1/2.
    static func critChance(stage: Int) -> Double {
        critChances[max(0, min(critChances.count - 1, stage))]
    }

    private static let critChances: [Double] = [1.0 / 16, 1.0 / 8, 1.0 / 4, 1.0 / 3, 1.0 / 2]

    /// Type effectiveness of a move (Freeze-Dry hits Water types super effectively).
    static func effectiveness(_ move: BattleMove, against defender: Combatant) -> Double {
        let freezeDry = move.rules.superEffectiveOnWater
        return defender.types.reduce(1.0) { result, type in
            if freezeDry && type.lowercased() == "water" { return result * 2 }
            return result * TypeChart.effectiveness(attack: move.type, defender: [type])
        }
    }

    /// The Gen 4/5 damage formula, rounding down at each step like the games:
    /// ((2×Lv/5+2) × Power × A/D) / 50 + 2, then ×2 critical, ×85–100% roll, ×1.5 STAB,
    /// × type effectiveness. Burn halves physical damage. Critical hits ignore the
    /// attacker's lowered and the defender's raised stats.
    static func damage(attacker: Combatant, defender: Combatant, move: BattleMove, power: Int? = nil,
                       critical: Bool, roll: Int = 100) -> Int {
        let rules = move.rules
        let multiplier = effectiveness(move, against: defender)
        guard multiplier > 0 else { return 0 }
        let physical = move.physical
        let source = rules.usesTargetAttack ? defender : attacker
        let attackStat: BattleStat = physical ? .attack : .spAttack
        var attackStage = source.volatile.stage(attackStat)
        if critical { attackStage = max(0, attackStage) }
        let defenseStat: BattleStat = physical || rules.usesTargetDefense ? .defense : .spDefense
        var defenseStage = defender.volatile.stage(defenseStat)
        if critical { defenseStage = min(0, defenseStage) }
        if rules.ignoresTargetStages { defenseStage = 0 }
        let a = max(1, Int(Double(source.stats.value(attackStat)) * stageMultiplier(attackStage)))
        let d = max(1, Int(Double(defender.stats.value(defenseStat)) * stageMultiplier(defenseStage)))

        var damage = (2 * attacker.level / 5 + 2) * (power ?? move.power) * a / d / 50
        if physical, attacker.status == .burn { damage /= 2 }
        damage += 2
        if critical { damage *= 2 }
        damage = damage * min(100, max(85, roll)) / 100
        if attacker.types.contains(where: { $0.lowercased() == move.type }) { damage = damage * 3 / 2 }
        damage = Int(Double(damage) * multiplier)
        return max(1, damage)
    }
}
