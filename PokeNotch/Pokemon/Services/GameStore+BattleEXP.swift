//
//  GameStore+BattleEXP.swift
//  PokeNotch
//
//  Battle EXP for everyone who fought, scaled by each one's level against the
//  foe's like Black & White (PartyCatchUp): more below the foe, less above it.
//

import Foundation

extension GameStore {
    /// Gives each of `members` the battle's EXP scaled to its level against
    /// `foeLevel` (`base` = what a Pokémon at the foe's level gets) and returns the
    /// results lines for the ones well below it. Levels are read before any EXP is
    /// given, so the order of `members` doesn't matter.
    @discardableResult
    func grantBattleEXP(_ base: Int, to members: [OwnedPokemon], won: Bool, foeLevel: Int?) -> [String] {
        guard base > 0, !members.isEmpty else { return [] }
        let plan = members.map { mon in
            (mon: mon, exp: PartyCatchUp.battleEXP(base: base, foeLevel: foeLevel, level: mon.level))
        }
        for entry in plan { xp.grant(xp: entry.exp, to: entry.mon) }
        let line = Double(base) * PartyCatchUp.boostLineFactor
        let boosted = plan.filter { Double($0.exp) >= line }.map { (name: $0.mon.displayName, exp: $0.exp) }
        return PartyCatchUp.boostLines(boosted, won: won)
    }
}

extension Array where Element == String {
    /// The results pages with `lines` right after the page that hands out the EXP
    /// (at the end when there's none).
    func insertingAfterEXP(_ lines: [String]) -> [String] {
        guard !lines.isEmpty else { return self }
        guard let i = firstIndex(where: { $0.contains("Exp. Points") }) else { return self + lines }
        var out = self
        out.insert(contentsOf: lines, at: i + 1)
        return out
    }
}
