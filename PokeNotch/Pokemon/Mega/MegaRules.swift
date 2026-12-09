//
//  MegaRules.swift
//  PokeNotch
//
//  MEGA EVOLUTION — PokeNotch's take, built on the games' three ingredients:
//
//   1. The MEGA RING (Key Stone): yours once you hold 8 Gym Badges.
//   2. The MEGA STONE: one per Mega form (Charizardite X, Lucarionite…). Earned by
//      defeating MEGA RAIDS (the boss drops its stone), on Battle Tower win streaks,
//      from Korrina (Kalos) — and a partner that reaches max friendship may find its own.
//   3. The BOND: Mega Evolution only answers a Pokémon that truly trusts you
//      (friendship ≥ 200, four hearts).
//
//  Then productivity powers it. The MEGA GAUGE fills with focused work (typing,
//  commits, merged PRs). When it's full your partner can MEGA EVOLVE for a MEGA
//  SURGE: its Mega form in the notch, +25–35% XP, 1.5× raid damage, and wild
//  Pokémon of its types drawn in. Each surge raises its MEGA LEVEL (longer, stronger
//  surges). In battle it works like the games: once per battle, the first party
//  member holding its stone Mega Evolves when it takes the field.
//
//  Pure value logic — unit tested.
//

import Foundation

nonisolated enum MegaRules {
    static let ringBadges = 8
    /// Species with a Mega Evolution (or Primal Reversion) — known offline, for
    /// trainers who choose their ace by it: X & Y and Omega Ruby & Alpha Sapphire's,
    /// then Legends: Z-A's and its Mega Dimension's. Floette and Zygarde are left out:
    /// only AZ's Eternal Floette and a Complete Forme Zygarde Mega Evolve.
    static let species: Set<Int> = classicSpecies.union(legendsZASpecies)

    static let classicSpecies: Set<Int> = [3, 6, 9, 15, 18, 65, 80, 94, 115, 127, 130, 142, 150, 181, 208, 212, 214,
                                           229, 248, 254, 257, 260, 282, 302, 303, 306, 308, 310, 319, 323, 334, 354,
                                           359, 362, 373, 376, 380, 381, 382, 383, 384, 428, 445, 448, 460, 475, 531, 719]

    /// Clefable, Victreebel, Starmie, Dragonite, Meganium, Feraligatr, Skarmory,
    /// Froslass, Emboar, Excadrill, Scolipede, Scrafty, Eelektross, Chandelure,
    /// Chesnaught, Delphox, Greninja, Pyroar, Malamar, Barbaracle, Dragalge, Hawlucha,
    /// Drampa, Falinks; and the Mega Dimension's Raichu (X and Y), Chimecho,
    /// Staraptor, Heatran, Darkrai, Golurk, Meowstic, Crabominable, Golisopod,
    /// Magearna, Zeraora, Scovillain, Glimmora, Tatsugiri and Baxcalibur (Absol,
    /// Garchomp and Lucario got a second one, "Z").
    static let legendsZASpecies: Set<Int> = [36, 71, 121, 149, 154, 160, 227, 478, 500, 530, 545, 560, 604, 609,
                                             652, 655, 658, 668, 687, 689, 691, 701, 780, 870,
                                             26, 358, 398, 485, 491, 623, 678, 740, 768, 801, 807, 952, 970, 978, 998]

    /// Each of those species' own types (before Mega Evolving), offline: a trainer's
    /// ace has to be of their type.
    static let baseTypes: [Int: [String]] = [
        3: ["grass", "poison"], 6: ["fire", "flying"], 9: ["water"], 15: ["bug", "poison"], 18: ["normal", "flying"],
        26: ["electric"], 36: ["fairy"], 65: ["psychic"], 71: ["grass", "poison"], 80: ["water", "psychic"],
        94: ["ghost", "poison"], 115: ["normal"], 121: ["water", "psychic"], 127: ["bug"], 130: ["water", "flying"],
        142: ["rock", "flying"], 149: ["dragon", "flying"], 150: ["psychic"], 154: ["grass"], 160: ["water"],
        181: ["electric"], 208: ["steel", "ground"], 212: ["bug", "steel"], 214: ["bug", "fighting"],
        227: ["steel", "flying"], 229: ["dark", "fire"], 248: ["rock", "dark"], 254: ["grass"], 257: ["fire", "fighting"],
        260: ["water", "ground"], 282: ["psychic", "fairy"], 302: ["dark", "ghost"], 303: ["steel", "fairy"],
        306: ["steel", "rock"], 308: ["fighting", "psychic"], 310: ["electric"], 319: ["water", "dark"],
        323: ["fire", "ground"], 334: ["dragon", "flying"], 354: ["ghost"], 358: ["psychic"], 359: ["dark"],
        362: ["ice"], 373: ["dragon", "flying"], 376: ["steel", "psychic"], 380: ["dragon", "psychic"],
        381: ["dragon", "psychic"], 382: ["water"], 383: ["ground"], 384: ["dragon", "flying"], 398: ["normal", "flying"],
        428: ["normal"], 445: ["dragon", "ground"], 448: ["fighting", "steel"], 460: ["grass", "ice"],
        475: ["psychic", "fighting"], 478: ["ice", "ghost"], 485: ["fire", "steel"], 491: ["dark"],
        500: ["fire", "fighting"], 530: ["ground", "steel"], 531: ["normal"], 545: ["bug", "poison"],
        560: ["dark", "fighting"], 604: ["electric"], 609: ["ghost", "fire"], 623: ["ground", "ghost"],
        652: ["grass", "fighting"], 655: ["fire", "psychic"], 658: ["water", "dark"], 668: ["fire", "normal"],
        678: ["psychic"], 687: ["dark", "psychic"], 689: ["rock", "water"], 691: ["poison", "dragon"],
        701: ["fighting", "flying"], 719: ["rock", "fairy"], 740: ["fighting", "ice"], 768: ["bug", "water"],
        780: ["normal", "dragon"], 801: ["steel", "fairy"], 807: ["electric"], 870: ["fighting"],
        952: ["grass", "fire"], 970: ["rock", "poison"], 978: ["dragon", "water"], 998: ["dragon", "ice"],
    ]

    /// `species` Mega Evolves and is of `type` (any type when nil).
    static func canMega(_ species: Int, ofType type: String?) -> Bool {
        guard self.species.contains(species) else { return false }
        guard let type else { return true }
        return baseTypes[species]?.contains(type) == true
    }

    /// Which of its Mega forms a League trainer's Pokémon takes: one of the trainer's
    /// type when it has several (Charizard X for a Dragon trainer), picked by `roll`
    /// in [0, 1) so both show up over time (Garchomp's Mega and Mega Z).
    static func trainerForm(_ forms: [MegaForm], type: String?, roll: Double) -> MegaForm? {
        let ofType = forms.filter { form in type.map(form.types.contains) ?? false }
        let pool = ofType.isEmpty ? forms : ofType
        guard !pool.isEmpty else { return nil }
        return pool[min(pool.count - 1, max(0, Int(roll * Double(pool.count))))]
    }

    /// Gauge fill rates: a full gauge ≈ a solid focused session.
    static let charactersToFill = 6_000.0
    static let commitFill = 0.2
    static let pullRequestFill = 0.35

    static let raidDamageBoost = 1.5

    static func ringUnlocked(badgeCount: Int) -> Bool { badgeCount >= ringBadges }

    static func fill(gauge: Double, characters: Int = 0, commits: Int = 0, pullRequests: Int = 0) -> Double {
        let added = Double(max(0, characters)) / charactersToFill
            + Double(max(0, commits)) * commitFill
            + Double(max(0, pullRequests)) * pullRequestFill
        return min(1, max(0, gauge) + added)
    }

    // MARK: Mega Level (per Pokémon)

    /// 1 = Base, 2 = High (7 surges), 3 = Max (30 surges).
    static func megaLevel(surges: Int) -> Int {
        switch surges {
        case ..<7: 1
        case ..<30: 2
        default: 3
        }
    }

    static func levelName(_ level: Int) -> String {
        switch level {
        case 1: "Base"
        case 2: "High"
        default: "Max"
        }
    }

    /// Surges still needed for the next Mega Level (nil at Max).
    static func surgesToNextLevel(surges: Int) -> Int? {
        switch megaLevel(surges: surges) {
        case 1: 7 - surges
        case 2: 30 - surges
        default: nil
        }
    }

    static func surgeDuration(level: Int) -> TimeInterval {
        switch level {
        case 1: 30 * 60
        case 2: 45 * 60
        default: 60 * 60
        }
    }

    static func xpBonus(level: Int) -> Double {
        switch level {
        case 1: 0.25
        case 2: 0.30
        default: 0.35
        }
    }

    // MARK: Eligibility

    /// Forms unlocked by a move instead of a stone: Rayquaza Mega Evolves when it
    /// knows Dragon Ascent, as in the games.
    static let moveKeys: [String: String] = ["rayquaza-mega": "dragon-ascent"]

    /// The move `form` needs, or nil when it needs a stone.
    static func requiredMove(forForm form: String) -> String? { moveKeys[form] }

    enum Block: Equatable {
        case noRing, noForm, noStone(String), noMove(String), weakBond(Int), gaugeNotFull(Double), alreadyActive

        var message: String {
            switch self {
            case .noRing: "Earn 8 Gym Badges to get the Mega Ring."
            case .noForm: "This Pokémon can't Mega Evolve."
            case .noStone(let stone): "Needs the \(stone)."
            case .noMove(let move): "Must know \(move)."
            case .weakBond(let affection): "Needs a stronger bond (\(BondRules.hearts(affection))/4 hearts)."
            case .gaugeNotFull(let gauge): "Mega Gauge \(Int((gauge * 100).rounded(.down)))%."
            case .alreadyActive: "A Mega Evolution is already active."
            }
        }
    }

    /// `hasStone`: the form's stone, or for a move-unlocked form (Rayquaza), knowing the move.
    static func block(hasRing: Bool, form: MegaForm?, hasStone: Bool, affection: Int,
                      gauge: Double, active: Bool) -> Block? {
        guard hasRing else { return .noRing }
        guard let form else { return .noForm }
        guard hasStone else {
            return requiredMove(forForm: form.formName) == nil ? .noStone(form.stoneName) : .noMove(form.stoneName)
        }
        guard affection >= BondRules.megaThreshold else { return .weakBond(affection) }
        guard !active else { return .alreadyActive }
        guard gauge >= 1 else { return .gaugeNotFull(gauge) }
        return nil
    }

    /// In battle only the ring, the stone and the bond matter (no gauge).
    static func canMegaInBattle(hasRing: Bool, hasStone: Bool, affection: Int) -> Bool {
        hasRing && hasStone && affection >= BondRules.megaThreshold
    }

    // MARK: Names & stones (from PokéAPI slugs)

    /// "x" for "charizard-mega-x", nil for "venusaur-mega" / "meowstic-male-mega".
    static func formLetter(_ form: String) -> String? {
        guard let range = form.range(of: "-mega-") else { return nil }
        let tail = form[range.upperBound...]
        return tail.count == 1 ? String(tail) : nil
    }

    static func displayName(form: String, speciesSlug: String, speciesName: String) -> String {
        if form.hasSuffix("-primal") { return "Primal \(speciesName)" }
        if let letter = formLetter(form) { return "Mega \(speciesName) \(letter.uppercased())" }
        return "Mega \(speciesName)"
    }

    /// The stone that unlocks `form`, matched against PokéAPI's mega-stones list by
    /// name (the stones are named after their Pokémon: "blastoise" → "blastoisinite").
    static func stone(forForm form: String, speciesSlug: String, stoneSlugs: [String]) -> (name: String, slug: String?) {
        switch form {
        case "kyogre-primal": return ("Blue Orb", "blue-orb")
        case "groudon-primal": return ("Red Orb", "red-orb")
        case "rayquaza-mega": return ("Dragon Ascent", nil)
        default: break
        }
        let letter = formLetter(form)
        let species = speciesSlug.lowercased().filter(\.isLetter)
        var best: (slug: String, score: Int)?
        for slug in stoneSlugs {
            let parts = slug.split(separator: "-")
            let stoneLetter = parts.count > 1 && parts.last?.count == 1 ? String(parts.last!) : nil
            guard stoneLetter == letter else { continue }
            let base = String(parts.first ?? "").filter(\.isLetter)
            let score = zip(species, base).prefix { $0 == $1 }.count
            if score >= 4, score > (best?.score ?? 0) { best = (slug, score) }
        }
        if let best { return (stoneDisplayName(best.slug), best.slug) }
        let fallback = speciesSlug.split(separator: "-").first.map { String($0).capitalized } ?? speciesSlug.capitalized
        return ("\(fallback)ite" + (letter.map { " \($0.uppercased())" } ?? ""), nil)
    }

    /// "charizardite-x" → "Charizardite X".
    static func stoneDisplayName(_ slug: String) -> String {
        slug.split(separator: "-").map { $0.count == 1 ? $0.uppercased() : $0.capitalized }.joined(separator: " ")
    }

    /// PokéAPI item sprite for a stone.
    static func stoneSpriteURL(_ slug: String) -> URL? {
        URL(string: "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/\(slug).png")
    }
}
