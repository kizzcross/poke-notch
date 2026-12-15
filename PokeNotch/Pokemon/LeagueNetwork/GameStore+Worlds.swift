//
//  GameStore+Worlds.swift
//  PokeNotch
//
//  Playing the World Championship (rules in WorldsRules.swift): drawing the bracket
//  once a month, your battles, and the ones you don't see. Checked on demand, like
//  the rest of the League.
//

import Combine
import Foundation

extension GameStore {
    var worlds: WorldsEdition? { network.worlds.current }

    /// The world ranking right now (about a hundred rows: only when it's needed).
    func worldRows() -> [WorldRanking.Row] {
        WorldRanking.rows(network, career: leagueCareer, playerName: trainerName, playerSprite: trainerSpriteID)
    }

    /// Your battle, when you can fight it.
    func worldsMatch(now: Date = Date()) -> WorldsMatch? {
        guard leagueCareer != nil, let edition = worlds, let match = edition.yourMatch,
              now >= WorldsRules.opens(edition.id, match.round) else { return nil }
        return match
    }

    /// What your opponent brings.
    func worldsFoe(_ match: WorldsMatch) -> LeagueFoe? {
        guard let e = match.foe else { return nil }
        let last = PokemonPool(maxGeneration: xp.gameSettings().maxGeneration).lastSpeciesID
        return WorldsRules.foe(e, rival: rival(e.id), round: match.round, teamLevel: leagueTeamLevel(), lastSpeciesID: last)
    }

    func updateWorlds(_ change: (inout WorldsState) -> Void) {
        extras.update { change(&$0.leagueNetwork.worlds) }
        objectWillChange.send()
    }

    private func decide(_ match: WorldsMatch, winner: String) {
        updateWorlds { $0.current?.decide(match, winner: winner) }
    }

    // MARK: - The month

    /// Cheap: compares dates. The bracket is drawn once a month.
    func worldsTick(now: Date = Date()) {
        // A battle you're watching is decided when it ends.
        guard let region = leagueCareer, regionLeague(region).isFounded, !worldsTickInFlight, battle?.watching == nil else { return }
        ensureWorldsPast(now: now)
        if let edition = worlds {
            if !edition.isOver, !playWorlds(edition, region: region, now: now) { return }
            if let played = worlds, played.isOver { closeWorlds(played, region: region, now: now) }
        }
        // The race to the next one, and its qualifier.
        guard circuitTick(region, now: now) else { return }
        if WorldsRules.isOn(now), worlds?.id != WorldsRules.editionID(now) { openWorlds(region, now: now) }
    }

    private func openWorlds(_ region: GymRegion, now: Date) {
        let id = WorldsRules.editionID(now)
        // The race's best 8 and the qualifier's 8; before the first race, the ranking's top 16.
        let field: [WorldsEntrant]
        if let race = network.worlds.race, race.id == id, let qualifier = race.qualifier {
            guard qualifier.isDone else { return }
            field = qualifier.field
        } else {
            field = WorldsRules.field(worldRows(), rivals: network.rivals)
        }
        guard field.count == WorldsRules.size else { return }
        let edition = WorldsEdition(id: id, seed: Int.random(in: 1...Int(Int32.max)), entrants: field)
        updateWorlds { $0.current = edition }
        addNews(region, "The World Championship of \(WorldsRules.name(id)) has begun in \(WorldsShow.venue(id).name).",
                personal: edition.youPlay, now: now)
        playWorlds(edition, region: region, now: now)
    }

    /// Everything that's due by now. False while a battle of yours is being fought.
    @discardableResult
    private func playWorlds(_ start: WorldsEdition, region: GymRegion, now: Date) -> Bool {
        var edition = start
        while let round = edition.round, now >= WorldsRules.opens(edition.id, round) {
            if let match = edition.yourMatch {
                guard now >= WorldsRules.closes(edition.id, round) else {
                    announceWorlds(match, edition: edition, region: region, now: now)
                    if now < WorldsRules.results(edition.id, round) { return true }
                    playOthers(edition, round, now: now)
                    return true
                }
                // You were away: your team fights on its own.
                guard battle == nil else { return false }
                worldsTickInFlight = true
                Task { [weak self] in
                    guard let self else { return }
                    await self.autoPlayWorlds(match, region: region, now: now)
                    self.worldsTickInFlight = false
                    self.worldsTick(now: now)
                }
                return false
            }
            // The others play once you have, or on the second day.
            let youFought = edition.matches(round).contains(where: \.hasYou)
            guard youFought || now >= WorldsRules.results(edition.id, round) else { return true }
            playOthers(edition, round, now: now)
            guard let after = worlds else { return true }
            guard after != edition else { return true }
            edition = after
        }
        return true
    }

    private func playOthers(_ edition: WorldsEdition, _ round: WorldsRound, now: Date) {
        var called = (right: 0, total: 0, money: 0)
        for match in edition.matches(round) where match.winner == nil && !match.hasYou {
            guard let right = decideWorlds(match, winner: WorldsRules.winner(match, seed: edition.seed), edition: edition,
                                           region: leagueCareer, now: now) else { continue }
            called.total += 1
            if right { called.right += 1; called.money += WorldsRules.pickPrize(round) }
        }
        // How your picks went, all at once.
        guard called.total > 0, let region = leagueCareer else { return }
        let paid = called.money > 0 ? " You got \(GymBuilding.money(called.money)) and candy." : ""
        addNews(region, "Your World Championship picks for the \(round.name.lowercased()): \(called.right) of \(called.total) right.\(paid)",
                personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: "Worlds picks: \(called.right) of \(called.total) right",
                                    sprite: trainerSpriteID, tone: called.right > 0 ? .good : .info))
    }

    private func announceWorlds(_ match: WorldsMatch, edition: WorldsEdition, region: GymRegion, now: Date) {
        guard edition.announced < match.round.rawValue, let foe = match.foe else { return }
        updateWorlds { $0.current?.announced = match.round.rawValue }
        addNews(region, "World Championship: you face \(foe.name) in the \(match.round.match).", personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: "Worlds: \(foe.name)!", sprite: foe.sprite, tone: .alert))
    }

    /// The final is decided.
    private func closeWorlds(_ edition: WorldsEdition, region: GymRegion, now: Date) {
        guard let champion = edition.champion, !network.worlds.champions.contains(where: { $0.id == edition.id }) else { return }
        updateWorlds { s in
            s.champions.insert(WorldsChampion(id: edition.id, name: champion.name, sprite: champion.sprite, title: champion.title,
                                              isYou: champion.isYou), at: 0)
            if s.champions.count > WorldsRules.maxChampions { s.champions.removeLast() }
        }
        closeWorldsStats(edition, region: region, now: now)
        // Every battle called right.
        if edition.perfectBracket, !network.worlds.perfect.contains(edition.id) {
            updateWorlds { $0.perfect.insert(edition.id, at: 0) }
            earnPrize(region, WorldsRules.perfectPrize)
            extras.update { $0.candy += WorldsRules.perfectCandy }
            addLegacy(region, "Called every battle of the World Championship of \(WorldsRules.name(edition.id)) right!", now: now)
            addNews(region, "A perfect bracket! You called every battle of the World Championship right.", personal: true, now: now)
            postLeagueToast(LeagueToast(region: region, text: "Perfect bracket!", sprite: trainerSpriteID, tone: .good))
        }
        guard !champion.isYou else { return }
        addNews(region, "\(champion.name) won the World Championship of \(WorldsRules.name(edition.id)).", personal: false, now: now)
        postLeagueToast(LeagueToast(region: region, text: "\(champion.name) won Worlds", sprite: champion.sprite, tone: .info))
    }

    // MARK: - Your battles

    func startWorldsBattle(now: Date = Date()) async {
        guard let region = leagueCareer, leagueBattleBlockReason(region) == nil, let gym = regionLeague(region).gym,
              let edition = worlds, let match = worldsMatch(now: now), let foe = worldsFoe(match) else { return }
        isBusy = true
        defer { isBusy = false }

        // Neutral ground: no gym bonus for anyone.
        var players: [Combatant] = []
        for mon in teamMembers() { players.append(await combatant(for: mon)) }
        var opponents: [Combatant] = []
        for (i, m) in foe.team.enumerated() { opponents.append(await foeCombatant(for: m, training: foe.training, id: "worlds-\(i)")) }
        // League members bring their own special move.
        let home = DynamaxRules.region(ofNPC: foe.npcID)
        var theirs: BattleMechanic?
        if let home, let npc = foe.npcID.flatMap({ LeagueHierarchy.npc($0, in: home) }) {
            theirs = await signatureMechanic(for: &opponents, species: foe.team.map(\.species), region: home,
                                             type: npc.type, training: foe.training)
        }
        guard battle == nil, !players.isEmpty, !opponents.isEmpty, worldsMatch(now: now) == match else { return }
        extras.update { $0.seenSpecies.formUnion(foe.team.map(\.species)) }

        let venue = WorldsShow.venue(edition.id)
        let arena = Gym(region: region, leader: foe.name, type: gym.type, badge: "", aceLevel: 0, roster: foe.team.map(\.species),
                        title: foe.title, fixedLevel: foe.level, plainArena: true, scenery: venue.art,
                        stage: .worlds(WorldsBroadcast(
                            round: match.round.name, venue: venue.city, final: match.round == .final,
                            left: .init(name: trainerName, sprite: trainerSpriteID, seed: edition.seedNumber(WorldsEntrant.you),
                                        isYou: true),
                            right: .init(name: foe.name, sprite: foe.sprite, seed: match.foe.map { edition.seedNumber($0.id) } ?? 0))))
        var intro = [WorldsShow.battleIntro(match, edition: edition, venue: venue)]
        if let rival = rival(foe.rivalID) {
            intro += RivalVoice.intro(rival, rivalContext(region)).pages.map { "\(rival.name): \($0)" }
        } else {
            intro.append(foe.line)
        }
        intro.append("\(leagueSpeaker(gym)): \(gym.intro)")
        intro.append("You're on neutral ground: no gym bonus here.")
        // The rotation: some of your party fight stronger or weaker (RotationRules).
        players = withRotation(players)
        guard let session = await trainerSession(
            gym: arena, player: players, opponent: opponents, trainerRegion: home,
            leon: foe.npcID == DynamaxRules.leon, theirs: theirs, opponentVariety: 0.05, intro: intro) else { return }
        let fighters = players.map(\.id)
        let foeID = match.foe?.id ?? ""
        session.onFinish = { [weak self, weak session] won in
            if let session {
                self?.recordWorldsBox(match, winner: won ? WorldsEntrant.you : foeID, session: session,
                                      left: WorldsEntrant.you, right: foeID)
            }
            return self?.finishWorldsBattle(match, foe: foe, won: won, fighters: fighters, detail: session.map(FightDetail.init(session:)))
                ?? GymBattleOutcome(pages: [], badgePage: nil)
        }
        giveBattleEXP(in: session)
        battle = session
        session.start()
    }

    /// A trained opponent (a shiny one: the red Gyarados of the Lake of Rage).
    func foeCombatant(for m: FoeMon, training: Double, id: String, shiny: Bool = false) async -> Combatant {
        let resolved = try? await repository.resolve(idOrName: String(m.species), shiny: shiny)
        let pokemonID = resolved?.pokemonID ?? m.species
        let types = resolved?.types ?? LeaguePool.types(of: m.species) ?? ["normal"]
        let base = await baseStats(pokemonID: pokemonID)
        return Combatant(id: id, name: resolved?.name ?? "#\(m.species)", types: types, level: m.level,
                         stats: BattleStats.compute(base: base, level: m.level, training: training),
                         spritePath: resolved?.spriteLocalPath,
                         moves: await moveset(pokemonID: pokemonID, level: m.level, types: types, trainer: true), pokemonID: pokemonID)
    }

    /// Pays out a hand-fought battle and returns the closing dialog pages.
    func finishWorldsBattle(_ match: WorldsMatch, foe: LeagueFoe, won: Bool, fighters: [String],
                            detail: FightDetail? = nil, now: Date = Date()) -> GymBattleOutcome {
        guard let region = leagueCareer, worlds?.yourMatch == match else { return GymBattleOutcome(pages: [], badgePage: nil) }
        let ids = Set(fighters)
        let fought = allOwned().filter { ids.contains($0.uuid.uuidString) }
        if won { for mon in fought { addAffection(BondRules.battleWinGain, to: mon) } }
        var pages = [won ? "You defeated \(foe.fullName)!" : "You're out of usable Pokémon!"]
        let booked = bookWorlds(match, foe: foe, won: won, manual: true, detail: detail, region: region, now: now)
        pages += booked.closing
        if let gym = regionLeague(region).gym { pages.append("\(leagueSpeaker(gym)): \(won ? gym.onWin : gym.onLose)") }
        pages += booked.pages
        objectWillChange.send()
        // The others of this round play now.
        worldsTick(now: now)
        Task { await checkEvolution() }
        return GymBattleOutcome(pages: pages, badgePage: won && match.round == .final ? pages.count - 1 : nil,
                                trophy: won && match.round == .final)
    }

    /// The round closed and you hadn't fought: your team did.
    func autoPlayWorlds(_ match: WorldsMatch, region: GymRegion, roll: Double = Double.random(in: 0..<1), now: Date = Date()) async {
        guard let foe = worldsFoe(match) else { return decide(match, winner: WorldsEntrant.you) }
        let outcome = AutoBattle.resolve(player: await strength(of: teamMembers(), gymType: nil, floor: 0),
                                         foe: await strength(of: foe), roll: roll)
        guard worlds?.yourMatch == match else { return }
        _ = bookWorlds(match, foe: foe, won: outcome.won, manual: false,
                       detail: FightDetail(chance: Int((outcome.chance * 100).rounded()), reason: outcome.reason.short),
                       region: region, now: now)
        postLeagueToast(LeagueToast(region: region, text: outcome.won ? "Worlds: you won!" : "Worlds: you're out",
                                    sprite: foe.sprite, tone: outcome.won ? .good : .bad))
    }

    /// Writes the result down everywhere it counts. Returns what to say about it.
    private func bookWorlds(_ match: WorldsMatch, foe: LeagueFoe, won: Bool, manual: Bool, detail: FightDetail?,
                            region: GymRegion, now: Date) -> (closing: [String], pages: [String]) {
        guard let edition = worlds else { return ([], []) }
        let name = WorldsRules.name(edition.id), round = match.round
        decide(match, winner: won ? WorldsEntrant.you : (match.foe?.id ?? ""))
        recordFight(region, foe: foe, kind: round == .final ? .worldsFinal : .worlds, won: won, manual: manual, lp: 0,
                    rank: regionLeague(region).rank, detail: detail, now: now)
        let rival = foe.rivalID.map { recordRivalFight($0, region: region, foe: foe, won: won, detail: detail, now: now) }
        let prize = WorldsRules.prize(round, won: won)
        earnPrize(region, prize)
        var pages = ["You got \(GymBuilding.money(prize)) \(won ? "in prize money!" : "for taking part.")"]
        let how = manual ? "" : " Your team fought without you."
        // The trophy comes in on the last page.
        var last: String?
        switch (won, round) {
        case (true, .final):
            extras.update { $0.candy += WorldsRules.titleCandy }
            addLegacy(region, "Won the World Championship of \(name)!", now: now)
            addNews(region, "\(trainerName) is the World Champion!\(how)", personal: true, now: now)
            postLeagueToast(LeagueToast(region: region, text: "World Champion!", sprite: trainerSpriteID, tone: .good))
            pages.append("You also got \(WorldsRules.titleCandy) candy.")
            last = "You're the World Champion! The trophy is on display in your gym."
        case (true, _):
            let next = round.next.map { $0.name.lowercased() } ?? "next round"
            addNews(region, "World Championship: you beat \(foe.name) and reached the \(next).\(how)", personal: true, now: now)
            pages.append("You're in the \(next)!")
            if let next = round.next, now < WorldsRules.opens(edition.id, next) {
                pages.append("Your next battle opens on \(WorldsRules.day(WorldsRules.opens(edition.id, next))).")
            }
        case (false, _):
            addLegacy(region, "Reached the \(round.name.lowercased()) of the World Championship of \(name).", now: now)
            addNews(region, "World Championship: \(foe.name) beat you in the \(round.match).\(how)", personal: true, now: now)
            pages.append("Your World Championship ends in the \(round.name.lowercased()). There's another one next month.")
        }
        return (rival?.closing ?? [], pages + (rival?.after ?? []) + (last.map { [$0] } ?? []))
    }

    // MARK: - The trophy

    /// It's yours for good, whichever region you move to.
    var showsTrophy: Bool { career.worldTitles > 0 && !network.worlds.trophyHidden }

    func toggleTrophyShown() {
        guard career.worldTitles > 0 else { return }
        updateWorlds { $0.trophyHidden.toggle() }
    }

    /// The crystal trophy for a perfect bracket, also yours for good.
    var showsCrystal: Bool { !network.worlds.perfect.isEmpty && !network.worlds.crystalHidden }

    func toggleCrystalShown() {
        guard !network.worlds.perfect.isEmpty else { return }
        updateWorlds { $0.crystalHidden.toggle() }
    }
}
