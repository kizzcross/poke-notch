//
//  DefenseRules.swift
//  PokeNotch
//
//  Keeping your region safe (the threats are in DefenseCatalog.swift). With a seat in
//  a region's League, people call on you: about once a day someone comes to your gym
//  for help. The evil team is always up to something, one story at a time: each one
//  goes chapter by chapter (grunts, then an admin, then the boss), with a Pokémon out
//  of control now and then. Once its climax is over, things calm down, and the next
//  story starts small again (no story is harder than another). Answer in time and the town
//  is saved (LP, reputation, prize money, candy); leave it two days and another
//  League member goes instead, and you lose a little LP. Pure rules: no timers, only
//  dates compared when the League is looked at.
//

import Foundation

// MARK: - Saved state

/// What a call is about.
nonisolated enum DefenseThreatKind: String, Codable, Sendable {
    case villain, rogue
}

/// One call for help, from the moment it comes until it's closed.
nonisolated struct DefenseIncident: Codable, Sendable, Equatable, Identifiable {
    var id = UUID()
    var region: String
    var kind: DefenseThreatKind
    /// A ThreatChapter's or RogueThreat's id.
    var threatID: String
    var startedAt: Date
    /// Past this, someone else goes instead.
    var deadline: Date
    /// Battles won so far.
    var won = 0
    /// Battles lost (you can try again until the deadline).
    var lost = 0
    /// You heard the caller out (the plea doesn't play again).
    var answered = false
    /// "Later": the notch doesn't open on it until then.
    var laterUntil: Date?
    /// All battles won: the town celebrates until you close it.
    var clearedAt: Date?
    var seed: Int

    init(region: GymRegion, kind: DefenseThreatKind, threatID: String, startedAt: Date, seed: Int) {
        self.region = region.rawValue; self.kind = kind; self.threatID = threatID
        self.startedAt = startedAt; self.deadline = startedAt.addingTimeInterval(DefenseBalance.window); self.seed = seed
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, or: UUID())
        region = c.value(.region, or: GymRegion.kanto.rawValue)
        kind = c.value(.kind, or: .villain)
        threatID = try c.decode(String.self, forKey: .threatID)
        startedAt = c.value(.startedAt, or: Date())
        deadline = c.value(.deadline, or: startedAt.addingTimeInterval(DefenseBalance.window))
        won = c.value(.won, or: 0)
        lost = c.value(.lost, or: 0)
        answered = c.value(.answered, or: false)
        laterUntil = c.value(.laterUntil, or: nil)
        clearedAt = c.value(.clearedAt, or: nil)
        seed = c.value(.seed, or: 1)
    }

    var gymRegion: GymRegion { GymRegion(rawValue: region) ?? .kanto }
    var chapter: ThreatChapter? { kind == .villain ? DefenseCatalog.chapter(threatID) : nil }
    var rogue: RogueThreat? { kind == .rogue ? DefenseCatalog.rogue(threatID) : nil }
    var isCleared: Bool { clearedAt != nil }

    /// Who you fight, in order.
    var foes: [ThreatFoe] { chapter?.foes ?? [.boss] }
    var place: String { chapter?.place ?? rogue?.place ?? "" }
    var art: String { chapter?.art ?? rogue?.art ?? "fx/bg-city.png" }
    var focus: Double { chapter?.focus ?? rogue?.focus ?? 0.4 }
    var night: Bool { chapter?.night ?? rogue?.night ?? false }
    var caller: DefenseCaller? { chapter?.caller ?? rogue?.caller }
    var deed: String { chapter?.deed ?? rogue?.deed ?? "" }
    var plea: [String] { chapter?.plea ?? rogue?.plea ?? [] }

    /// The next battle (nil once they're all won).
    var nextFoe: ThreatFoe? { foes.indices.contains(won) ? foes[won] : nil }
}

/// Your watch over one region: where its story is.
nonisolated struct DefenseArc: Codable, Sendable, Equatable {
    /// Place in DefenseBalance.cycle.
    var step = 0
    /// How many stories have ended in the region (which one runs now: DefenseRules.story).
    var arc = 0
    /// The next out-of-control Pokémon.
    var rogue = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        step = c.value(.step, or: 0)
        arc = c.value(.arc, or: 0)
        rogue = c.value(.rogue, or: 0)
    }
}

/// How a call ended.
nonisolated enum DefenseOutcome: String, Codable, Sendable {
    /// The town is safe thanks to you.
    case saved
    /// You stopped the boss (the plan's last chapter).
    case boss
    /// You calmed a Pokémon out of control.
    case calmed
    /// Someone else went.
    case missed
}

nonisolated struct DefenseLogEntry: Codable, Sendable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var region: String
    var place: String
    var text: String
    /// A trainer sprite (the boss, a grunt, who went instead).
    var sprite: String?
    /// The Pokémon calmed (instead of a trainer).
    var pokemonID: Int?
    var outcome: DefenseOutcome
    /// The chapter or Pokémon the call was about (its town's card on the Defense page).
    var threatID: String?

    init(date: Date, region: GymRegion, place: String, text: String, sprite: String?, pokemonID: Int? = nil,
         outcome: DefenseOutcome, threatID: String? = nil) {
        self.date = date; self.region = region.rawValue; self.place = place; self.text = text
        self.sprite = sprite; self.pokemonID = pokemonID; self.outcome = outcome; self.threatID = threatID
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.value(.id, or: UUID())
        date = c.value(.date, or: Date())
        region = c.value(.region, or: GymRegion.kanto.rawValue)
        place = c.value(.place, or: "")
        text = c.value(.text, or: "")
        sprite = c.value(.sprite, or: nil)
        pokemonID = c.value(.pokemonID, or: nil)
        outcome = c.value(.outcome, or: .saved)
        threatID = c.value(.threatID, or: nil)
    }
}

nonisolated struct DefenseState: Codable, Sendable, Equatable {
    /// The open call, if any.
    var incident: DefenseIncident?
    /// When the next one comes (nil until your first gym).
    var nextAt: Date?
    /// Each region's story, by region id.
    var arcs: [String: DefenseArc] = [:]
    /// Newest first.
    var log: [DefenseLogEntry] = []
    /// Calls you answered in time, bosses beaten, Pokémon calmed, calls missed.
    var saved = 0
    var bosses = 0
    var calmed = 0
    var missed = 0
    /// Teams you've driven out for good (a region's team id), at least once.
    var disbanded: Set<String> = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        incident = c.value(.incident, or: nil)
        nextAt = c.value(.nextAt, or: nil)
        arcs = c.value(.arcs, or: [:])
        log = c.value(.log, or: [])
        saved = c.value(.saved, or: 0)
        bosses = c.value(.bosses, or: 0)
        calmed = c.value(.calmed, or: 0)
        missed = c.value(.missed, or: 0)
        disbanded = c.value(.disbanded, or: [])
    }

    func arc(_ region: GymRegion) -> DefenseArc { arcs[region.rawValue] ?? DefenseArc() }

    mutating func addLog(_ entry: DefenseLogEntry) {
        log.insert(entry, at: 0)
        if log.count > DefenseBalance.maxLog { log.removeLast(log.count - DefenseBalance.maxLog) }
    }
}

// MARK: - Numbers

/// A chapter of the team's plan, as the League's page shows it.
nonisolated enum ChapterMark: Equatable, Sendable {
    case done
    /// Under way: someone is asking for help right now.
    case now
    /// What the team does next.
    case next
    case later
}

/// A poster on the Defense page's wanted board.
nonisolated enum WantedState: Equatable, Sendable {
    /// Not met yet this time: a dark shape and "???".
    case unknown
    /// You know their face: they're the one you're after (grunts always).
    case wanted
    /// You beat them: stamped.
    case defeated
}

/// A town you saved, as the card it sent you.
nonisolated struct DefensePostcard: Identifiable, Equatable, Sendable {
    let entry: DefenseLogEntry
    let art: String
    let focus: Double
    let night: Bool
    let caller: DefenseCaller?
    /// The Pokémon you calmed there.
    let rogue: RogueThreat?
    /// Their thank-you, its {you}/{place}… not filled in yet.
    let thanks: String?

    var id: UUID { entry.id }
}

nonisolated enum DefenseStep: Equatable, Sendable {
    case chapter(Int)
    case rogue
}

nonisolated enum DefenseBalance {
    /// The first call comes soon after your gym opens (or after this update).
    static let firstDelay: TimeInterval = 8 * 60
    /// Hours between calls…
    static let gapHours: ClosedRange<Double> = 18...30
    /// …and the quiet after a team's boss falls.
    static let peaceHours: ClosedRange<Double> = 40...60
    /// How long a call waits for you.
    static let window: TimeInterval = 48 * 3600
    static let laterSeconds: TimeInterval = 3600
    /// The town celebrates this long if you never close it.
    static let celebration: TimeInterval = 12 * 3600
    /// What a missed call costs.
    static let missedLP = -15
    static let missedReputation = 6
    /// What the League member who went instead gains in the ranking.
    static let stepInRating = 15
    static let maxLog = 30

    /// One story's calls: two chapters, a Pokémon out of control, the climax, another one.
    static let cycle: [DefenseStep] = [.chapter(0), .chapter(1), .rogue, .chapter(2), .rogue]

    static func lp(_ step: DefenseStep) -> Int {
        switch step {
        case .chapter(0): 10
        case .chapter(1): 15
        case .chapter: 25
        case .rogue: 15
        }
    }

    static func reputation(_ step: DefenseStep) -> Int {
        switch step {
        case .chapter(2): 8
        case .chapter: 4
        case .rogue: 5
        }
    }

    static func candy(_ step: DefenseStep) -> Int {
        switch step {
        case .chapter(0): 3
        case .chapter(1): 5
        case .chapter: 10
        case .rogue: 5
        }
    }

    /// Prize money for one battle won.
    static func prize(_ foe: ThreatFoe, rogue: Bool) -> Int {
        if rogue { return 1_000 }
        return switch foe {
        case .grunt: 300
        case .admin: 700
        case .boss: 1_800
        }
    }
}

// MARK: - Rules

nonisolated enum DefenseRules {
    /// "Gym Leader Kizz", "Champion Kizz": how people call you.
    static func address(_ rank: LeagueRank, name: String) -> String { "\(rank.title) \(name)" }

    /// A line with its {you}, {name}, {gym} and {place} filled in.
    static func fill(_ line: String, you: String, name: String, gym: String, place: String) -> String {
        line.replacingOccurrences(of: "{you}", with: you)
            .replacingOccurrences(of: "{name}", with: name)
            .replacingOccurrences(of: "{gym}", with: gym)
            .replacingOccurrences(of: "{place}", with: place)
    }

    static func step(_ arc: DefenseArc) -> DefenseStep {
        DefenseBalance.cycle[min(max(0, arc.step), DefenseBalance.cycle.count - 1)]
    }

    /// The story running in a region: the first time round in the order they're written
    /// (Hoenn: Magma's, then Aqua's…), then shuffled each time round, never the same one
    /// twice in a row. Endless, and none harder than another.
    static func story(_ region: GymRegion, arc: DefenseArc) -> ThreatArc? {
        let arcs = DefenseCatalog.threats(region).arcs
        guard !arcs.isEmpty else { return nil }
        let done = max(0, arc.arc)
        let salt = GymRegion.allCases.firstIndex(of: region) ?? 0
        return arcs[storyOrder(count: arcs.count, round: done / arcs.count, salt: salt)[done % arcs.count]]
    }

    /// The order of a region's `count` stories in its `round`-th time round.
    static func storyOrder(count: Int, round: Int, salt: Int) -> [Int] {
        var order = Array(0..<count)
        guard count > 1, round > 0 else { return order }
        for r in 1...round {
            let last = order[count - 1]
            var rng = SeededGenerator(seed: UInt64(r) &* 0x2545_F491_4F6C_DD1D &+ UInt64(salt))
            order = Array(0..<count)
            for i in stride(from: count - 1, to: 0, by: -1) {
                order.swapAt(i, Int(rng.next() % UInt64(i + 1)))
            }
            if order[0] == last { order.swapAt(0, 1) }
        }
        return order
    }

    /// The team whose story runs in `arc`.
    static func team(_ region: GymRegion, arc: DefenseArc) -> VillainTeam? {
        story(region, arc: arc).flatMap { DefenseCatalog.threats(region).team($0.team) }
    }

    /// The call that comes next in a region.
    static func incident(_ region: GymRegion, arc: DefenseArc, now: Date, seed: Int) -> DefenseIncident? {
        let threats = DefenseCatalog.threats(region)
        switch step(arc) {
        case let .chapter(n):
            guard let chapters = story(region, arc: arc)?.chapters, chapters.indices.contains(n) else { return nil }
            return DefenseIncident(region: region, kind: .villain, threatID: chapters[n].id, startedAt: now, seed: seed)
        case .rogue:
            guard !threats.rogues.isEmpty else { return nil }
            let rogue = threats.rogues[arc.rogue % threats.rogues.count]
            return DefenseIncident(region: region, kind: .rogue, threatID: rogue.id, startedAt: now, seed: seed)
        }
    }

    /// The story moves on once a call is closed (answered or not).
    static func advanced(_ arc: DefenseArc) -> (arc: DefenseArc, finished: Bool) {
        var next = arc
        if step(arc) == .rogue { next.rogue += 1 }
        next.step += 1
        guard next.step >= DefenseBalance.cycle.count else { return (next, false) }
        next.step = 0
        next.arc += 1
        return (next, true)
    }

    /// When the next call comes.
    static func nextCall(after now: Date, peace: Bool, seed: Int) -> Date {
        let range = peace ? DefenseBalance.peaceHours : DefenseBalance.gapHours
        var rng = SeededGenerator(seed: UInt64(bitPattern: Int64(seed)))
        let u = Double(rng.next() % 10_000) / 10_000
        let hours = range.lowerBound + (range.upperBound - range.lowerBound) * u
        return now.addingTimeInterval(hours * 3600)
    }

    // MARK: Who you face

    /// The grunts of a chapter (Galar's first one has Team Yell's).
    static func grunts(_ incident: DefenseIncident) -> GruntLook? {
        guard let chapter = incident.chapter else { return nil }
        return chapter.grunts ?? DefenseCatalog.threats(incident.gymRegion).team(chapter.team)?.grunts
    }

    static func villainTeam(_ incident: DefenseIncident) -> VillainTeam? {
        incident.chapter.flatMap { DefenseCatalog.threats(incident.gymRegion).team($0.team) }
    }

    /// The `index`-th grunt's name and sprite.
    static func grunt(_ look: GruntLook, seed: Int, index: Int) -> (name: String, sprite: String) {
        let k = abs(seed &+ index * 7) % max(1, look.names.count)
        return (look.names[k], look.sprites[k % max(1, look.sprites.count)])
    }

    /// The story a call belongs to (nil for a Pokémon out of control).
    static func story(of incident: DefenseIncident) -> ThreatArc? {
        incident.kind == .villain ? DefenseCatalog.arc(ofChapter: incident.threatID) : nil
    }

    /// What an admin or the boss says in this call's story.
    static func lines(_ incident: DefenseIncident, _ figure: VillainFigure) -> FigureLines {
        story(of: incident)?.lines[figure.id] ?? FigureLines(intro: figure.intro, defeat: figure.defeat)
    }

    /// The trainer of a battle (nil for a Pokémon out of control).
    static func figure(_ incident: DefenseIncident, _ foe: ThreatFoe) -> VillainFigure? {
        guard let team = villainTeam(incident) else { return nil }
        switch foe {
        case .grunt: return nil
        case let .admin(i): return team.admins.indices.contains(i) ? team.admins[i] : team.admins.first
        case .boss: return team.boss
        }
    }

    /// Who's standing there for battle `index`: the sprite of a grunt, an admin or the boss.
    static func sprite(_ incident: DefenseIncident, index: Int) -> String? {
        guard incident.foes.indices.contains(index) else { return nil }
        let foe = incident.foes[index]
        if let figure = figure(incident, foe) { return figure.sprite }
        return grunts(incident).map { grunt($0, seed: incident.seed, index: index).sprite }
    }

    /// Their levels follow your party: a little under it for grunts, over it for the boss.
    static func level(_ foe: ThreatFoe, rogue: Bool, teamLevel: Int, index: Int) -> Int {
        let edge: Int
        if rogue {
            edge = 5
        } else {
            switch foe {
            case .grunt: edge = -3 + index
            case .admin: edge = 1
            case .boss: edge = 3
            }
        }
        return min(100, max(5, teamLevel + edge))
    }

    /// Battle `index` of a call, as fought.
    static func foe(_ incident: DefenseIncident, index: Int, teamLevel: Int) -> LeagueFoe? {
        guard incident.foes.indices.contains(index) else { return nil }
        let foe = incident.foes[index]
        if let rogue = incident.rogue {
            let level = level(foe, rogue: true, teamLevel: teamLevel, index: index)
            return LeagueFoe(name: rogue.name, title: "", sprite: rogue.caller.sprite, archetype: .offensive,
                             team: [FoeMon(species: rogue.speciesID, level: level)], training: rogue.kind.training,
                             stars: 4, line: rogue.deed)
        }
        let level = level(foe, rogue: false, teamLevel: teamLevel, index: index)
        if let figure = figure(incident, foe) {
            let boss = foe == .boss
            return LeagueFoe(name: figure.name, title: figure.title, sprite: figure.sprite, archetype: .balanced,
                             team: figure.roster.prefix(boss ? 6 : 4).map { FoeMon(species: $0, level: level) },
                             training: boss ? 0.15 : 0.08, stars: boss ? 5 : 3,
                             line: lines(incident, figure).intro.first ?? "")
        }
        guard let look = grunts(incident) else { return nil }
        let who = grunt(look, seed: incident.seed, index: index)
        var rng = SeededGenerator(seed: UInt64(bitPattern: Int64(incident.seed)) &+ UInt64(index + 1) &* 0x9E37)
        var picked: [Int] = []
        while picked.count < min(3, look.pool.count) {
            let species = look.pool[Int(rng.next() % UInt64(look.pool.count))]
            if !picked.contains(species) { picked.append(species) }
        }
        let line = look.intro[abs(incident.seed &+ index) % max(1, look.intro.count)]
        return LeagueFoe(name: who.name, title: look.title, sprite: who.sprite, archetype: .balanced,
                         team: picked.map { FoeMon(species: $0, level: level) }, training: 0, stars: 2, line: line)
    }

    /// What they say when you beat them.
    static func defeatLine(_ incident: DefenseIncident, index: Int) -> String? {
        guard incident.foes.indices.contains(index) else { return nil }
        let foe = incident.foes[index]
        if let figure = figure(incident, foe) { return lines(incident, figure).defeat }
        guard let look = grunts(incident), !look.defeat.isEmpty else { return nil }
        let who = grunt(look, seed: incident.seed, index: index)
        return "\(who.name): \(look.defeat[abs(incident.seed &+ index) % look.defeat.count])"
    }

    /// Before a Pokémon out of control comes at you.
    static func rogueIntro(_ rogue: RogueThreat) -> String {
        switch rogue.kind {
        case .rage: "\(rogue.species) is in a rage! It's coming right at you!"
        case .blocking: "\(rogue.species) woke up, and it doesn't look happy!"
        case .frenzy: "\(rogue.species) is in a frenzy! It has to be calmed down!"
        case .rogueMega: "\(rogue.species)'s Mega power is out of control!"
        case .dynamax: "Red light pours out of the ground… \(rogue.species) is growing huge!"
        case .titan: "The ground shakes! \(rogue.species) is a Titan, far bigger than the others of its kind!"
        }
    }

    /// What's waiting for you, before each battle.
    static func missionLine(_ incident: DefenseIncident, foe: LeagueFoe?) -> String {
        if let rogue = incident.rogue {
            return rogue.kind == .blocking ? "\(rogue.species) is still blocking \(rogue.place). Will you go?"
                                           : "\(rogue.species) is still out of control at \(rogue.place). Will you go?"
        }
        guard let next = incident.nextFoe, let foe else { return "" }
        let count = incident.foes.count, k = incident.won + 1
        switch next {
        case .grunt:
            return "\(foe.title) \(foe.name) is in the way. This is battle \(k) of \(count)."
        case .admin:
            return "\(foe.fullName) is giving the orders here. This is battle \(k) of \(count)."
        case .boss:
            return "\(foe.fullName) is waiting for you. This is the last battle!"
        }
    }

    /// After a battle that isn't the last: who's still there.
    static func nextLine(_ incident: DefenseIncident, after index: Int) -> String {
        guard incident.foes.indices.contains(index + 1) else { return "" }
        switch incident.foes[index + 1] {
        case .grunt: return "Another one is still in the way!"
        case .admin:
            let who = figure(incident, incident.foes[index + 1]).map { "\($0.title) \($0.name)" } ?? "Their leader"
            return "\(who) is waiting further in!"
        case .boss:
            let who = figure(incident, .boss)?.name ?? "Their boss"
            return "\(who) is waiting for you. This is it!"
        }
    }

    /// "tomorrow at 3:40 PM", "Thursday at 9:00 AM".
    static func day(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let time = date.formatted(.dateTime.hour().minute().locale(Locale(identifier: "en_US")))
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ...0: return "today at \(time)"
        case 1: return "tomorrow at \(time)"
        default: return date.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_US"))) + " at \(time)"
        }
    }

    /// Where each of the story's three chapters is.
    static func chapterMarks(_ arc: DefenseArc, incident: DefenseIncident?) -> [ChapterMark] {
        (0..<3).map { k in
            guard let at = DefenseBalance.cycle.firstIndex(of: .chapter(k)) else { return .later }
            if at < arc.step { return .done }
            guard at == arc.step else { return .later }
            if let incident, !incident.isCleared, incident.kind == .villain, step(of: incident) == .chapter(k) { return .now }
            return .next
        }
    }

    /// A poster on the wanted board, this time round: a dark shape until they show
    /// up (grunts are always wanted), stamped once you've beaten them.
    static func wanted(_ foe: ThreatFoe, chapters: [ThreatChapter], marks: [ChapterMark],
                       incident: DefenseIncident?) -> WantedState {
        let known: WantedState = foe == .grunt ? .wanted : .unknown
        // The chapter where you beat them (a grunt: the first one).
        guard let k = chapters.firstIndex(where: { $0.foes.contains(foe) }), marks.indices.contains(k) else { return known }
        switch marks[k] {
        case .done:
            return .defeated
        case .now:
            // Already beaten in this very call?
            if let incident, let last = incident.foes.lastIndex(of: foe), incident.won > last { return .defeated }
            return .wanted
        case .next, .later:
            return known
        }
    }

    /// The towns you saved in a region, newest first, as the cards they sent you.
    static func postcards(_ log: [DefenseLogEntry], region: GymRegion) -> [DefensePostcard] {
        log.filter { $0.region == region.rawValue && $0.outcome != .missed }.map { entry in
            let threats = DefenseCatalog.threats(region)
            let chapters = threats.chapters
            // Older entries have no id: their place tells.
            let chapter = entry.threatID.flatMap(DefenseCatalog.chapter)
                ?? (entry.threatID == nil && entry.outcome != .calmed ? chapters.first { $0.place == entry.place } : nil)
            let rogue = entry.threatID.flatMap(DefenseCatalog.rogue)
                ?? (entry.threatID == nil && entry.outcome == .calmed
                    ? threats.rogues.first { $0.speciesID == entry.pokemonID || $0.place == entry.place } : nil)
            let place = rogue.map { $0.place.prefix(1).uppercased() + $0.place.dropFirst() } ?? entry.place
            return DefensePostcard(
                entry: entry,
                art: chapter?.art ?? rogue?.art ?? "fx/bg-city.png",
                focus: chapter?.focus ?? rogue?.focus ?? 0.4,
                night: chapter?.night ?? rogue?.night ?? false,
                caller: chapter?.caller ?? rogue?.caller,
                rogue: rogue,
                thanks: chapter?.thanks.last ?? (rogue == nil ? nil : "Thank you, {you}! \(place) is safe again thanks to you."))
        }
    }

    /// The step this call is in its region's story.
    static func step(of incident: DefenseIncident) -> DefenseStep {
        if incident.kind == .rogue { return .rogue }
        if let k = story(of: incident)?.chapters.firstIndex(where: { $0.id == incident.threatID }) { return .chapter(k) }
        let n = Int(incident.threatID.split(separator: "-").last ?? "1") ?? 1
        return .chapter(max(0, n - 1))
    }

    /// The story's last chapter: its climax, with the boss.
    static func isFinale(_ incident: DefenseIncident) -> Bool { step(of: incident) == .chapter(2) }

    /// Who goes when you don't: the Champion, or the first of the Elite Four when
    /// you're the Champion yourself.
    static func standIn(_ region: GymRegion, state: RegionLeagueState) -> LeagueNPC? {
        let seats = LeagueHierarchy.seats(region: region, state: state)
        return seats.first { $0.rank == .champion } ?? seats.first { $0.rank == .eliteFour }
    }
}
