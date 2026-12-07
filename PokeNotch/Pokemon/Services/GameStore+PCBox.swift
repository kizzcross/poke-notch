//
//  GameStore+PCBox.swift
//  PokeNotch
//
//  The PC Box's hand, like the games' Move Pokémon: you pick a Pokémon up (from
//  the party tray or the Box) and let go of it somewhere else. Let go on another
//  Pokémon and the two swap; on a free party slot it joins the party; on the Box
//  it goes back to the Box. The partner never leaves the party, and neither does
//  a Pokémon away on an expedition.
//

import Combine
import Foundation

extension GameStore {
    /// What happened when the hand let go.
    enum PCHandResult: Equatable {
        /// It moved (and maybe another one with it).
        case placed
        /// Nothing changed: it went back where it was.
        case putBack
        /// It can't go there: it stays in your hand, and this says why.
        case refused(String)
    }

    /// Lets go of `held` on `target`, a Pokémon in the party tray or the Box, or on
    /// an empty spot (`target` nil): a free party slot when `toParty`, else the Box.
    @discardableResult
    func letGo(_ held: OwnedPokemon, on target: OwnedPokemon?, toParty: Bool) -> PCHandResult {
        if let target {
            guard target.uuid != held.uuid else { return .putBack }
            switch (held.inTeam, target.inTeam) {
            case (true, true):
                // Two party members trade places.
                swapPartyPlaces(held, target)
                return .placed
            case (true, false):
                if let why = staysInParty(held) { return .refused(why) }
                return swapPartyMember(held, for: target) ? .placed : .putBack
            case (false, true):
                if let why = staysInParty(target) { return .refused(why) }
                return swapPartyMember(target, for: held) ? .placed : .putBack
            case (false, false):
                // The Box keeps its order: nothing to move.
                return .putBack
            }
        }
        if toParty {
            if held.inTeam {
                moveToPartyEnd(held)
                return .placed
            }
            guard !isTeamFull else {
                return .refused("Your party is full. Drop \(held.displayName) on the one that goes to the Box.")
            }
            return setInTeam(held, true) ? .placed : .putBack
        }
        guard held.inTeam else { return .putBack }
        if let why = staysInParty(held) { return .refused(why) }
        return setInTeam(held, false) ? .placed : .putBack
    }

    /// Why a party member can't go to the Box (nil if it can).
    func staysInParty(_ mon: OwnedPokemon) -> String? {
        if mon.isActive { return "\(mon.displayName) is your partner and stays in the party." }
        if mon.expeditionID != nil { return "\(mon.displayName) is away on an expedition." }
        return nil
    }

    /// Two party members trade places in the party's order.
    func swapPartyPlaces(_ a: OwnedPokemon, _ b: OwnedPokemon) {
        var ids = teamMembers().map(\.uuid)
        guard let i = ids.firstIndex(of: a.uuid), let j = ids.firstIndex(of: b.uuid), i != j else { return }
        ids.swapAt(i, j)
        extras.update { $0.teamOrder = ids }
        objectWillChange.send()
    }

    /// A party member moves to the party's last place.
    private func moveToPartyEnd(_ mon: OwnedPokemon) {
        var ids = teamMembers().map(\.uuid)
        guard let i = ids.firstIndex(of: mon.uuid), i != ids.count - 1 else { return }
        ids.remove(at: i)
        ids.append(mon.uuid)
        extras.update { $0.teamOrder = ids }
        objectWillChange.send()
    }
}
