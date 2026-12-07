//
//  PartyCatchUp.swift
//  PokeNotch
//
//  Keeps the party levelling together the way the games do, without letting it run
//  away (a 25%-of-the-gap boost per win took a Lv 42 to Lv 70 in one day):
//
//  - Battle EXP: Black & White's scaled formula. A Pokémon below the foe's level
//    gets more, one above it gets less: base × ((2·foe + 10) / (foe + mine + 10))^2.5.
//    ×1 at the foe's level, ×1.45 for a Lv 42 against a Lv 60, ×4.4 for a Lv 1
//    against a Lv 50, and ×0.8 for a Lv 70 against a Lv 60.
//  - Work EXP (typing, commits): the partner earns it and the rest of the party
//    gets half, like the Exp. Share (XPService.sharedFraction). A member below the
//    party gets the same scaling against the party's level, up to ×2: never more
//    than the partner itself.
//
//  "The party's level" for one member = the average level of the OTHER members, or
//  the partner's level when that's higher. Pure value logic, unit tested.
//

import Foundation

nonisolated enum PartyCatchUp {
    /// Work EXP: a member far behind gets at most twice its share (= the partner's EXP).
    static let workCap = 2.0
    /// The results screen names a Pokémon whose battle EXP is at least this many
    /// times what a Pokémon at the foe's level got.
    static let boostLineFactor = 1.25

    /// Black & White's level scaling: ((2·foe + 10) / (foe + mine + 10))^2.5.
    static func levelScale(foeLevel: Int, level: Int) -> Double {
        let foe = Double(max(1, foeLevel))
        let mine = Double(max(1, level))
        return pow((2 * foe + 10) / (foe + mine + 10), 2.5)
    }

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

    /// Work EXP: what a member's share is multiplied by. 1 at or above the party;
    /// below it, the battles' scaling against the party's level, up to `workCap`.
    static func workFactor(reference: Int?, level: Int) -> Double {
        guard let reference, reference > level else { return 1 }
        return min(workCap, levelScale(foeLevel: reference, level: level))
    }

    /// Battle EXP for one fighter at `level`. `base` is what a Pokémon at the foe's
    /// level gets; nil `foeLevel` (no foe to measure against) gives just `base`.
    static func battleEXP(base: Int, foeLevel: Int?, level: Int) -> Int {
        guard base > 0 else { return 0 }
        guard let foeLevel else { return base }
        return max(1, Int((Double(base) * levelScale(foeLevel: foeLevel, level: level)).rounded()))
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
                "\(boosted.count - 1) more gained boosted Exp. Points\(end)"]
    }
}
