//
//  GameStore+LegendChoice.swift
//  PokeNotch
//
//  A new Champion's legendary: where the region has more than one (Ho-Oh and
//  Lugia…), the choice waits in extras until you pick one on the choice screen;
//  then it appears like the old prize, to be caught with the Master Ball. The ones
//  you didn't take come back after a rematch (see LegendChoiceCatalog).
//

import Combine
import Foundation
import os

extension GameStore {
    /// The legends waiting for you to choose right now (nil = none).
    var pendingLegendChoice: LegendChoiceScene? {
        guard let region = extras.state.legendChoice.flatMap(GymRegion.init(rawValue:)) else { return nil }
        return LegendChoiceCatalog.scene(region, taken: legendsTaken(region))
    }

    /// The legends this region's League already gave you.
    func legendsTaken(_ region: GymRegion) -> Set<Int> {
        if let taken = extras.state.legendsTaken[region.rawValue] { return Set(taken) }
        // A title from before the choice: the League gave its cover legendary.
        return isChampion(region) ? [LeagueRules.prizeLegendary(region)] : []
    }

    /// The legends a rematch would bring (none until you're Champion there).
    func legendsWaiting(_ region: GymRegion) -> [LegendOption] {
        guard isChampion(region) else { return [] }
        return LegendChoiceCatalog.scene(region, taken: legendsTaken(region))?.legends ?? []
    }

    /// The extra strength of the Elite Four and the Champion in a rematch for the
    /// next legend (0 when no legend is waiting).
    func legendRematchTraining(_ region: GymRegion) -> Double {
        guard !legendsWaiting(region).isEmpty else { return 0 }
        return LegendChoiceCatalog.rematchTraining(taken: legendsTaken(region).count)
    }

    /// The League's legend after beating the Champion: the region's legends to
    /// choose from (the ones still waiting, after a rematch), or Kanto's Mewtwo
    /// right away on the first title. Returns the page that announces it (nil when
    /// no legend comes).
    func awardChampionLegend(_ region: GymRegion, firstTitle: Bool) -> String? {
        guard LegendChoiceCatalog.hasChoice(region) else {
            guard firstTitle else { return nil }
            Task { await spawnChampionPrize(speciesID: LeagueRules.prizeLegendary(region),
                                            level: WildLevels.championPrizeLevel(region)) }
            return "Something is stirring… A legendary Pokémon has appeared before the new Champion!"
        }
        let taken: Set<Int> = firstTitle ? [] : legendsTaken(region)
        guard let scene = LegendChoiceCatalog.scene(region, taken: taken) else { return nil }
        extras.update {
            $0.legendsTaken[region.rawValue] = Array(taken).sorted()
            $0.legendChoice = region.rawValue
        }
        objectWillChange.send()
        if scene.isLast {
            return "Something is stirring… \(scene.legends[0].name) has come to meet the Champion!"
        }
        return firstTitle ? "Something is stirring… The legends of \(region.name) have come to meet the new Champion!"
                          : "Something is stirring… The legends of \(region.name) have come to meet the Champion again!"
    }

    /// You chose: it appears at the Champion's level, for the Master Ball. Only one
    /// of the legends still waiting counts.
    func chooseLegend(_ speciesID: Int) async {
        guard let scene = pendingLegendChoice,
              scene.legends.contains(where: { $0.speciesID == speciesID }) else { return }
        let region = scene.region
        extras.update {
            $0.legendChoice = nil
            $0.legendsTaken[region.rawValue, default: []].append(speciesID)
        }
        objectWillChange.send()
        Log.pokemon.info("legend chosen: \(speciesID) in \(region.rawValue, privacy: .public)")
        await spawnChampionPrize(speciesID: speciesID, level: WildLevels.championPrizeLevel(region))
    }

    /// A legend's sprite for the choice screen. Nil offline.
    func legendSpritePath(id: Int) async -> String? {
        (try? await repository.resolve(idOrName: String(id), shiny: false))?.spriteLocalPath
    }
}
