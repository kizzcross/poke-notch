//
//  WorldsCircuit.swift
//  PokeNotch
//
//  The road to each World Championship, like a season in esports: the day after a
//  championship ends, a race starts again from zero for everyone. Wins in the League
//  give you points; the League's other trainers earn theirs too. When the race
//  closes (the 14th), the best 8 go straight to the World Championship, and the next
//  16 play the World Qualifier: five days of Swiss rounds where three wins put you
//  in and three losses send you home. The 8 who make it fill the bracket. Pure
//  rules; the game side is GameStore+WorldsCircuit.swift.
//

import Foundation

// MARK: - The race

/// The race to one championship, and its qualifier once the race is over.
nonisolated struct WorldsRace: Codable, Sendable, Equatable {
    /// The championship it's for ("2027-01").
    var id: String
    var seed: Int
    /// Your points.
    var points = 0
    /// Where you were last told you stand (WorldsCircuit.Zone).
    var zone: Int?
    var qualifier: WorldsQualifier?
    /// Your points at the end of each day of the race (index = day).
    var log: [Int] = []
    /// When it really opened, if that's earlier than the calendar says: the first race
    /// on a save opens right away and counts what already happened (see firstRace).
    var opened: Date?
    /// Your battles outside the League count too. False for a race from before they
    /// did: its past battles are counted once, from the days' logs.
    var battlesCounted = true

    /// Points won on `day` (any day of the race, also one before the last).
    mutating func add(_ more: Int, day: Int) {
        while log.count <= day { log.append(log.last ?? points) }
        points += more
        for i in day..<log.count { log[i] += more }
    }

    /// Your points at the end of each day, like WorldsCircuit.curve.
    func curve(days: Int) -> [Int] {
        var curve = [0]
        for day in 0..<max(0, days) { curve.append(log.indices.contains(day) ? log[day] : (curve.last ?? 0)) }
        return curve
    }

    init(id: String, seed: Int) {
        self.id = id; self.seed = seed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        seed = c.value(.seed, or: 1)
        points = c.value(.points, or: 0)
        zone = c.value(.zone, or: nil)
        qualifier = c.value(.qualifier, or: nil)
        log = c.value(.log, or: [])
        opened = c.value(.opened, or: nil)
        battlesCounted = c.value(.battlesCounted, or: false)
    }
}

// MARK: - The qualifier

nonisolated struct QualifierBattle: Codable, Sendable, Equatable {
    var a: String
    var b: String
    /// "" until it's decided.
    var winner = ""

    var decided: Bool { !winner.isEmpty }
    func has(_ id: String) -> Bool { a == id || b == id }
    func other(_ id: String) -> String { a == id ? b : a }

    init(a: String, b: String, winner: String = "") {
        self.a = a; self.b = b; self.winner = winner
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        a = try c.decode(String.self, forKey: .a)
        b = try c.decode(String.self, forKey: .b)
        winner = c.value(.winner, or: "")
    }
}

/// The World Qualifier: sixteen trainers, Swiss rounds. Everyone plays someone with
/// the same record each round; three wins and you're in, three losses and you're out.
nonisolated struct WorldsQualifier: Codable, Sendable, Equatable {
    /// The best 8 of the race: straight to the championship.
    var direct: [WorldsEntrant]
    /// The next 16, best first.
    var entrants: [WorldsEntrant]
    /// Each round's battles.
    var rounds: [[QualifierBattle]] = []
    /// The last round of yours you were told about (−1 = none).
    var announced = -1
    /// The end was told.
    var told = false

    init(direct: [WorldsEntrant], entrants: [WorldsEntrant]) {
        self.direct = direct; self.entrants = entrants
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        direct = try c.decode([WorldsEntrant].self, forKey: .direct)
        entrants = try c.decode([WorldsEntrant].self, forKey: .entrants)
        rounds = c.value(.rounds, or: [])
        announced = c.value(.announced, or: -1)
        told = c.value(.told, or: false)
    }

    func entrant(_ id: String?) -> WorldsEntrant? { entrants.first { $0.id == id } ?? direct.first { $0.id == id } }
    /// 1 (best) to 16.
    func seed(_ id: String) -> Int { (entrants.firstIndex { $0.id == id } ?? entrants.count) + 1 }

    func record(_ id: String) -> (wins: Int, losses: Int) {
        var record = (wins: 0, losses: 0)
        for battle in rounds.joined() where battle.decided && battle.has(id) {
            battle.winner == id ? (record.wins += 1) : (record.losses += 1)
        }
        return record
    }

    func isQualified(_ id: String) -> Bool { record(id).wins >= WorldsCircuit.winsToQualify }
    func isOut(_ id: String) -> Bool { record(id).losses >= WorldsCircuit.winsToQualify }

    var qualified: [WorldsEntrant] { entrants.filter { isQualified($0.id) } }
    var isDone: Bool { entrants.allSatisfy { isQualified($0.id) || isOut($0.id) } }

    /// The round being played (its battles not all decided).
    var current: Int? { rounds.indices.last.flatMap { rounds[$0].allSatisfy(\.decided) ? nil : $0 } }

    var youPlay: Bool { entrants.contains(where: \.isYou) }
    var youGoDirect: Bool { direct.contains(where: \.isYou) }

    /// Your battle of the round being played, still to be fought.
    var yourBattle: (round: Int, index: Int, battle: QualifierBattle)? {
        guard let r = current, let i = rounds[r].firstIndex(where: { $0.has(WorldsEntrant.you) && !$0.decided }) else { return nil }
        return (r, i, rounds[r][i])
    }

    /// The championship's sixteen: the race's best 8, then those who qualified.
    var field: [WorldsEntrant] {
        var field = direct + qualified
        // Never short: the best records of the rest fill in.
        let rest = entrants.filter { !isQualified($0.id) }
            .sorted { record($0.id).wins != record($1.id).wins ? record($0.id).wins > record($1.id).wins : seed($0.id) < seed($1.id) }
        field += rest.prefix(max(0, WorldsRules.size - field.count))
        return Array(field.prefix(WorldsRules.size))
    }

    mutating func decide(round: Int, index: Int, winner: String) {
        guard rounds.indices.contains(round), rounds[round].indices.contains(index), !rounds[round][index].decided,
              rounds[round][index].has(winner) else { return }
        rounds[round][index].winner = winner
    }

    /// Draws the next round once the last one is over: the same records meet, the
    /// best seed against the lowest it hasn't played yet.
    mutating func pairNext() {
        guard rounds.count < WorldsCircuit.rounds, rounds.last?.allSatisfy(\.decided) ?? true else { return }
        let active = entrants.filter { !isQualified($0.id) && !isOut($0.id) }
        guard active.count >= 2 else { return }
        let met = Set(rounds.joined().flatMap { ["\($0.a)|\($0.b)", "\($0.b)|\($0.a)"] })
        let groups = Dictionary(grouping: active) { e -> Int in
            let r = record(e.id)
            return r.wins * 10 - r.losses
        }
        var battles: [QualifierBattle] = []
        var carry: [WorldsEntrant] = []
        for key in groups.keys.sorted(by: >) {
            var pool = carry + (groups[key] ?? []).sorted { seed($0.id) < seed($1.id) }
            while pool.count >= 2 {
                let top = pool.removeFirst()
                let pick = pool.lastIndex { !met.contains("\(top.id)|\($0.id)") } ?? pool.count - 1
                let other = pool.remove(at: pick)
                battles.append(QualifierBattle(a: top.id, b: other.id))
            }
            carry = pool
        }
        if !battles.isEmpty { rounds.append(battles) }
    }
}

// MARK: - Rules

nonisolated enum WorldsCircuit {
    /// Straight to the championship.
    static let direct = 8
    static let qualifierSize = 16
    static let rounds = 5
    static let winsToQualify = 3
    /// The race closes and the qualifier starts on this day of the month.
    static let qualifierDay = 14

    enum Zone: Int, Sendable {
        case direct, qualifier, out
    }

    static func zone(_ position: Int) -> Zone {
        position <= direct ? .direct : (position <= direct + qualifierSize ? .qualifier : .out)
    }

    // MARK: Dates

    static func previous(_ id: String) -> String { shift(id, by: -1) }
    static func next(_ id: String) -> String { shift(id, by: 1) }

    private static func shift(_ id: String, by months: Int) -> String {
        let parts = id.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return id }
        let index = parts[0] * 12 + parts[1] - 1 + months
        return String(format: "%04d-%02d", index / 12, index % 12 + 1)
    }

    /// The race starts the day after the championship before ends.
    static func raceOpens(_ id: String, calendar: Calendar = .current) -> Date {
        WorldsRules.raceStart(after: previous(id), calendar: calendar)
    }

    /// It closes when the qualifier starts.
    static func raceCloses(_ id: String, calendar: Calendar = .current) -> Date {
        qualifierOpens(id, round: 0, calendar: calendar)
    }

    static func qualifierOpens(_ id: String, round: Int, calendar: Calendar = .current) -> Date {
        WorldsRules.date(id, day: qualifierDay + round, calendar: calendar)
    }

    /// Past this, a battle of yours you didn't fight is fought without you.
    static func qualifierCloses(_ id: String, round: Int, calendar: Calendar = .current) -> Date {
        WorldsRules.date(id, day: qualifierDay + round + 1, calendar: calendar)
    }

    /// The championship whose race is on now (nil during the qualifier and the
    /// championship itself).
    static func raceID(_ now: Date, calendar: Calendar = .current) -> String? {
        let this = WorldsRules.editionID(now, calendar: calendar)
        if now >= WorldsRules.raceStart(after: this, calendar: calendar) { return next(this) }
        return now < raceCloses(this, calendar: calendar) ? this : nil
    }

    /// Whole days of the race played by `now` (the others' points come in daily).
    static func days(_ id: String, now: Date, calendar: Calendar = .current) -> Int {
        days(from: raceOpens(id, calendar: calendar), id: id, now: now, calendar: calendar)
    }

    /// The same for a race that may have opened early.
    static func days(_ race: WorldsRace, now: Date, calendar: Calendar = .current) -> Int {
        days(from: opens(race, calendar: calendar), id: race.id, now: now, calendar: calendar)
    }

    private static func days(from start: Date, id: String, now: Date, calendar: Calendar) -> Int {
        let end = min(now, raceCloses(id, calendar: calendar))
        return max(0, Int((end.timeIntervalSince(start) / 86_400).rounded(.down)))
    }

    /// When this race opened.
    static func opens(_ race: WorldsRace, calendar: Calendar = .current) -> Date {
        race.opened ?? raceOpens(race.id, calendar: calendar)
    }

    /// The race is on: open, and not closed into its qualifier yet.
    static func isOn(_ race: WorldsRace, now: Date, calendar: Calendar = .current) -> Bool {
        now >= opens(race, calendar: calendar) && now < raceCloses(race.id, calendar: calendar)
    }

    /// The first race on a save (an update, or a gym founded mid-month) doesn't wait
    /// for the calendar: it opens right away, for the next championship whose race
    /// can still be run, and it counts from the last day a race opened, so the League
    /// wins you already had count, and everyone else gets the same days. Between the
    /// 14th and the 29th (the qualifier and the championship) that's next month's
    /// race, opened early.
    static func firstRace(_ now: Date, calendar: Calendar = .current) -> (id: String, opened: Date) {
        let this = WorldsRules.editionID(now, calendar: calendar)
        if let id = raceID(now, calendar: calendar) { return (id, raceOpens(id, calendar: calendar)) }
        return (next(this), raceOpens(this, calendar: calendar))
    }

    // MARK: Points

    /// Any other battle you win (a trainer on the road, a gym, a raid, the Tower):
    /// a few points, for the first `battlesPerDay` of the day, so the Tower can't be
    /// farmed for the race.
    static let battlePoints = 3
    static let battlesPerDay = 15

    /// What the day's battles outside the League are worth.
    static func battlePoints(won: Int) -> Int { min(max(0, won), battlesPerDay) * battlePoints }

    /// What a League win is worth in the race.
    static func points(_ kind: LeagueChallengeKind) -> Int {
        switch kind {
        case .regular: 5
        case .tough, .rival, .title, .defense: 15
        case .promotion: 25
        case .permanence: 20
        case .worlds, .worldsFinal: 0
        }
    }

    /// The others: how much they earn on an average day, by rank and rating.
    static func dailyRate(_ e: WorldsEntrant) -> Double {
        // About what an active player makes (five League wins a day is ~37 points).
        let base: Double = e.isRival ? 27 : [21, 30, 38][min(2, e.rank.order)]
        let rating = Double(max(0, e.score % 2_000)) / 1_999
        return base * (0.8 + 0.4 * rating)
    }

    /// Their points after `days` days: a good or bad month, and good and bad days.
    static func points(_ e: WorldsEntrant, seed: Int, days: Int) -> Int {
        curve(e, seed: seed, days: days).last ?? 0
    }

    /// Their points at the end of each day of the race (the first is 0, at the start).
    static func curve(_ e: WorldsEntrant, seed: Int, days: Int) -> [Int] {
        var month = SeededGenerator(seed: stableHash("\(seed)|\(e.id)"))
        let form = 0.85 + 0.3 * unit(&month)
        let rate = dailyRate(e) * form
        var total = 0.0
        var curve = [0]
        for day in 0..<max(0, days) {
            var rng = SeededGenerator(seed: stableHash("\(seed)|\(e.id)|\(day)"))
            total += rate * (0.5 + unit(&rng))
            curve.append(Int(total.rounded()))
        }
        return curve
    }

    private static func unit(_ rng: inout SeededGenerator) -> Double { Double(rng.next() % 10_000) / 10_000 }

    /// The same on every launch (String.hashValue isn't).
    static func stableHash(_ text: String) -> UInt64 {
        text.utf8.reduce(0xCBF2_9CE4_8422_2325 as UInt64) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }

    // MARK: Standings

    nonisolated struct Standing: Sendable, Equatable, Identifiable {
        var entrant: WorldsEntrant
        let points: Int
        var position = 0
        var id: String { entrant.id }
    }

    /// Everyone in the race, best first. Someone with a seat in two regions runs once.
    static func standings(_ rows: [WorldRanking.Row], race: WorldsRace, now: Date, calendar: Calendar = .current) -> [Standing] {
        let days = days(race, now: now, calendar: calendar)
        var names = Set<String>()
        var list: [Standing] = []
        for row in rows {
            if !row.isPlayer, !row.isRival, !names.insert(row.name).inserted { continue }
            let e = WorldsEntrant(row)
            list.append(Standing(entrant: e, points: row.isPlayer ? race.points : points(e, seed: race.seed, days: days)))
        }
        // Ties: the better world ranking first.
        list.sort { $0.points != $1.points ? $0.points > $1.points : $0.entrant.position < $1.entrant.position }
        for i in list.indices {
            list[i].position = i + 1
            list[i].entrant.position = i + 1
        }
        return list
    }

    /// The race is over: the best 8 go straight in, the next 16 play the qualifier.
    static func qualifier(_ standings: [Standing]) -> WorldsQualifier? {
        guard standings.count >= direct + qualifierSize else { return nil }
        var q = WorldsQualifier(direct: standings.prefix(direct).map(\.entrant),
                                entrants: standings.dropFirst(direct).prefix(qualifierSize).map(\.entrant))
        q.pairNext()
        return q
    }

    /// A qualifier battle you don't play: the same battle always ends the same way.
    static func winner(_ battle: QualifierBattle, round: Int, index: Int, in q: WorldsQualifier, seed: Int) -> String {
        guard let a = q.entrant(battle.a), let b = q.entrant(battle.b) else { return battle.a }
        var rng = SeededGenerator(seed: stableHash("\(seed)|q\(round)|\(index)"))
        return unit(&rng) < WorldsRules.chance(a, over: b) ? a.id : b.id
    }

    /// What a qualifier battle pays.
    static func prize(won: Bool) -> Int { won ? 500 : 150 }
}
