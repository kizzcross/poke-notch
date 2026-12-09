//
//  MoveCatalog.swift
//  PokeNotch
//
//  Real damaging moves (type, base power, physical/special) used in battles and
//  raids. A Pokémon's moveset comes from its actual level-up learnset (PokéAPI,
//  newest game), intersected with this table: its four strongest moves learned by
//  its level, at most two per type. Without learnset data we fall back to type-matched
//  moves from this table, tiered by level. Pure; unit tested.
//

import Foundation

nonisolated struct BattleMove: Codable, Sendable, Equatable, Hashable {
    let id: String          // PokéAPI slug, e.g. "thunder-punch"
    let type: String
    let power: Int
    let physical: Bool

    /// "thunder-punch" → "Thunder Punch".
    var displayName: String {
        if let name = MoveCatalog.names[id] ?? ZMoveRules.names[id] { return name }
        let words = id.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }
        // "gmax-wildfire" → "G-Max Wildfire".
        if words.first == "Gmax" { return (["G-Max"] + words.dropFirst()).joined(separator: " ") }
        return words.joined(separator: " ")
    }

    /// Swords Dance & co.: no power, it only raises the user's stats.
    var isStatus: Bool { power == 0 }
}

/// A level-up move entry from a Pokémon's learnset.
nonisolated struct LearnEntry: Codable, Sendable, Equatable {
    let move: String
    let level: Int
}

nonisolated enum MoveCatalog {
    // (slug, power, physical) grouped by type.
    private static let raw: [String: [(String, Int, Bool)]] = [
        "normal": [("tackle", 40, true), ("scratch", 40, true), ("pound", 40, true), ("quick-attack", 40, true),
                   ("rapid-spin", 50, true), ("cut", 50, true), ("swift", 60, false), ("round", 60, false),
                   ("stomp", 65, true), ("headbutt", 70, true), ("facade", 70, true), ("crush-claw", 75, true),
                   ("slam", 80, true), ("hyper-fang", 80, true), ("strength", 80, true), ("mega-punch", 80, true),
                   ("extreme-speed", 80, true), ("body-slam", 85, true), ("hyper-voice", 90, false),
                   ("take-down", 90, true), ("double-edge", 120, true), ("mega-kick", 120, true),
                   ("boomburst", 140, false), ("hyper-beam", 150, false), ("giga-impact", 150, true),
                   ("fake-out", 40, true), ("double-hit", 35, true), ("tri-attack", 80, false),
                   ("super-fang", 1, true), ("thrash", 120, true)],
        "fire": [("ember", 40, false), ("fire-spin", 35, false), ("flame-charge", 50, true),
                 ("flame-wheel", 60, true), ("incinerate", 60, false), ("fire-fang", 65, true),
                 ("fire-punch", 75, true), ("mystical-fire", 75, false), ("lava-plume", 80, false),
                 ("fiery-dance", 80, false), ("blaze-kick", 85, true), ("flamethrower", 90, false),
                 ("heat-wave", 95, false), ("inferno", 100, false), ("fire-blast", 110, false),
                 ("flare-blitz", 120, true), ("overheat", 130, false), ("torch-song", 80, false),
                 ("bitter-blade", 90, true), ("pyro-ball", 120, true), ("armor-cannon", 120, false)],
        "water": [("water-gun", 40, false), ("bubble", 40, false), ("aqua-jet", 40, true), ("water-pulse", 60, false),
                  ("bubble-beam", 65, false), ("brine", 65, false), ("aqua-cutter", 70, true),
                  ("razor-shell", 75, true), ("waterfall", 80, true), ("scald", 80, false), ("liquidation", 85, true),
                  ("surf", 90, false), ("aqua-tail", 90, true), ("muddy-water", 90, false), ("crabhammer", 100, true),
                  ("hydro-pump", 110, false), ("hydro-cannon", 150, false), ("flip-turn", 60, true),
                  ("snipe-shot", 80, false), ("wave-crash", 120, true), ("water-spout", 150, false)],
        "electric": [("nuzzle", 20, true), ("thunder-shock", 40, false), ("charge-beam", 50, false),
                     ("shock-wave", 60, false), ("spark", 65, true), ("thunder-fang", 65, true),
                     ("parabolic-charge", 65, false), ("volt-switch", 70, false), ("thunder-punch", 75, true),
                     ("discharge", 80, false), ("thunderbolt", 90, false), ("wild-charge", 90, true),
                     ("thunder", 110, false), ("volt-tackle", 120, true), ("zap-cannon", 120, false),
                     ("electroweb", 55, false), ("zing-zap", 80, true)],
        "grass": [("absorb", 20, false), ("bullet-seed", 25, true), ("mega-drain", 40, false), ("leafage", 40, true),
                  ("vine-whip", 45, true), ("razor-leaf", 55, true), ("magical-leaf", 60, false),
                  ("leaf-tornado", 65, false), ("trop-kick", 70, true), ("giga-drain", 75, false),
                  ("horn-leech", 75, true), ("seed-bomb", 80, true), ("leaf-blade", 90, true),
                  ("energy-ball", 90, false), ("petal-blizzard", 90, true), ("solar-beam", 120, false),
                  ("petal-dance", 120, false), ("power-whip", 120, true), ("wood-hammer", 120, true),
                  ("solar-blade", 125, true), ("leaf-storm", 130, false), ("flower-trick", 70, true),
                  ("drum-beating", 80, true)],
        "ice": [("icicle-spear", 25, true), ("powder-snow", 40, false), ("ice-shard", 40, true),
                ("icy-wind", 55, false), ("avalanche", 60, true), ("frost-breath", 60, false),
                ("aurora-beam", 65, false), ("ice-fang", 65, true), ("freeze-dry", 70, false),
                ("ice-punch", 75, true), ("ice-spinner", 80, true), ("icicle-crash", 85, true),
                ("ice-beam", 90, false), ("blizzard", 110, false), ("ice-hammer", 100, true),
                ("mountain-gale", 100, true)],
        "fighting": [("rock-smash", 40, true), ("mach-punch", 40, true), ("vacuum-wave", 40, false),
                     ("power-up-punch", 40, true), ("karate-chop", 50, true), ("force-palm", 60, true),
                     ("revenge", 60, true), ("low-sweep", 65, true), ("brick-break", 75, true),
                     ("drain-punch", 75, true), ("aura-sphere", 80, false), ("submission", 80, true),
                     ("sky-uppercut", 85, true), ("cross-chop", 100, true), ("dynamic-punch", 100, true),
                     ("hammer-arm", 100, true), ("jump-kick", 100, true), ("close-combat", 120, true),
                     ("superpower", 120, true), ("focus-blast", 120, false), ("high-jump-kick", 130, true),
                     ("double-kick", 30, true), ("seismic-toss", 1, true), ("triple-arrows", 90, true),
                     ("axe-kick", 120, true)],
        "poison": [("smog", 30, false), ("acid", 40, false), ("poison-fang", 50, true), ("poison-tail", 50, true),
                   ("clear-smog", 50, false), ("sludge", 65, false), ("venoshock", 65, false),
                   ("cross-poison", 70, true), ("poison-jab", 80, true), ("sludge-bomb", 90, false),
                   ("sludge-wave", 95, false), ("gunk-shot", 120, true), ("poison-sting", 15, true),
                   ("barb-barrage", 60, true), ("dire-claw", 80, true)],
        "ground": [("mud-slap", 20, false), ("sand-tomb", 35, true), ("bonemerang", 50, true),
                   ("mud-shot", 55, false), ("bulldoze", 60, true), ("bone-club", 65, true), ("mud-bomb", 65, false),
                   ("scorching-sands", 70, false), ("stomping-tantrum", 75, true), ("dig", 80, true),
                   ("drill-run", 80, true), ("earth-power", 90, false), ("high-horsepower", 95, true),
                   ("earthquake", 100, true), ("headlong-rush", 120, true), ("bone-rush", 25, true)],
        "flying": [("peck", 35, true), ("gust", 40, false), ("dual-wingbeat", 40, true), ("acrobatics", 55, true),
                   ("wing-attack", 60, true), ("aerial-ace", 60, true), ("air-cutter", 60, false),
                   ("pluck", 60, true), ("air-slash", 75, false), ("drill-peck", 80, true),
                   ("oblivion-wing", 80, false), ("bounce", 85, true), ("fly", 90, true), ("aeroblast", 100, false),
                   ("hurricane", 110, false), ("brave-bird", 120, true), ("dragon-ascent", 120, true),
                   ("sky-attack", 140, true)],
        "psychic": [("confusion", 50, false), ("psybeam", 65, false), ("psycho-cut", 70, true),
                    ("psyshock", 80, false), ("zen-headbutt", 80, true), ("expanding-force", 80, false),
                    ("psychic-fangs", 85, true), ("psychic", 90, false), ("extrasensory", 90, false),
                    ("psystrike", 100, false), ("psyshield-bash", 70, true), ("dream-eater", 100, false)],
        "bug": [("pin-missile", 25, true), ("twineedle", 25, true), ("fury-cutter", 40, true), ("pounce", 50, true),
                ("struggle-bug", 50, false), ("bug-bite", 60, true), ("silver-wind", 60, false), ("u-turn", 70, true),
                ("signal-beam", 75, false), ("x-scissor", 80, true), ("leech-life", 80, true), ("lunge", 80, true),
                ("bug-buzz", 90, false), ("attack-order", 90, true), ("first-impression", 90, true),
                ("megahorn", 120, true), ("infestation", 20, false)],
        "rock": [("rock-blast", 25, true), ("rollout", 30, true), ("accelerock", 40, true), ("rock-throw", 50, true),
                 ("smack-down", 50, true), ("rock-tomb", 60, true), ("ancient-power", 60, false),
                 ("stone-axe", 65, true), ("rock-slide", 75, true), ("power-gem", 80, false),
                 ("stone-edge", 100, true), ("meteor-beam", 120, false), ("head-smash", 150, true),
                 ("rock-wrecker", 150, true)],
        "ghost": [("lick", 30, true), ("astonish", 30, true), ("shadow-sneak", 40, true), ("shadow-punch", 60, true),
                  ("ominous-wind", 60, false), ("infernal-parade", 60, false), ("hex", 65, false),
                  ("shadow-claw", 70, true), ("bitter-malice", 75, false), ("shadow-ball", 80, false),
                  ("spirit-shackle", 80, true), ("shadow-bone", 85, true), ("phantom-force", 90, true),
                  ("shadow-force", 120, true), ("night-shade", 1, false)],
        "dragon": [("twister", 40, false), ("dual-chop", 40, true), ("scale-shot", 25, true),
                   ("dragon-darts", 50, true), ("dragon-breath", 60, false), ("dragon-tail", 60, true),
                   ("breaking-swipe", 60, true), ("dragon-claw", 80, true), ("dragon-pulse", 85, false),
                   ("dragon-rush", 100, true), ("core-enforcer", 100, false), ("spacial-rend", 100, false),
                   ("clanging-scales", 110, false), ("outrage", 120, true), ("draco-meteor", 130, false),
                   ("roar-of-time", 150, false), ("dragon-energy", 150, false), ("dragon-hammer", 90, true)],
        "dark": [("pursuit", 40, true), ("payback", 50, true), ("snarl", 55, false), ("bite", 60, true),
                 ("feint-attack", 60, true), ("assurance", 60, true), ("thief", 60, true), ("brutal-swing", 60, true),
                 ("knock-off", 65, true), ("night-slash", 70, true), ("sucker-punch", 70, true),
                 ("lash-out", 75, true), ("crunch", 80, true), ("dark-pulse", 80, false), ("throat-chop", 80, true),
                 ("jaw-lock", 80, true), ("darkest-lariat", 85, true), ("night-daze", 85, false),
                 ("fiery-wrath", 90, false), ("foul-play", 95, true), ("false-surrender", 80, true),
                 ("kowtow-cleave", 85, true)],
        "steel": [("bullet-punch", 40, true), ("metal-claw", 50, true), ("magnet-bomb", 60, true),
                  ("mirror-shot", 65, false), ("steel-wing", 70, true), ("smart-strike", 70, true),
                  ("iron-head", 80, true), ("flash-cannon", 80, false), ("anchor-shot", 80, true),
                  ("meteor-mash", 90, true), ("iron-tail", 100, true), ("sunsteel-strike", 100, true),
                  ("steel-beam", 140, false), ("spin-out", 100, true), ("make-it-rain", 120, false)],
        "fairy": [("fairy-wind", 40, false), ("disarming-voice", 40, false), ("draining-kiss", 50, false),
                  ("spirit-break", 75, true), ("dazzling-gleam", 80, false), ("play-rough", 90, true),
                  ("strange-steam", 90, false), ("moonblast", 95, false), ("fleur-cannon", 130, false)],
    ]

    /// Moves only certain Pokémon learn (a fusion's, a form's). Kept apart so a Pokémon
    /// whose learnset couldn't be read never gets them from `fallback`.
    /// Legendary and Mythical Pokémon's own moves are here too (see SignatureMoves).
    /// Nature's Madness and Ruination take half the target's HP: their power (1) is
    /// only a placeholder.
    private static let signature: [String: [(String, Int, Bool)]] = [
        "normal": [("judgment", 100, false), ("multi-attack", 120, true), ("techno-blast", 120, false),
                   ("revelation-dance", 90, false), ("crush-grip", 120, true), ("tera-starstorm", 120, false)],
        "fire": [("fusion-flare", 100, false), ("sacred-fire", 100, true), ("blue-flare", 130, false),
                 ("magma-storm", 100, false), ("v-create", 180, true)],
        "water": [("origin-pulse", 110, false), ("steam-eruption", 110, false), ("surging-strikes", 25, true)],
        "electric": [("fusion-bolt", 100, true), ("wildbolt-storm", 100, false), ("bolt-strike", 130, true),
                     ("plasma-fists", 100, true), ("thunder-cage", 80, false), ("electro-drift", 100, false)],
        "grass": [("seed-flare", 120, false), ("ivy-cudgel", 100, true)],
        "ice": [("freeze-shock", 140, true), ("ice-burn", 140, false), ("glaciate", 65, false),
                ("glacial-lance", 120, true)],
        "fighting": [("sacred-sword", 90, true), ("secret-sword", 85, false), ("collision-course", 100, true),
                     ("thunderous-kick", 90, true)],
        "poison": [("malignant-chain", 100, false)],
        "ground": [("thousand-arrows", 90, true), ("thousand-waves", 90, true), ("lands-wrath", 90, true),
                   ("sandsear-storm", 100, false), ("precipice-blades", 120, true)],
        "flying": [("bleakwind-storm", 100, false)],
        "psychic": [("photon-geyser", 100, false), ("prismatic-laser", 160, false), ("psycho-boost", 140, false),
                    ("hyperspace-hole", 80, false), ("mist-ball", 95, false), ("luster-purge", 95, false),
                    ("freezing-glare", 90, false)],
        "rock": [("diamond-storm", 100, true)],
        "ghost": [("moongeist-beam", 100, false), ("astral-barrage", 120, false), ("spectral-thief", 90, true)],
        "dragon": [("dynamax-cannon", 100, false)],
        "dark": [("hyperspace-fury", 100, true), ("wicked-blow", 75, true), ("ruination", 1, false)],
        "steel": [("behemoth-blade", 100, true), ("behemoth-bash", 100, true), ("double-iron-bash", 60, true)],
        "fairy": [("springtide-storm", 100, false), ("natures-madness", 1, false)],
    ]

    /// Moves that only raise the user's stats: just the famous ones. Your Pokémon use
    /// one when you pick it; trainers' Pokémon carry one when it suits their attacks
    /// (`setupMove`). The engine decides when it's worth a turn (BattleEngine).
    static let statusMoves: [(id: String, type: String)] = [
        ("swords-dance", "normal"), ("dragon-dance", "dragon"), ("nasty-plot", "dark"), ("calm-mind", "psychic"),
        ("bulk-up", "fighting"), ("quiver-dance", "bug"), ("shell-smash", "normal"), ("agility", "psychic"),
        ("geomancy", "fairy"),
    ]

    /// Status moves aimed at the foe: only Darkrai's Dark Void (sleep). Picked like
    /// the others; trainers' Pokémon that know it carry it.
    static let foeStatusMoves: [(id: String, type: String)] = [("dark-void", "dark")]

    /// Names the slug doesn't spell right.
    static let names: [String: String] = ["v-create": "V-create", "natures-madness": "Nature's Madness"]

    static let all: [String: BattleMove] = {
        var out: [String: BattleMove] = [:]
        for (type, moves) in Array(raw) + Array(signature) {
            for (id, power, physical) in moves {
                out[id] = BattleMove(id: id, type: type, power: power, physical: physical)
            }
        }
        for (id, type) in statusMoves + foeStatusMoves {
            out[id] = BattleMove(id: id, type: type, power: 0, physical: false)
        }
        return out
    }()

    /// Bumped whenever moves are added, so saved learnsets (which keep only moves
    /// listed here) are read again (GameStore.learnset).
    static let version = 4

    /// At most this many status moves among a Pokémon's four (it still has to attack).
    static let maxStatus = 2

    /// How strong a move counts when choosing the automatic four: its power, or a
    /// fair stand-in for the moves that take half the target's HP or the user's level.
    static func rankPower(_ move: BattleMove) -> Int {
        switch move.rules.special {
        case .halfHP: 90
        case .levelDamage: 65
        default: move.power
        }
    }

    static func move(_ id: String) -> BattleMove? { all[id] }

    /// Max moves of one type in a moveset (keeps some coverage).
    static let maxPerType = 2

    /// The four strongest known damaging moves the Pokémon has learned by `level`
    /// (at most two per type, for coverage). Falls back to type-matched moves when
    /// the learnset yields nothing.
    /// `adapt`: what a move is like for this Pokémon (see FormMoves).
    /// `setup`: a trainer's Pokémon also carries Dark Void if it knows it, and one
    /// status move it has learned that suits its attacks (`setupMove`), keeping two
    /// attacks at least; yours only use the ones you pick.
    static func moveset(learnset: [LearnEntry], level: Int, types: [String], setup: Bool = false,
                        adapt: (BattleMove) -> BattleMove = { $0 }) -> [BattleMove] {
        let learned = learnable(learnset: learnset, level: level).map(adapt)
        var picked: [BattleMove] = []
        var perType: [String: Int] = [:]
        // Dream Eater only when you pick it: on its own it rarely has a sleeping target.
        for move in learned where !move.isStatus && move.rules.special != .onlyAsleep
            && picked.count < 4 && perType[move.type, default: 0] < maxPerType {
            picked.append(move)
            perType[move.type, default: 0] += 1
        }
        if picked.isEmpty { return fallback(types: types, level: level) }
        if setup {
            let attacks = picked
            let extras = [learned.first { $0.rules.inflicts != nil }, setupMove(among: learned, attacks: attacks)].compactMap { $0 }
            for extra in extras where picked.filter({ !$0.isStatus }).count >= 2 {
                if picked.count == 4 {
                    guard picked.filter({ !$0.isStatus }).count > 2, let last = picked.lastIndex(where: { !$0.isStatus }) else { break }
                    picked.remove(at: last)
                }
                picked.append(extra)
            }
        }
        return picked
    }

    /// Every battle move the Pokémon has learned by `level`, strongest first
    /// (what you can pick from when choosing its four moves); status moves last.
    static func learnable(learnset: [LearnEntry], level: Int) -> [BattleMove] {
        var seen = Set<String>()
        return learnset
            .filter { $0.level <= max(1, level) }
            .compactMap { entry -> BattleMove? in
                guard let move = all[entry.move], seen.insert(move.id).inserted else { return nil }
                return move
            }
            .sorted { rankPower($0) != rankPower($1) ? rankPower($0) > rankPower($1) : $0.id < $1.id }
    }

    /// The status move a trainer's Pokémon brings along: the first of these it has
    /// learned that raises the stat its attacks use. Needs at least two attacks.
    static func setupMove(among learned: [BattleMove], attacks: [BattleMove]) -> BattleMove? {
        let damaging = attacks.filter { !$0.isStatus }
        guard damaging.count >= 2 else { return nil }
        let physical = damaging.filter(\.physical).count, special = damaging.count - physical
        let known = Set(learned.filter(\.isStatus).map(\.id))
        for id in setupPreference where known.contains(id) {
            let raised = Set(MoveRules.data(for: id).selfChanges.filter { $0.stages > 0 }.map(\.stat))
            let suits = (raised.contains(.attack) && physical > 0 && physical >= special)
                || (raised.contains(.spAttack) && special > 0 && special >= physical)
                || raised == [.speed]
            if suits { return learned.first { $0.id == id } }
        }
        return nil
    }

    /// Strongest first; Agility only when nothing else suits.
    private static let setupPreference = ["shell-smash", "quiver-dance", "dragon-dance", "geomancy", "swords-dance",
                                          "nasty-plot", "calm-mind", "bulk-up", "agility"]

    /// The moves you picked (those it still knows, at most four, in your order, at
    /// most `maxStatus` status moves); any slot left open is filled with the automatic
    /// pick. Nothing picked = automatic.
    /// `taught`: moves it knows besides its level-up ones (Gym Leaders' moves); they're
    /// only ever used when picked.
    static func moveset(learnset: [LearnEntry], level: Int, types: [String], chosen: [String],
                        taught: [BattleMove] = [], setup: Bool = false,
                        adapt: (BattleMove) -> BattleMove = { $0 }) -> [BattleMove] {
        let auto = moveset(learnset: learnset, level: level, types: types, setup: setup, adapt: adapt)
        let known = Dictionary((learnable(learnset: learnset, level: level).map(adapt) + taught).map { ($0.id, $0) },
                               uniquingKeysWith: { a, _ in a })
        var picked: [BattleMove] = []
        for id in chosen where picked.count < 4 {
            guard let move = known[id], !picked.contains(move) else { continue }
            if move.isStatus, picked.filter(\.isStatus).count >= maxStatus { continue }
            picked.append(move)
        }
        guard !picked.isEmpty else { return auto }
        for move in auto where picked.count < 4 && !picked.contains(move) && !move.isStatus { picked.append(move) }
        return picked
    }

    /// Type-matched moves tiered by level: weak moves early, stronger ones later.
    /// Only "plain" moves (no recharge, recoil, self-drops…) so a Pokémon without
    /// learnset data doesn't end up with nothing but Hyper Beam.
    static func fallback(types: [String], level: Int) -> [BattleMove] {
        let cap = level < 20 ? 60 : (level < 45 ? 90 : 150)
        func plain(_ type: String) -> [(String, Int, Bool)] {
            (raw[type] ?? []).filter { $0.1 <= cap && MoveRules.data(for: $0.0).isPlain }.sorted { $0.1 < $1.1 }
        }
        var moves: [BattleMove] = []
        for type in (types.isEmpty ? ["normal"] : types) {
            for entry in plain(type.lowercased()).suffix(2) {
                moves.append(BattleMove(id: entry.0, type: type.lowercased(), power: entry.1, physical: entry.2))
            }
        }
        if moves.count < 4, let normal = plain("normal").last, !moves.contains(where: { $0.id == normal.0 }) {
            moves.append(BattleMove(id: normal.0, type: "normal", power: normal.1, physical: normal.2))
        }
        return Array(moves.prefix(4))
    }

    /// Expected damage score of `move` from an attacker vs a defender (for choosing).
    static func score(_ move: BattleMove, attackerTypes: [String], attack: Int, spAttack: Int,
                      defenderTypes: [String], defense: Int, spDefense: Int) -> Double {
        let stab = attackerTypes.map { $0.lowercased() }.contains(move.type) ? 1.5 : 1
        let eff = TypeChart.effectiveness(attack: move.type, defender: defenderTypes)
        let ratio = move.physical ? Double(attack) / Double(max(1, defense))
                                  : Double(spAttack) / Double(max(1, spDefense))
        return Double(move.power) * stab * eff * ratio
    }

    /// Ranked choices (best first) for the given matchup.
    static func ranked(_ moves: [BattleMove], attackerTypes: [String], attack: Int, spAttack: Int,
                       defenderTypes: [String], defense: Int, spDefense: Int) -> [BattleMove] {
        moves.sorted {
            score($0, attackerTypes: attackerTypes, attack: attack, spAttack: spAttack,
                  defenderTypes: defenderTypes, defense: defense, spDefense: spDefense)
            > score($1, attackerTypes: attackerTypes, attack: attack, spAttack: spAttack,
                    defenderTypes: defenderTypes, defense: defense, spDefense: spDefense)
        }
    }
}
