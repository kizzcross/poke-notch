//
//  GameStore+WorldsCircuit.swift
//  PokeNotch
//
//  The road to each World Championship (rules in WorldsCircuit.swift): the race's
//  points for your League wins, the qualifier drawn when the race closes, its
//  rounds day by day, and your qualifier battles (fought by hand, or by your team
//  when the day ends).
//

import Combine
import Foundation

extension GameStore {
    var worldsRace: WorldsRace? { network.worlds.race }

    /// Everyone in the race, best first (about a hundred rows: only when needed).
    func raceStandings(now: Date = Date()) -> [WorldsCircuit.Standing] {
        guard let race = worldsRace else { return [] }
        let end = race.qualifier == nil ? now : WorldsCircuit.raceCloses(race.id)
        return WorldsCircuit.standings(worldRows(), race: race, now: end)
    }

    private func ensureRace(_ id: String) {
        guard network.worlds.race?.id != id else { return }
        updateWorlds { $0.race = WorldsRace(id: id, seed: Int.random(in: 1...Int(Int32.max))) }
    }

    /// The championship whose race is on now: the calendar's, or a first race that
    /// opened early and is still running.
    func liveRaceID(_ now: Date = Date()) -> String? {
        if let id = WorldsCircuit.raceID(now) { return id }
        guard let race = worldsRace, race.opened != nil, WorldsCircuit.isOn(race, now: now) else { return nil }
        return race.id
    }

    /// The first race on this save opens now, whatever the day (WorldsCircuit.firstRace),
    /// with the League wins already in your record since it opened.
    private func openFirstRace(_ region: GymRegion, now: Date) {
        guard worldsRace == nil else { return }
        let first = WorldsCircuit.firstRace(now)
        var race = WorldsRace(id: first.id, seed: Int.random(in: 1...Int(Int32.max)))
        if first.opened != WorldsCircuit.raceOpens(first.id) { race.opened = first.opened }
        // League fights before now (a fight being booked right now adds its own points),
        // and the other battles you won each day, today's included.
        var perDay: [Int: Int] = [:]
        for fight in fightLog.all() where fight.won && fight.date >= first.opened && fight.date < now {
            perDay[WorldsCircuit.days(race, now: fight.date), default: 0] += WorldsCircuit.points(fight.kind)
        }
        for (day, points) in pastBattlePoints(race, now: now) { perDay[day, default: 0] += points }
        for day in perDay.keys.sorted() where perDay[day, default: 0] > 0 { race.add(perDay[day] ?? 0, day: day) }
        updateWorlds { $0.race = race }
        guard leagueCareer != nil else { return }
        let name = WorldsRules.name(race.id)
        let you = raceStandings(now: now).first(where: \.entrant.isYou)
        if let you { updateWorlds { $0.race?.zone = WorldsCircuit.zone(you.position).rawValue } }
        let since = WorldsRules.day(first.opened)
        if let you, race.points > 0 {
            addNews(region, "The race to the World Championship of \(name) is on! Your wins since \(since) count: you're #\(you.position).",
                    personal: true, now: now)
        } else {
            addNews(region, "The race to the World Championship of \(name) is on! Every League win counts until "
                    + "\(WorldsRules.day(WorldsCircuit.raceCloses(race.id))).", personal: true, now: now)
        }
        postLeagueToast(LeagueToast(region: region, text: you.map { "Race to Worlds: #\($0.position)" } ?? "Race to Worlds!",
                                    sprite: trainerSpriteID, tone: .good))
    }

    /// The other battles you won each day of the race, as points (WorldsCircuit.battlePoints).
    private func pastBattlePoints(_ race: WorldsRace, now: Date) -> [(day: Int, points: Int)] {
        let start = WorldsCircuit.opens(race), calendar = Calendar.current
        return (0...WorldsCircuit.days(race, now: now)).compactMap { day in
            guard let date = calendar.date(byAdding: .day, value: day, to: start) else { return nil }
            let points = WorldsCircuit.battlePoints(won: extras.state.dayLogs[DayKey.string(for: date)]?.battlesWon ?? 0)
            return points > 0 ? (day, points) : nil
        }
    }

    /// Once, for a race from before your other battles counted: the ones you already won.
    private func countPastBattles(_ region: GymRegion, now: Date) {
        guard var race = worldsRace, !race.battlesCounted else { return }
        race.battlesCounted = true
        var added = 0
        if race.id == liveRaceID(now) {
            for (day, points) in pastBattlePoints(race, now: now) {
                race.add(points, day: day)
                added += points
            }
        }
        updateWorlds { $0.race = race }
        guard added > 0, leagueCareer != nil else { return }
        addNews(region, "Your battles outside the League count for the race too: +\(added) points!", personal: true, now: now)
        raceMoved(region, id: race.id, now: now)
    }

    // MARK: - The race

    /// A League win while a race is on: its points, and the news when it moves you
    /// into (or out of) the places that go to the championship.
    func addRacePoints(_ kind: LeagueChallengeKind, region: GymRegion, now: Date = Date()) {
        let points = WorldsCircuit.points(kind)
        guard points > 0, leagueCareer != nil else { return }
        openFirstRace(region, now: now)
        countPastBattles(region, now: now)
        guard let id = liveRaceID(now) else { return }
        ensureRace(id)
        guard let race = worldsRace else { return }
        let day = WorldsCircuit.days(race, now: now)
        updateWorlds { $0.race?.add(points, day: day) }
        raceMoved(region, id: id, now: now)
    }

    /// Any other battle you just won (a trainer on the road, a gym, a raid, the Tower),
    /// already in today's log: a few points, for the first ones of the day.
    func addRaceBattle(now: Date = Date()) {
        guard let region = leagueCareer else { return }
        // A race opened or caught up right now counts today's battles, this one too.
        if worldsRace?.battlesCounted != true {
            openFirstRace(region, now: now)
            countPastBattles(region, now: now)
            return
        }
        guard let id = liveRaceID(now) else { return }
        ensureRace(id)
        let won = extras.state.dayLogs[DayKey.string(for: now)]?.battlesWon ?? 0
        guard let race = worldsRace, won <= WorldsCircuit.battlesPerDay else { return }
        updateWorlds { $0.race?.add(WorldsCircuit.battlePoints, day: WorldsCircuit.days(race, now: now)) }
        raceMoved(region, id: id, now: now)
    }

    /// Where you stand now, and the news when it moved you into (or out of) the places
    /// that go to the championship.
    private func raceMoved(_ region: GymRegion, id: String, now: Date) {
        guard let you = raceStandings(now: now).first(where: \.entrant.isYou) else { return }
        let zone = WorldsCircuit.zone(you.position)
        let before = worldsRace?.zone.flatMap(WorldsCircuit.Zone.init(rawValue:)) ?? .out
        updateWorlds { $0.race?.zone = zone.rawValue }
        guard zone != before else { return }
        let name = WorldsRules.name(id)
        let text: String
        switch zone {
        case .direct: text = "You're in the race's top \(WorldsCircuit.direct): straight to the World Championship of \(name) if you stay there!"
        case .qualifier where before == .out: text = "You're #\(you.position) in the race: that's a place in the World Qualifier."
        case .qualifier: text = "You dropped to #\(you.position) in the race: the World Qualifier, unless you climb back."
        case .out: text = "You dropped out of the race's top \(WorldsCircuit.direct + WorldsCircuit.qualifierSize)."
        }
        addNews(region, text, personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: zone == .direct ? "Race: top \(WorldsCircuit.direct)!" : "Race: #\(you.position)",
                                    sprite: trainerSpriteID, tone: zone.rawValue < before.rawValue ? .good : .bad))
    }

    // MARK: - The month

    /// Keeps the race and the qualifier up to date. False while a qualifier battle of
    /// yours is being fought without you.
    func circuitTick(_ region: GymRegion, now: Date) -> Bool {
        openFirstRace(region, now: now)
        countPastBattles(region, now: now)
        if let id = liveRaceID(now) {
            ensureRace(id)
            return true
        }
        let id = WorldsRules.editionID(now)
        guard let race = worldsRace, race.id == id, now >= WorldsCircuit.raceCloses(id),
              now < WorldsRules.opens(id, .sixteen) || race.qualifier?.isDone != true else { return true }
        if race.qualifier == nil { drawQualifier(race, region: region, now: now) }
        return playQualifier(region, now: now)
    }

    /// The race is over: the best 8 go straight in, the next 16 play the qualifier.
    private func drawQualifier(_ race: WorldsRace, region: GymRegion, now: Date) {
        let standings = WorldsCircuit.standings(worldRows(), race: race, now: WorldsCircuit.raceCloses(race.id))
        guard let qualifier = WorldsCircuit.qualifier(standings) else { return }
        updateWorlds { $0.race?.qualifier = qualifier }
        let name = WorldsRules.name(race.id)
        let place = standings.first(where: \.entrant.isYou)?.position
        switch place.map(WorldsCircuit.zone) {
        case .direct:
            addNews(region, "You finished the race #\(place ?? 0): straight to the World Championship of \(name)!", personal: true, now: now)
            addLegacy(region, "Finished the race to the World Championship of \(name) in the top \(WorldsCircuit.direct).", now: now)
            postLeagueToast(LeagueToast(region: region, text: "Straight to Worlds!", sprite: trainerSpriteID, tone: .good))
        case .qualifier:
            addNews(region, "You finished the race #\(place ?? 0). The World Qualifier starts today: three wins and you're in!",
                    personal: true, now: now)
            postLeagueToast(LeagueToast(region: region, text: "World Qualifier!", sprite: trainerSpriteID, tone: .alert))
        default:
            addNews(region, "The race to the World Championship of \(name) is over. This time you watch from the stands.",
                    personal: true, now: now)
        }
    }

    /// Every round that's due by now.
    private func playQualifier(_ region: GymRegion, now: Date) -> Bool {
        guard let race = worldsRace, var q = race.qualifier else { return true }
        while !q.isDone, let r = q.current, now >= WorldsCircuit.qualifierOpens(race.id, round: r) {
            let closes = WorldsCircuit.qualifierCloses(race.id, round: r)
            if let mine = q.yourBattle {
                guard now >= closes else {
                    announceQualifier(mine.round, foe: q.entrant(mine.battle.other(WorldsEntrant.you)), region: region, now: now)
                    return true
                }
                // You were away: your team fights on its own.
                guard battle == nil else { return false }
                worldsTickInFlight = true
                Task { [weak self] in
                    guard let self else { return }
                    await self.autoPlayQualifier(round: mine.round, index: mine.index, region: region, now: now)
                    self.worldsTickInFlight = false
                    self.worldsTick(now: now)
                }
                return false
            }
            // The others play once you have, or when the day ends.
            let youFought = q.rounds[r].contains { $0.has(WorldsEntrant.you) }
            guard youFought || now >= closes else { return true }
            for (i, b) in q.rounds[r].enumerated() where !b.decided {
                q.decide(round: r, index: i, winner: WorldsCircuit.winner(b, round: r, index: i, in: q, seed: race.seed))
            }
            q.pairNext()
            updateWorlds { $0.race?.qualifier = q }
        }
        if q.isDone, !q.told {
            updateWorlds { $0.race?.qualifier?.told = true }
            let names = q.qualified.map(\.name).joined(separator: ", ")
            addNews(region, "The World Qualifier is over. Going to the World Championship: \(names).", personal: false, now: now)
        }
        return true
    }

    private func announceQualifier(_ round: Int, foe: WorldsEntrant?, region: GymRegion, now: Date) {
        guard let q = worldsRace?.qualifier, q.announced < round, let foe else { return }
        updateWorlds { $0.race?.qualifier?.announced = round }
        addNews(region, "World Qualifier, round \(round + 1): you face \(foe.name) today.", personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: "Qualifier: \(foe.name)!", sprite: foe.sprite, tone: .alert))
    }

    // MARK: - Your qualifier battles

    /// Your battle of the round, when you can fight it.
    func qualifierBattle(now: Date = Date()) -> (round: Int, index: Int, foe: WorldsEntrant)? {
        guard leagueCareer != nil, let race = worldsRace, let q = race.qualifier, let mine = q.yourBattle,
              now >= WorldsCircuit.qualifierOpens(race.id, round: mine.round),
              let foe = q.entrant(mine.battle.other(WorldsEntrant.you)) else { return nil }
        return (mine.round, mine.index, foe)
    }

    /// What your opponent brings (the level of the championship's first round).
    func qualifierFoe(_ e: WorldsEntrant) -> LeagueFoe? {
        let last = PokemonPool(maxGeneration: xp.gameSettings().maxGeneration).lastSpeciesID
        return WorldsRules.foe(e, rival: rival(e.id), round: .sixteen, teamLevel: leagueTeamLevel(), lastSpeciesID: last)
    }

    func startQualifierBattle(now: Date = Date()) async {
        guard let region = leagueCareer, leagueBattleBlockReason(region) == nil, let gym = regionLeague(region).gym,
              let race = worldsRace, let q = race.qualifier, let mine = qualifierBattle(now: now),
              let foe = qualifierFoe(mine.foe) else { return }
        isBusy = true
        defer { isBusy = false }

        var players: [Combatant] = []
        for mon in teamMembers() { players.append(await combatant(for: mon)) }
        var opponents: [Combatant] = []
        for (i, m) in foe.team.enumerated() { opponents.append(await foeCombatant(for: m, training: foe.training, id: "qualifier-\(i)")) }
        let home = DynamaxRules.region(ofNPC: foe.npcID)
        var theirs: BattleMechanic?
        if let home, let npc = foe.npcID.flatMap({ LeagueHierarchy.npc($0, in: home) }) {
            theirs = await signatureMechanic(for: &opponents, species: foe.team.map(\.species), region: home,
                                             type: npc.type, training: foe.training)
        }
        guard battle == nil, !players.isEmpty, !opponents.isEmpty,
              qualifierBattle(now: now).map({ $0.round == mine.round && $0.index == mine.index }) == true else { return }
        extras.update { $0.seenSpecies.formUnion(foe.team.map(\.species)) }

        let venue = WorldsShow.venue(race.id)
        let record = q.record(WorldsEntrant.you)
        let arena = Gym(region: region, leader: foe.name, type: gym.type, badge: "", aceLevel: 0, roster: foe.team.map(\.species),
                        title: foe.title, fixedLevel: foe.level, isTower: true, scenery: venue.art,
                        stage: .worlds(WorldsBroadcast(
                            round: "Qualifier · Round \(mine.round + 1)", venue: venue.city, final: false,
                            left: .init(name: trainerName, sprite: trainerSpriteID, seed: 0, isYou: true),
                            right: .init(name: foe.name, sprite: foe.sprite, seed: 0))))
        var intro = [WorldsShow.qualifierIntro(round: mine.round, record: record, venue: venue)]
        if let rival = rival(foe.rivalID) {
            intro += RivalVoice.intro(rival, rivalContext(region)).pages.map { "\(rival.name): \($0)" }
        } else {
            intro.append(foe.line)
        }
        intro.append("\(leagueSpeaker(gym)): \(gym.intro)")
        players = withRotation(players)
        guard let session = await trainerSession(
            gym: arena, player: players, opponent: opponents, trainerRegion: home,
            leon: foe.npcID == DynamaxRules.leon, theirs: theirs, opponentVariety: 0.05, intro: intro) else { return }
        let fighters = players.map(\.id)
        let round = mine.round, index = mine.index
        session.onFinish = { [weak self, weak session] won in
            self?.finishQualifierBattle(round: round, index: index, foe: foe, won: won, fighters: fighters,
                                        detail: session.map(FightDetail.init(session:)))
                ?? GymBattleOutcome(pages: [], badgePage: nil)
        }
        giveBattleEXP(in: session)
        battle = session
        session.start()
    }

    func finishQualifierBattle(round: Int, index: Int, foe: LeagueFoe, won: Bool, fighters: [String],
                               detail: FightDetail? = nil, now: Date = Date()) -> GymBattleOutcome {
        guard let region = leagueCareer, let mine = worldsRace?.qualifier?.yourBattle, mine.round == round,
              mine.index == index else { return GymBattleOutcome(pages: [], badgePage: nil) }
        let ids = Set(fighters)
        if won { for mon in allOwned().filter({ ids.contains($0.uuid.uuidString) }) { addAffection(BondRules.battleWinGain, to: mon) } }
        var pages = [won ? "You defeated \(foe.fullName)!" : "You're out of usable Pokémon!"]
        let booked = bookQualifier(round: round, index: index, foe: foe, won: won, manual: true, detail: detail,
                                   region: region, now: now)
        pages += booked.closing
        if let gym = regionLeague(region).gym { pages.append("\(leagueSpeaker(gym)): \(won ? gym.onWin : gym.onLose)") }
        pages += booked.pages
        objectWillChange.send()
        worldsTick(now: now)
        Task { await checkEvolution() }
        return GymBattleOutcome(pages: pages, badgePage: nil)
    }

    /// The day ended and you hadn't fought: your team did.
    func autoPlayQualifier(round: Int, index: Int, region: GymRegion, roll: Double = Double.random(in: 0..<1),
                           now: Date = Date()) async {
        guard let q = worldsRace?.qualifier, let mine = q.yourBattle, mine.round == round, mine.index == index,
              let e = q.entrant(mine.battle.other(WorldsEntrant.you)) else { return }
        guard let foe = qualifierFoe(e) else {
            updateWorlds { $0.race?.qualifier?.decide(round: round, index: index, winner: WorldsEntrant.you) }
            return
        }
        let outcome = AutoBattle.resolve(player: await strength(of: teamMembers(), gymType: nil, floor: 0),
                                         foe: await strength(of: foe), roll: roll)
        guard worldsRace?.qualifier?.yourBattle.map({ $0.round == round && $0.index == index }) == true else { return }
        _ = bookQualifier(round: round, index: index, foe: foe, won: outcome.won, manual: false,
                          detail: FightDetail(chance: Int((outcome.chance * 100).rounded()), reason: outcome.reason.short),
                          region: region, now: now)
        postLeagueToast(LeagueToast(region: region, text: outcome.won ? "Qualifier: you won!" : "Qualifier: you lost",
                                    sprite: foe.sprite, tone: outcome.won ? .good : .bad))
    }

    /// Writes the result down everywhere it counts. Returns what to say about it.
    private func bookQualifier(round: Int, index: Int, foe: LeagueFoe, won: Bool, manual: Bool, detail: FightDetail?,
                               region: GymRegion, now: Date) -> (closing: [String], pages: [String]) {
        guard let race = worldsRace, let battle = race.qualifier?.yourBattle?.battle else { return ([], []) }
        let them = battle.other(WorldsEntrant.you)
        updateWorlds { $0.race?.qualifier?.decide(round: round, index: index, winner: won ? WorldsEntrant.you : them) }
        recordFight(region, foe: foe, kind: .worlds, won: won, manual: manual, lp: 0, rank: regionLeague(region).rank,
                    detail: detail, now: now)
        let rival = foe.rivalID.map { recordRivalFight($0, region: region, foe: foe, won: won, detail: detail, now: now) }
        let prize = WorldsCircuit.prize(won: won)
        earnPrize(region, prize)
        var pages = ["You got \(GymBuilding.money(prize)) \(won ? "in prize money!" : "for taking part.")"]
        let how = manual ? "" : " Your team fought without you."
        guard let q = worldsRace?.qualifier else { return (rival?.closing ?? [], pages) }
        let record = q.record(WorldsEntrant.you)
        let venue = WorldsShow.venue(race.id)
        let name = WorldsRules.name(race.id)
        if q.isQualified(WorldsEntrant.you) {
            addNews(region, "You qualified for the World Championship of \(name) with \(record.wins) wins!\(how)", personal: true, now: now)
            addLegacy(region, "Qualified for the World Championship of \(name) through the World Qualifier.", now: now)
            postLeagueToast(LeagueToast(region: region, text: "Qualified for Worlds!", sprite: trainerSpriteID, tone: .good))
            pages.append("Three wins! You're going to the World Championship in \(venue.name)!")
        } else if q.isOut(WorldsEntrant.you) {
            addNews(region, "Three losses at the World Qualifier: no World Championship this month.\(how)", personal: true, now: now)
            pages.append("That's three losses: your qualifier ends here. The next race starts on "
                         + "\(WorldsRules.day(WorldsRules.raceStart(after: race.id))).")
        } else {
            addNews(region, "World Qualifier: you \(won ? "beat" : "lost to") \(foe.name). You're \(record.wins)–\(record.losses).\(how)",
                    personal: true, now: now)
            pages.append("You're \(record.wins)–\(record.losses) in the qualifier. Three wins and you're in!")
            let next = WorldsCircuit.qualifierOpens(race.id, round: round + 1)
            if now < next { pages.append("Your next qualifier battle is on \(WorldsRules.day(next)).") }
        }
        return (rival?.closing ?? [], pages + (rival?.after ?? []))
    }
}
