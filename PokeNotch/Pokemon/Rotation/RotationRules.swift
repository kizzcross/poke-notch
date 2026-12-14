//
//  RotationRules.swift
//  PokeNotch
//
//  Rotations, like the VGC's regulation sets — without bans. Every week a new rule
//  set decides which parties fight better: how many legendaries, mythicals and
//  starters fight at full power, which types are featured, what kind of team gets a
//  boost. Any party is allowed; the rotation only makes some Pokémon stronger or
//  weaker in trainer battles (a stat change on your side, shown on the Party screen).
//
//  The calendar is the same for everyone: rotation N starts on a Monday, a week
//  after rotation N-1, and its cup and featured types are drawn at random with a
//  seed, so every Mac draws the same. Pure value logic, unit tested.
//

import Foundation

// MARK: - Clauses

/// The kinds of Pokémon a rotation counts.
nonisolated enum RotationGroup: String, Sendable, Equatable, CaseIterable {
    case legendary, mythical, starter

    var singular: String { rawValue }
    var plural: String {
        switch self {
        case .legendary: "legendaries"
        case .mythical: "mythicals"
        case .starter: "starters"
        }
    }
    var title: String { plural.capitalized }
}

/// One rule of a rotation.
nonisolated enum RotationClause: Sendable, Equatable {
    /// The first `fullPower` of the group (party order) fight at full power; any more at −`penalty`.
    case limit(RotationGroup, fullPower: Int, penalty: Double)
    /// Every one of the group fights at +`bonus`.
    case boost(RotationGroup, bonus: Double)
    /// A party without legendaries or mythicals: everyone fights at +`bonus`.
    case legendFree(bonus: Double)
    /// Pokémon of these types fight at +`bonus` (without `legendaries`, all but those).
    case featured(types: [String], bonus: Double, legendaries: Bool = true)
    /// A Pokémon that shares a type with two or more others in the party: +`bonus`.
    case typeUnion(bonus: Double)
    /// A party covering `minTypes`+ different types: everyone fights at +`bonus`.
    case variety(minTypes: Int, bonus: Double)
    /// Pokémon that can still evolve fight at +`bonus`.
    case risingStars(bonus: Double)
}

// MARK: - Rule sets and the calendar

nonisolated struct RotationRuleSet: Sendable, Equatable, Identifiable {
    let id: String
    let name: String
    /// One line in the games' voice: what this rotation is about.
    let pitch: String
    let clauses: [RotationClause]
    /// Whether legendaries also get the featured types' bonus.
    var featuresLegendaries = true
}

nonisolated struct Rotation: Sendable, Equatable {
    /// Counted one a week; 24 is the week of Dec 7, 2026.
    let number: Int
    let start: Date
    /// When the next one starts.
    let end: Date
    let ruleSet: RotationRuleSet
    /// The two featured types.
    let featured: [String]

    var name: String { ruleSet.name }
    var clauses: [RotationClause] {
        ruleSet.clauses + [.featured(types: featured, bonus: RotationBalance.featured, legendaries: ruleSet.featuresLegendaries)]
    }
}

/// Every number of the rotations in one place.
nonisolated enum RotationBalance {
    static let featured = 0.10
    static let penalty = 0.15
    static let strictPenalty = 0.20
    static let starterPenalty = 0.10
    /// The Legends Cup's bonus: small, since legendaries start out stronger than everyone.
    static let legends = 0.03
    /// A limit this high means "any number".
    static let noLimit = 6
    /// No Pokémon ends up stronger or weaker than this, whatever stacks.
    static let maxBonus = 0.30
    static let maxPenalty = 0.30
}

nonisolated enum RotationCalendar {
    /// One week each (two until Dec 13, 2026).
    static let days = 7
    /// Where the count starts: a Monday at midnight (your clock), so that rotation 24
    /// still starts on Dec 7, 2026, as it did when they lasted two weeks, and the
    /// cups drawn after it stay the same.
    static let epoch = DateComponents(year: 2026, month: 6, day: 22)

    private static func limit(_ g: RotationGroup, _ n: Int, _ penalty: Double = RotationBalance.penalty) -> RotationClause {
        .limit(g, fullPower: n, penalty: penalty)
    }

    /// The cups. Each rotation draws one at random (see `draw`).
    static let ruleSets: [RotationRuleSet] = [
        RotationRuleSet(id: "classic", name: "Classic Cup",
                        pitch: "The classic format: one legendary, one mythical and two starters at full power.",
                        clauses: [limit(.legendary, 1), limit(.mythical, 1),
                                  limit(.starter, 2, RotationBalance.starterPenalty)]),
        RotationRuleSet(id: "starter", name: "Starter Cup",
                        pitch: "The first partners of every region take the spotlight.",
                        clauses: [limit(.legendary, 1), limit(.mythical, 0),
                                  .boost(.starter, bonus: 0.12)]),
        RotationRuleSet(id: "grassroots", name: "Grassroots Cup",
                        pitch: "Legendaries and mythicals take a rest. Everyday Pokémon shine!",
                        clauses: [limit(.legendary, 0, RotationBalance.strictPenalty),
                                  limit(.mythical, 0, RotationBalance.strictPenalty),
                                  limit(.starter, 3, RotationBalance.starterPenalty),
                                  .legendFree(bonus: 0.10)]),
        RotationRuleSet(id: "union", name: "Union Cup",
                        pitch: "Teams built around one type fight as one.",
                        clauses: [limit(.legendary, 2), limit(.mythical, 1),
                                  limit(.starter, 2, RotationBalance.starterPenalty),
                                  .typeUnion(bonus: 0.12)]),
        RotationRuleSet(id: "legends", name: "Legends Cup",
                        pitch: "Legendaries unleashed: bring as many as you like!",
                        clauses: [.boost(.legendary, bonus: RotationBalance.legends), limit(.mythical, 1),
                                  limit(.starter, 1, RotationBalance.penalty)],
                        featuresLegendaries: false),
        RotationRuleSet(id: "rising", name: "Rising Star Cup",
                        pitch: "Pokémon that haven't finished evolving get their chance.",
                        clauses: [limit(.legendary, 0), limit(.mythical, 0),
                                  limit(.starter, 2, RotationBalance.starterPenalty),
                                  .risingStars(bonus: 0.12)]),
        RotationRuleSet(id: "mythic", name: "Mythic Cup",
                        pitch: "The rarest Pokémon of all come out of hiding.",
                        clauses: [limit(.legendary, 0), .boost(.mythical, bonus: 0.10),
                                  limit(.starter, 2, RotationBalance.starterPenalty)]),
        RotationRuleSet(id: "rainbow", name: "Rainbow Cup",
                        pitch: "Variety wins: the more types your party covers, the better.",
                        clauses: [limit(.legendary, 1), limit(.mythical, 1),
                                  limit(.starter, 1, RotationBalance.starterPenalty),
                                  .variety(minTypes: 5, bonus: 0.08)]),
        RotationRuleSet(id: "twin", name: "Twin Legends Cup",
                        pitch: "Two legendaries at full power, side by side.",
                        clauses: [limit(.legendary, 2), limit(.mythical, 0),
                                  limit(.starter, 2, RotationBalance.starterPenalty)]),
        RotationRuleSet(id: "open", name: "Open Cup",
                        pitch: "No limits this time: every party fights at full power.",
                        clauses: [limit(.legendary, RotationBalance.noLimit), limit(.mythical, RotationBalance.noLimit),
                                  limit(.starter, RotationBalance.noLimit)]),
    ]

    /// The old fixed order's featured pairs (every type once in nine rotations).
    /// Only rotations up to `lastFixed` use them.
    static let featuredPairs: [[String]] = [
        ["fire", "water"], ["grass", "electric"], ["dragon", "fairy"], ["ghost", "psychic"],
        ["fighting", "dark"], ["steel", "ground"], ["ice", "flying"], ["rock", "bug"], ["poison", "normal"],
    ]

    static func epochDate(_ calendar: Calendar = .current) -> Date {
        calendar.date(from: epoch) ?? Date(timeIntervalSince1970: 1_782_086_400)
    }

    /// Which rotation `date` falls in.
    static func number(at date: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: epochDate(calendar), to: calendar.startOfDay(for: date)).day ?? 0
        return Int((Double(days) / Double(Self.days)).rounded(.down))
    }

    /// Rotations up to this one came in a fixed order (cup after cup, pair after
    /// pair). It's the one running when the draw began (the Legends Cup of Dec 7,
    /// 2026), so it stays as it was.
    static let lastFixed = 24

    static func rotation(number n: Int, calendar: Calendar = .current) -> Rotation {
        let start = calendar.date(byAdding: .day, value: n * days, to: epochDate(calendar)) ?? epochDate(calendar)
        let end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        let pick = draw(n)
        return Rotation(number: n, start: start, end: end, ruleSet: ruleSets[pick.cup], featured: pick.featured)
    }

    /// Rotation `n`'s cup (an index into `ruleSets`) and featured types. From
    /// `lastFixed + 1` on, both are drawn at random. The longer a cup or a type has
    /// been away, the likelier it comes up, and whatever ran last time can't come
    /// straight back: random, but no cup waits forever for its turn. The draw is seeded
    /// by the rotation's number, so it's the same on every Mac (you and your friends
    /// are always in the same cup) and the same every time the app opens.
    static func draw(_ n: Int) -> (cup: Int, featured: [String]) {
        func wrap(_ i: Int, _ count: Int) -> Int { ((i % count) + count) % count }
        func fixed(_ k: Int) -> (cup: Int, featured: [String]) {
            (wrap(k, ruleSets.count), featuredPairs[wrap(k, featuredPairs.count)])
        }
        guard n > lastFixed else { return fixed(n) }
        // When each cup and each type last came up, starting from the fixed order.
        var cupSeen = [Int](repeating: 0, count: ruleSets.count)
        var typeSeen: [String: Int] = [:]
        for k in 0...lastFixed {
            let f = fixed(k)
            cupSeen[f.cup] = k
            for type in f.featured { typeSeen[type] = k }
        }
        var result = fixed(lastFixed)
        for k in (lastFixed + 1)...n {
            var rng = SeededGenerator(seed: UInt64(k) &* 0x2545_F491_4F6C_DD1D ^ 0x524F_5441_5449_4F4E)
            // One draw, weighted by how long each has been away (last time = 0).
            // Plain modulo (not `random(in:using:)`, whose algorithm Swift may change)
            // keeps the draw the same across app versions.
            func weighted(_ away: [Int]) -> Int {
                let weights = away.map { max(0, $0) }
                let total = weights.reduce(0, +)
                guard total > 0 else { return 0 }
                var x = Int(rng.next() % UInt64(total))
                for (i, w) in weights.enumerated() {
                    if x < w { return i }
                    x -= w
                }
                return weights.count - 1
            }
            let cup = weighted(cupSeen.map { k - $0 - 1 })
            cupSeen[cup] = k
            var types = TypeChart.allTypes
            var away = types.map { k - (typeSeen[$0] ?? 0) - 1 }
            let i = weighted(away)
            let first = types.remove(at: i)
            away.remove(at: i)
            let second = types[weighted(away)]
            typeSeen[first] = k
            typeSeen[second] = k
            result = (cup, [first, second])
        }
        return result
    }

    static func current(at date: Date = Date(), calendar: Calendar = .current) -> Rotation {
        rotation(number: number(at: date, calendar: calendar), calendar: calendar)
    }

    /// Whole days left including today (1 on the last day).
    static func daysLeft(_ rotation: Rotation, at date: Date = Date(), calendar: Calendar = .current) -> Int {
        let d = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: rotation.end).day ?? 0
        return max(1, d)
    }
}

// MARK: - Judging a party

/// One party member as the rotation sees it.
nonisolated struct RotationMember: Sendable, Equatable {
    /// The battler's id (your Pokémon's UUID string).
    let id: String
    let name: String
    let speciesID: Int
    let types: [String]
}

/// What one clause did to your party.
nonisolated struct RotationEffect: Sendable, Equatable {
    enum Status: Sendable, Equatable {
        /// Someone in your party gets the bonus.
        case bonus
        /// Someone in your party is weakened.
        case penalty
        /// The rule is met without any change (e.g. one legendary under a limit of one).
        case clear
        /// A bonus nobody in your party gets.
        case missed
    }

    let clause: RotationClause
    let status: Status
    /// The members it changes (bonus or penalty), by name.
    let members: [String]
    /// What it means for your party, in a few words.
    let partyLine: String
    /// The same members by id (names can repeat: two Pikachu).
    var memberIDs: [String] = []
}

nonisolated struct RotationVerdict: Sendable, Equatable {
    let rotation: Rotation
    /// Member id → stat change (+0.10 = 10% stronger, −0.15 = 15% weaker), already capped.
    let modifiers: [String: Double]
    let effects: [RotationEffect]

    func modifier(_ id: String) -> Double { modifiers[id] ?? 0 }

    /// The rules that make this member stronger or weaker (the Summary lists them).
    func reasons(for id: String) -> [RotationEffect] {
        effects.filter { ($0.status == .bonus || $0.status == .penalty) && $0.memberIDs.contains(id) }
    }

    /// The party's average change.
    var average: Double {
        modifiers.isEmpty ? 0 : modifiers.values.reduce(0, +) / Double(modifiers.count)
    }
}

nonisolated enum RotationRules {
    // MARK: Who is what

    static func isMythical(_ speciesID: Int) -> Bool { PokemonPool.mythicalIDs.contains(speciesID) }

    /// Legendary and not mythical (rotations count them apart).
    static func isLegendary(_ speciesID: Int) -> Bool {
        PokemonPool.legendaryIDs.contains(speciesID) && !isMythical(speciesID)
    }

    /// The species its line starts from (Charizard → Charmander).
    static func root(of speciesID: Int) -> Int {
        var id = speciesID
        var steps = 0
        while let parent = SpeciesFacts.fact(id)?.parent, parent > 0, steps < 4 {
            id = parent
            steps += 1
        }
        return id
    }

    /// The first partners' lines: every region's Grass, Fire and Water starter.
    static let starterRoots: Set<Int> = Set(StarterCatalog.trios.map(\.id))

    static func isStarter(_ speciesID: Int) -> Bool { starterRoots.contains(root(of: speciesID)) }

    static func belongs(_ speciesID: Int, to group: RotationGroup) -> Bool {
        switch group {
        case .legendary: isLegendary(speciesID)
        case .mythical: isMythical(speciesID)
        case .starter: isStarter(speciesID)
        }
    }

    /// It still has an evolution ahead of it.
    static func canEvolve(_ speciesID: Int) -> Bool { !(SpeciesFacts.children[speciesID] ?? []).isEmpty }

    // MARK: The verdict

    static func judge(_ party: [RotationMember], under rotation: Rotation) -> RotationVerdict {
        var change: [String: Double] = Dictionary(party.map { ($0.id, 0.0) }, uniquingKeysWith: { a, _ in a })
        var effects: [RotationEffect] = []
        func add(_ amount: Double, to members: [RotationMember]) {
            for m in members { change[m.id, default: 0] += amount }
        }
        func names(_ members: [RotationMember]) -> String { listed(members.map(\.name)) }
        func gets(_ members: [RotationMember]) -> String { members.count == 1 ? "gets" : "get" }
        func bonusEffect(_ clause: RotationClause, _ fits: [RotationMember], _ bonus: Double, none: String) -> RotationEffect {
            add(bonus, to: fits)
            return fits.isEmpty
                ? RotationEffect(clause: clause, status: .missed, members: [], partyLine: none)
                : RotationEffect(clause: clause, status: .bonus, members: fits.map(\.name),
                                 partyLine: "\(names(fits)) \(gets(fits)) +\(pct(bonus)).", memberIDs: fits.map(\.id))
        }

        for clause in rotation.clauses {
            switch clause {
            case let .limit(group, fullPower, penalty):
                let members = party.filter { belongs($0.speciesID, to: group) }
                let over = Array(members.dropFirst(fullPower))
                add(-penalty, to: over)
                if !over.isEmpty {
                    effects.append(RotationEffect(clause: clause, status: .penalty, members: over.map(\.name),
                                                  partyLine: "\(names(over)) at −\(pct(penalty)).", memberIDs: over.map(\.id)))
                } else {
                    let line = members.isEmpty ? "No \(group.plural) in your party." : "\(names(members)): full power."
                    effects.append(RotationEffect(clause: clause, status: .clear, members: [], partyLine: line))
                }
            case let .boost(group, bonus):
                effects.append(bonusEffect(clause, party.filter { belongs($0.speciesID, to: group) }, bonus,
                                           none: "No \(group.plural) in your party."))
            case let .legendFree(bonus):
                let rare = party.filter { isLegendary($0.speciesID) || isMythical($0.speciesID) }
                if rare.isEmpty, !party.isEmpty {
                    add(bonus, to: party)
                    effects.append(RotationEffect(clause: clause, status: .bonus, members: party.map(\.name),
                                                  partyLine: "Your whole party gets +\(pct(bonus))!", memberIDs: party.map(\.id)))
                } else {
                    effects.append(RotationEffect(clause: clause, status: .missed, members: [],
                                                  partyLine: party.isEmpty ? "Your party is empty."
                                                      : "\(names(rare)) in your party: no bonus."))
                }
            case let .featured(types, bonus, legendaries):
                let ofType = party.filter { !Set($0.types).isDisjoint(with: types) }
                let fits = legendaries ? ofType : ofType.filter { !isLegendary($0.speciesID) }
                effects.append(bonusEffect(clause, fits, bonus,
                                           none: ofType.isEmpty
                                               ? "No \(listed(types.map(\.capitalized), joiner: "or")) Pokémon in your party."
                                               : "Only legendaries in your party: no bonus."))
            case let .typeUnion(bonus):
                var count: [String: Int] = [:]
                for m in party { for t in Set(m.types) { count[t, default: 0] += 1 } }
                let united = Set(count.filter { $0.value >= 3 }.map(\.key))
                effects.append(bonusEffect(clause, party.filter { !Set($0.types).isDisjoint(with: united) }, bonus,
                                           none: "No type is shared by three of your party."))
            case let .variety(minTypes, bonus):
                let types = Set(party.flatMap(\.types))
                if types.count >= minTypes {
                    add(bonus, to: party)
                    effects.append(RotationEffect(clause: clause, status: .bonus, members: party.map(\.name),
                                                  partyLine: "\(types.count) types: everyone gets +\(pct(bonus))!",
                                                  memberIDs: party.map(\.id)))
                } else {
                    effects.append(RotationEffect(clause: clause, status: .missed, members: [],
                                                  partyLine: "Your party covers \(types.count) type\(types.count == 1 ? "" : "s")."))
                }
            case let .risingStars(bonus):
                effects.append(bonusEffect(clause, party.filter { canEvolve($0.speciesID) }, bonus,
                                           none: "Your whole party is fully evolved."))
            }
        }
        let capped = change.mapValues { min(RotationBalance.maxBonus, max(-RotationBalance.maxPenalty, $0)) }
        return RotationVerdict(rotation: rotation, modifiers: capped, effects: effects)
    }

    // MARK: In battle

    static func stats(_ s: BattleStats, modifier: Double) -> BattleStats {
        guard modifier != 0 else { return s }
        let k = 1 + modifier
        func scale(_ v: Int) -> Int { max(1, Int((Double(v) * k).rounded())) }
        return BattleStats(maxHP: scale(s.maxHP), attack: scale(s.attack), defense: scale(s.defense),
                           spAttack: scale(s.spAttack), spDefense: scale(s.spDefense), speed: scale(s.speed))
    }

    /// A fighter with the rotation's change (its Mega form too). Unchanged at 0.
    static func boosted(_ c: Combatant, modifier: Double) -> Combatant {
        guard modifier != 0 else { return c }
        let mega = c.mega.map { MegaTransform(name: $0.name, types: $0.types, stats: stats($0.stats, modifier: modifier),
                                              spritePath: $0.spritePath) }
        return Combatant(id: c.id, name: c.name, types: c.types, level: c.level,
                         stats: stats(c.stats, modifier: modifier), spritePath: c.spritePath, moves: c.moves, mega: mega,
                         pokemonID: c.pokemonID)
    }

    /// For the automatic gym defenses' estimate.
    static func boosted(_ m: StrengthMon, modifier: Double) -> StrengthMon {
        guard modifier != 0 else { return m }
        var out = StrengthMon(name: m.name, level: m.level, types: m.types, stats: stats(m.stats, modifier: modifier))
        out.offenceBoost = m.offenceBoost
        return out
    }

    // MARK: Words

    /// "15%".
    static func pct(_ v: Double) -> String { "\(Int((abs(v) * 100).rounded()))%" }

    /// "+10%", "−15%", "±0%".
    static func signed(_ v: Double) -> String {
        let n = Int((v * 100).rounded())
        return n > 0 ? "+\(n)%" : n < 0 ? "−\(-n)%" : "±0%"
    }

    /// "A", "A and B", "A, B and C".
    static func listed(_ items: [String], joiner: String = "and") -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        default: return items.dropLast().joined(separator: ", ") + " \(joiner) " + items[items.count - 1]
        }
    }

    /// The rule's short title ("Legendaries: 1", "Featured: Fire & Water").
    static func title(_ clause: RotationClause) -> String {
        switch clause {
        case let .limit(group, n, _): "\(group.title): \(n >= RotationBalance.noLimit ? "any" : "\(n)")"
        case let .boost(group, _): "\(group.title): any"
        case .legendFree: "No-legend bonus"
        case let .featured(types, _, _): "Featured: " + listed(types.map(\.capitalized), joiner: "&")
        case .typeUnion: "Type union"
        case let .variety(n, _): "Variety: \(n)+ types"
        case .risingStars: "Rising stars"
        }
    }

    /// Why the rule changes one Pokémon, in a couple of words (the Summary's line).
    static func reason(_ clause: RotationClause) -> String {
        switch clause {
        case let .limit(group, _, _): "Over the \(group.singular) limit"
        case let .boost(group, _): group.title
        case .legendFree: "No legends in the party"
        case let .featured(types, _, _): "Featured " + listed(types.map(\.capitalized), joiner: "&")
        case .typeUnion: "Type union"
        case .variety: "Variety"
        case .risingStars: "Can still evolve"
        }
    }

    /// The rule in one sentence.
    static func rule(_ clause: RotationClause) -> String {
        switch clause {
        case let .limit(group, n, _) where n >= RotationBalance.noLimit:
            return "Any number of \(group.plural) at full power."
        case let .limit(group, 0, penalty):
            return "\(group.title) may join, but each fights at −\(pct(penalty))."
        case let .limit(group, 1, penalty):
            return "Your first \(group.singular) fights at full power; more at −\(pct(penalty))."
        case let .limit(group, n, penalty):
            return "Your first \(n) \(group.plural) fight at full power; more at −\(pct(penalty))."
        case let .boost(.starter, bonus):
            return "Every starter and its evolutions get +\(pct(bonus))."
        case let .boost(group, bonus):
            return "Bring as many as you like: every \(group.singular) gets +\(pct(bonus))."
        case let .legendFree(bonus):
            return "No legendaries or mythicals in the party: everyone gets +\(pct(bonus))."
        case let .featured(types, bonus, legendaries):
            return "\(listed(types.map(\.capitalized))) Pokémon get +\(pct(bonus))\(legendaries ? "" : ", except legendaries")."
        case let .typeUnion(bonus):
            return "Three or more sharing a type: each of them gets +\(pct(bonus))."
        case let .variety(n, bonus):
            return "A party covering \(n) or more types: everyone gets +\(pct(bonus))."
        case let .risingStars(bonus):
            return "Pokémon that can still evolve get +\(pct(bonus))."
        }
    }

    /// The text box under the Rotation page.
    static func summary(_ verdict: RotationVerdict) -> String {
        let avg = verdict.average
        if verdict.modifiers.isEmpty { return "Add Pokémon to your party to see how this rotation treats it." }
        if avg >= 0.05 { return "This rotation favors your party: \(signed(avg)) on average in trainer battles!" }
        if avg <= -0.03 { return "This rotation is tough on your party: \(signed(avg)) on average. Any party may still battle." }
        return "Your party fights about as usual this rotation (\(signed(avg)) on average)."
    }
}
