//
//  GameStore+Rotation.swift
//  PokeNotch
//
//  The current rotation applied to your party: the Party screen shows it, and every
//  trainer battle (gyms, League, Tower, trainers, challengers, Worlds, friends)
//  fights with it. Raids are productivity battles and don't use it.
//

import Foundation

extension GameStore {
    func currentRotation(now: Date = Date()) -> Rotation { RotationCalendar.current(at: now) }

    /// How the rotation sees these Pokémon (party order matters: the first ones under
    /// a limit fight at full power).
    func rotationMembers(_ mons: [OwnedPokemon]) -> [RotationMember] {
        mons.map { RotationMember(id: $0.uuid.uuidString, name: $0.displayName, speciesID: $0.speciesID, types: $0.types) }
    }

    /// The rotation's verdict on your party right now.
    func rotationVerdict(now: Date = Date()) -> RotationVerdict {
        RotationRules.judge(rotationMembers(teamMembers()), under: currentRotation(now: now))
    }

    /// Your fighters with the rotation's change (each by its place in the party).
    func withRotation(_ players: [Combatant], now: Date = Date()) -> [Combatant] {
        let verdict = rotationVerdict(now: now)
        return players.map { RotationRules.boosted($0, modifier: verdict.modifier($0.id)) }
    }
}
