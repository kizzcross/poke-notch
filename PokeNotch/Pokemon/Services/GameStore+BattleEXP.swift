//
//  GameStore+BattleEXP.swift
//  PokeNotch
//
//  Battle EXP like X & Y: a battle that gives EXP hands its session your party
//  (BattleEXP); each foe that faints pays everyone right then, and the session gives
//  it all back at the end to be saved, in the same steps the screen showed.
//
//  The Battle Tower and friends' battles give none, like X & Y's Battle Maison and
//  link battles. Raids and the gym's training hall aren't fought battles: they pay
//  the team the app's own EXP (grantTeamEXP).
//

import Combine
import Foundation

extension GameStore {
    /// Set up before the battle starts: the party at home (and any fighter from
    /// outside it) earns EXP from every foe that faints. `fainted`: ones still down
    /// from an earlier battle (a League run), which earn nothing, like in the games.
    func giveBattleEXP(in session: BattleSession, fainted: Set<String> = []) {
        let home = homeTeam().filter { !fainted.contains($0.uuid.uuidString) }
        let homeIDs = Set(home.map(\.uuid.uuidString))
        let fighters = Set(session.team(.player).map(\.id))
        let outside = allOwned().filter { fighters.contains($0.uuid.uuidString) && !homeIDs.contains($0.uuid.uuidString) }
        session.giveEXP(to: (home + outside).map { mon in
            BattleEXPMember(id: mon.uuid.uuidString, name: mon.displayName, pokemonID: mon.pokemonID,
                            spritePath: mon.spriteLocalPath, level: mon.level, currentXP: mon.currentXP,
                            growth: XPService.growth(of: mon),
                            affectionate: BondRules.hearts(affection(of: mon)) >= XYExperience.affectionHearts)
        })
        session.onEXP = { [weak self] batches in self?.saveBattleEXP(batches) }
    }

    /// Saves a battle's EXP, batch after batch.
    func saveBattleEXP(_ batches: [EXPBatch]) {
        let owned = Dictionary(allOwned().map { ($0.uuid.uuidString, $0) }, uniquingKeysWith: { a, _ in a })
        let gains = batches.flatMap(\.gains).compactMap { gain in owned[gain.id].map { (mon: $0, points: gain.points) } }
        guard !gains.isEmpty else { return }
        xp.grant(points: gains)
        objectWillChange.send()
    }

    /// The app's own EXP for each of `members` (raids, the training hall).
    func grantTeamEXP(_ amount: Int, to members: [OwnedPokemon]) {
        guard amount > 0 else { return }
        for mon in members { xp.grant(xp: amount, to: mon) }
    }
}
