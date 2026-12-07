//
//  GameStore+BattleEXP.swift
//  PokeNotch
//
//  Battle EXP for everyone who fought: the battle's EXP each, and a boost for any
//  Pokémon below the party's level so it catches up (PartyCatchUp).
//

import Foundation

extension GameStore {
    /// Gives `base` EXP to each of `members` (boosted for those below the party) and
    /// returns the results lines for the boosted ones. Levels are read before any
    /// EXP is given, so the order of `members` doesn't matter.
    @discardableResult
    func grantBattleEXP(_ base: Int, to members: [OwnedPokemon], won: Bool) -> [String] {
        guard base > 0, !members.isEmpty else { return [] }
        let team = teamMembers()
        let party = team.map { (id: $0.uuid, level: $0.level) }
        let partnerLevel = team.first(where: \.isActive)?.level
        var plan: [(mon: OwnedPokemon, exp: Int)] = []
        for mon in members {
            // A member outside the party (a Box Pokémon in a lineup) is measured
            // against the whole party.
            let others = PartyCatchUp.others(of: mon.uuid, in: party)
            let reference = PartyCatchUp.referenceLevel(others: others, partnerLevel: mon.isActive ? nil : partnerLevel)
            plan.append((mon, PartyCatchUp.battleEXP(base: base, reference: reference, level: mon.level,
                                                     currentXP: mon.currentXP, won: won)))
        }
        for entry in plan { xp.grant(xp: entry.exp, to: entry.mon) }
        let boosted = plan.filter { $0.exp > base }.map { (name: $0.mon.displayName, exp: $0.exp) }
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
