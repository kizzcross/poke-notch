//
//  GameStore+WorldsShow.swift
//  PokeNotch
//
//  The World Championship's show (WorldsShow.swift): the big moments on the notch,
//  and the battles of the others, which you can watch while their round is on.
//  Watching decides the battle: the trainers fight it out in front of you.
//

import Combine
import Foundation

extension GameStore {
    /// This month's city.
    var worldsVenue: WorldsVenue? { worlds.map { WorldsShow.venue($0.id) } }

    // MARK: - The moments

    /// The moment the notch shows now (nil: none).
    func pendingWorldsMoment(now: Date = Date()) -> WorldsMoment? {
        guard leagueCareer != nil, let edition = worlds else { return nil }
        return WorldsShow.moment(edition, now: now, yourMatch: worldsMatch(now: now))
    }

    /// Shown: it won't open again.
    func markWorldsMoment(_ moment: WorldsMoment) {
        updateWorlds { s in
            s.current?.seen.insert(moment.key)
            // After the crowning, nothing earlier is worth showing.
            if moment == .crowned { s.current?.seen.formUnion(["opening", "final"]) }
        }
    }

    /// What the scene of a moment draws and says.
    func worldsMomentInfo(_ moment: WorldsMoment, now: Date = Date()) -> WorldsMomentInfo? {
        guard let edition = worlds else { return nil }
        let venue = WorldsShow.venue(edition.id)
        let you = edition.entrant(WorldsEntrant.you)
        var pages: [String] = []
        var left: WorldsEntrant?, right: WorldsEntrant?
        var mvp: WorldsMVP?
        switch moment {
        case .opening:
            let first = edition.matches(.sixteen).first { $0.hasYou }?.foe
            let position = edition.youPlay ? nil : openingPosition(edition, now: now)
            let holder = worldsChampions.first { $0.id == WorldsCircuit.previous(edition.id) }
            let titles = holder.map { h in worldsChampions.filter { $0.name == h.name && $0.id < edition.id }.count } ?? 0
            pages = WorldsShow.openingPages(edition, venue: venue, yourPosition: position, yourFirst: first,
                                            raced: worldsRace?.id == edition.id && worldsRace?.qualifier != nil,
                                            holder: holder, titles: titles)
        case let .yourMatch(match):
            let foe = worldsFoe(match)
            pages = WorldsShow.matchPages(match, edition: edition, venue: venue, foeLine: foe.map { "\($0.name): \($0.line)" })
            left = you; right = match.foe
        case let .final(match):
            pages = WorldsShow.finalPages(match, edition: edition, venue: venue)
            left = match.a; right = match.b
        case .crowned:
            mvp = network.worlds.mvps.first { $0.edition == edition.id }
                ?? edition.champion.flatMap { c in
                    WorldsStats.mvp(edition).map { WorldsMVP(edition: edition.id, trainer: c.id, trainerName: c.name, sprite: c.sprite, line: $0) }
                }
            let next = WorldsCircuit.next(edition.id)
            let early = worldsRace.flatMap { $0.id == next && $0.opened != nil ? WorldsCircuit.raceCloses(next) : nil }
            pages = WorldsShow.crownedPages(edition, venue: venue, raceStart: WorldsRules.raceStart(after: edition.id), mvp: mvp,
                                            raceOn: early)
            let final = edition.matches(.final).first
            left = edition.champion
            right = final.flatMap { $0.a.id == edition.champion?.id ? $0.b : $0.a }
        }
        let mvpPath = mvp.flatMap { m in
            m.mon.flatMap { id in allOwned().first { $0.uuid.uuidString == id }?.spriteLocalPath } ?? cachedSpeciesSprite(m.species)
        }
        return WorldsMomentInfo(moment: moment, edition: edition, venue: venue, pages: pages, left: left, right: right,
                                you: trainerSpriteID, partnerPath: activePokemon()?.spriteLocalPath,
                                youPlay: edition.youPlay, mvp: mvp, mvpPath: mvpPath)
    }

    /// Your place in the world ranking for the opening's lines. The ranking is about a
    /// hundred rows and the card is drawn again on every change: worked out once a day.
    private func openingPosition(_ edition: WorldsEdition, now: Date) -> Int? {
        let key = "\(edition.id) \(DayKey.string(for: now))"
        if let cached = Self.openingPositionCache, cached.key == key { return cached.position }
        let raced = worldsRace?.id == edition.id && worldsRace?.qualifier != nil
        let position = raced ? raceStandings(now: now).first(where: \.entrant.isYou)?.position
            : worldRows().first(where: \.isPlayer)?.position
        Self.openingPositionCache = (key, position)
        return position
    }

    private static var openingPositionCache: (key: String, position: Int?)?

    /// A trainer's best Pokémon (their last), to stand beside them.
    func worldsAceSprite(_ e: WorldsEntrant) async -> String? {
        if e.isYou { return activePokemon()?.spriteLocalPath }
        let species: Int?
        if e.isRival, let c = RivalCast.character(e.id) {
            let last = PokemonPool(maxGeneration: xp.gameSettings().maxGeneration).lastSpeciesID
            species = RivalRules.team(c, size: LeagueBalance.teamSize, lastSpeciesID: last).last
        } else if let region = GymRegion(rawValue: e.region) {
            species = LeagueHierarchy.npc(e.id, in: region)?.roster.last
        } else {
            species = nil
        }
        guard let species else { return nil }
        return (try? await repository.resolve(idOrName: String(species), shiny: false))?.spriteLocalPath
    }

    // MARK: - Watching

    /// The others' battles of the round that's on, still to be fought.
    func watchableWorlds(now: Date = Date()) -> [WorldsMatch] {
        guard leagueCareer != nil, let edition = worlds, let round = edition.round,
              now >= WorldsRules.opens(edition.id, round) else { return [] }
        return edition.matches(round).filter { $0.winner == nil && !$0.hasYou }
    }

    /// The one to watch: the final, a rival's, then the best seeds'.
    func featuredWorlds(now: Date = Date()) -> WorldsMatch? {
        guard let edition = worlds else { return nil }
        return watchableWorlds(now: now).min { a, b in
            let ra = a.a.isRival || a.b.isRival, rb = b.a.isRival || b.b.isRival
            if ra != rb { return ra }
            return edition.seedNumber(a.a.id) + edition.seedNumber(a.b.id) < edition.seedNumber(b.a.id) + edition.seedNumber(b.b.id)
        }
    }

    /// Why you can't watch now (nil: you can).
    func watchBlockReason(_ match: WorldsMatch, now: Date = Date()) -> String? {
        if battle != nil { return "Finish the battle first" }
        if isBusy { return "Wait a moment" }
        guard watchableWorlds(now: now).contains(match) else { return "This battle is over" }
        return nil
    }

    /// Watch two others battle: the trainers fight on their own, and whoever wins goes through.
    func watchWorldsMatch(_ match: WorldsMatch, now: Date = Date()) async {
        guard let region = leagueCareer, let edition = worlds, watchBlockReason(match, now: now) == nil else { return }
        let last = PokemonPool(maxGeneration: xp.gameSettings().maxGeneration).lastSpeciesID
        let level = leagueTeamLevel()
        guard let foeA = WorldsRules.foe(match.a, rival: rival(match.a.id), round: match.round, teamLevel: level, lastSpeciesID: last),
              let foeB = WorldsRules.foe(match.b, rival: rival(match.b.id), round: match.round, teamLevel: level, lastSpeciesID: last)
        else { return }
        isBusy = true
        defer { isBusy = false }
        // Both at the same level: it's the trainers who make the difference.
        let fair = max(foeA.level, foeB.level)
        var left: [Combatant] = [], right: [Combatant] = []
        for (i, m) in foeA.team.enumerated() {
            left.append(await foeCombatant(for: FoeMon(species: m.species, level: fair), training: foeA.training, id: "watch-a\(i)"))
        }
        for (i, m) in foeB.team.enumerated() {
            right.append(await foeCombatant(for: FoeMon(species: m.species, level: fair), training: foeB.training, id: "watch-b\(i)"))
        }
        let mechA = await watchMechanic(for: &left, foe: foeA)
        let mechB = await watchMechanic(for: &right, foe: foeB)
        guard battle == nil, watchableWorlds(now: now).contains(match), !left.isEmpty, !right.isEmpty else { return }
        extras.update { $0.seenSpecies.formUnion(foeA.team.map(\.species) + foeB.team.map(\.species)) }

        let venue = WorldsShow.venue(edition.id)
        let type = foeB.npcID.flatMap { id in DynamaxRules.region(ofNPC: id).flatMap { LeagueHierarchy.npc(id, in: $0)?.type } }
        let arena = Gym(region: region, leader: foeB.name, type: type ?? "normal", badge: "", aceLevel: 0,
                        roster: foeB.team.map(\.species), title: foeB.title, fixedLevel: fair, plainArena: true,
                        scenery: venue.art,
                        stage: .worlds(WorldsBroadcast(
                            round: match.round.name, venue: venue.city, final: match.round == .final,
                            left: .init(name: match.a.name, sprite: match.a.sprite, seed: edition.seedNumber(match.a.id)),
                            right: .init(name: match.b.name, sprite: match.b.sprite, seed: edition.seedNumber(match.b.id)))))
        let session = BattleSession(gym: arena, player: left, opponent: right, seed: UInt64(now.timeIntervalSince1970 * 1000),
                                    opponentVariety: 0.05, intro: WorldsShow.watchIntro(match, venue: venue),
                                    mechanics: [.player: mechA.map { [$0] } ?? [], .opponent: mechB.map { [$0] } ?? []],
                                    partnerID: nil, watching: (left: match.a.name, right: match.b.name))
        session.onFinish = { [weak self, weak session] won in
            if let session {
                self?.recordWorldsBox(match, winner: won ? match.a.id : match.b.id, session: session,
                                      left: match.a.id, right: match.b.id)
            }
            return self?.finishWatching(match, winner: won ? match.a : match.b)
                ?? GymBattleOutcome(pages: [], badgePage: nil)
        }
        battle = session
        session.start()
    }

    /// A League member's own special move; rivals Mega Evolve, if they can.
    private func watchMechanic(for team: inout [Combatant], foe: LeagueFoe) async -> BattleMechanic? {
        guard let id = foe.npcID, let home = DynamaxRules.region(ofNPC: id), let npc = LeagueHierarchy.npc(id, in: home)
        else { return .mega }
        return await signatureMechanic(for: &team, species: foe.team.map(\.species), region: home,
                                       type: npc.type, training: foe.training)
    }

    /// Whoever won the battle you watched goes through.
    func finishWatching(_ match: WorldsMatch, winner: WorldsEntrant, now: Date = Date()) -> GymBattleOutcome {
        guard let region = leagueCareer, let edition = worlds,
              edition.matches(match.round).contains(where: { $0.slot == match.slot && $0.winner == nil }) else {
            return GymBattleOutcome(pages: [], badgePage: nil)
        }
        let right = decideWorlds(match, winner: winner.id, edition: edition, region: region, now: now)
        addNews(region, "You watched \(winner.name) win a \(match.round.match) of the World Championship.", personal: false, now: now)
        objectWillChange.send()
        var pages = WorldsShow.watchedPages(match, winner: winner)
        if let right, let pick = edition.entrant(edition.pick(match)) {
            pages.append(WorldsShow.pickLine(match, pick: pick, right: right))
        }
        return GymBattleOutcome(pages: pages, badgePage: nil)
    }

    // MARK: - Picks

    /// You think `winner` wins this battle. You can change your mind until it's decided.
    func pickWorlds(_ match: WorldsMatch, winner: String) {
        guard let edition = worlds, WorldsRules.canPick(match), winner == match.a.id || winner == match.b.id,
              edition.matches(match.round).contains(where: { $0.slot == match.slot && $0.winner == nil }) else { return }
        updateWorlds { $0.current?.picks[WorldsEdition.key(match)] = winner }
    }

    /// Writes down who won a battle you weren't in (and tells of an upset). Pays your
    /// pick if it was right: returns whether it was (nil when you didn't pick).
    @discardableResult
    func decideWorlds(_ match: WorldsMatch, winner: String, edition: WorldsEdition, region: GymRegion?, now: Date) -> Bool? {
        updateWorlds { $0.current?.decide(match, winner: winner) }
        let right = edition.pick(match).map { $0 == winner }
        if right == true, let region {
            earnPrize(region, WorldsRules.pickPrize(match.round))
            extras.update { $0.candy += WorldsRules.pickCandy(match.round) }
        }
        // A rival's own record.
        for e in [match.a, match.b] where e.isRival {
            updateRival(e.id) { if e.id == winner { $0.careerWins += 1 } else { $0.careerLosses += 1 } }
        }
        guard let region, WorldsShow.isUpset(match, winner: winner, in: edition),
              let won = edition.entrant(winner), let lost = [match.a, match.b].first(where: { $0.id != winner }) else { return right }
        addNews(region, WorldsShow.upsetNews(match, winner: won, loser: lost, edition: edition), personal: false, now: now)
        return right
    }
}

/// What a moment's scene draws (WorldsMomentView), its lines filled in.
struct WorldsMomentInfo {
    let moment: WorldsMoment
    let edition: WorldsEdition
    let venue: WorldsVenue
    let pages: [String]
    /// You, the finalist on the left, or the new World Champion.
    let left: WorldsEntrant?
    /// Your opponent, the other finalist, or the runner-up.
    let right: WorldsEntrant?
    /// Your trainer sprite and your partner's.
    let you: String
    let partnerPath: String?
    let youPlay: Bool
    /// The championship's MVP (the crowning), and its sprite if it's on disk.
    var mvp: WorldsMVP? = nil
    var mvpPath: String? = nil
}
