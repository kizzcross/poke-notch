//
//  LeagueStreakPrizes.swift
//  PokeNotch
//
//  League wins in a row pay prizes, the ones the Battle Tower used to give: a Mega
//  Stone for one of your Pokémon every 7 wins, a Mystery Egg at 21 and a shining
//  Pokémon to catch at 49. Every win counts, the battles you fight and the ones your
//  gym wins while you're away; one loss and the count starts again.
//

import Foundation

nonisolated enum LeagueStreakPrize: Sendable, Equatable {
    case megaStone, mysteryEgg, shinyEncounter

    static let every = 7

    /// The prize for reaching this many wins in a row, if any.
    static func after(streak: Int) -> LeagueStreakPrize? {
        guard streak > 0 else { return nil }
        if streak % 49 == 0 { return .shinyEncounter }
        if streak % 21 == 0 { return .mysteryEgg }
        if streak % every == 0 { return .megaStone }
        return nil
    }

    /// The next streak that pays, from where you are.
    static func next(after streak: Int) -> Int { (streak / every + 1) * every }
}

extension GameStore {
    /// Pays the prize for the streak the region just reached.
    func payLeagueStreakPrize(_ region: GymRegion, now: Date = Date()) {
        let streak = regionLeague(region).streak
        guard let prize = LeagueStreakPrize.after(streak: streak) else { return }
        let reason = "\(streak) League wins in a row!"
        switch prize {
        case .megaStone:
            Task { [weak self] in
                guard let self else { return }
                if await self.grantRandomUsefulStone(reason: reason) {
                    self.addNews(region, "\(streak) wins in a row! You got a Mega Stone for one of your Pokémon.", personal: true, now: now)
                } else {
                    // Every Pokémon of yours that can Mega Evolve already has its stone.
                    self.extras.update { $0.candy += 10 }
                    self.announce("\(reason) You received 10 Candy!", icon: "gift.fill", now: now)
                }
            }
        case .mysteryEgg:
            if giveMysteryEgg(reason: reason) {
                addNews(region, "\(streak) wins in a row! You received a Mystery Egg.", personal: true, now: now)
            }
        case .shinyEncounter:
            announce("\(reason) A shining Pokémon was spotted nearby. Go catch it!", icon: "sparkles", now: now)
            addNews(region, "\(streak) wins in a row! A shining Pokémon was spotted nearby.", personal: true, now: now)
            Task { [weak self] in
                guard let self else { return }
                self.prepareEncounterSinks()
                await self.encounters.spawnShinyReward(settings: self.xp.gameSettings(), wild: self.wildProgress(),
                                                       context: self.context)
                self.save()
                self.refreshEncounter()
            }
        }
    }
}
