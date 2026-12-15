//
//  GameStore+WorldsStats.swift
//  PokeNotch
//
//  The World Championship's numbers (rules in WorldsStats.swift): box scores from
//  the battles fought in front of you, the rest filled in when it ends, the MVP,
//  and everyone's history for their profile.
//

import Foundation

extension GameStore {
    /// A trainer's team at the championship, their ace last.
    func worldsTeam(_ e: WorldsEntrant) -> [Int] {
        if e.isYou { return teamMembers().map(\.speciesID) }
        let last = PokemonPool(maxGeneration: xp.gameSettings().maxGeneration).lastSpeciesID
        return WorldsRules.foe(e, rival: rival(e.id), round: .sixteen, teamLevel: 50, lastSpeciesID: last)?.team.map(\.species) ?? []
    }

    /// A battle fought in front of you: what really happened. `left` is the
    /// session's player side (you, or the first trainer of a battle you watch).
    func recordWorldsBox(_ match: WorldsMatch, winner: String, session: BattleSession, left: String, right: String) {
        func lines(_ side: BattleSide, trainer: String, kos: [Int: Int]) -> [WorldsKO] {
            session.team(side).enumerated().map { i, c in
                WorldsKO(trainer: trainer, species: c.pokemonID ?? 0, name: c.name, kos: kos[i] ?? 0,
                         mon: trainer == WorldsEntrant.you ? c.id : nil)
            }
        }
        let winnerSide: BattleSide = winner == left ? .player : .opponent
        let team = session.team(winnerSide)
        let box = WorldsBox(winner: winner, left: max(1, team.filter { !$0.isFainted }.count), team: team.count,
                            lines: lines(.player, trainer: left, kos: session.knockouts)
                                + lines(.opponent, trainer: right, kos: session.foeKnockouts),
                            live: true)
        updateWorlds { s in
            guard s.current?.id == self.worlds?.id else { return }
            s.current?.boxes[WorldsEdition.key(match)] = box
        }
    }

    /// Every decided battle without a box score gets one that fits its result.
    func fillWorldsBoxes() {
        guard let edition = worlds else { return }
        var boxes = edition.boxes
        let mine = teamMembers()
        for match in WorldsRound.allCases.flatMap(edition.matches) {
            let key = WorldsEdition.key(match)
            guard let winner = match.winner, boxes[key] == nil else { continue }
            var box = WorldsStats.simulated(winner: winner, a: (match.a.id, worldsTeam(match.a)),
                                            b: (match.b.id, worldsTeam(match.b)), seed: edition.seed, key: key)
            // Your team fought on its own: still your own Pokémon.
            var n = 0
            for i in box.lines.indices where box.lines[i].trainer == WorldsEntrant.you {
                if mine.indices.contains(n) {
                    box.lines[i].mon = mine[n].uuid.uuidString
                    box.lines[i].name = mine[n].displayName
                }
                n += 1
            }
            boxes[key] = box
        }
        guard boxes != edition.boxes else { return }
        updateWorlds { $0.current?.boxes = boxes }
    }

    /// The championship is over: its MVP, and everyone's line in the history.
    func closeWorldsStats(_ edition: WorldsEdition, region: GymRegion, now: Date) {
        guard !network.worlds.mvps.contains(where: { $0.edition == edition.id }),
              !network.worlds.history.contains(where: { $0.edition == edition.id }) else { return }
        fillWorldsBoxes()
        guard let done = worlds, done.id == edition.id else { return }
        let mvp = WorldsStats.mvp(done)
        let qualifier = network.worlds.race.flatMap { $0.id == done.id ? $0.qualifier : nil }
        let results = WorldsStats.results(done, qualifier: qualifier, mvp: mvp)
        updateWorlds { s in
            s.history += results
            if s.history.count > WorldsStats.maxHistory { s.history.removeFirst(s.history.count - WorldsStats.maxHistory) }
            if let mvp, let champion = done.champion {
                s.mvps.insert(WorldsMVP(edition: done.id, trainer: champion.id, trainerName: champion.name,
                                        sprite: champion.sprite, line: mvp), at: 0)
            }
        }
        if let mvp, mvp.trainer == WorldsEntrant.you {
            let name = mvp.name.isEmpty ? "Your ace" : "Your \(mvp.name)"
            addLegacy(region, "\(name) was the MVP of the World Championship of \(WorldsRules.name(done.id)), with \(mvp.kos) knockouts.", now: now)
            postLeagueToast(LeagueToast(region: region, text: "World Championship MVP!", sprite: trainerSpriteID, tone: .good))
        }
        Task { await resolveWorldsNames() }
    }

    /// Names for the box scores filled in without a battle (looked up once, then cached).
    func resolveWorldsNames() async {
        var species = Set<Int>()
        for box in worlds?.boxes.values.map({ $0 }) ?? [] { for l in box.lines where l.name.isEmpty { species.insert(l.species) } }
        for m in network.worlds.mvps where m.name.isEmpty { species.insert(m.species) }
        guard !species.isEmpty else { return }
        var names: [Int: String] = [:]
        for id in species where id > 0 {
            if let r = try? await repository.resolve(idOrName: String(id)) { names[id] = r.name }
        }
        guard !names.isEmpty else { return }
        updateWorlds { s in
            if var e = s.current {
                for (key, var box) in e.boxes {
                    for i in box.lines.indices where box.lines[i].name.isEmpty { box.lines[i].name = names[box.lines[i].species] ?? "" }
                    e.boxes[key] = box
                }
                s.current = e
            }
            for i in s.mvps.indices where s.mvps[i].name.isEmpty { s.mvps[i].name = names[s.mvps[i].species] ?? "" }
        }
    }

    // MARK: - Profiles

    /// Everything a trainer's profile shows: who they are, and what they're up to
    /// right now (it changes every day of the race).
    struct WorldsProfile {
        var entrant: WorldsEntrant
        var worldPosition: Int?
        var rating: Double
        var race: WorldsCircuit.Standing?
        /// Places gained since yesterday in the race (negative: lost).
        var move = 0
        /// Their race points day by day, and what today brought.
        var curve: [Int] = []
        var today = 0
        var qualifier: (wins: Int, losses: Int)?
        var career: WorldsStats.Career
        var team: [Int]
        /// This month's championship: their battles so far, and whether they're still in.
        var thisMonth: [Bool]
        var stillIn = false
        var reigning = false
        var mvps: [WorldsMVP]
        var headline = ""
        var quote: String?
        var news: [String] = []
    }

    func worldsProfile(_ id: String, now: Date = Date()) -> WorldsProfile? {
        let rows = worldRows()
        let scores = rows.map(\.score)
        let row = rows.first { id == WorldsEntrant.you ? $0.isPlayer : $0.id == id }
        let known = row.map(WorldsEntrant.init) ?? worlds?.entrant(id) ?? worldsRace?.qualifier?.entrant(id)
        guard var entrant = known else { return nil }
        if entrant.isYou { entrant.name = trainerName; entrant.sprite = trainerSpriteID }
        var p = WorldsProfile(entrant: entrant, worldPosition: row?.position,
                              rating: WorldsStats.rating(score: row?.score ?? (scores.min() ?? 0), among: scores),
                              career: WorldsStats.career(id, history: worldsHistory),
                              team: worldsTeam(entrant), thisMonth: [], mvps: worldsMVPs.filter { $0.trainer == id })

        // The race: today's place, yesterday's, and the points day by day.
        if let race = worldsRace, race.id == liveRaceID(now) || race.qualifier != nil {
            let end = race.qualifier == nil ? now : WorldsCircuit.raceCloses(race.id)
            let days = WorldsCircuit.days(race, now: end)
            p.race = WorldsCircuit.standings(rows, race: race, now: end).first { $0.id == entrant.id }
            if race.qualifier == nil, days > 0 {
                var yesterday = race
                yesterday.points = race.curve(days: days).last ?? 0
                let before = WorldsCircuit.standings(rows, race: yesterday, now: end.addingTimeInterval(-86_400))
                    .first { $0.id == entrant.id }
                if let before, let race = p.race { p.move = before.position - race.position }
            }
            if entrant.isYou {
                p.curve = race.curve(days: days) + [race.points]
                p.today = race.points - (race.curve(days: days).last ?? 0)
            } else {
                p.curve = WorldsCircuit.curve(entrant, seed: race.seed, days: days)
                p.today = p.curve.count > 1 ? p.curve[p.curve.count - 1] - p.curve[p.curve.count - 2] : 0
            }
        }
        p.qualifier = worldsRace?.qualifier.flatMap { q in q.entrants.contains { $0.id == id } ? q.record(id) : nil }
        if let e = worlds, !e.isOver, e.entrants.contains(where: { $0.id == id }) {
            p.thisMonth = WorldsStats.form(id, in: e)
            p.stillIn = !p.thisMonth.contains(false)
        }
        if let last = worldsChampions.first {
            p.reigning = entrant.isYou ? last.isYou : (!last.isYou && last.name == entrant.name)
        }
        p.headline = WorldsStats.headline(p.headlineFacts)
        p.quote = entrant.isYou ? nil : WorldsStats.quote(p.headlineFacts, name: entrant.name)
        if let region = leagueCareer {
            p.news = regionLeague(region).news.filter { $0.text.contains(entrant.isYou ? "you" : entrant.name) }
                .prefix(2).map(\.text)
            if entrant.isYou { p.news = [] }
        }
        return p
    }

    /// You played in a World Championship (the Trainer Card's fourth star).
    var playedWorlds: Bool {
        worlds?.youPlay == true || network.worlds.history.contains {
            $0.trainer == WorldsEntrant.you && $0.finish != WorldsStats.Finish.qualifier.rawValue
        }
    }

    /// Your Pokémon that were a championship's MVP, newest first.
    var yourWorldsMVPs: [WorldsMVP] { network.worlds.mvps.filter(\.isYours) }

    // MARK: - Before you

    private static var worldsPastCache: (info: WorldsPastInfo, past: WorldsPast)?

    /// The championships before this save's first (WorldsPast), worked out once per launch.
    var worldsPast: WorldsPast? {
        guard let info = network.worlds.past else { return nil }
        if let cached = Self.worldsPastCache, cached.info == info { return cached.past }
        let past = WorldsPast.make(info)
        Self.worldsPastCache = (info, past)
        return past
    }

    /// Once per save: its past ends the month before the first championship it plays
    /// (this month's, unless this month's is already over).
    func ensureWorldsPast(now: Date) {
        guard network.worlds.past == nil else { return }
        let this = WorldsRules.editionID(now)
        var first = now >= WorldsRules.raceStart(after: this) ? WorldsCircuit.next(this) : this
        let played = [worlds?.id].compactMap { $0 } + network.worlds.champions.map(\.id) + network.worlds.history.map(\.edition)
        for id in played where id < first { first = id }
        updateWorlds { $0.past = WorldsPastInfo(seed: Int.random(in: 1...Int(Int32.max)), until: first) }
    }

    /// Everyone's results, this save's and from before it.
    var worldsHistory: [WorldsResult] { network.worlds.history + (worldsPast?.results ?? []) }

    /// Every championship's MVP, newest first.
    var worldsMVPs: [WorldsMVP] { network.worlds.mvps + (worldsPast?.mvps ?? []) }

    /// Every World Champion, newest first.
    var worldsChampions: [WorldsChampion] { network.worlds.champions + (worldsPast?.champions ?? []) }

    /// The last championship that's over: this save's, or the one before it.
    var lastWorlds: WorldsEdition? {
        if let edition = worlds, edition.champion != nil { return edition }
        return worldsPast?.editions.last
    }
}

extension GameStore.WorldsProfile {
    var headlineFacts: WorldsStats.Facts {
        WorldsStats.Facts(isYou: entrant.isYou, reigning: reigning, thisMonth: thisMonth, stillIn: stillIn,
                          qualifier: qualifier, racePosition: race?.position, move: move, titles: career.titles)
    }
}
