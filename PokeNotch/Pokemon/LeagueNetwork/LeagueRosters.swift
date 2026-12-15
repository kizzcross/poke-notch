//
//  LeagueRosters.swift
//  PokeNotch
//
//  A League trainer's two teams. The first time you face a Gym Leader, the Elite
//  Four or a Champion, they bring the team from their own game. After you beat them
//  (gym rematches, the League again once you hold its title) and in the League
//  Network they bring their League team: six Pokémon of their type, fully evolved,
//  their ace last. Outside Galar that ace Mega Evolves: their own Pokémon when one
//  can (Falkner's Pidgeot, Cynthia's Garchomp), else one of their type picked for
//  them. Galar's trainers keep their own ace, which Dynamaxes.
//
//  Pure value logic, offline — unit tested.
//

import Foundation

nonisolated enum LeagueRosters {
    static let size = 6

    /// The newest Pokédex number a region's trainers pick from when filling a team.
    static func lastSpeciesID(_ region: GymRegion) -> Int {
        switch region {
        case .kanto: 151
        case .johto: 251
        case .hoenn: 386
        case .sinnoh: 493
        case .unova: 649
        case .kalos: 721
        case .galar: 898
        case .paldea: 1025
        }
    }

    /// `type`s known offline: the Mega species' and the League pool's.
    static func types(of id: Int) -> [String]? { MegaRules.baseTypes[id] ?? LeaguePool.types(of: id) }

    /// The last form `id` evolves into, up to `maxID` (the trainer's region: Raihan's
    /// Duraludon stays a Duraludon in Galar). A branch takes the one of `type` when
    /// known, else the lowest number (Kirlia → Gardevoir). Regional-only evolutions
    /// are skipped.
    static func finalForm(_ id: Int, type: String?, maxID: Int = .max) -> Int {
        var current = id
        var seen: Set<Int> = [id]
        while true {
            let next = (SpeciesFacts.children[current] ?? []).filter {
                $0 <= maxID && SpeciesFacts.fact($0)?.parentForm == nil
            }
            guard !next.isEmpty else { return current }
            let pick = next.first { child in type.map { types(of: child)?.contains($0) == true } ?? false } ?? next[0]
            guard seen.insert(pick).inserted else { return current }
            current = pick
        }
    }

    /// A Pokémon of `type` that Mega Evolves, for a trainer whose team has none: no
    /// legendaries, preferably from their region's Pokédex or before.
    static func megaAce(type: String, region: GymRegion, excluding: [Int], rng: inout SeededGenerator) -> Int? {
        let banned = PokemonPool.legendaryIDs.union(PokemonPool.mythicalIDs)
        let all = MegaRules.species.filter { MegaRules.canMega($0, ofType: type) && !banned.contains($0) && !excluding.contains($0) }.sorted()
        let local = all.filter { $0 <= lastSpeciesID(region) }
        let pool = local.isEmpty ? all : local
        guard !pool.isEmpty else { return nil }
        return pool[Int(rng.next() % UInt64(pool.count))]
    }

    /// The trainer's League team (see the top of the file). Same team every time for
    /// the same `seed` (their id).
    static func upgraded(roster: [Int], type: String, region: GymRegion, seed: String) -> [Int] {
        var rng = SeededGenerator(seed: stableSeed(seed))
        var team: [Int] = []
        for id in roster {
            let final = finalForm(id, type: type, maxID: lastSpeciesID(region))
            if !team.contains(final) { team.append(final) }
        }
        let ace: Int?
        if region == .galar {
            ace = team.last
        } else {
            ace = team.last { MegaRules.canMega($0, ofType: type) }
                ?? megaAce(type: type, region: region, excluding: team, rng: &rng)
                ?? team.last
        }
        if let ace { team.removeAll { $0 == ace } }
        let room = size - (ace == nil ? 0 : 1)
        // The weakest of their originals make room first.
        if team.count > room { team = Array(team.suffix(room)) }
        // Then more of their type from the League pool, their region's first.
        let candidates = LeaguePool.all.map(\.id).filter {
            types(of: $0)?.contains(type) == true && !team.contains($0) && $0 != ace
        }
        let local = candidates.filter { $0 <= lastSpeciesID(region) }
        // A type the pool runs short of: other Pokémon of it that Mega Evolve.
        let banned = PokemonPool.legendaryIDs.union(PokemonPool.mythicalIDs)
        let more = MegaRules.species.filter {
            MegaRules.canMega($0, ofType: type) && !banned.contains($0) && !candidates.contains($0) && !team.contains($0) && $0 != ace
        }.sorted()
        for pool in [local, candidates.filter { !local.contains($0) }, more] {
            var left = pool
            while team.count < room, !left.isEmpty {
                team.append(left.remove(at: Int(rng.next() % UInt64(left.count))))
            }
        }
        return team + (ace.map { [$0] } ?? [])
    }

    /// A stable number for a trainer's id (FNV-1a), so their team never changes.
    static func stableSeed(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        return hash
    }

    /// `gym` with its leader's League team.
    static func rematch(_ gym: Gym) -> Gym {
        Gym(region: gym.region, leader: gym.leader, type: gym.type, badge: gym.badge, aceLevel: gym.aceLevel,
            roster: upgraded(roster: gym.roster, type: gym.type, region: gym.region, seed: gym.id),
            title: gym.title, fixedLevel: gym.fixedLevel, plainArena: gym.plainArena, scenery: gym.scenery)
    }
}
