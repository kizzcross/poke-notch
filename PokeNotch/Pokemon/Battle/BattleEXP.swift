//
//  BattleEXP.swift
//  PokeNotch
//
//  Who earns what in a battle, like Pokémon X & Y. Each foe that faints pays the
//  party right then (XYExperience):
//
//  - every Pokémon of yours that was out while that foe was out (and hasn't
//    fainted) gets its full share;
//  - the rest of the party gets half, thanks to the Exp. Share;
//  - a fainted Pokémon gets nothing, and a Lv. 100 one has nothing left to gain.
//
//  The ledger follows the battle's events and keeps where each member stands, so the
//  narration ("Pikachu grew to Lv. 12!") and the window after the battle show the
//  same numbers the save gets. Pure value logic, unit tested.
//

import Foundation

/// One of your party, as the battle's EXP sees it.
nonisolated struct BattleEXPMember: Identifiable, Equatable, Sendable {
    /// Its uuid string: the same id as its fighter, when it fights.
    let id: String
    let name: String
    let pokemonID: Int
    let spritePath: String?
    let level: Int
    let currentXP: Int
    let growth: GrowthRate
    /// 2 hearts of affection or more: ×1.2, like X & Y's Pokémon-Amie.
    var affectionate = false
}

/// Where a member's level bar stands.
nonisolated struct EXPStanding: Equatable, Sendable {
    var level: Int
    var currentXP: Int

    /// How full its bar is (full at the top level).
    func fraction(levels: LevelService = LevelService()) -> Double {
        guard level < levels.maxLevel else { return 1 }
        return min(1, max(0, Double(currentXP) / Double(max(1, levels.xpToNext(level: level)))))
    }
}

/// What one fainted foe paid.
nonisolated struct EXPBatch: Equatable, Sendable {
    struct Gain: Equatable, Sendable {
        let id: String
        let points: Int
        /// It fought the foe (full share); otherwise the Exp. Share's half.
        let fought: Bool
        let from: EXPStanding
        let to: EXPStanding
        var levelsGained: Int { to.level - from.level }
    }

    let foeName: String
    let gains: [Gain]
}

/// A battle's EXP from start to end: who was out against whom, and the batches.
nonisolated struct BattleEXPLedger: Sendable {
    let roster: [BattleEXPMember]
    /// Your battle team's ids, by team index.
    let fighters: [String]
    private(set) var playerOut: Int
    private(set) var foeOut: Int
    /// Foe index → your team indices that were out against it.
    private(set) var faced: [Int: Set<Int>] = [:]
    /// Your team indices that fainted.
    private(set) var fainted: Set<Int>
    private(set) var standing: [String: EXPStanding]
    private(set) var batches: [EXPBatch] = []
    private let levels: LevelService

    init(roster: [BattleEXPMember], fighters: [String], playerOut: Int = 0, foeOut: Int = 0,
         fainted: Set<Int> = [], levels: LevelService = LevelService()) {
        self.roster = roster
        self.fighters = fighters
        self.playerOut = playerOut
        self.foeOut = foeOut
        self.fainted = fainted
        self.levels = levels
        standing = Dictionary(roster.map { ($0.id, EXPStanding(level: $0.level, currentXP: $0.currentXP)) },
                              uniquingKeysWith: { a, _ in a })
        meet()
    }

    /// Where each member started (before the battle).
    func start(of id: String) -> EXPStanding? {
        roster.first { $0.id == id }.map { EXPStanding(level: $0.level, currentXP: $0.currentXP) }
    }

    /// Exp. Points each member earned in the whole battle.
    var totals: [String: Int] {
        batches.reduce(into: [:]) { out, batch in
            for gain in batch.gains { out[gain.id, default: 0] += gain.points }
        }
    }

    /// One of yours came out (switch, send-out after a faint, dragged out).
    mutating func playerSent(_ index: Int) {
        playerOut = index
        meet()
    }

    /// One of the foe's came out.
    mutating func foeSent(_ index: Int) {
        foeOut = index
        meet()
    }

    mutating func playerFainted(_ index: Int) {
        fainted.insert(index)
    }

    /// The foe at `index` fainted: pays the party and returns what it paid (nil when
    /// nobody could gain anything).
    @discardableResult
    mutating func foeFainted(_ index: Int, name: String, yield: Int, level: Int) -> EXPBatch? {
        let fought = Set((faced[index] ?? []).filter { !fainted.contains($0) && fighters.indices.contains($0) }
                            .map { fighters[$0] })
        let down = Set(fainted.filter { fighters.indices.contains($0) }.map { fighters[$0] })
        var gains: [EXPBatch.Gain] = []
        for member in roster where !down.contains(member.id) {
            guard let from = standing[member.id], from.level < levels.maxLevel else { continue }
            let points = XYExperience.points(foeYield: yield, foeLevel: level, fought: fought.contains(member.id),
                                             affectionate: member.affectionate)
            let gain = EXPBridge.add(points, level: from.level, currentXP: from.currentXP,
                                     growth: member.growth, levels: levels)
            let to = EXPStanding(level: gain.level, currentXP: gain.currentXP)
            standing[member.id] = to
            gains.append(EXPBatch.Gain(id: member.id, points: points, fought: fought.contains(member.id), from: from, to: to))
        }
        guard !gains.isEmpty else { return nil }
        let batch = EXPBatch(foeName: name, gains: gains)
        batches.append(batch)
        return batch
    }

    /// The one out now has met the foe out now.
    private mutating func meet() {
        faced[foeOut, default: []].insert(playerOut)
    }
}

/// One row of the window after the battle.
nonisolated struct BattleEXPResult: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let pokemonID: Int
    let spritePath: String?
    let from: EXPStanding
    let to: EXPStanding
    let points: Int
    /// Fainted in the battle (it earned nothing after that).
    let fainted: Bool

    var levelsGained: Int { to.level - from.level }

    /// The party in order, with what each earned (0 for the ones that earned nothing).
    static func rows(_ ledger: BattleEXPLedger) -> [BattleEXPResult] {
        let totals = ledger.totals
        let down = Set(ledger.fainted.filter { ledger.fighters.indices.contains($0) }.map { ledger.fighters[$0] })
        return ledger.roster.map { member in
            let from = EXPStanding(level: member.level, currentXP: member.currentXP)
            return BattleEXPResult(id: member.id, name: member.name, pokemonID: member.pokemonID,
                                   spritePath: member.spritePath, from: from, to: ledger.standing[member.id] ?? from,
                                   points: totals[member.id] ?? 0, fainted: down.contains(member.id))
        }
    }
}
