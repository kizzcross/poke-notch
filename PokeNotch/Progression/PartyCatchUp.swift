//
//  PartyCatchUp.swift
//  PokeNotch
//
//  Keeps the party levelling together. A Pokémon below the party's level gets more
//  EXP, so a newcomer at Lv 1 in a Lv 50 party isn't stuck at the bottom forever:
//
//  - Work EXP (typing, commits): the partner earns it, the rest of the party gets a
//    share (TeamBonus.sharedXPFraction). Members below the party multiply that share,
//    up to ×3 for one far behind.
//  - Battle EXP: on top of the battle's EXP, a member below the party closes part of
//    the gap in one go ("gained a boosted 4,200 Exp. Points!"), a quarter per win.
//
//  "The party's level" for one member = the average level of the OTHER members, or
//  the partner's level when that's higher. Pure value logic, unit tested.
//

import Foundation

nonisolated enum PartyCatchUp {
    /// Work EXP: +4% share per level below the party…
    static let workPerLevel = 0.04
    /// …up to +200% (×3) for a member far behind.
    static let workCap = 2.0
    /// Battle EXP: the share of the EXP gap to the party's level a member closes per win…
    static let battleWinShare = 0.25
    /// …and per loss (it still learned something).
    static let battleLossShare = 0.08

    /// The level `member` is measured against: the other members' average level, or
    /// `partnerLevel` when that's higher. Nil when there's nobody to catch up with.
    static func referenceLevel(others: [Int], partnerLevel: Int? = nil) -> Int? {
        let average: Int? = others.isEmpty
            ? nil
            : Int((Double(others.reduce(0, +)) / Double(others.count)).rounded())
        switch (average, partnerLevel) {
        case let (a?, p?): return max(a, p)
        case let (a?, nil): return a
        case let (nil, p?): return p
        default: return nil
        }
    }

    /// The other members' levels as seen by `member` (party = every member's level).
    static func others<ID: Equatable>(of member: ID, in party: [(id: ID, level: Int)]) -> [Int] {
        party.filter { $0.id != member }.map(\.level)
    }

    /// Work EXP: what a member's share is multiplied by (1 at or above the party).
    static func workFactor(reference: Int?, level: Int) -> Double {
        guard let reference else { return 1 }
        let gap = max(0, reference - level)
        return 1 + min(workCap, workPerLevel * Double(gap))
    }

    /// Battle EXP: the boosted total for a member (`base` = what everyone got). Below
    /// the party it closes part of the EXP gap, never passing the party's level on
    /// the boost alone; at or above the party it's just `base`.
    static func battleEXP(base: Int, reference: Int?, level: Int, currentXP: Int, won: Bool,
                          levels: LevelService = LevelService()) -> Int {
        let base = max(0, base)
        guard let reference, reference > level, level < levels.maxLevel else { return base }
        let have = levels.cumulativeXP(toReach: level) + max(0, currentXP)
        let gap = levels.cumulativeXP(toReach: min(reference, levels.maxLevel)) - have
        guard gap > 0 else { return base }
        let share = won ? battleWinShare : battleLossShare
        let boosted = base + Int((Double(gap) * share).rounded())
        return min(boosted, max(base, gap))
    }

    /// The results-screen lines for members who got a boost, in the games' words
    /// ("Pichu gained a boosted 5080 Exp. Points!"). At most two names, then a total.
    static func boostLines(_ boosted: [(name: String, exp: Int)], won: Bool) -> [String] {
        guard !boosted.isEmpty else { return [] }
        let end = won ? "!" : "."
        if boosted.count <= 2 {
            return boosted.map { "\($0.name) gained a boosted \($0.exp) Exp. Points\(end)" }
        }
        let first = boosted[0]
        return ["\(first.name) gained a boosted \(first.exp) Exp. Points\(end)",
                "\(boosted.count - 1) more caught up with your party with boosted Exp. Points\(end)"]
    }
}
