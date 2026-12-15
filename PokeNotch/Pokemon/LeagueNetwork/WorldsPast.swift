//
//  WorldsPast.swift
//  PokeNotch
//
//  The World Championships before yours. You just got here, but Cynthia, Leon and
//  the rest have been at it for years: two years of championships, one a month,
//  played with the same rules (the 16 strongest of the month, the same bracket, the
//  same odds), so their profiles have titles, finals, MVPs and a record to defend.
//  You and your rivals have no past there.
//
//  Nothing of it is in the save but a seed and the month it stops: the same seed
//  always plays the same championships, so it's worked out once per launch.
//

import Foundation

/// Where a save's past comes from.
nonisolated struct WorldsPastInfo: Codable, Sendable, Equatable {
    var seed: Int
    /// The first championship of this save: the past is the months before it.
    var until: String

    init(seed: Int, until: String) {
        self.seed = seed; self.until = until
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seed = c.value(.seed, or: 1)
        until = try c.decode(String.self, forKey: .until)
    }
}

/// The championships played before yours.
nonisolated struct WorldsPast: Sendable {
    /// Oldest first, every battle decided, with box scores.
    var editions: [WorldsEdition] = []
    var results: [WorldsResult] = []
    /// Newest first.
    var mvps: [WorldsMVP] = []
    /// Newest first.
    var champions: [WorldsChampion] = []

    /// Two years of them.
    static let months = 24

    /// How much a trainer's month can lift or sink them in the ranking.
    static let form = 350

    /// The championships before `info.until`.
    static func make(_ info: WorldsPastInfo) -> WorldsPast {
        var past = WorldsPast()
        for back in stride(from: months, through: 1, by: -1) {
            var id = info.until
            for _ in 0..<back { id = WorldsCircuit.previous(id) }
            let seed = Int(truncatingIfNeeded: WorldsCircuit.stableHash("\(info.seed)|past|\(id)") & 0x7FFF_FFFF)
            var edition = WorldsEdition(id: id, seed: seed, entrants: field(id, seed: info.seed))
            guard edition.entrants.count == WorldsRules.size else { continue }
            for round in WorldsRound.allCases {
                for match in edition.matches(round) where match.winner == nil {
                    edition.decide(match, winner: WorldsRules.winner(match, seed: seed))
                }
            }
            for match in WorldsRound.allCases.flatMap(edition.matches) {
                guard let winner = match.winner else { continue }
                let key = WorldsEdition.key(match)
                edition.boxes[key] = WorldsStats.simulated(winner: winner, a: (match.a.id, team(match.a)),
                                                           b: (match.b.id, team(match.b)), seed: seed, key: key)
            }
            guard let champion = edition.champion else { continue }
            let line = WorldsStats.mvp(edition)
            past.editions.append(edition)
            past.results += WorldsStats.results(edition, qualifier: nil, mvp: line)
            if let line {
                past.mvps.insert(WorldsMVP(edition: id, trainer: champion.id, trainerName: champion.name, sprite: champion.sprite,
                                           line: line), at: 0)
            }
            past.champions.insert(WorldsChampion(id: id, name: champion.name, sprite: champion.sprite, title: champion.title,
                                                 isYou: false), at: 0)
        }
        return past
    }

    /// A League member's own team (the same one they bring now).
    static func team(_ e: WorldsEntrant) -> [Int] {
        guard let region = GymRegion(rawValue: e.region) else { return [] }
        return LeagueHierarchy.npc(e.id, in: region)?.roster ?? []
    }

    /// That month's 16: every League member of every region, by rank and rating,
    /// give or take their form that month. Someone in two seats plays once.
    static func field(_ id: String, seed: Int) -> [WorldsEntrant] {
        var rows: [WorldRanking.Row] = []
        for region in GymRegion.allCases {
            for npc in LeagueHierarchy.npcs(region) {
                let hash = WorldsCircuit.stableHash("\(seed)|form|\(id)|\(npc.id)")
                let swing = Int(hash % UInt64(form * 2 + 1)) - form
                rows.append(WorldRanking.Row(id: npc.id, name: npc.name, sprite: npc.sprite, region: region, rank: npc.rank,
                                             score: WorldRanking.score(rank: npc.rank, rating: npc.baseRating + swing,
                                                                       bonus: region.levelOffset),
                                             isPlayer: false, title: "\(region.name) \(npc.rank.title)"))
            }
        }
        rows.sort { $0.score != $1.score ? $0.score > $1.score : $0.id < $1.id }
        var names = Set<String>()
        var field: [WorldsEntrant] = []
        for var row in rows where field.count < WorldsRules.size && names.insert(row.name).inserted {
            row.position = field.count + 1
            field.append(WorldsEntrant(row))
        }
        return field
    }
}
