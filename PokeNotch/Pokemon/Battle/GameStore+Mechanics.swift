//
//  GameStore+Mechanics.swift
//  PokeNotch
//
//  The World Coronation rule in your trainer battles: the special mechanic you
//  picked on the Party screen (Mega Evolution, Dynamax or a Z-Move) is the one your
//  partner uses; Galar's trainers Dynamax their ace and everyone else Mega Evolves
//  as before; against Leon, everything goes. The rules are in Dynamax.swift.
//

import Combine
import Foundation

extension GameStore {
    /// The special mechanic you picked.
    var battleMechanic: BattleMechanic { extras.state.battleMechanic }

    func setBattleMechanic(_ mechanic: BattleMechanic) {
        guard mechanic != battleMechanic else { return }
        extras.update { $0.battleMechanic = mechanic }
        objectWillChange.send()
    }

    /// Your partner's id in battle: only it Mega Evolves, Dynamaxes or uses a Z-Move.
    var battlePartnerID: String? { activePokemon()?.uuid.uuidString }

    /// A battle against a trainer under the rule. Gigantamax forms are fetched for the
    /// sides that can Dynamax, so call it last: the rotation and type bonuses rebuild
    /// the fighters. Nil if another battle started meanwhile.
    func trainerSession(gym: Gym, player: [Combatant], opponent: [Combatant], trainerRegion: GymRegion?,
                        leon: Bool = false, opponentVariety: Double = BattleEngine.secondChoiceChance,
                        intro: [String] = []) async -> BattleSession? {
        let mechanics = DynamaxRules.mechanics(yours: battleMechanic, trainerRegion: trainerRegion, leon: leon)
        let partner = battlePartnerID
        let player = await withGigantamax(player, side: .player, mechanics: mechanics, partnerID: partner)
        let opponent = await withGigantamax(opponent, side: .opponent, mechanics: mechanics, partnerID: partner)
        guard battle == nil else { return nil }
        return BattleSession(gym: gym, player: player, opponent: opponent, seed: UInt64(Date().timeIntervalSince1970 * 1000),
                             opponentVariety: opponentVariety, intro: intro, mechanics: mechanics, partnerID: partner)
    }

    /// Gives the ones who may Dynamax (your partner; any of a trainer's) their
    /// Gigantamax form when they have one. Offline, they Dynamax plainly.
    private func withGigantamax(_ team: [Combatant], side: BattleSide, mechanics: [BattleSide: Set<BattleMechanic>],
                                partnerID: String?) async -> [Combatant] {
        guard mechanics[side]?.contains(.dynamax) == true else { return team }
        var out = team
        for (i, c) in team.enumerated() {
            guard side == .opponent || c.id == partnerID,
                  let id = c.pokemonID, let entry = DynamaxRules.gigantamax[id] else { continue }
            let shiny = c.spritePath?.contains("/shiny/") == true
            guard let path = await repository.gigantamaxSpritePath(formID: entry.formID, shiny: shiny) else { continue }
            out[i] = c.withGigantamax(GigantamaxForm(move: entry.move, type: entry.type, power: entry.power,
                                                     pokemonID: entry.formID, spritePath: path))
        }
        return out
    }
}

extension PokemonRepository {
    /// A Gigantamax form's sprite (cached like any Pokémon's, by its form id). Nil offline.
    func gigantamaxSpritePath(formID: Int, shiny: Bool) async -> String? {
        await sprites.localSpritePath(pokemonID: formID, remoteURL: DynamaxRules.spriteURL(formID: formID, shiny: shiny), shiny: shiny)
    }
}
