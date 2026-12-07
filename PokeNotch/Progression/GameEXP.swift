//
//  GameEXP.swift
//  PokeNotch
//
//  Battle EXP exactly like Pokémon X & Y:
//
//  - Each foe that faints is worth (a · b · L) / (7 · s) Exp. Points: b = its
//    species' base experience yield, L = its level, a = 1.5 in a trainer battle,
//    s = 1 for each Pokémon that fought it and 2 for the rest of the party (the
//    Exp. Share), ×1.2 for a Pokémon with 2 hearts of affection or more.
//  - The receiver's level doesn't change the amount (no scaling in Gen 6): a low
//    level catches up because its species' growth curve (Slow, Medium Fast…) needs
//    far fewer points for its next level.
//
//  The app keeps its own, gentler level bar (LevelService: what typing and commits
//  fill). EXPBridge converts: a Pokémon gains exactly the levels (and part of a
//  level) these points give it in X & Y, and the screens show X & Y's numbers.
//  Pure value logic, unit tested.
//

import Foundation

/// The games' six growth curves: Exp. Points needed to reach each level.
nonisolated enum GrowthRate: Int, Sendable, CaseIterable {
    case slow = 1, mediumFast = 2, fast = 3, mediumSlow = 4, erratic = 5, fluctuating = 6

    /// Total Exp. Points a Pokémon at `level` has at the start of it (Lv 1 = 0).
    func total(at level: Int) -> Int {
        let n = min(100, level)
        guard n > 1 else { return 0 }
        let cube = n * n * n
        switch self {
        case .slow: return 5 * cube / 4
        case .mediumFast: return cube
        case .fast: return 4 * cube / 5
        case .mediumSlow: return 6 * cube / 5 - 15 * n * n + 100 * n - 140
        case .erratic:
            if n <= 50 { return cube * (100 - n) / 50 }
            if n <= 68 { return cube * (150 - n) / 100 }
            if n <= 98 { return cube * ((1911 - 10 * n) / 3) / 500 }
            return cube * (160 - n) / 100
        case .fluctuating:
            if n <= 15 { return cube * ((n + 1) / 3 + 24) / 50 }
            if n <= 36 { return cube * (n + 14) / 50 }
            return cube * (n / 2 + 32) / 50
        }
    }
}

/// Each Pokémon's base experience yield and growth curve (ExpYieldData).
nonisolated enum ExpYield {
    private static let table: [Int: (yield: Int, species: Int)] = {
        var out: [Int: (yield: Int, species: Int)] = [:]
        for line in ExpYieldData.yields.split(separator: "\n") {
            let parts = line.split(separator: " ").compactMap { Int($0) }
            guard parts.count >= 2 else { continue }
            out[parts[0]] = (parts[1], parts.count > 2 ? parts[2] : parts[0])
        }
        return out
    }()
    private static let growthDigits = Array(ExpYieldData.growth)

    /// What it's worth when it faints. Unknown ones count as a middling 100.
    static func baseYield(pokemonID: Int) -> Int { table[pokemonID]?.yield ?? 100 }

    /// Its species' growth curve (a form grows like its species).
    static func growth(pokemonID: Int) -> GrowthRate {
        let species = table[pokemonID]?.species ?? pokemonID
        guard species >= 1, species <= growthDigits.count,
              let digit = Int(String(growthDigits[species - 1])) else { return .mediumFast }
        return GrowthRate(rawValue: digit) ?? .mediumFast
    }
}

/// X & Y's EXP formula.
nonisolated enum XYExperience {
    /// The share for the party members that didn't fight (the Exp. Share): half.
    static let expShareDivisor = 2.0
    /// a: a trainer's Pokémon is worth 1.5 times a wild one.
    static let trainerBonus = 1.5
    /// f: 2 hearts of affection or more (Pokémon-Amie in X & Y).
    static let affectionBonus = 1.2
    static let affectionHearts = 2

    /// Exp. Points one Pokémon gets for a foe that fainted.
    static func points(foeYield: Int, foeLevel: Int, trainer: Bool = true,
                       fought: Bool, affectionate: Bool = false) -> Int {
        var exp = Double(max(0, foeYield) * max(1, foeLevel)) / 7
        if !fought { exp /= expShareDivisor }
        if trainer { exp *= trainerBonus }
        if affectionate { exp *= affectionBonus }
        return max(1, Int(exp))
    }
}

/// Between the games' Exp. Points and the app's own level bar.
nonisolated enum EXPBridge {
    /// The Exp. Points a Pokémon has, as X & Y would count them: the start of its
    /// level on its curve plus how far along the bar it is.
    static func points(level: Int, currentXP: Int, growth: GrowthRate,
                       levels: LevelService = LevelService()) -> Int {
        guard level < levels.maxLevel else { return growth.total(at: levels.maxLevel) }
        let start = growth.total(at: level)
        let span = growth.total(at: level + 1) - start
        let fraction = min(1, max(0, Double(currentXP) / Double(max(1, levels.xpToNext(level: level)))))
        return start + Int(fraction * Double(span))
    }

    /// Exp. Points still needed for its next level (0 at the top).
    static func toNextLevel(level: Int, currentXP: Int, growth: GrowthRate,
                            levels: LevelService = LevelService()) -> Int {
        guard level < levels.maxLevel else { return 0 }
        return max(0, growth.total(at: level + 1) - points(level: level, currentXP: currentXP, growth: growth, levels: levels))
    }

    struct Gain: Equatable, Sendable {
        var level: Int
        var currentXP: Int
        /// The same gain on the app's own bar (for totalXP).
        var appXP: Int
        var levelsGained: Int
    }

    /// Adds `points` Exp. Points: the levels X & Y would give, then the same part of
    /// the next level on the app's bar.
    static func add(_ points: Int, level: Int, currentXP: Int, growth: GrowthRate,
                    levels: LevelService = LevelService()) -> Gain {
        guard points > 0, level < levels.maxLevel else {
            return Gain(level: level, currentXP: currentXP, appXP: 0, levelsGained: 0)
        }
        let total = self.points(level: level, currentXP: currentXP, growth: growth, levels: levels) + points
        var newLevel = level
        while newLevel < levels.maxLevel, total >= growth.total(at: newLevel + 1) { newLevel += 1 }
        var newXP = 0
        if newLevel < levels.maxLevel {
            let start = growth.total(at: newLevel)
            let span = max(1, growth.total(at: newLevel + 1) - start)
            newXP = Int(Double(total - start) / Double(span) * Double(levels.xpToNext(level: newLevel)))
            if newLevel == level { newXP = max(newXP, currentXP) }
        }
        let before = levels.cumulativeXP(toReach: level) + currentXP
        let after = levels.cumulativeXP(toReach: newLevel) + newXP
        return Gain(level: newLevel, currentXP: newXP, appXP: max(0, after - before), levelsGained: newLevel - level)
    }

    /// The Exp. Points that `appXP` on the app's bar is worth to a Pokémon (its
    /// partner's work, which the rest of the party shares). At the top level it's
    /// measured on the last level's bar.
    static func points(forAppXP appXP: Int, level: Int, currentXP: Int, growth: GrowthRate,
                       levels: LevelService = LevelService()) -> Int {
        guard appXP > 0 else { return 0 }
        let level = min(level, levels.maxLevel - 1)
        let currentXP = level < levels.maxLevel - 1 ? currentXP : 0
        let after = levels.apply(xp: appXP, level: level, currentXP: currentXP)
        let reached = points(level: after.level, currentXP: after.currentXP, growth: growth, levels: levels)
        return max(0, reached - points(level: level, currentXP: currentXP, growth: growth, levels: levels))
    }
}
