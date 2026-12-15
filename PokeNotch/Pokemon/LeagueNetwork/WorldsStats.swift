//
//  WorldsStats.swift
//  PokeNotch
//
//  The numbers of the World Championship, like an esports stats site: a box score
//  for every battle (who knocked out whom, how many were left), the championship's
//  MVP (the champion's Pokémon with the most knockouts), and every trainer's
//  history from one championship to the next, for their profile. Battles fought
//  in front of you keep what really happened; the others get a box score that
//  fits their result, the same on every launch. Pure rules; the game side is
//  GameStore+WorldsStats.swift.
//

import Foundation

/// One Pokémon's part in a battle.
nonisolated struct WorldsKO: Codable, Sendable, Equatable {
    /// Its trainer (a WorldsEntrant id).
    var trainer: String
    var species: Int
    /// Its name ("" until it's been looked up).
    var name = ""
    var kos = 0
    /// One of yours: its id.
    var mon: String?

    init(trainer: String, species: Int, name: String = "", kos: Int = 0, mon: String? = nil) {
        self.trainer = trainer; self.species = species; self.name = name; self.kos = kos; self.mon = mon
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        trainer = try c.decode(String.self, forKey: .trainer)
        species = c.value(.species, or: 0)
        name = c.value(.name, or: "")
        kos = c.value(.kos, or: 0)
        mon = c.value(.mon, or: nil)
    }
}

/// A battle's box score.
nonisolated struct WorldsBox: Codable, Sendable, Equatable {
    var winner: String
    /// How many Pokémon the winner had left, out of how many.
    var left: Int
    var team: Int
    var lines: [WorldsKO]
    /// It was fought in front of you (yours, or one you watched).
    var live = false

    init(winner: String, left: Int, team: Int, lines: [WorldsKO], live: Bool = false) {
        self.winner = winner; self.left = left; self.team = team; self.lines = lines; self.live = live
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        winner = c.value(.winner, or: "")
        left = c.value(.left, or: 1)
        team = c.value(.team, or: 6)
        lines = c.value(.lines, or: [])
        live = c.value(.live, or: false)
    }

    /// "4–0": Pokémon left against none.
    var score: String { "\(left)–0" }
}

/// How a trainer did in one championship (and its qualifier).
nonisolated struct WorldsResult: Codable, Sendable, Equatable, Identifiable {
    var edition: String
    var trainer: String
    var name: String
    var sprite: String
    /// Their seed at the championship (0 = didn't get in).
    var seed = 0
    /// How far they got (WorldsStats.Finish).
    var finish: Int
    var wins = 0
    var losses = 0
    var kos = 0
    var mvp = false
    /// Their World Qualifier, if they played it.
    var qualifierWins: Int?
    var qualifierLosses: Int?

    var id: String { "\(edition)|\(trainer)" }

    init(edition: String, trainer: String, name: String, sprite: String, finish: Int) {
        self.edition = edition; self.trainer = trainer; self.name = name; self.sprite = sprite; self.finish = finish
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        edition = try c.decode(String.self, forKey: .edition)
        trainer = try c.decode(String.self, forKey: .trainer)
        name = c.value(.name, or: "")
        sprite = c.value(.sprite, or: "")
        seed = c.value(.seed, or: 0)
        finish = c.value(.finish, or: WorldsStats.Finish.qualifier.rawValue)
        wins = c.value(.wins, or: 0)
        losses = c.value(.losses, or: 0)
        kos = c.value(.kos, or: 0)
        mvp = c.value(.mvp, or: false)
        qualifierWins = c.value(.qualifierWins, or: nil)
        qualifierLosses = c.value(.qualifierLosses, or: nil)
    }
}

/// A championship's MVP.
nonisolated struct WorldsMVP: Codable, Sendable, Equatable, Identifiable {
    var edition: String
    var trainer: String
    var trainerName: String
    var sprite: String
    var species: Int
    var name: String
    var kos: Int
    /// Yours: the Pokémon's id.
    var mon: String?

    var id: String { edition }
    var isYours: Bool { trainer == WorldsEntrant.you }

    init(edition: String, trainer: String, trainerName: String, sprite: String, line: WorldsKO) {
        self.edition = edition; self.trainer = trainer; self.trainerName = trainerName; self.sprite = sprite
        species = line.species; name = line.name; kos = line.kos; mon = line.mon
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        edition = try c.decode(String.self, forKey: .edition)
        trainer = c.value(.trainer, or: "")
        trainerName = c.value(.trainerName, or: "")
        sprite = c.value(.sprite, or: "")
        species = c.value(.species, or: 0)
        name = c.value(.name, or: "")
        kos = c.value(.kos, or: 0)
        mon = c.value(.mon, or: nil)
    }
}

nonisolated enum WorldsStats {
    /// How far someone got.
    enum Finish: Int, Sendable, Comparable {
        case qualifier = -1, sixteen, quarter, semi, final, champion

        static func < (a: Finish, b: Finish) -> Bool { a.rawValue < b.rawValue }

        var name: String {
            switch self {
            case .qualifier: "Qualifier"
            case .sixteen: "Round of 16"
            case .quarter: "Quarterfinals"
            case .semi: "Semifinals"
            case .final: "Runner-up"
            case .champion: "Champion"
            }
        }

        /// Esports style: "1st", "2nd", "3-4th"…
        var place: String {
            switch self {
            case .champion: "1st"
            case .final: "2nd"
            case .semi: "3-4th"
            case .quarter: "5-8th"
            case .sixteen: "9-16th"
            case .qualifier: "17-24th"
            }
        }
    }

    /// History kept per trainer (oldest dropped).
    static let maxHistory = 800

    // MARK: Box scores

    /// A box score for a battle nobody saw: the winner keeps one to four of their
    /// team, the knockouts go mostly to each side's ace (the last of their team).
    static func simulated(winner: String, a: (id: String, team: [Int]), b: (id: String, team: [Int]), seed: Int,
                          key: String) -> WorldsBox {
        let (won, lost) = winner == a.id ? (a, b) : (b, a)
        var rng = SeededGenerator(seed: WorldsCircuit.stableHash("\(seed)|box|\(key)"))
        let wonTeam = won.team.isEmpty ? [0] : won.team, lostTeam = lost.team.isEmpty ? [0] : lost.team
        // Close battles happen more than walkovers.
        let roll = Int(rng.next() % 100)
        let left = min(wonTeam.count, roll < 40 ? 1 : (roll < 72 ? 2 : (roll < 92 ? 3 : 4)))
        var lines = wonTeam.map { WorldsKO(trainer: won.id, species: $0) } + lostTeam.map { WorldsKO(trainer: lost.id, species: $0) }
        func hand(_ count: Int, to trainer: String) {
            let idx = lines.indices.filter { lines[$0].trainer == trainer }
            guard !idx.isEmpty else { return }
            for _ in 0..<count {
                // The ace (last) is three times as likely.
                let weights = idx.enumerated().map { $0.offset == idx.count - 1 ? 3 : 1 }
                var pick = Int(rng.next() % UInt64(weights.reduce(0, +)))
                for (i, w) in weights.enumerated() {
                    if pick < w { lines[idx[i]].kos += 1; break }
                    pick -= w
                }
            }
        }
        hand(lostTeam.count, to: won.id)
        hand(wonTeam.count - left, to: lost.id)
        return WorldsBox(winner: won.id, left: left, team: wonTeam.count, lines: lines)
    }

    // MARK: The whole championship

    /// Every Pokémon's knockouts over the championship, most first.
    static func leaders(_ e: WorldsEdition) -> [WorldsKO] {
        var totals: [String: WorldsKO] = [:]
        var order: [String] = []
        for match in WorldsRound.allCases.flatMap(e.matches) {
            guard let box = e.boxes[WorldsEdition.key(match)] else { continue }
            for line in box.lines {
                let key = "\(line.trainer)|\(line.mon ?? String(line.species))"
                if totals[key] == nil { totals[key] = WorldsKO(trainer: line.trainer, species: line.species, name: line.name, mon: line.mon); order.append(key) }
                totals[key]?.kos += line.kos
                if totals[key]?.name.isEmpty == true { totals[key]?.name = line.name }
            }
        }
        return order.compactMap { totals[$0] }.enumerated()
            .sorted { $0.element.kos != $1.element.kos ? $0.element.kos > $1.element.kos : $0.offset < $1.offset }
            .map(\.element)
    }

    /// The MVP: the champion's Pokémon with the most knockouts.
    static func mvp(_ e: WorldsEdition) -> WorldsKO? {
        guard let champion = e.champion else { return nil }
        return leaders(e).first { $0.trainer == champion.id && $0.kos > 0 }
    }

    /// A trainer's battles at this championship, in order: won or lost.
    static func form(_ id: String, in e: WorldsEdition) -> [Bool] {
        WorldsRound.allCases.flatMap(e.matches).compactMap { m in
            guard let winner = m.winner, m.a.id == id || m.b.id == id else { return nil }
            return winner == id
        }
    }

    static func finish(_ id: String, in e: WorldsEdition) -> Finish {
        guard e.entrants.contains(where: { $0.id == id }) else { return .qualifier }
        if e.champion?.id == id { return .champion }
        for round in WorldsRound.allCases {
            if e.matches(round).contains(where: { ($0.a.id == id || $0.b.id == id) && $0.winner != nil && $0.winner != id }) {
                return Finish(rawValue: round.rawValue) ?? .sixteen
            }
        }
        return .sixteen
    }

    /// How everyone did: the sixteen, and the qualifier's other eight.
    static func results(_ e: WorldsEdition, qualifier: WorldsQualifier?, mvp: WorldsKO?) -> [WorldsResult] {
        let kos = Dictionary(grouping: leaders(e), by: \.trainer).mapValues { $0.reduce(0) { $0 + $1.kos } }
        var list: [WorldsResult] = e.entrants.map { entrant in
            var r = WorldsResult(edition: e.id, trainer: entrant.id, name: entrant.name, sprite: entrant.sprite,
                                 finish: finish(entrant.id, in: e).rawValue)
            let form = form(entrant.id, in: e)
            r.seed = e.seedNumber(entrant.id)
            r.wins = form.filter { $0 }.count
            r.losses = form.count - r.wins
            r.kos = kos[entrant.id] ?? 0
            r.mvp = mvp?.trainer == entrant.id
            return r
        }
        if let qualifier {
            for entrant in qualifier.entrants {
                let record = qualifier.record(entrant.id)
                if let i = list.firstIndex(where: { $0.trainer == entrant.id }) {
                    list[i].qualifierWins = record.wins
                    list[i].qualifierLosses = record.losses
                } else {
                    var r = WorldsResult(edition: e.id, trainer: entrant.id, name: entrant.name, sprite: entrant.sprite,
                                         finish: Finish.qualifier.rawValue)
                    r.qualifierWins = record.wins
                    r.qualifierLosses = record.losses
                    list.append(r)
                }
            }
        }
        return list
    }

    // MARK: A trainer's profile

    nonisolated struct Career: Sendable, Equatable {
        var played = 0
        var titles = 0
        var finals = 0
        var mvps = 0
        var wins = 0
        var losses = 0
        var kos = 0
        var qualifierWins = 0
        var qualifierLosses = 0
        var best: Finish?
        /// Newest first.
        var events: [WorldsResult] = []

        var winRate: Int? { wins + losses == 0 ? nil : Int((Double(wins) / Double(wins + losses) * 100).rounded()) }
    }

    static func career(_ id: String, history: [WorldsResult]) -> Career {
        var c = Career()
        let mine = history.filter { $0.trainer == id }
        for r in mine {
            let finish = Finish(rawValue: r.finish) ?? .qualifier
            if finish != .qualifier { c.played += 1 }
            if finish == .champion { c.titles += 1 }
            if finish >= .final { c.finals += 1 }
            if r.mvp { c.mvps += 1 }
            c.wins += r.wins; c.losses += r.losses; c.kos += r.kos
            c.qualifierWins += r.qualifierWins ?? 0
            c.qualifierLosses += r.qualifierLosses ?? 0
            c.best = max(c.best ?? finish, finish)
        }
        c.events = mine.sorted { $0.edition > $1.edition }
        return c
    }

    // MARK: What they're up to

    /// What a profile's headline and quote are made from.
    nonisolated struct Facts: Sendable, Equatable {
        var isYou = false
        var reigning = false
        var thisMonth: [Bool] = []
        var stillIn = false
        var qualifier: (wins: Int, losses: Int)?
        var racePosition: Int?
        var move = 0
        var titles = 0

        static func == (a: Facts, b: Facts) -> Bool {
            a.isYou == b.isYou && a.reigning == b.reigning && a.thisMonth == b.thisMonth && a.stillIn == b.stillIn
                && a.qualifier?.wins == b.qualifier?.wins && a.qualifier?.losses == b.qualifier?.losses
                && a.racePosition == b.racePosition && a.move == b.move && a.titles == b.titles
        }
    }

    /// One line on where they are right now, the most important thing first.
    static func headline(_ f: Facts) -> String {
        let they = f.isYou ? "You're" : "They're"
        if !f.thisMonth.isEmpty || f.stillIn {
            let wins = f.thisMonth.filter { $0 }.count
            if f.stillIn {
                return wins == 0 ? "\(they) in this month's World Championship." : "Still in the World Championship, \(wins)–0 so far."
            }
            return "Knocked out of this month's World Championship."
        }
        if let q = f.qualifier {
            if q.wins >= WorldsCircuit.winsToQualify { return "Qualified for the World Championship through the qualifier." }
            if q.losses >= WorldsCircuit.winsToQualify { return "Out of the World Qualifier, \(q.wins)–\(q.losses)." }
            if q.wins == WorldsCircuit.winsToQualify - 1 { return "World Qualifier: \(q.wins)–\(q.losses). One more win and \(f.isYou ? "you're" : "they're") in." }
            return "Playing the World Qualifier: \(q.wins)–\(q.losses)."
        }
        if let position = f.racePosition {
            let moved = f.move > 0 ? " Up \(f.move) today." : (f.move < 0 ? " Down \(-f.move) today." : "")
            if f.reigning { return "The reigning World Champion, #\(position) in the race." + moved }
            switch WorldsCircuit.zone(position) {
            case _ where position == 1: return "Leading the race to Worlds." + moved
            case .direct: return "#\(position) in the race: straight to Worlds for now." + moved
            case .qualifier: return "#\(position) in the race: in the qualifier zone." + moved
            case .out: return "#\(position) in the race, outside the top \(WorldsCircuit.direct + WorldsCircuit.qualifierSize)." + moved
            }
        }
        if f.reigning { return "The reigning World Champion." }
        return f.titles > 0 ? "World Champion \(f.titles == 1 ? "once" : "\(f.titles) times")." : "Still chasing a first world title."
    }

    /// What they'd say about it, in their own words.
    static func quote(_ f: Facts, name: String) -> String {
        let pick = Int(WorldsCircuit.stableHash(name) % 2)
        func say(_ a: String, _ b: String) -> String { pick == 0 ? a : b }
        if f.stillIn { return say("One battle at a time. That's how you win this.", "I didn't come all this way to lose now.") }
        if !f.thisMonth.isEmpty { return say("It hurts. But I'll be back next month.", "That's how it goes. The race starts again.") }
        if let q = f.qualifier {
            if q.wins >= WorldsCircuit.winsToQualify { return say("I made it. Now the real thing starts.", "The qualifier is done. Worlds, here I come.") }
            if q.losses >= WorldsCircuit.winsToQualify { return say("Not this time. I'll race harder next month.", "I'll be back, and I'll go straight in.") }
            return say("Every battle here is a final.", "Three wins. That's all I need.")
        }
        if f.reigning { return say("Come and take the title from me, if you can.", "Everyone wants my trophy. Let them try.") }
        if let position = f.racePosition {
            switch WorldsCircuit.zone(position) {
            case _ where position == 1: return say("Everyone's chasing me now. Good.", "First place. I plan to keep it.")
            case .direct: return say("Straight to Worlds. That's the plan.", "I'd rather skip the qualifier, thanks.")
            case .qualifier: return say("The qualifier doesn't scare me.", "A few more wins and I'm in the top 8.")
            case .out: return say("It's a long race. I'm not done yet.", "Watch me climb.")
            }
        }
        return say("I'll see you at Worlds.", "My team is ready for anyone.")
    }

    /// Like a stats site's rating: about 1.00 for an average trainer of the world
    /// ranking, higher for the strongest. From the ranking's score.
    static func rating(score: Int, among scores: [Int]) -> Double {
        guard let low = scores.min(), let high = scores.max(), high > low else { return 1 }
        let x = Double(score - low) / Double(high - low)
        return ((0.72 + 0.6 * x * x * (3 - 2 * x)) * 100).rounded() / 100
    }
}
