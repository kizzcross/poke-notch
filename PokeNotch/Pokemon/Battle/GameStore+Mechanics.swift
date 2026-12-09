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
    /// `theirs` sets the trainer's special move; with `story` (your first battle against
    /// them) nil means they have none.
    func trainerSession(gym: Gym, player: [Combatant], opponent: [Combatant], trainerRegion: GymRegion?,
                        leon: Bool = false, theirs: BattleMechanic? = nil, story: Bool = false,
                        opponentVariety: Double = BattleEngine.secondChoiceChance,
                        intro: [String] = []) async -> BattleSession? {
        var mechanics = DynamaxRules.mechanics(yours: battleMechanic, trainerRegion: trainerRegion, leon: leon)
        if !leon {
            if story { mechanics[.opponent] = theirs.map { [$0] } ?? [] } else if let theirs { mechanics[.opponent] = [theirs] }
        }
        let partner = battlePartnerID
        let player = await withGigantamax(player, side: .player, mechanics: mechanics, partnerID: partner)
        let opponent = await withGigantamax(opponent, side: .opponent, mechanics: mechanics, partnerID: partner)
        guard battle == nil else { return nil }
        return BattleSession(gym: gym, player: player, opponent: opponent, seed: UInt64(Date().timeIntervalSince1970 * 1000),
                             opponentVariety: opponentVariety, intro: intro, mechanics: mechanics, partnerID: partner)
    }

    // MARK: - First battle or League team

    /// The gym as you'll face it: the leader's team from their game until you have the
    /// badge, then their League team (LeagueRosters).
    func gymOpponent(_ gym: Gym) -> Gym { badges.contains(gym.id) ? LeagueRosters.rematch(gym) : gym }

    /// A League member as you'll face them: their team from their game until your first
    /// title in that region, then their League team.
    func leagueOpponent(_ league: League, stage: Int) -> Gym {
        let gym = league.opponent(at: stage)
        return isChampion(league.region) ? LeagueRosters.rematch(gym) : gym
    }

    /// The special move in your first battle against a League trainer, as in their game
    /// (DynamaxRules.storySignature): Diantha's Gardevoir Mega Evolves, Galar Dynamaxes.
    func storyMechanic(for team: inout [Combatant], gym: Gym, training: Double) async -> BattleMechanic? {
        let story = DynamaxRules.storySignature(region: gym.region, trainer: gym.leader, team: gym.roster)
        guard story.mechanic == .mega, let i = story.megaIndex, team.indices.contains(i), gym.roster.indices.contains(i)
        else { return story.mechanic }
        let c = team[i]
        guard let mega = await opponentMegaTransform(speciesID: gym.roster[i], name: c.name, level: c.level, training: training)
        else { return nil }
        team[i] = c.withMega(mega)
        return .mega
    }

    /// A League trainer's own special move (DynamaxRules.signature), the Mega Stone
    /// given to the Pokémon that uses it (`species[i]` is `team[i]`'s species).
    /// Offline, without its Mega form, a Z-Move.
    func signatureMechanic(for team: inout [Combatant], species: [Int], region: GymRegion, type: String?,
                           training: Double, roll: Double = .random(in: 0..<1)) async -> BattleMechanic {
        let signature = DynamaxRules.signature(region: region, type: type, team: species)
        guard signature.mechanic == .mega, let i = signature.megaIndex, team.indices.contains(i), species.indices.contains(i)
        else { return signature.mechanic }
        let c = team[i]
        guard let mega = await opponentMegaTransform(speciesID: species[i], name: c.name, level: c.level,
                                                     training: training, type: type, roll: roll)
        else { return .zMove }
        team[i] = c.withMega(mega)
        return .mega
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
