//
//  MythicalEvents.swift
//  PokeNotch
//
//  Mythical Pokémon only come in their events, as in the games (never in the wild
//  or in raids: PokemonPool.wildLegendaryIDs). While an event is on and you have
//  eight badges, its ticket arrives as a gift and takes you to the Mythical's
//  island, where a little ritual from its game calls it. Deoxys is the first: during
//  the meteor showers the Aurora Ticket takes you to Birth Island (FireRed and
//  LeafGreen), where a triangle hops around until a meteor falls on it.
//  One visit a day while the event is on; once you catch it, the island is quiet.
//  Pure value logic — unit tested.
//

import Foundation

nonisolated struct MythicalEvent: Sendable, Equatable, Identifiable {
    let id: String
    /// Where it waits: "Birth Island".
    let place: String
    let speciesID: Int
    let name: String
    /// The Key Item that takes you there (KeyItems).
    let ticket: String
    /// The calendar events it comes with (SeasonalEvents.festivals keys).
    let seasons: [String]
    /// What the seasons are called in the lines ("the meteor showers").
    let seasonName: String
    /// Where it goes when it gets away ("went back to space").
    let gone: String
}

/// What the save remembers of the Mythical events.
nonisolated struct MythicalState: Codable, Sendable, Equatable {
    /// Events whose Mythical you caught there (event id).
    var caught: Set<String> = []
    /// Each event's last visit (EventDates.dayNumber): one a day.
    var visited: [String: Int] = [:]
    /// "Later" on the island: it waits until then.
    var laterUntil: Date?

    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        caught = c.value(.caught, or: [])
        visited = c.value(.visited, or: [:])
        laterUntil = try? c.decodeIfPresent(Date.self, forKey: .laterUntil)
    }
}

nonisolated enum MythicalEvents {
    static let birthIsland = MythicalEvent(id: "birth-island", place: "Birth Island", speciesID: 386, name: "Deoxys",
                                           ticket: "aurora-ticket", seasons: ["meteors", "geminids"],
                                           seasonName: "the meteor showers", gone: "went back to space")
    static let all = [birthIsland]

    static func event(_ id: String) -> MythicalEvent? { all.first { $0.id == id } }

    /// The Ultra Balls you get to throw at it on its island, and the help they give.
    static let ultraBalls = 5
    static let ultraBallBonus = 0.1
    /// How long "Later" keeps the island waiting.
    static let laterSeconds: TimeInterval = 3600

    /// When it comes: its seasons' days.
    static func windows(_ event: MythicalEvent) -> [EventWhen] {
        SeasonalEvents.festivals.filter { event.seasons.contains($0.key) }.map(\.when)
    }

    /// Its days, as the lines say them: "August 11 to 14 and December 12 to 15".
    static func datesLine(_ event: MythicalEvent) -> String {
        let months = DateFormatter()
        months.locale = Locale(identifier: "en_US")
        let names = months.monthSymbols ?? []
        func month(_ n: Int) -> String { names.indices.contains(n - 1) ? names[n - 1] : "\(n)" }
        return windows(event).compactMap { when -> String? in
            guard case let .dates(first, last) = when else { return nil }
            let (m1, d1, m2, d2) = (first / 100, first % 100, last / 100, last % 100)
            return m1 == m2 ? "\(month(m1)) \(d1) to \(d2)" : "\(month(m1)) \(d1) to \(month(m2)) \(d2)"
        }.joined(separator: " and ")
    }

    static func isOn(_ event: MythicalEvent, at date: Date, calendar: Calendar = .current) -> Bool {
        windows(event).contains { $0.contains(date, calendar: calendar) }
    }

    /// The events on now whose Mythical still waits for you (nothing before eight badges).
    static func running(at date: Date, calendar: Calendar = .current, state: MythicalState,
                        unlocked: Bool) -> [MythicalEvent] {
        guard unlocked else { return [] }
        return all.filter { !state.caught.contains($0.id) && isOn($0, at: date, calendar: calendar) }
    }

    /// Tickets to hand over now: events on whose ticket isn't in the Bag yet.
    static func ticketsDue(at date: Date, calendar: Calendar = .current, state: MythicalState,
                           have: Set<String>, unlocked: Bool) -> [MythicalEvent] {
        running(at: date, calendar: calendar, state: state, unlocked: unlocked).filter { !have.contains($0.ticket) }
    }

    /// The island open now: its event is on, you hold its ticket, you haven't been
    /// there today and didn't put it off a moment ago.
    static func open(at date: Date, calendar: Calendar = .current, state: MythicalState,
                     have: Set<String>, unlocked: Bool) -> MythicalEvent? {
        if let later = state.laterUntil, date < later { return nil }
        let today = EventDates.dayNumber(of: date, calendar: calendar)
        return running(at: date, calendar: calendar, state: state, unlocked: unlocked)
            .first { have.contains($0.ticket) && state.visited[$0.id] != today }
    }

    /// The next day the event is on after `date` (nil = none within the year).
    static func nextDay(_ event: MythicalEvent, after date: Date, calendar: Calendar = .current) -> Date? {
        let start = calendar.startOfDay(for: date)
        for offset in 1...366 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            if isOn(event, at: day, calendar: calendar) { return day }
        }
        return nil
    }

    /// What's said when it gets away: when it comes back.
    static func goneLine(_ event: MythicalEvent, at date: Date, calendar: Calendar = .current) -> String {
        let gone = "\(event.name) \(event.gone)."
        guard let next = nextDay(event, after: date, calendar: calendar) else { return gone }
        if calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: next).day == 1 {
            return "\(gone) Come back to \(event.place) tomorrow!"
        }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US")
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.dateFormat = "MMMM d"
        return "\(gone) It may come back on \(format.string(from: next)), with \(event.seasonName)."
    }
}

// MARK: - Birth Island

/// Birth Island's ritual, as in FireRed and LeafGreen: touch the triangle and it
/// hops somewhere else on the island, until it shines and a meteor falls on it.
nonisolated enum BirthIsland {
    /// Where the triangle stands in turn: across the island (0…1) and how far up its
    /// slope (0 = the top).
    static let spots: [(x: Double, y: Double)] = [
        (0.50, 0.0), (0.30, 0.55), (0.70, 0.45), (0.40, 0.25),
        (0.62, 0.15), (0.24, 0.75), (0.78, 0.7), (0.50, 0.0),
    ]
    /// Touches before it shines.
    static var touches: Int { spots.count }

    static let intro = [
        "The Aurora Ticket is glowing… The ship carries you through the night to Birth Island.",
        "Shooting stars are falling all over the sky. On top of the island stands a strange triangle.",
    ]
}

/// Where the visit is. Pure value logic.
nonisolated enum BirthIslandPhase: Equatable, Sendable {
    /// The arrival's lines.
    case arrive(Int)
    /// Touching the triangle (touches so far).
    case puzzle(Int)
    /// It shines, the meteor falls and Deoxys comes down.
    case awaken
    /// Deoxys stands on the island: Next and it's the wild battle.
    case appeared

    var text: String {
        switch self {
        case let .arrive(line): BirthIsland.intro[min(max(0, line), BirthIsland.intro.count - 1)]
        case .puzzle(0): "Touch the triangle."
        case let .puzzle(n) where n >= BirthIsland.touches - 2: "The triangle is glowing brighter and brighter…"
        case .puzzle: "The triangle moved!"
        case .awaken: "The triangle is shining! Something is falling from the sky…"
        case .appeared: "The triangle shattered, and Deoxys came down from space!"
        }
    }

    /// The triangle was touched.
    func touched() -> BirthIslandPhase {
        guard case let .puzzle(n) = self else { return self }
        return n + 1 < BirthIsland.touches ? .puzzle(n + 1) : .awaken
    }

    /// Tapping the text box or Next: the next line (nil = Deoxys is met). The puzzle
    /// waits for the triangle, and the awakening for its animation.
    func advanced() -> BirthIslandPhase? {
        switch self {
        case let .arrive(line): line + 1 < BirthIsland.intro.count ? .arrive(line + 1) : .puzzle(0)
        case .puzzle, .awaken: self
        case .appeared: nil
        }
    }

    /// Where the triangle stands now.
    var spot: Int {
        if case let .puzzle(n) = self { return min(n, BirthIsland.spots.count - 1) }
        return phaseIsBefore ? 0 : BirthIsland.spots.count - 1
    }

    private var phaseIsBefore: Bool { if case .arrive = self { true } else { false } }
}
