//
//  MoveFX.swift
//  PokeNotch
//
//  Move animations: every Legendary and Mythical Pokémon's own move (one each, at
//  most) and the famous status moves (Swords Dance, Dragon Dance…) get their own.
//  Every other move keeps the type-colored hit burst.
//
//  A recipe is pure data: a few building blocks (light gathering, a beam, a volley,
//  pillars out of the ground, a vortex, slashes, rings, lightning, an aura…), each
//  with its time window, in the move's colors. MoveFXView draws them on one Canvas
//  that only runs while a move plays, so nothing costs anything between moves.
//

import Foundation

/// One move animation playing on the battle screen.
nonisolated struct MoveFXScene: Equatable, Sendable {
    let move: String
    /// The move's type as it was used (Multi-Attack follows Silvally's).
    let type: String
    let user: BattleSide
    let start: Date
    /// Reduce Motion: twice as fast, without particles or shaking.
    var reduced = false

    /// Seconds into the animation, on its own 1× clock.
    func time(at date: Date) -> Double { max(0, date.timeIntervalSince(start)) * (reduced ? 2 : 1) }

    var recipe: MoveFXRecipe? { MoveFXLibrary.recipe(for: move) }
}

/// Where a block plays: on the Pokémon using the move or on its target.
nonisolated enum FXAnchor: Sendable, Equatable { case user, target }

/// The little things that fly, circle and fall.
nonisolated enum FXShape: Sendable, Equatable {
    case pixel, orb, shard, flame, star, blade, leaf, arrow, wisp, lance, streak, flake
    /// A tumbling rock (Continental Crush).
    case boulder
}

/// How a volley travels: straight at the target, in an arc, down from the sky, or
/// winding.
nonisolated enum FXPath: Sendable, Equatable {
    case straight, arc, sky, spiral
    /// Appearing all round the target and crashing in (Psystrike).
    case converge
    /// Shot up from the ground round the user, out of sight (Thousand Arrows).
    case rise
}

nonisolated enum FXBeam: Sendable, Equatable {
    case solid
    /// Two strands winding round it (Aeroblast, Oblivion Wing).
    case spiral
    /// Bright pulses running along it (Origin Pulse, Dynamax Cannon).
    case pulse
}

nonisolated enum FXPillar: Sendable, Equatable { case flame, rock, light, steam, ice }

nonisolated enum FXSlash: Sendable, Equatable {
    case single, cross, v, claw
    /// A tear in space (Spacial Rend).
    case rift
}

/// What the user's sprite does meanwhile.
nonisolated enum FXPose: Sendable, Equatable {
    case none
    /// Rushes at the target and back (it replaces the usual lunge).
    case dash
    /// Swells with power (Bulk Up).
    case pump
    /// Shivers on the spot (Shell Smash, Agility).
    case shiver
    /// Flies up out of sight, then comes back (Dragon Ascent).
    case ascend
}

/// When the animation plays.
nonisolated enum FXTrigger: Sendable, Equatable {
    /// When the move hits (not on a miss, like the games).
    case onHit
    /// Right after "X used Y!" (status moves).
    case onUse
    /// On the charging turn of a two-turn move (Geomancy).
    case onCharge
    /// When it gives its condition (Dark Void: not on a miss).
    case onStatus
}

/// A block's time window, in seconds from the start.
nonisolated struct FXWindow: Sendable, Equatable {
    let from: Double
    let to: Double

    init(_ from: Double, _ to: Double) {
        self.from = from
        self.to = to
    }

    /// 0…1 inside the window, nil outside it.
    func progress(_ t: Double) -> Double? {
        guard to > from, t >= from, t <= to else { return nil }
        return (t - from) / (to - from)
    }
}

nonisolated enum FXElement: Sendable, Equatable {
    /// Light gathering into a glowing ball (at the user's front, or on the target).
    case charge(FXAnchor, FXWindow, size: Double)
    /// A beam from the user to the target.
    case beam(FXWindow, width: Double, style: FXBeam)
    /// Things flying at the target.
    case volley(FXWindow, count: Int, shape: FXShape, path: FXPath, size: Double)
    /// Columns bursting out of the ground.
    case pillars(FXAnchor, FXWindow, count: Int, kind: FXPillar, height: Double)
    /// A spinning funnel.
    case vortex(FXAnchor, FXWindow, shape: FXShape)
    /// Big slashes across the target.
    case slashes(FXWindow, kind: FXSlash)
    /// Rings growing out (or closing in); `travel`: rolling from the user to the target.
    case rings(FXAnchor, FXWindow, count: Int, inward: Bool, travel: Bool, size: Double)
    /// The impact: a flash, rays, a shock ring and flying pieces.
    case burst(FXAnchor, at: Double, size: Double)
    /// A comet's tail from the user to the target (rushing attacks).
    case trail(FXWindow)
    /// Lightning striking the target from above.
    case bolts(FXWindow, count: Int)
    /// Flames of light rising off a Pokémon.
    case aura(FXAnchor, FXWindow)
    /// Things circling a Pokémon (swords, sparkles…), rising as they go.
    case orbit(FXAnchor, FXWindow, count: Int, shape: FXShape)
    /// Speed lines streaking past.
    case streaks(FXAnchor, FXWindow)

    // The legendaries' own pieces (MoveFXLegends.swift).

    /// Electricity crackling round a Pokémon (Zekrom, Zeraora).
    case arcs(FXAnchor, FXWindow, count: Int)
    /// One giant forked lightning bolt from the sky onto the target (Bolt Strike).
    case thunderclap(at: Double, size: Double)
    /// Flames spiralling in round the target over a ring of fire (Blue Flare).
    case firestorm(FXWindow)
    /// A huge clock face over the battle, its hands racing backwards (Roar of Time).
    case clock(FXWindow)
    /// A swirling void opening on a Pokémon (Shadow Force).
    case portal(FXAnchor, FXWindow)
    /// The user diving out of the sky like a comet (Dragon Ascent).
    case meteor(FXWindow, size: Double)
    /// A burning V on the target (V-create).
    case vflame(FXWindow)
    /// Freezing wind blowing from the user to the target.
    case gust(FXWindow, shape: FXShape)
    /// A block of ice crackling with electricity, flung at the target (Freeze Shock).
    case iceblock(FXWindow, size: Double)
    /// A neon road zigzagging to the target (Electro Drift).
    case drift(FXWindow)
    /// A giant sword appearing over the target and swinging through it (Behemoth Blade).
    case greatsword(FXWindow)
    /// Punches landing all over the target, one after another (Plasma Fists).
    case jabs(FXWindow, count: Int)
    /// A ball of darkness flung at the target, swallowing it whole (Dark Void).
    case darkvoid(FXWindow)
    /// "Z z z" drifting up off a Pokémon that's asleep.
    case snooze(FXAnchor, FXWindow)

    // The Z-Moves' own pieces (ZMoveFX.swift).

    /// The dome of light every Z-Move ends in, swelling over the target.
    case zdome(at: Double, size: Double)
    /// A black hole opening over the target and dropping onto it (Black Hole Eclipse).
    case blackhole(FXWindow)
}

nonisolated struct MoveFXRecipe: Sendable, Equatable {
    /// Colors, brightest first (0xRRGGBB): core, main, deep, edge.
    var palette: [UInt]
    var duration: Double
    /// When the hit lands (the HP drains); for status moves, when the stat text comes.
    var impact: Double
    var elements: [FXElement]
    /// The arena darkens to this color while it plays (the Pokémon stay lit).
    var tint: UInt? = nil
    var tintAmount = 0.0
    /// A white flash at this time.
    var flash: Double? = nil
    /// The arena shakes at this time.
    var shake: Double? = nil
    var pose: FXPose = .none
    var poseWindow = FXWindow(0, 0)
    /// Colors from the move's type as used (Multi-Attack), not the palette.
    var typed = false

    // MARK: Curves (pure, unit tested)

    /// How dark the arena is (0…tintAmount): in over 0.25 s, out over the last 0.35 s.
    func tintLevel(_ t: Double) -> Double {
        guard tint != nil, tintAmount > 0, t >= 0, t < duration else { return 0 }
        let fadeIn = FXCurve.clamp01(t / 0.25), fadeOut = FXCurve.clamp01((duration - t) / 0.35)
        return tintAmount * min(fadeIn, fadeOut)
    }

    /// The white flash (0…0.7).
    func flashLevel(_ t: Double) -> Double {
        guard let flash, t >= flash else { return 0 }
        let k = 1 - FXCurve.clamp01((t - flash) / 0.4)
        return 0.7 * k * k
    }

    /// The arena's shake, sideways, in points.
    func shakeOffset(_ t: Double) -> Double {
        guard let shake, t >= shake, t < shake + 0.3 else { return 0 }
        let d = t - shake
        return sin(d * 95) * 4 * (1 - d / 0.3)
    }

    /// How far the user has rushed toward the target (0…1 of `FXCurve.dashReach`).
    func dashAmount(_ t: Double) -> Double {
        guard pose == .dash, let p = poseWindow.progress(t) else { return 0 }
        return p < 0.7 ? FXCurve.easeIn(p / 0.7) : 1 - FXCurve.easeOut((p - 0.7) / 0.3)
    }

    /// The user's size while it swells (Bulk Up).
    func pumpScale(_ t: Double) -> Double {
        guard pose == .pump, let p = poseWindow.progress(t) else { return 1 }
        return 1 + 0.07 * abs(sin(p * .pi * 3))
    }

    /// Flying up out of sight (Dragon Ascent): how high it is (0…1) and how visible.
    func ascent(_ t: Double) -> (lift: Double, visible: Double) {
        guard pose == .ascend, let p = poseWindow.progress(t) else { return (0, 1) }
        if p < 0.25 {
            let k = FXCurve.easeIn(p / 0.25)
            return (k, 1 - k)
        }
        if p < 0.85 { return (1, 0) }
        return (0, (p - 0.85) / 0.15)
    }

    /// The user's shiver, sideways, in points.
    func shiverOffset(_ t: Double) -> Double {
        guard pose == .shiver, let p = poseWindow.progress(t) else { return 0 }
        return sin(t * 80) * 2.2 * (1 - p * 0.5)
    }
}

nonisolated enum FXCurve {
    /// How far a rush goes, as a share of the way to the target.
    static let dashReach = 0.4

    static func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
    static func easeIn(_ x: Double) -> Double { let x = clamp01(x); return x * x }
    static func easeOut(_ x: Double) -> Double { let x = clamp01(x); return 1 - (1 - x) * (1 - x) }
    static func easeInOut(_ x: Double) -> Double { let x = clamp01(x); return x * x * (3 - 2 * x) }
    /// Overshoots a little before settling (pillars shooting up).
    static func easeOutBack(_ x: Double) -> Double {
        let x = clamp01(x), c = 1.7
        return 1 + (c + 1) * pow(x - 1, 3) + c * pow(x - 1, 2)
    }
}

// MARK: - Whose move is whose

/// The one move per Legendary or Mythical Pokémon that gets its own animation
/// (move → who it belongs to). Pokémon without a move of their own get none.
nonisolated enum SignatureMoves {
    static let owners: [String: String] = [
        "psystrike": "Mewtwo", "aeroblast": "Lugia", "sacred-fire": "Ho-Oh",
        "origin-pulse": "Kyogre", "precipice-blades": "Groudon", "dragon-ascent": "Rayquaza",
        "mist-ball": "Latias", "luster-purge": "Latios", "psycho-boost": "Deoxys",
        "roar-of-time": "Dialga", "spacial-rend": "Palkia", "shadow-force": "Giratina",
        "magma-storm": "Heatran", "crush-grip": "Regigigas", "seed-flare": "Shaymin", "judgment": "Arceus",
        "v-create": "Victini", "sacred-sword": "Cobalion, Terrakion and Virizion", "secret-sword": "Keldeo",
        "blue-flare": "Reshiram", "bolt-strike": "Zekrom", "glaciate": "Kyurem",
        "freeze-shock": "Black Kyurem", "ice-burn": "White Kyurem",
        "bleakwind-storm": "Tornadus", "wildbolt-storm": "Thundurus", "sandsear-storm": "Landorus",
        "techno-blast": "Genesect",
        "geomancy": "Xerneas", "oblivion-wing": "Yveltal", "thousand-arrows": "Zygarde",
        "diamond-storm": "Diancie", "hyperspace-hole": "Hoopa", "hyperspace-fury": "Hoopa Unbound",
        "steam-eruption": "Volcanion",
        "natures-madness": "the Tapus", "multi-attack": "Silvally", "sunsteel-strike": "Solgaleo",
        "moongeist-beam": "Lunala", "photon-geyser": "Necrozma", "fleur-cannon": "Magearna",
        "spectral-thief": "Marshadow", "plasma-fists": "Zeraora", "double-iron-bash": "Melmetal",
        "behemoth-blade": "Zacian", "behemoth-bash": "Zamazenta", "dynamax-cannon": "Eternatus",
        "wicked-blow": "Urshifu", "surging-strikes": "Rapid Strike Urshifu",
        "thunder-cage": "Regieleki", "dragon-energy": "Regidrago",
        "glacial-lance": "Glastrier", "astral-barrage": "Spectrier",
        "freezing-glare": "Galarian Articuno", "thunderous-kick": "Galarian Zapdos",
        "fiery-wrath": "Galarian Moltres", "springtide-storm": "Enamorus",
        "ruination": "Ting-Lu, Chien-Pao, Wo-Chien and Chi-Yu", "collision-course": "Koraidon",
        "electro-drift": "Miraidon", "ivy-cudgel": "Ogerpon", "tera-starstorm": "Terapagos",
        "malignant-chain": "Pecharunt", "dark-void": "Darkrai",
    ]
}

// MARK: - Recipes

nonisolated enum MoveFXLibrary {
    /// Status moves with their own animation (they play right after "X used Y!").
    static let statusMoves: Set<String> = Set(MoveCatalog.statusMoves.map(\.id))

    /// Not a move: the "Z z z" over a Pokémon that's fast asleep.
    static let asleep = BattleMove(id: "asleep", type: "normal", power: 0, physical: false)

    static func trigger(for move: String) -> FXTrigger {
        if move == "geomancy" { return .onCharge }
        if MoveRules.data(for: move).inflicts != nil { return .onStatus }
        return statusMoves.contains(move) ? .onUse : .onHit
    }

    static func recipe(for move: String) -> MoveFXRecipe? { recipes[move] ?? ZMoveFXLibrary.recipes[move] }

    private typealias W = FXWindow

    // Palettes: core, main, deep, edge.
    static let fire: [UInt] = [0xFFF7D6, 0xFFC94A, 0xFF7A1A, 0xD7261E]
    private static let sacred: [UInt] = [0xFFFBE0, 0xFFE46B, 0xFF8A1F, 0xE0262E]
    private static let blueFire: [UInt] = [0xF4FBFF, 0x9FE3FF, 0x3BA7FF, 0x2A4BD8]
    static let water: [UInt] = [0xF2FDFF, 0x8FE3FF, 0x2F9BFF, 0x1E4FC9]
    static let electric: [UInt] = [0xFFFFF2, 0xFFF36B, 0xFFD21F, 0x4FC3FF]
    static let psychic: [UInt] = [0xFFF0FB, 0xFF9AD8, 0xE85BC1, 0x9B4DFF]
    static let dragon: [UInt] = [0xF2ECFF, 0xA98BFF, 0x6A4BFF, 0x3B2B9E]
    static let ghost: [UInt] = [0xF3EAFF, 0xB794FF, 0x7B4BCF, 0x2E1A57]
    static let dark: [UInt] = [0xFFE9E9, 0xFF5A6E, 0x9E1B3A, 0x2A0A14]
    static let steel: [UInt] = [0xFFFFFF, 0xDDE6F0, 0x9FB2C6, 0x5B6E85]
    static let ice: [UInt] = [0xFFFFFF, 0xCFF6FF, 0x7FDDF5, 0x3BA8D6]
    static let grass: [UInt] = [0xF5FFE9, 0xB6F26B, 0x5DCB3F, 0x2E8B3A]
    static let lava: [UInt] = [0xFFF0C2, 0xFF9A3C, 0xD9361E, 0x5A2416]
    static let fairy: [UInt] = [0xFFF4FB, 0xFFB8E1, 0xFF7CC7, 0xC94BFF]
    static let fighting: [UInt] = [0xFFF3E6, 0xFFB36B, 0xFF6A2B, 0xB8321E]
    static let poison: [UInt] = [0xFBEFFF, 0xD58BFF, 0x9B3FD1, 0x4E1A6E]
    static let holy: [UInt] = [0xFFFFFF, 0xFFF4C2, 0xFFE07A, 0xF5B83D]
    static let rainbow: [UInt] = [0xFFFFFF, 0xFF5FA2, 0xFFE14D, 0x5BE37D, 0x3FD5FF, 0xB47BFF]
    private static let palkia: [UInt] = [0xFFF4FB, 0xFFB3E6, 0xE07BD4, 0x8E5BE8]
    private static let dialga: [UInt] = [0xF2FBFF, 0x9CD9FF, 0x4A8CFF, 0x2B3F8F]
    private static let giratina: [UInt] = [0xFFE9F1, 0xFF4F6E, 0x8E1B4A, 0x1A0A1E]
    static let sun: [UInt] = [0xFFFFFF, 0xFFF3B0, 0xFFB52E, 0xFF6A1A]
    static let moon: [UInt] = [0xFFFFFF, 0xE6E0FF, 0x9C8CFF, 0x4A3BA8]

    private static let recipes: [String: MoveFXRecipe] = [
        // Gen 1–3
        "psystrike": MoveFXRecipe(
            palette: psychic, duration: 1.6, impact: 1.05,
            elements: [.charge(.user, W(0, 0.45), size: 0.9), .rings(.target, W(0.25, 0.95), count: 3, inward: true, travel: false, size: 1),
                       .volley(W(0.35, 1.05), count: 10, shape: .orb, path: .converge, size: 1.8), .burst(.target, at: 1.05, size: 1.15)],
            tint: 0x1A0528, tintAmount: 0.45, shake: 1.05),
        "aeroblast": MoveFXRecipe(
            palette: [0xFFFFFF, 0xDDF2FF, 0x8FC8FF, 0x5B7BD6], duration: 1.6, impact: 0.95,
            elements: [.charge(.user, W(0, 0.45), size: 1), .gust(W(0.3, 1.35), shape: .streak),
                       .beam(W(0.4, 1.35), width: 1.15, style: .spiral),
                       .rings(.user, W(0.45, 1.2), count: 5, inward: false, travel: true, size: 0.9), .burst(.target, at: 0.95, size: 1)],
            tint: 0x0B1A3A, tintAmount: 0.35),
        "sacred-fire": MoveFXRecipe(
            palette: sacred, duration: 1.55, impact: 0.7,
            elements: [.aura(.user, W(0, 0.45)), .pillars(.target, W(0.25, 1.4), count: 5, kind: .flame, height: 1.9),
                       .burst(.target, at: 0.7, size: 0.9)],
            tint: 0x3A1405, tintAmount: 0.3),
        "origin-pulse": MoveFXRecipe(
            palette: water, duration: 1.6, impact: 0.9,
            elements: [.charge(.user, W(0, 0.4), size: 1.1), .rings(.user, W(0.25, 0.85), count: 3, inward: false, travel: false, size: 0.9),
                       .beam(W(0.35, 1.3), width: 1.4, style: .pulse), .burst(.target, at: 0.9, size: 1.1)],
            tint: 0x04163A, tintAmount: 0.45, flash: 0.9),
        "precipice-blades": MoveFXRecipe(
            palette: lava, duration: 1.5, impact: 0.55,
            elements: [.pillars(.target, W(0.2, 1.35), count: 6, kind: .rock, height: 1.6), .burst(.target, at: 0.55, size: 1)],
            tint: 0x3A0A05, tintAmount: 0.35, shake: 0.4),
        "dragon-ascent": MoveFXRecipe(
            palette: [0xF2FFF4, 0x8CFFB0, 0x2FCF6E, 0x156B4A, 0xFFE14D], duration: 1.5, impact: 0.9,
            elements: [.streaks(.user, W(0, 0.4)), .meteor(W(0.38, 0.9), size: 1.1), .burst(.target, at: 0.9, size: 1.3),
                       .rings(.target, W(0.9, 1.45), count: 2, inward: false, travel: false, size: 1.1)],
            tint: 0x051E0F, tintAmount: 0.3, flash: 0.9, shake: 0.9, pose: .ascend, poseWindow: W(0.05, 1.45)),
        "mist-ball": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFD6EC, 0xFF8EC6, 0xE0569B], duration: 1.35, impact: 0.8,
            elements: [.volley(W(0.1, 0.8), count: 3, shape: .orb, path: .spiral, size: 1.8),
                       .rings(.target, W(0.7, 1.3), count: 2, inward: false, travel: false, size: 1)]),
        "luster-purge": MoveFXRecipe(
            palette: [0xFFFFFF, 0xD6E6FF, 0x6FA0FF, 0x3657D6], duration: 1.35, impact: 0.8,
            elements: [.charge(.user, W(0, 0.4), size: 1), .beam(W(0.35, 1.1), width: 1.1, style: .solid),
                       .burst(.target, at: 0.8, size: 0.9)]),
        "psycho-boost": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFD3A3, 0xFF8A4D, 0xD63A8A], duration: 1.5, impact: 0.95,
            elements: [.charge(.user, W(0, 0.5), size: 1.3), .volley(W(0.45, 0.95), count: 1, shape: .orb, path: .straight, size: 2.6),
                       .burst(.target, at: 0.95, size: 1.3)],
            tint: 0x2A0B1E, tintAmount: 0.3),

        // Gen 4
        "roar-of-time": MoveFXRecipe(
            palette: dialga, duration: 1.95, impact: 1.25,
            elements: [.clock(W(0, 1.7)), .charge(.user, W(0.1, 0.55), size: 1.1),
                       .rings(.user, W(0.45, 1.0), count: 3, inward: false, travel: false, size: 1.5),
                       .rings(.user, W(0.6, 1.25), count: 5, inward: false, travel: true, size: 1.1), .burst(.target, at: 1.25, size: 1.5)],
            tint: 0x061A3A, tintAmount: 0.6, flash: 1.25, shake: 1.25),
        "spacial-rend": MoveFXRecipe(
            palette: palkia, duration: 1.55, impact: 0.75,
            elements: [.slashes(W(0.25, 1.35), kind: .rift), .slashes(W(0.35, 0.8), kind: .cross),
                       .burst(.target, at: 0.75, size: 0.9)],
            tint: 0x2A0A3A, tintAmount: 0.45, flash: 0.75),
        "shadow-force": MoveFXRecipe(
            palette: giratina, duration: 1.45, impact: 0.75,
            elements: [.portal(.target, W(0, 0.95)), .slashes(W(0.5, 0.95), kind: .cross),
                       .burst(.target, at: 0.75, size: 1), .rings(.target, W(0.75, 1.4), count: 2, inward: false, travel: false, size: 1)],
            tint: 0x000000, tintAmount: 0.65, shake: 0.75),
        "magma-storm": MoveFXRecipe(
            palette: fire, duration: 1.55, impact: 0.6,
            elements: [.volley(W(0.05, 0.55), count: 6, shape: .flame, path: .arc, size: 1),
                       .vortex(.target, W(0.25, 1.5), shape: .flame)],
            tint: 0x3A0A05, tintAmount: 0.3),
        "crush-grip": MoveFXRecipe(
            palette: holy, duration: 1.2, impact: 0.55,
            elements: [.rings(.target, W(0.05, 0.55), count: 3, inward: true, travel: false, size: 1.1),
                       .burst(.target, at: 0.55, size: 1.1)],
            shake: 0.55, pose: .dash, poseWindow: W(0.15, 0.8)),
        "seed-flare": MoveFXRecipe(
            palette: grass, duration: 1.45, impact: 0.75,
            elements: [.charge(.user, W(0, 0.35), size: 1), .rings(.user, W(0.3, 0.8), count: 3, inward: false, travel: false, size: 0.9),
                       .pillars(.target, W(0.45, 1.35), count: 4, kind: .light, height: 1.8), .burst(.target, at: 0.75, size: 1)],
            flash: 0.75),
        "judgment": MoveFXRecipe(
            palette: rainbow, duration: 1.75, impact: 1.05,
            elements: [.charge(.user, W(0, 0.5), size: 1.2), .volley(W(0.4, 1.2), count: 9, shape: .orb, path: .sky, size: 1.3),
                       .burst(.target, at: 1.05, size: 1.4)],
            tint: 0x0A0A1E, tintAmount: 0.5, flash: 1.05, typed: false),

        // Gen 5
        "v-create": MoveFXRecipe(
            palette: fire, duration: 1.6, impact: 0.85,
            elements: [.aura(.user, W(0, 0.5)), .trail(W(0.3, 0.85)), .vflame(W(0.7, 1.55)), .burst(.target, at: 0.85, size: 1.2)],
            tint: 0x3A0A05, tintAmount: 0.35, flash: 0.85, pose: .dash, poseWindow: W(0.3, 1.1)),
        "sacred-sword": MoveFXRecipe(
            palette: holy, duration: 1.05, impact: 0.45,
            elements: [.slashes(W(0.15, 0.75), kind: .single), .burst(.target, at: 0.45, size: 0.9)],
            flash: 0.45),
        "secret-sword": MoveFXRecipe(
            palette: [0xFFFFFF, 0xD9FBFF, 0x5FD8FF, 0x2F7FD6], duration: 1.1, impact: 0.5,
            elements: [.slashes(W(0.1, 0.8), kind: .cross), .burst(.target, at: 0.5, size: 0.9)],
            flash: 0.5),
        "blue-flare": MoveFXRecipe(
            palette: blueFire, duration: 1.75, impact: 0.95,
            elements: [.charge(.user, W(0, 0.5), size: 1.2), .firestorm(W(0.3, 1.3)),
                       .pillars(.target, W(0.8, 1.7), count: 5, kind: .flame, height: 2.0), .burst(.target, at: 0.95, size: 1.25)],
            tint: 0x020A2E, tintAmount: 0.5, flash: 0.95),
        "bolt-strike": MoveFXRecipe(
            palette: [0xFFFFF2, 0xFFF36B, 0xFFD21F, 0x4F8BFF], duration: 1.55, impact: 0.8,
            elements: [.arcs(.user, W(0, 0.85), count: 5), .aura(.user, W(0, 0.45)), .trail(W(0.3, 0.8)),
                       .thunderclap(at: 0.72, size: 1.3), .burst(.target, at: 0.8, size: 1.2), .arcs(.target, W(0.85, 1.5), count: 4)],
            tint: 0x05081E, tintAmount: 0.5, flash: 0.8, shake: 0.8, pose: .dash, poseWindow: W(0.3, 0.95)),
        "glaciate": MoveFXRecipe(
            palette: ice, duration: 1.6, impact: 0.95,
            elements: [.gust(W(0, 1.05), shape: .flake), .pillars(.target, W(0.6, 1.55), count: 6, kind: .ice, height: 1.3),
                       .burst(.target, at: 0.95, size: 0.9)],
            tint: 0x0A1E2E, tintAmount: 0.4),
        "freeze-shock": MoveFXRecipe(
            palette: [0xFFFFFF, 0xCFF6FF, 0x7FDDF5, 0xFFE14D], duration: 1.5, impact: 0.85,
            elements: [.iceblock(W(0.05, 0.85), size: 1.2), .burst(.target, at: 0.85, size: 1.1),
                       .bolts(W(0.8, 1.2), count: 2), .arcs(.target, W(0.85, 1.45), count: 5)],
            tint: 0x0A0A1E, tintAmount: 0.35, flash: 0.85),
        "ice-burn": MoveFXRecipe(
            palette: [0xFFFFFF, 0xCFF6FF, 0x7FDDF5, 0x3B7BD6], duration: 1.6, impact: 0.75,
            elements: [.charge(.user, W(0, 0.4), size: 0.9), .gust(W(0.1, 0.85), shape: .flame), .pillars(.target, W(0.4, 1.5), count: 5, kind: .flame, height: 2.0),
                       .burst(.target, at: 0.75, size: 1), .rings(.target, W(0.75, 1.45), count: 2, inward: false, travel: false, size: 1.1)],
            tint: 0x0A1E2E, tintAmount: 0.4),
        "bleakwind-storm": MoveFXRecipe(
            palette: [0xFFFFFF, 0xE3FFF8, 0x9BF0D8, 0x4FB8A8], duration: 1.35, impact: 0.5,
            elements: [.vortex(.target, W(0.05, 1.3), shape: .streak)],
            tint: 0x0A1E1E, tintAmount: 0.25),
        "wildbolt-storm": MoveFXRecipe(
            palette: electric, duration: 1.35, impact: 0.5,
            elements: [.vortex(.target, W(0.05, 1.3), shape: .streak), .bolts(W(0.25, 1.05), count: 3)],
            tint: 0x0A0A1E, tintAmount: 0.35, flash: 0.5),
        "sandsear-storm": MoveFXRecipe(
            palette: [0xFFF1D6, 0xFFC46B, 0xE0742A, 0x8A3F1C], duration: 1.35, impact: 0.5,
            elements: [.vortex(.target, W(0.05, 1.3), shape: .pixel)],
            tint: 0x2E1A05, tintAmount: 0.3),
        "techno-blast": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE0F3, 0xFF6FB0, 0x8A5BD6], duration: 1.35, impact: 0.8,
            elements: [.charge(.user, W(0, 0.45), size: 1), .beam(W(0.4, 1.1), width: 1.1, style: .pulse),
                       .burst(.target, at: 0.8, size: 1)]),

        // Gen 6
        "oblivion-wing": MoveFXRecipe(
            palette: giratina, duration: 1.55, impact: 0.9,
            elements: [.charge(.user, W(0, 0.4), size: 1.1), .beam(W(0.35, 1.25), width: 1.2, style: .spiral),
                       .burst(.target, at: 0.9, size: 1)],
            tint: 0x1E0005, tintAmount: 0.5),
        "thousand-arrows": MoveFXRecipe(
            palette: [0xFFFFFF, 0xC8FFD0, 0x3FD67A, 0x1B5E3A], duration: 1.6, impact: 1.15,
            elements: [.volley(W(0, 0.55), count: 12, shape: .arrow, path: .rise, size: 1.7),
                       .volley(W(0.4, 1.2), count: 18, shape: .arrow, path: .sky, size: 1.7), .burst(.target, at: 1.15, size: 0.9)],
            tint: 0x051E0F, tintAmount: 0.35),
        "diamond-storm": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE3F4, 0xFF9AD5, 0xB8E8FF], duration: 1.35, impact: 0.85,
            elements: [.orbit(.user, W(0, 0.5), count: 6, shape: .shard),
                       .volley(W(0.35, 0.95), count: 10, shape: .shard, path: .straight, size: 1),
                       .burst(.target, at: 0.85, size: 1)],
            flash: 0.85),
        "hyperspace-hole": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFD9F4, 0xD96BE0, 0x5B2A8A], duration: 1.25, impact: 0.6,
            elements: [.rings(.user, W(0, 0.45), count: 2, inward: true, travel: false, size: 1),
                       .rings(.target, W(0.15, 0.6), count: 3, inward: true, travel: false, size: 1.2),
                       .burst(.target, at: 0.6, size: 1)],
            tint: 0x1A0A2E, tintAmount: 0.4),
        "hyperspace-fury": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFB3E6, 0xB33FD1, 0x2E0A3A], duration: 1.4, impact: 0.75,
            elements: [.rings(.target, W(0, 0.5), count: 2, inward: true, travel: false, size: 1.3),
                       .volley(W(0.25, 0.95), count: 6, shape: .orb, path: .sky, size: 1.2),
                       .burst(.target, at: 0.75, size: 1.1)],
            tint: 0x14051E, tintAmount: 0.5, shake: 0.75),
        "steam-eruption": MoveFXRecipe(
            palette: [0xFFFFFF, 0xEAF6FF, 0xBFD6E6, 0xFF8A4D], duration: 1.45, impact: 0.5,
            elements: [.pillars(.target, W(0.1, 1.35), count: 5, kind: .steam, height: 1.6), .burst(.target, at: 0.5, size: 0.9)]),

        // Gen 7
        "natures-madness": MoveFXRecipe(
            palette: fairy, duration: 1.35, impact: 0.8,
            elements: [.rings(.target, W(0.05, 0.8), count: 4, inward: true, travel: false, size: 1.05),
                       .volley(W(0.3, 0.9), count: 6, shape: .star, path: .sky, size: 1), .burst(.target, at: 0.8, size: 1)],
            tint: 0x2A0A2A, tintAmount: 0.4),
        "multi-attack": MoveFXRecipe(
            palette: steel, duration: 1.15, impact: 0.55,
            elements: [.trail(W(0.1, 0.45)), .slashes(W(0.35, 0.85), kind: .claw), .burst(.target, at: 0.55, size: 1)],
            pose: .dash, poseWindow: W(0.1, 0.7), typed: true),
        "sunsteel-strike": MoveFXRecipe(
            palette: sun, duration: 1.5, impact: 0.85,
            elements: [.aura(.user, W(0, 0.5)), .trail(W(0.4, 0.85)), .burst(.target, at: 0.85, size: 1.4)],
            tint: 0x2E1A05, tintAmount: 0.3, flash: 0.85, shake: 0.85, pose: .dash, poseWindow: W(0.35, 1.05)),
        "moongeist-beam": MoveFXRecipe(
            palette: moon, duration: 1.55, impact: 0.9,
            elements: [.charge(.user, W(0, 0.45), size: 1.2), .beam(W(0.4, 1.3), width: 1.4, style: .solid),
                       .burst(.target, at: 0.9, size: 1.1)],
            tint: 0x05052E, tintAmount: 0.5),
        "photon-geyser": MoveFXRecipe(
            palette: holy, duration: 1.55, impact: 0.65,
            elements: [.charge(.user, W(0, 0.45), size: 1.1), .pillars(.target, W(0.4, 1.5), count: 1, kind: .light, height: 3.2),
                       .burst(.target, at: 0.65, size: 1.2)],
            tint: 0x0A0A1E, tintAmount: 0.45, flash: 0.65),
        "fleur-cannon": MoveFXRecipe(
            palette: fairy, duration: 1.45, impact: 0.85,
            elements: [.charge(.user, W(0, 0.45), size: 1.1), .beam(W(0.4, 1.2), width: 1.5, style: .pulse),
                       .burst(.target, at: 0.85, size: 1.1)],
            tint: 0x2A0A1E, tintAmount: 0.3),
        "spectral-thief": MoveFXRecipe(
            palette: [0xF3EAFF, 0x9DFFB0, 0x3B2B5E, 0x0A0510], duration: 1.25, impact: 0.65,
            elements: [.rings(.target, W(0, 0.4), count: 2, inward: true, travel: false, size: 1),
                       .trail(W(0.3, 0.65)), .slashes(W(0.5, 0.95), kind: .cross), .burst(.target, at: 0.65, size: 0.9)],
            tint: 0x000000, tintAmount: 0.5, pose: .dash, poseWindow: W(0.2, 0.85)),
        "plasma-fists": MoveFXRecipe(
            palette: electric, duration: 1.45, impact: 0.6,
            elements: [.arcs(.user, W(0, 0.6), count: 4), .trail(W(0.2, 0.55)), .jabs(W(0.45, 1.05), count: 6),
                       .bolts(W(0.75, 1.2), count: 3), .burst(.target, at: 1.0, size: 1.1)],
            tint: 0x0A0A1E, tintAmount: 0.3, flash: 1.0, pose: .dash, poseWindow: W(0.15, 0.8)),
        "double-iron-bash": MoveFXRecipe(
            palette: steel, duration: 1.0, impact: 0.45,
            elements: [.trail(W(0.1, 0.45)), .rings(.target, W(0.4, 0.9), count: 2, inward: false, travel: false, size: 1),
                       .burst(.target, at: 0.45, size: 1)],
            shake: 0.45, pose: .dash, poseWindow: W(0, 0.65)),

        // Gen 8
        "behemoth-blade": MoveFXRecipe(
            palette: [0xFFFFFF, 0xE8F4FF, 0x8FC3FF, 0x3A6FD6], duration: 1.4, impact: 0.65,
            elements: [.greatsword(W(0, 1.3)), .burst(.target, at: 0.65, size: 1.2)],
            tint: 0x0A0F2E, tintAmount: 0.3, flash: 0.65, shake: 0.65, pose: .dash, poseWindow: W(0, 0.93)),
        "behemoth-bash": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE3A3, 0xFF6A4D, 0xB8321E], duration: 1.15, impact: 0.45,
            elements: [.trail(W(0.05, 0.45)), .rings(.target, W(0.4, 1.0), count: 3, inward: false, travel: false, size: 1.3),
                       .burst(.target, at: 0.45, size: 1.4)],
            shake: 0.45, pose: .dash, poseWindow: W(0, 0.65)),
        "dynamax-cannon": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFC2D6, 0xFF2E63, 0x7A0A3A], duration: 1.65, impact: 0.95,
            elements: [.charge(.user, W(0, 0.5), size: 1.3), .beam(W(0.45, 1.35), width: 1.7, style: .pulse),
                       .burst(.target, at: 0.95, size: 1.3)],
            tint: 0x1E0005, tintAmount: 0.5, flash: 0.95, shake: 0.95),
        "wicked-blow": MoveFXRecipe(
            palette: dark, duration: 1.0, impact: 0.45,
            elements: [.trail(W(0.05, 0.4)), .rings(.target, W(0.4, 0.85), count: 2, inward: false, travel: false, size: 1),
                       .burst(.target, at: 0.45, size: 1.2)],
            tint: 0x000000, tintAmount: 0.35, shake: 0.45, pose: .dash, poseWindow: W(0.05, 0.7)),
        "surging-strikes": MoveFXRecipe(
            palette: water, duration: 1.0, impact: 0.4,
            elements: [.trail(W(0.05, 0.35)), .volley(W(0.3, 0.8), count: 3, shape: .wisp, path: .spiral, size: 1),
                       .burst(.target, at: 0.4, size: 1)],
            pose: .dash, poseWindow: W(0, 0.58)),
        "thunder-cage": MoveFXRecipe(
            palette: electric, duration: 1.25, impact: 0.55,
            elements: [.bolts(W(0.05, 0.8), count: 4), .rings(.target, W(0.3, 1.2), count: 3, inward: true, travel: false, size: 1.1)],
            tint: 0x0A0A1E, tintAmount: 0.35, flash: 0.55),
        "dragon-energy": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFD6A3, 0xFF7A3C, 0x7A3BD6], duration: 1.45, impact: 0.85,
            elements: [.charge(.user, W(0, 0.45), size: 1.2), .beam(W(0.4, 1.2), width: 1.5, style: .pulse),
                       .burst(.target, at: 0.85, size: 1.1)],
            tint: 0x14051E, tintAmount: 0.35),
        "glacial-lance": MoveFXRecipe(
            palette: ice, duration: 1.3, impact: 0.75,
            elements: [.volley(W(0.15, 0.8), count: 1, shape: .lance, path: .sky, size: 2.2),
                       .volley(W(0.3, 0.9), count: 6, shape: .shard, path: .sky, size: 0.8),
                       .burst(.target, at: 0.75, size: 1.2)],
            tint: 0x0A1E2E, tintAmount: 0.3, shake: 0.75),
        "astral-barrage": MoveFXRecipe(
            palette: ghost, duration: 1.35, impact: 0.85,
            elements: [.volley(W(0.1, 1.0), count: 10, shape: .wisp, path: .spiral, size: 1.3), .burst(.target, at: 0.85, size: 1)],
            tint: 0x0A051E, tintAmount: 0.45),
        "freezing-glare": MoveFXRecipe(
            palette: [0xFFFFFF, 0xDDF3FF, 0x8FB8FF, 0x6A4BFF], duration: 1.25, impact: 0.85,
            elements: [.charge(.user, W(0, 0.35), size: 0.9), .rings(.user, W(0.3, 0.95), count: 3, inward: false, travel: true, size: 0.8),
                       .burst(.target, at: 0.85, size: 0.9)],
            tint: 0x0A0A2E, tintAmount: 0.3),
        "thunderous-kick": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFE38A, 0xFF9A3C, 0xD9361E], duration: 1.05, impact: 0.5,
            elements: [.trail(W(0.1, 0.45)), .bolts(W(0.35, 0.75), count: 1), .burst(.target, at: 0.5, size: 1)],
            pose: .dash, poseWindow: W(0.1, 0.75)),
        "fiery-wrath": MoveFXRecipe(
            palette: [0xFFE9F6, 0xFF7AD9, 0xA21BD6, 0x2E0A3A], duration: 1.35, impact: 0.5,
            elements: [.pillars(.target, W(0.15, 1.25), count: 5, kind: .flame, height: 1.8), .burst(.target, at: 0.5, size: 1)],
            tint: 0x0A0510, tintAmount: 0.45),
        "springtide-storm": MoveFXRecipe(
            palette: fairy, duration: 1.35, impact: 0.5,
            elements: [.vortex(.target, W(0.05, 1.3), shape: .leaf)],
            tint: 0x2A0A1E, tintAmount: 0.25),

        // Gen 9
        "ruination": MoveFXRecipe(
            palette: [0xFFE3E3, 0xFF4F4F, 0x7A0A1E, 0x1A0505], duration: 1.35, impact: 0.7,
            elements: [.rings(.target, W(0.05, 0.7), count: 3, inward: true, travel: false, size: 1.05),
                       .pillars(.target, W(0.35, 1.25), count: 3, kind: .light, height: 1.6), .burst(.target, at: 0.7, size: 1)],
            tint: 0x1A0000, tintAmount: 0.55),
        "collision-course": MoveFXRecipe(
            palette: fighting, duration: 1.25, impact: 0.65,
            elements: [.aura(.user, W(0, 0.35)), .trail(W(0.25, 0.65)), .burst(.target, at: 0.65, size: 1.5)],
            flash: 0.65, shake: 0.65, pose: .dash, poseWindow: W(0.15, 0.85)),
        "electro-drift": MoveFXRecipe(
            palette: [0xFFFFFF, 0xC8F4FF, 0x5FD8FF, 0x8A5BFF], duration: 1.45, impact: 0.7,
            elements: [.streaks(.user, W(0, 0.3)), .drift(W(0.1, 1.1)), .arcs(.user, W(0.15, 0.7), count: 3),
                       .bolts(W(0.6, 1.0), count: 2), .burst(.target, at: 0.7, size: 1.1)],
            tint: 0x0A0520, tintAmount: 0.35, flash: 0.7, pose: .dash, poseWindow: W(0.2, 0.9)),
        "ivy-cudgel": MoveFXRecipe(
            palette: grass, duration: 1.15, impact: 0.55,
            elements: [.trail(W(0.05, 0.4)), .slashes(W(0.3, 0.8), kind: .single), .burst(.target, at: 0.55, size: 1.1)],
            shake: 0.55, pose: .dash, poseWindow: W(0.05, 0.7)),
        "tera-starstorm": MoveFXRecipe(
            palette: rainbow, duration: 1.65, impact: 1.0,
            elements: [.charge(.user, W(0, 0.45), size: 1.2), .volley(W(0.35, 1.15), count: 10, shape: .star, path: .sky, size: 1.3),
                       .burst(.target, at: 1.0, size: 1.3)],
            tint: 0x05051E, tintAmount: 0.5, flash: 1.0),
        "malignant-chain": MoveFXRecipe(
            palette: poison, duration: 1.25, impact: 0.6,
            elements: [.volley(W(0.05, 0.6), count: 6, shape: .shard, path: .spiral, size: 1),
                       .rings(.target, W(0.5, 1.1), count: 3, inward: true, travel: false, size: 1),
                       .burst(.target, at: 0.6, size: 0.9)],
            tint: 0x14051E, tintAmount: 0.4),
        "dark-void": MoveFXRecipe(
            palette: [0xFFFFFF, 0xE8304A, 0x3A1446, 0x07050B, 0x5FE3FF], duration: 1.9, impact: 1.15,
            elements: [.darkvoid(W(0, 1.45)), .snooze(.target, W(1.1, 1.9))],
            tint: 0x000000, tintAmount: 0.55),

        // Not a move: over a Pokémon that's fast asleep (`impact` = when the text comes).
        "asleep": MoveFXRecipe(
            palette: [0xFFFFFF, 0xDCE6FF, 0x8FA3E8, 0x3A4A8F], duration: 1.3, impact: 0.45,
            elements: [.snooze(.user, W(0, 1.3))]),

        // Status moves (on the user; `impact` = when the stat text comes)
        "swords-dance": MoveFXRecipe(
            palette: steel, duration: 1.1, impact: 0.9,
            elements: [.orbit(.user, W(0, 0.85), count: 4, shape: .blade), .burst(.user, at: 0.8, size: 0.6)]),
        "dragon-dance": MoveFXRecipe(
            palette: [0xFFFFFF, 0xC9B8FF, 0x7A5BFF, 0xFF6B4A], duration: 1.1, impact: 0.9,
            elements: [.aura(.user, W(0, 1.0)), .orbit(.user, W(0, 0.95), count: 10, shape: .flame),
                       .burst(.user, at: 0.8, size: 0.5)]),
        "nasty-plot": MoveFXRecipe(
            palette: [0xFFE9F6, 0xD96BE0, 0x6A1B9A, 0x1A0520], duration: 1.0, impact: 0.85,
            elements: [.aura(.user, W(0, 0.9)), .rings(.user, W(0.1, 0.8), count: 2, inward: true, travel: false, size: 0.75)],
            tint: 0x0A0510, tintAmount: 0.35),
        "calm-mind": MoveFXRecipe(
            palette: psychic, duration: 1.0, impact: 0.85,
            elements: [.rings(.user, W(0, 0.9), count: 4, inward: true, travel: false, size: 0.9),
                       .aura(.user, W(0.2, 0.95))]),
        "bulk-up": MoveFXRecipe(
            palette: fighting, duration: 1.0, impact: 0.85,
            elements: [.aura(.user, W(0, 0.9)), .rings(.user, W(0.1, 0.9), count: 3, inward: false, travel: false, size: 0.6)],
            pose: .pump, poseWindow: W(0, 0.9)),
        "quiver-dance": MoveFXRecipe(
            palette: [0xFFFFFF, 0xFFF0A8, 0x9BF06B, 0xFF8AD8], duration: 1.1, impact: 0.9,
            elements: [.orbit(.user, W(0, 1.0), count: 10, shape: .leaf), .aura(.user, W(0.2, 1.0))]),
        "shell-smash": MoveFXRecipe(
            palette: [0xFFFFFF, 0xE6E0D6, 0xB8A890, 0x6B5E4A], duration: 0.95, impact: 0.75,
            elements: [.rings(.user, W(0, 0.4), count: 2, inward: true, travel: false, size: 0.8), .burst(.user, at: 0.4, size: 0.9)],
            shake: 0.4, pose: .shiver, poseWindow: W(0, 0.45)),
        "agility": MoveFXRecipe(
            palette: [0xFFFFFF, 0xE6F4FF, 0xA8D8FF, 0x5FA8E6], duration: 0.95, impact: 0.8,
            elements: [.streaks(.user, W(0, 0.85))],
            pose: .shiver, poseWindow: W(0, 0.85)),
        // On its charging turn; the stats rise on the next one.
        "geomancy": MoveFXRecipe(
            palette: rainbow, duration: 1.7, impact: 1.2,
            elements: [.rings(.user, W(0, 1.1), count: 6, inward: true, travel: false, size: 1.1), .aura(.user, W(0.2, 1.55)),
                       .orbit(.user, W(0.2, 1.5), count: 10, shape: .star), .burst(.user, at: 1.15, size: 0.7)],
            tint: 0x05051E, tintAmount: 0.5),
    ]
}

// MARK: - Stat changes

/// The DS games' stat change look: stripes rising through the Pokémon (in the
/// stat's color) when a stat goes up, dark stripes sinking when it goes down.
nonisolated struct StatFXScene: Equatable, Sendable {
    let stat: BattleStat
    let up: Bool
    let start: Date
    var reduced = false

    static let duration = 0.9

    func time(at date: Date) -> Double { max(0, date.timeIntervalSince(start)) * (reduced ? 2 : 1) }

    /// How strong the stripes are at `t` (0…1).
    static func strength(_ t: Double) -> Double {
        guard t >= 0, t < duration else { return 0 }
        return sin(t / duration * .pi)
    }

    /// The stripes' color: one per stat going up, a dark blue going down.
    var color: UInt {
        guard up else { return 0x3D5AA8 }
        switch stat {
        case .attack: return 0xFF7043
        case .defense: return 0xFFC94A
        case .spAttack: return 0xD86BFF
        case .spDefense: return 0x6BE38A
        case .speed: return 0x4FC3FF
        case .accuracy, .evasion: return 0xFFFFFF
        }
    }
}
