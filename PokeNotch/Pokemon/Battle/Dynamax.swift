//
//  Dynamax.swift
//  PokeNotch
//
//  The battle rule of the World Coronation Series: one special mechanic per
//  battle. You pick yours on the Party screen — Mega Evolution, Dynamax or a
//  Z-Move — and your partner is the one who uses it, the first time it's out.
//  Trainers bring their own (Galar's Dynamax their ace, the last Pokémon they send
//  out). Against Leon, everything is allowed, for both sides.
//
//  Dynamax, like Sword & Shield: for three turns the Pokémon is giant, has twice
//  its HP, can't flinch or be dragged out, and its moves become Max Moves (no
//  misses, the games' power tables, and an effect: a stat change, weather or
//  terrain). Pokémon with a Gigantamax form take it (its own sprite and height) and
//  use its G-Max Move instead of their type's Max Move. No Dynamax levels or Power
//  Spots: it just works.
//
//  Z-Moves, like Sun & Moon: once per battle one of its moves becomes its type's
//  Z-Move (no misses, the games' power table). No Z-Crystals needed.
//  Pure data and rules; unit tested.
//

import Foundation

// MARK: - The rule

/// The special mechanic a side may use once per battle.
nonisolated enum BattleMechanic: String, Codable, Sendable, CaseIterable {
    case mega, dynamax, zMove

    var name: String {
        switch self {
        case .mega: "Mega Evolution"
        case .dynamax: "Dynamax"
        case .zMove: "Z-Move"
        }
    }

    var short: String {
        switch self {
        case .mega: "Mega"
        case .dynamax: "Dynamax"
        case .zMove: "Z-Move"
        }
    }

    /// What a trainer wears to use it.
    var gear: String {
        switch self {
        case .mega: "a Key Stone"
        case .dynamax: "a Dynamax Band"
        case .zMove: "a Z-Ring"
        }
    }

    /// The next one, for the Party screen's button.
    var next: BattleMechanic {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// What the Party screen says once you pick it.
    var partyLine: String {
        let what = switch self {
        case .mega: "Your partner will Mega Evolve in trainer battles, if it holds its Mega Stone."
        case .dynamax: "Your partner will Dynamax in trainer battles."
        case .zMove: "Your partner will use a Z-Move in trainer battles."
        }
        return what + " Against Leon, all three are allowed."
    }
}

// MARK: - Field

nonisolated enum BattleWeather: String, Sendable, Equatable, CaseIterable {
    case sun, rain, sand, hail
}

nonisolated enum BattleTerrain: String, Sendable, Equatable, CaseIterable {
    case electric, grassy, psychic, misty
}

/// G-Max Wildfire & co.: the side caught in it takes 1/6 of its HP each turn
/// (Pokémon of the move's type don't).
nonisolated struct SideResidual: Sendable, Equatable {
    let move: BattleMove
    var turns: Int
}

/// What Max Moves leave on the field. Weather and terrain last five turns.
nonisolated struct BattleField: Sendable, Equatable {
    static let weatherTurns = 5
    static let terrainTurns = 5
    static let residualTurns = 4
    static let veilTurns = 5

    var weather: BattleWeather?
    var weatherTurns = 0
    var terrain: BattleTerrain?
    var terrainTurns = 0
    /// Keyed by the side that takes the damage.
    var residual: [BattleSide: SideResidual] = [:]
    /// Aurora Veil (G-Max Resonance), keyed by the side it protects.
    var veil: [BattleSide: Int] = [:]
}

// MARK: - Max Moves

/// What a Max Move does besides its damage (all of them, every time).
nonisolated enum MaxEffect: Sendable, Equatable {
    /// Max Strike, Max Wyrmwind…: lowers the target's stat.
    case foeStat(BattleStat, Int)
    /// Max Knuckle, Max Airstream…: raises the user's.
    case userStat(BattleStat, Int)
    case weather(BattleWeather)
    case terrain(BattleTerrain)
    /// G-Max Wildfire, Vine Lash, Cannonade, Volcalith: four turns of damage to the
    /// foe's side (not to Pokémon of the move's type).
    case residual
    /// One of these, at random (G-Max Befuddle, Stun Shock…).
    case status([MajorStatus])
    case confuse
    /// G-Max Terror: the target can't switch out.
    case trap
    /// G-Max Sandblast, Centiferno: binds the target for 4–5 turns.
    case bind
    /// G-Max Chi Strike: the user's critical-hit ratio rises.
    case critUp
    /// G-Max Snooze: the target may grow drowsy and fall asleep next turn.
    case drowsy
    /// G-Max Finale: heals the user by 1/6 of its HP.
    case heal
    /// G-Max Sweetness: cures the user's status condition.
    case cure
    /// G-Max Resonance: Aurora Veil for the user's side.
    case veil
    /// G-Max Wind Rage: the foe's veil and the terrain are gone.
    case clearField
    /// The ones whose effect has nothing to work on here (no held items, hazards…).
    case none
}

/// A Pokémon's Gigantamax form in battle: its sprite and its G-Max Move.
nonisolated struct GigantamaxForm: Sendable, Equatable {
    /// "gmax-wildfire".
    let move: String
    /// The G-Max Move's type: moves of this type become it.
    let type: String
    /// G-Max Drum Solo, Fireball, Hydrosnipe: always 160.
    let power: Int?
    /// PokéAPI pokemon id of the form (10196 for Charizard).
    let pokemonID: Int
    let spritePath: String?
}

nonisolated enum DynamaxRules {
    /// The turn it Dynamaxes counts.
    static let turns = 3
    /// HP doubles (Dynamax Level 10).
    static let hpMultiplier = 2

    /// Zacian, Zamazenta and Eternatus can't Dynamax (forms included).
    static let cannotDynamax: Set<Int> = [888, 889, 890, 10188, 10189, 10190]

    // MARK: Max Moves

    /// Each type's Max Move and what it does.
    static let maxMoves: [String: (id: String, effect: MaxEffect)] = [
        "normal": ("max-strike", .foeStat(.speed, 1)),
        "fighting": ("max-knuckle", .userStat(.attack, 1)),
        "flying": ("max-airstream", .userStat(.speed, 1)),
        "poison": ("max-ooze", .userStat(.spAttack, 1)),
        "ground": ("max-quake", .userStat(.spDefense, 1)),
        "rock": ("max-rockfall", .weather(.sand)),
        "bug": ("max-flutterby", .foeStat(.spAttack, 1)),
        "ghost": ("max-phantasm", .foeStat(.defense, 1)),
        "steel": ("max-steelspike", .userStat(.defense, 1)),
        "fire": ("max-flare", .weather(.sun)),
        "water": ("max-geyser", .weather(.rain)),
        "grass": ("max-overgrowth", .terrain(.grassy)),
        "electric": ("max-lightning", .terrain(.electric)),
        "psychic": ("max-mindstorm", .terrain(.psychic)),
        "ice": ("max-hailstorm", .weather(.hail)),
        "dragon": ("max-wyrmwind", .foeStat(.attack, 1)),
        "dark": ("max-darkness", .foeStat(.spDefense, 1)),
        "fairy": ("max-starfall", .terrain(.misty)),
    ]

    /// A Max Move's power from its base move's (Sword & Shield's tables; Fighting
    /// and Poison Max Moves hit softer because they raise stats).
    static func maxPower(base: Int, type: String) -> Int {
        let tiers: [(limit: Int, normal: Int, soft: Int)] = [
            (40, 90, 70), (50, 100, 75), (60, 110, 80), (70, 120, 85), (100, 130, 90), (140, 140, 95),
        ]
        let soft = type == "fighting" || type == "poison"
        for tier in tiers where base <= tier.limit { return soft ? tier.soft : tier.normal }
        return soft ? 100 : 150
    }

    /// The power its move counts as: multi-hit moves count all their hits, fixed
    /// damage (Seismic Toss, Super Fang) counts as 70.
    static func basePower(of move: BattleMove) -> Int {
        let rules = move.rules
        if rules.fixedDamage { return 70 }
        if rules.hits.upperBound > 1 {
            return move.power * (rules.hits.lowerBound == rules.hits.upperBound ? rules.hits.lowerBound : 3)
        }
        return move.power
    }

    /// What `move` becomes while its user is Dynamaxed (nil for status moves, which
    /// would be Max Guard: a Dynamaxed Pokémon here only attacks).
    static func maxMove(for move: BattleMove, gigantamax: GigantamaxForm?) -> BattleMove? {
        guard !move.isStatus, move.id != BattleMove.struggle.id else { return nil }
        let type = move.type.lowercased()
        let power = maxPower(base: basePower(of: move), type: type)
        if let g = gigantamax, g.type == type {
            return BattleMove(id: g.move, type: type, power: g.power ?? power, physical: move.physical)
        }
        guard let max = maxMoves[type] else { return nil }
        return BattleMove(id: max.id, type: type, power: power, physical: move.physical)
    }

    /// Rules for Max, G-Max and Z-Moves (MoveRules asks here for ids it doesn't know).
    static func rules(for id: String) -> MoveData? {
        if let effect = maxEffects[id] {
            var data = MoveData().acc(nil)
            data.maxEffect = effect
            return data
        }
        return ZMoveRules.rules(for: id)
    }

    private static let maxEffects: [String: MaxEffect] = {
        var out: [String: MaxEffect] = [:]
        for (_, max) in maxMoves { out[max.id] = max.effect }
        for (_, g) in gigantamax { out[g.move] = g.effect }
        return out
    }()

    // MARK: Gigantamax

    nonisolated struct GmaxEntry: Sendable, Equatable {
        /// PokéAPI pokemon id of the Gigantamax form.
        let formID: Int
        let move: String
        let type: String
        let effect: MaxEffect
        var power: Int? = nil
    }

    /// Every Pokémon with a Gigantamax form, by its PokéAPI pokemon id (Toxtricity's
    /// and Urshifu's two forms each have their own).
    static let gigantamax: [Int: GmaxEntry] = [
        3: GmaxEntry(formID: 10195, move: "gmax-vine-lash", type: "grass", effect: .residual),
        6: GmaxEntry(formID: 10196, move: "gmax-wildfire", type: "fire", effect: .residual),
        9: GmaxEntry(formID: 10197, move: "gmax-cannonade", type: "water", effect: .residual),
        12: GmaxEntry(formID: 10198, move: "gmax-befuddle", type: "bug", effect: .status([.poison, .paralysis, .sleep])),
        25: GmaxEntry(formID: 10199, move: "gmax-volt-crash", type: "electric", effect: .status([.paralysis])),
        52: GmaxEntry(formID: 10200, move: "gmax-gold-rush", type: "normal", effect: .confuse),
        68: GmaxEntry(formID: 10201, move: "gmax-chi-strike", type: "fighting", effect: .critUp),
        94: GmaxEntry(formID: 10202, move: "gmax-terror", type: "ghost", effect: .trap),
        99: GmaxEntry(formID: 10203, move: "gmax-foam-burst", type: "water", effect: .foeStat(.speed, 2)),
        131: GmaxEntry(formID: 10204, move: "gmax-resonance", type: "ice", effect: .veil),
        133: GmaxEntry(formID: 10205, move: "gmax-cuddle", type: "normal", effect: .none),
        143: GmaxEntry(formID: 10206, move: "gmax-replenish", type: "normal", effect: .none),
        569: GmaxEntry(formID: 10207, move: "gmax-malodor", type: "poison", effect: .status([.poison])),
        809: GmaxEntry(formID: 10208, move: "gmax-meltdown", type: "steel", effect: .none),
        812: GmaxEntry(formID: 10209, move: "gmax-drum-solo", type: "grass", effect: .none, power: 160),
        815: GmaxEntry(formID: 10210, move: "gmax-fireball", type: "fire", effect: .none, power: 160),
        818: GmaxEntry(formID: 10211, move: "gmax-hydrosnipe", type: "water", effect: .none, power: 160),
        823: GmaxEntry(formID: 10212, move: "gmax-wind-rage", type: "flying", effect: .clearField),
        826: GmaxEntry(formID: 10213, move: "gmax-gravitas", type: "psychic", effect: .none),
        834: GmaxEntry(formID: 10214, move: "gmax-stonesurge", type: "water", effect: .none),
        839: GmaxEntry(formID: 10215, move: "gmax-volcalith", type: "rock", effect: .residual),
        841: GmaxEntry(formID: 10216, move: "gmax-tartness", type: "grass", effect: .foeStat(.evasion, 1)),
        842: GmaxEntry(formID: 10217, move: "gmax-sweetness", type: "grass", effect: .cure),
        844: GmaxEntry(formID: 10218, move: "gmax-sandblast", type: "ground", effect: .bind),
        849: GmaxEntry(formID: 10219, move: "gmax-stun-shock", type: "electric", effect: .status([.poison, .paralysis])),
        10184: GmaxEntry(formID: 10228, move: "gmax-stun-shock", type: "electric", effect: .status([.poison, .paralysis])),
        851: GmaxEntry(formID: 10220, move: "gmax-centiferno", type: "fire", effect: .bind),
        858: GmaxEntry(formID: 10221, move: "gmax-smite", type: "fairy", effect: .confuse),
        861: GmaxEntry(formID: 10222, move: "gmax-snooze", type: "dark", effect: .drowsy),
        869: GmaxEntry(formID: 10223, move: "gmax-finale", type: "fairy", effect: .heal),
        879: GmaxEntry(formID: 10224, move: "gmax-steelsurge", type: "steel", effect: .none),
        884: GmaxEntry(formID: 10225, move: "gmax-depletion", type: "dragon", effect: .none),
        892: GmaxEntry(formID: 10226, move: "gmax-one-blow", type: "dark", effect: .none),
        10191: GmaxEntry(formID: 10227, move: "gmax-rapid-flow", type: "water", effect: .none),
    ]

    /// PokéAPI's sprite of a Gigantamax form (front; the back one comes by id).
    static func spriteURL(formID: Int, shiny: Bool) -> String {
        "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/\(shiny ? "shiny/" : "")\(formID).png"
    }

    // MARK: Who uses what

    /// The Champion of Galar: against him everything is allowed, on both sides.
    static let leon = "galar-champion-leon"

    /// A trainer's own special mechanic: Galar's trainers Dynamax, everyone else
    /// Mega Evolves (when they bring a Mega form: Diantha, the Tower Tycoon…).
    static func opponentMechanics(region: GymRegion?) -> Set<BattleMechanic> {
        region == .galar ? [.dynamax] : [.mega]
    }

    /// A trainer battle's rule: the one you picked, against the trainer's own; against
    /// Leon, everything for both sides.
    static func mechanics(yours: BattleMechanic, trainerRegion: GymRegion?, leon: Bool) -> [BattleSide: Set<BattleMechanic>] {
        if leon { return [.player: Set(BattleMechanic.allCases), .opponent: Set(BattleMechanic.allCases)] }
        return [.player: [yours], .opponent: opponentMechanics(region: trainerRegion)]
    }

    /// A League trainer's own special move (Gym Leaders, the Elite Four, Champions),
    /// true to who they are: Galar's Dynamax (Gigantamax when their ace can); elsewhere
    /// a Pokémon of their type that can Mega Evolve does (the last one: `megaIndex` in
    /// their team) — Sabrina's Alakazam, Diantha's Gardevoir; with none, their ace
    /// unleashes a Z-Move (Brock's Continental Crush).
    static func signature(region: GymRegion, type: String?, team: [Int]) -> (mechanic: BattleMechanic, megaIndex: Int?) {
        if region == .galar { return (.dynamax, nil) }
        let ofTheirType = team.lastIndex { MegaRules.canMega($0, ofType: type) }
        if let i = ofTheirType { return (.mega, i) }
        return (.zMove, nil)
    }

    /// The special move in your FIRST battle against a League trainer, as in their own
    /// game: Galar's Dynamax and Diantha's Mega Gardevoir (X & Y); nobody else has one.
    /// Their League team (rematches, the League Network) uses `signature`.
    static func storySignature(region: GymRegion, trainer: String, team: [Int]) -> (mechanic: BattleMechanic?, megaIndex: Int?) {
        if region == .galar { return (.dynamax, nil) }
        if let species = storyMegas[trainer], let i = team.lastIndex(of: species) { return (.mega, i) }
        return (nil, nil)
    }

    /// Who Mega Evolves the first time you meet them, as they did in their game.
    static let storyMegas = ["Diantha": 282]

    /// The region a League NPC comes from ("galar-gym-raihan" → Galar).
    static func region(ofNPC id: String?) -> GymRegion? {
        id.flatMap { $0.split(separator: "-").first }.flatMap { GymRegion(rawValue: String($0)) }
    }

    /// What a trainer says before their ace Dynamaxes (nil: nothing special).
    static func callout(trainer: String, pokemon: String, gigantamax: Bool) -> String? {
        let grow = gigantamax ? "Gigantamax" : "Dynamax"
        return switch trainer {
        case "Leon": "Leon: Now for the main event! \(pokemon), it's time to \(grow)!"
        case "Raihan": "Raihan: Weather's turning, mate. \(pokemon), let's go big!"
        default: nil
        }
    }

    // MARK: Look

    /// How tall a giant stands in the arena (points): well above anything that
    /// isn't Dynamaxed, taller for the tallest Gigantamax forms (Centiskorch 75 m,
    /// Duraludon 43 m) than for the smallest (Corviknight 14 m). `meters`: its
    /// Gigantamax height, nil for a plain Dynamax.
    static func giantHeight(budget: CGFloat, meters: Double?) -> CGFloat {
        let t = meters.map { min(1, max(0, ($0 - 14) / 31)) } ?? 0.35
        return (budget * (1.45 + 0.4 * CGFloat(t))).rounded()
    }
}

// MARK: - Z-Moves

nonisolated enum ZMoveRules {
    /// Each type's Z-Move.
    static let zMoves: [String: String] = [
        "normal": "breakneck-blitz", "fighting": "all-out-pummeling", "flying": "supersonic-skystrike",
        "poison": "acid-downpour", "ground": "tectonic-rage", "rock": "continental-crush",
        "bug": "savage-spin-out", "ghost": "never-ending-nightmare", "steel": "corkscrew-crash",
        "fire": "inferno-overdrive", "water": "hydro-vortex", "grass": "bloom-doom",
        "electric": "gigavolt-havoc", "psychic": "shattered-psyche", "ice": "subzero-slammer",
        "dragon": "devastating-drake", "dark": "black-hole-eclipse", "fairy": "twinkle-tackle",
    ]

    /// A Pokémon's own Z-Move (Sun & Moon, Ultra Sun & Ultra Moon), like a Gigantamax
    /// form's G-Max Move: its moves of this type become it. The games ask for one
    /// move in particular (Volt Tackle for Catastropika); here any of the type will do.
    nonisolated struct Exclusive: Sendable, Equatable {
        let move: String
        let type: String
        /// Fixed, whatever the move it comes from (nil: Guardian of Alola, which
        /// takes three quarters of the target's HP).
        let power: Int?
        let physical: Bool
    }

    private static func ex(_ move: String, _ type: String, _ power: Int?, physical: Bool) -> Exclusive {
        Exclusive(move: move, type: type, power: power, physical: physical)
    }

    /// By PokéAPI pokemon id (a form's own: Alolan Raichu, Lycanroc's three forms,
    /// Necrozma's fusions).
    static let exclusives: [Int: Exclusive] = {
        var out: [Int: Exclusive] = [
            25: ex("catastropika", "electric", 210, physical: true),
            10100: ex("stoked-sparksurfer", "electric", 175, physical: false),
            143: ex("pulverizing-pancake", "normal", 210, physical: true),
            151: ex("genesis-supernova", "psychic", 185, physical: false),
            724: ex("sinister-arrow-raid", "ghost", 180, physical: true),
            727: ex("malicious-moonsault", "dark", 180, physical: true),
            730: ex("oceanic-operetta", "water", 195, physical: false),
            784: ex("clangorous-soulblaze", "dragon", 185, physical: false),
            802: ex("soul-stealing-7-star-strike", "ghost", 195, physical: true),
            791: ex("searing-sunraze-smash", "steel", 200, physical: true),
            10155: ex("searing-sunraze-smash", "steel", 200, physical: true),
            792: ex("menacing-moonraze-maelstrom", "ghost", 200, physical: false),
            10156: ex("menacing-moonraze-maelstrom", "ghost", 200, physical: false),
            10157: ex("light-that-burns-the-sky", "psychic", 200, physical: false),
        ]
        // Pikachu in a cap (Ash's).
        for id in [10094, 10095, 10096, 10097, 10098, 10099, 10148, 10160] {
            out[id] = ex("10000000-volt-thunderbolt", "electric", 195, physical: false)
        }
        for id in [745, 10126, 10152] { out[id] = ex("splintered-stormshards", "rock", 190, physical: true) }
        for id in [778, 10143] { out[id] = ex("lets-snuggle-forever", "fairy", 190, physical: true) }
        for id in 785...788 { out[id] = ex("guardian-of-alola", "fairy", nil, physical: false) }
        return out
    }()

    static let names: [String: String] = [
        "breakneck-blitz": "Breakneck Blitz", "all-out-pummeling": "All-Out Pummeling",
        "supersonic-skystrike": "Supersonic Skystrike", "acid-downpour": "Acid Downpour",
        "tectonic-rage": "Tectonic Rage", "continental-crush": "Continental Crush",
        "savage-spin-out": "Savage Spin-Out", "never-ending-nightmare": "Never-Ending Nightmare",
        "corkscrew-crash": "Corkscrew Crash", "inferno-overdrive": "Inferno Overdrive",
        "hydro-vortex": "Hydro Vortex", "bloom-doom": "Bloom Doom", "gigavolt-havoc": "Gigavolt Havoc",
        "shattered-psyche": "Shattered Psyche", "subzero-slammer": "Subzero Slammer",
        "devastating-drake": "Devastating Drake", "black-hole-eclipse": "Black Hole Eclipse",
        "twinkle-tackle": "Twinkle Tackle",
        // Exclusive Z-Moves.
        "catastropika": "Catastropika", "10000000-volt-thunderbolt": "10,000,000 Volt Thunderbolt",
        "stoked-sparksurfer": "Stoked Sparksurfer", "pulverizing-pancake": "Pulverizing Pancake",
        "genesis-supernova": "Genesis Supernova", "sinister-arrow-raid": "Sinister Arrow Raid",
        "malicious-moonsault": "Malicious Moonsault", "oceanic-operetta": "Oceanic Operetta",
        "splintered-stormshards": "Splintered Stormshards", "lets-snuggle-forever": "Let's Snuggle Forever",
        "clangorous-soulblaze": "Clangorous Soulblaze", "guardian-of-alola": "Guardian of Alola",
        "soul-stealing-7-star-strike": "Soul-Stealing 7-Star Strike", "searing-sunraze-smash": "Searing Sunraze Smash",
        "menacing-moonraze-maelstrom": "Menacing Moonraze Maelstrom", "light-that-burns-the-sky": "Light That Burns the Sky",
    ]

    static func isZMove(_ id: String) -> Bool { names[id] != nil }

    /// Sun & Moon's Z-Move power from the base move's.
    static func zPower(base: Int) -> Int {
        let tiers: [(limit: Int, power: Int)] = [
            (55, 100), (65, 120), (75, 140), (85, 160), (95, 175), (100, 180), (110, 185), (125, 190), (130, 195),
        ]
        return tiers.first { base <= $0.limit }?.power ?? 200
    }

    /// What `move` becomes as a Z-Move (nil for status moves and Struggle): its
    /// type's, or the Pokémon's own (`pokemonID`) when the type matches.
    static func zMove(for move: BattleMove, pokemonID: Int? = nil) -> BattleMove? {
        guard !move.isStatus, move.id != BattleMove.struggle.id else { return nil }
        let type = move.type.lowercased()
        if let own = pokemonID.flatMap({ exclusives[$0] }), own.type == type {
            return BattleMove(id: own.move, type: type, power: own.power ?? 1, physical: own.physical)
        }
        guard let id = zMoves[type] else { return nil }
        return BattleMove(id: id, type: type, power: zPower(base: DynamaxRules.basePower(of: move)), physical: move.physical)
    }

    /// How a Z-Move works: it never misses; some exclusive ones do more.
    static func rules(for id: String) -> MoveData? {
        guard isZMove(id) else { return nil }
        var data = MoveData().acc(nil)
        switch id {
        case "stoked-sparksurfer": data = data.par(100)
        case "genesis-supernova": data.maxEffect = .terrain(.psychic)
        case "splintered-stormshards": data.maxEffect = .clearField
        case "guardian-of-alola": data.special = .threeQuartersHP
        case "10000000-volt-thunderbolt": data.critStage = 2
        case "clangorous-soulblaze":
            data.selfChanges = [.attack, .defense, .spAttack, .spDefense, .speed].map { StatChange(stat: $0, stages: 1) }
        default: break
        }
        return data
    }
}
