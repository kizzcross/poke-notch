//
//  MythicalEvents.swift
//  PokeNotch
//
//  Mythical Pokémon only come in their events, as in the games (never in the wild
//  or in raids: PokemonPool.wildLegendaryIDs). While an event is on and you have
//  eight badges, its ticket arrives as a gift and takes you to the Mythical's place,
//  where a little ritual from its game calls it:
//  - Deoxys on Birth Island (FireRed and LeafGreen), Aurora Ticket, during the
//    meteor showers: touch the triangle until a meteor falls on it.
//  - Darkrai on Newmoon Island (Diamond and Pearl), Member Card, on the new moon:
//    chase the shadow through the forest until the fog gathers in the clearing.
//  - Mew on Faraway Island (Emerald), Old Sea Map, on the Partners' Birthday and the
//    Pirate Days: it hides in the tall grass and runs off until you corner it.
//  - Jirachi on Wish Hill, Comet Shard, at the Star Festival: seven wishes tied to
//    the bamboo, then the Millennium Comet wakes it. No game had a place for it, so
//    this one comes from Tanabata and its movie.
//  - Shaymin in Flower Paradise (Platinum), Oak's Letter, on Earth Days and at the
//    Blossom Festival: the buds bloom one by one until the whole field is in flower.
//  - Victini in Liberty Garden (Black and White), Liberty Pass, at the New Year
//    Fireworks and the Harvest Festival (its movie's festival): chase off the Team
//    Plasma grunts hiding around the lighthouse, and Victini writes a V of fire in
//    the sky.
//  - Arceus at Spear Pillar (Diamond and Pearl), Azure Flute, on the Sun and Moon
//    Days: the flute's notes become a staircase of light to the Hall of Origin.
//  - Celebi in Ilex Forest (Crystal), GS Ball, on Rainforest Days and the Days of
//    Memory: green lights fly into the shrine until the GS Ball opens.
//  - Manaphy in Samiya, the Sea Temple (Pokémon Ranger and its movie), Manaphy Egg,
//    on Ocean Days and in Beach Week: bubbles of light float into the temple until
//    the Sea Crown shines and the egg hatches, as the egg came from Ranger.
//  - Keldeo in Pledge Grove (Black 2 and White 2), Sword Crest, in Dojo Week and
//    Thunder Week: follow its hoofprints across the rainy pond while the Swords of
//    Justice watch, until its horn cuts the rain like a sword.
//  - Hoopa in Dahara City (its movie), Golden Ring, on April Fools and at the Psychic
//    Fair: touch the golden rings it keeps opening while its Prison Bottle rattles,
//    until they join into one and Hoopa pops out. The games had no ticket for it:
//    the ring is one of its own, fallen out of the sky.
//  - Genesect at the P2 Laboratory (Black and White), Plasma Card (Black 2 and White
//    2), in Fossil Week and on Programmers' Day: power up Team Plasma's machine,
//    switch by switch, until Genesect breaks out of its capsule.
//  One visit a day while the event is on; once you catch it, the place is quiet.
//  Pure value logic — unit tested.
//

import Foundation

/// Where the thing you touch stands: across the scene and how deep or high in it
/// (0…1 each; every scene places them its own way).
nonisolated struct RitualSpot: Sendable, Equatable {
    let x: Double
    let y: Double

    init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// The little ritual that calls a Mythical: lines on arrival, something to touch
/// that moves after every touch, and the awakening.
nonisolated struct MythicalRitual: Sendable, Equatable {
    /// The arrival's lines.
    let intro: [String]
    /// Where the thing to touch stands in turn: one touch each.
    let spots: [RitualSpot]
    /// What to touch: "Touch the triangle."
    let first: String
    /// After a touch.
    let moved: String
    /// The last two touches.
    let close: String
    /// While it awakens.
    let awaken: String
    /// It stands before you.
    let appeared: String
    /// Seconds from the last touch until it stands there (its scene's timeline).
    let awakening: Double

    var touches: Int { spots.count }
}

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
    /// Where it goes when it gets away ("went back to space").
    let gone: String
    let ritual: MythicalRitual
    /// "Met on Birth Island", but "Met in Flower Paradise".
    var preposition = "on"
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
    static let birthIsland = MythicalEvent(
        id: "birth-island", place: "Birth Island", speciesID: 386, name: "Deoxys",
        ticket: "aurora-ticket", seasons: ["meteors", "geminids"], gone: "went back to space",
        ritual: MythicalRitual(
            intro: ["The Aurora Ticket is glowing… The ship carries you through the night to Birth Island.",
                    "Shooting stars are falling all over the sky. On top of the island stands a strange triangle."],
            // Across the island and how far up its slope (0 = the top). It comes back
            // to the middle before it shines.
            spots: [RitualSpot(0.5, 0), RitualSpot(0.3, 0.55), RitualSpot(0.7, 0.45), RitualSpot(0.4, 0.25),
                    RitualSpot(0.62, 0.15), RitualSpot(0.24, 0.75), RitualSpot(0.78, 0.7), RitualSpot(0.5, 0)],
            first: "Touch the triangle.",
            moved: "The triangle moved!",
            close: "The triangle is glowing brighter and brighter…",
            awaken: "The triangle is shining! Something is falling from the sky…",
            appeared: "The triangle shattered, and Deoxys came down from space!",
            awakening: 3.2))

    static let newmoonIsland = MythicalEvent(
        id: "newmoon-island", place: "Newmoon Island", speciesID: 491, name: "Darkrai",
        ticket: "member-card", seasons: ["newmoon"], gone: "vanished into the dark",
        ritual: MythicalRitual(
            intro: ["The Member Card is glowing… You sleep at the Harbor Inn, and a sailor takes you to Newmoon Island.",
                    "There's no moon tonight. Deep in the dark forest, a shadow is watching you."],
            // Across the forest and how near (0 = by the far trees). The last one is
            // the clearing.
            spots: [RitualSpot(0.2, 0.35), RitualSpot(0.76, 0.55), RitualSpot(0.34, 0.85), RitualSpot(0.84, 0.2),
                    RitualSpot(0.14, 0.7), RitualSpot(0.64, 0.15), RitualSpot(0.5, 0.62)],
            first: "Touch the shadow.",
            moved: "The shadow slipped away between the trees!",
            close: "The fog is getting thicker and thicker…",
            awaken: "The fog is swirling into the clearing! Something is coming out of the dark…",
            appeared: "Darkrai came out of the darkness!",
            awakening: 3.0))

    static let farawayIsland = MythicalEvent(
        id: "faraway-island", place: "Faraway Island", speciesID: 151, name: "Mew",
        ticket: "old-sea-map", seasons: ["anniversary", "pirate"], gone: "ran off into the tall grass",
        ritual: MythicalRitual(
            intro: ["The Old Sea Map is glowing… The ship sails across the sea to Faraway Island.",
                    "Tall grass covers the whole island. Something in the grass is giggling…"],
            // Across the grass and how near.
            spots: [RitualSpot(0.5, 0.3), RitualSpot(0.2, 0.72), RitualSpot(0.8, 0.5), RitualSpot(0.34, 0.15),
                    RitualSpot(0.68, 0.85), RitualSpot(0.12, 0.38), RitualSpot(0.52, 0.55)],
            first: "Touch the moving grass.",
            moved: "It ran off to another patch of grass!",
            close: "It's running out of places to hide…",
            awaken: "You cornered it! Something is jumping out of the grass…",
            appeared: "Mew jumped out of the grass!",
            awakening: 2.6))

    static let wishHill = MythicalEvent(
        id: "wish-hill", place: "Wish Hill", speciesID: 385, name: "Jirachi",
        ticket: "comet-shard", seasons: ["stars"], gone: "went back to sleep",
        ritual: MythicalRitual(
            intro: ["The Comet Shard is glowing warm… It shows you the way up to Wish Hill.",
                    "Bamboo sways under the Milky Way. On top of the hill, a crystal is sleeping."],
            // Stars across the sky and how low (0 = the top of the sky).
            spots: [RitualSpot(0.28, 0.3), RitualSpot(0.7, 0.15), RitualSpot(0.2, 0.7), RitualSpot(0.8, 0.55),
                    RitualSpot(0.42, 0.1), RitualSpot(0.64, 0.62), RitualSpot(0.5, 0.3)],
            first: "Touch a wishing star.",
            moved: "Your wish is tied to the bamboo!",
            close: "The crystal is starting to glow…",
            awaken: "The Millennium Comet is crossing the sky! The crystal is opening…",
            appeared: "Jirachi woke up from its thousand-year sleep!",
            awakening: 3.4))

    static let flowerParadise = MythicalEvent(
        id: "flower-paradise", place: "Flower Paradise", speciesID: 492, name: "Shaymin",
        ticket: "oaks-letter", seasons: ["earth", "blossom"], gone: "hid in the flowers",
        ritual: MythicalRitual(
            intro: ["Oak's Letter took you to an old stone tablet. You write a message of thanks on it…",
                    "A path opens across the sea to Flower Paradise. The Gracidea there are still closed."],
            // Across the meadow and how near.
            spots: [RitualSpot(0.3, 0.3), RitualSpot(0.64, 0.62), RitualSpot(0.18, 0.82), RitualSpot(0.8, 0.32),
                    RitualSpot(0.42, 0.72), RitualSpot(0.88, 0.8), RitualSpot(0.52, 0.45)],
            first: "Touch the flower bud.",
            moved: "A Gracidea bloomed! Another bud is waiting.",
            close: "The air is full of the scent of flowers…",
            awaken: "The whole field is blooming! Something is hiding in the flowers…",
            appeared: "Shaymin came out of the flowers!",
            awakening: 2.8),
        preposition: "in")

    static let libertyGarden = MythicalEvent(
        id: "liberty-garden", place: "Liberty Garden", speciesID: 494, name: "Victini",
        ticket: "liberty-pass", seasons: ["newyear", "harvest"], gone: "flew back into the lighthouse",
        ritual: MythicalRitual(
            intro: ["The Liberty Pass is glowing… The boat from Castelia City takes you across the bay to Liberty Garden.",
                    "Team Plasma is here! Their grunts are hiding around the lighthouse, looking for Victini."],
            // Across the lawn and how near.
            spots: [RitualSpot(0.18, 0.2), RitualSpot(0.56, 0.75), RitualSpot(0.3, 0.9), RitualSpot(0.9, 0.55),
                    RitualSpot(0.08, 0.6), RitualSpot(0.44, 0.35)],
            first: "Touch a Plasma Grunt.",
            moved: "The grunt ran away! Another one is hiding nearby.",
            close: "The lighthouse is getting warm… Only a few grunts are left!",
            awaken: "Team Plasma ran away! Something in the lighthouse is burning bright…",
            appeared: "Victini flew out of the lighthouse and wrote a V in the sky!",
            awakening: 3.8),
        preposition: "in")

    static let spearPillar = MythicalEvent(
        id: "spear-pillar", place: "Spear Pillar", speciesID: 493, name: "Arceus",
        ticket: "azure-flute", seasons: ["equinox"], gone: "went back to the Hall of Origin",
        ritual: MythicalRitual(
            intro: ["The Azure Flute is shining… You climb Mt. Coronet, up to Spear Pillar above the clouds.",
                    "Broken pillars stand under the stars. You play the flute, and its notes float in the air."],
            // Notes across the sky and how low (0 = the top of the sky).
            spots: [RitualSpot(0.2, 0.5), RitualSpot(0.78, 0.35), RitualSpot(0.34, 0.12), RitualSpot(0.88, 0.7),
                    RitualSpot(0.1, 0.2), RitualSpot(0.66, 0.08), RitualSpot(0.5, 0.45)],
            first: "Touch a note of light.",
            moved: "The note became a step of light!",
            close: "The staircase is climbing into the sky…",
            awaken: "The staircase reached the sky! The Hall of Origin is opening…",
            appeared: "Arceus came down the staircase of light!",
            awakening: 3.4),
        preposition: "at")

    static let ilexForest = MythicalEvent(
        id: "ilex-forest", place: "Ilex Forest", speciesID: 251, name: "Celebi",
        ticket: "gs-ball", seasons: ["rainforest", "memory"], gone: "went back to its own time",
        ritual: MythicalRitual(
            intro: ["Kurt looked at the GS Ball all night. \"Take it to the shrine in Ilex Forest,\" he said.",
                    "You put the GS Ball before the old shrine. Little green lights drift between the trees…"],
            // Lights across the forest and how low (0 = up in the canopy).
            spots: [RitualSpot(0.16, 0.4), RitualSpot(0.82, 0.2), RitualSpot(0.3, 0.8), RitualSpot(0.7, 0.66),
                    RitualSpot(0.06, 0.1), RitualSpot(0.92, 0.85), RitualSpot(0.56, 0.12)],
            first: "Touch a green light.",
            moved: "The light flew into the shrine!",
            close: "The GS Ball is starting to shake…",
            awaken: "The GS Ball is opening! Time is rippling around the shrine…",
            appeared: "Celebi came out of the GS Ball!",
            awakening: 3.2),
        preposition: "in")

    static let samiya = MythicalEvent(
        id: "samiya", place: "Samiya", speciesID: 490, name: "Manaphy",
        ticket: "manaphy-egg", seasons: ["ocean", "beach"], gone: "swam off into the deep sea",
        ritual: MythicalRitual(
            intro: ["A Pokémon Ranger gave you a blue egg. \"It wants to go home, to Samiya,\" she said.",
                    "You dive down to Samiya, the Sea Temple. Bubbles of light are drifting around it…"],
            // Bubbles across the sea and how deep (0 = up near the surface).
            spots: [RitualSpot(0.16, 0.3), RitualSpot(0.84, 0.55), RitualSpot(0.3, 0.85), RitualSpot(0.7, 0.12),
                    RitualSpot(0.06, 0.7), RitualSpot(0.94, 0.2), RitualSpot(0.42, 0.4)],
            first: "Touch a bubble of light.",
            moved: "The bubble floated into the temple! A lamp lit up.",
            close: "The egg is glowing and moving…",
            awaken: "The Sea Crown is shining on the egg! It's hatching…",
            appeared: "Manaphy hatched from the egg!",
            awakening: 3.2),
        preposition: "in")

    static let pledgeGrove = MythicalEvent(
        id: "pledge-grove", place: "Pledge Grove", speciesID: 647, name: "Keldeo",
        ticket: "sword-crest", seasons: ["dojo", "thunder"], gone: "galloped off across the water",
        ritual: MythicalRitual(
            intro: ["The Sword Crest is shining… It leads you through the rain, across the Moor of Icirrus.",
                    "At Pledge Grove, hoofprints of light are racing across the water…"],
            // Hoofprints across the pond and how near (0 = by the far trees).
            spots: [RitualSpot(0.22, 0.1), RitualSpot(0.7, 0.45), RitualSpot(0.12, 0.85), RitualSpot(0.86, 0.2),
                    RitualSpot(0.36, 0.6), RitualSpot(0.92, 0.8), RitualSpot(0.58, 0.05)],
            first: "Touch the hoofprints.",
            moved: "Something galloped off across the water!",
            close: "The hoofprints are leading into the grove…",
            awaken: "The Swords of Justice are watching! A blade of light cuts through the rain…",
            appeared: "Keldeo leaped out, its horn shining like a sword!",
            awakening: 3.2),
        preposition: "in")

    static let daharaCity = MythicalEvent(
        id: "dahara-city", place: "Dahara City", speciesID: 720, name: "Hoopa",
        ticket: "golden-ring", seasons: ["aprilfools", "psychicfair"], gone: "slipped back through a ring",
        ritual: MythicalRitual(
            intro: ["The Golden Ring is spinning… It grows big enough to step through, and you come out in Dahara City.",
                    "Golden rings keep popping up all over the desert city. Someone is playing tricks…"],
            // Rings across the sky and how low (0 = the top of the sky).
            spots: [RitualSpot(0.2, 0.25), RitualSpot(0.78, 0.6), RitualSpot(0.36, 0.8), RitualSpot(0.9, 0.12),
                    RitualSpot(0.08, 0.62), RitualSpot(0.64, 0.08), RitualSpot(0.5, 0.45)],
            first: "Touch a golden ring.",
            moved: "Something peeked out of the ring and giggled! Another ring popped up.",
            close: "The old Prison Bottle on the wall is shaking harder and harder…",
            awaken: "The rings are joining into one big ring! Something is coming through…",
            appeared: "Hoopa popped out of the ring, laughing!",
            awakening: 3.4),
        preposition: "in")

    static let p2Laboratory = MythicalEvent(
        id: "p2-laboratory", place: "P2 Laboratory", speciesID: 649, name: "Genesect",
        ticket: "plasma-card", seasons: ["fossil", "programmer"], gone: "flew off over the sea",
        ritual: MythicalRitual(
            intro: ["The Plasma Card is beeping… It opens the doors of the P2 Laboratory, an old lab out at sea.",
                    "Team Plasma left a machine running. In its capsule, a 300-million-year-old fossil is waiting…"],
            // Switches on the lab's walls and how low (0 = up by the ceiling); the
            // capsule stands in the middle.
            spots: [RitualSpot(0.12, 0.3), RitualSpot(0.86, 0.6), RitualSpot(0.26, 0.78), RitualSpot(0.74, 0.14),
                    RitualSpot(0.04, 0.66), RitualSpot(0.96, 0.28), RitualSpot(0.3, 0.1)],
            first: "Touch a flashing switch.",
            moved: "Power is flowing into the capsule!",
            close: "The capsule is humming louder and louder…",
            awaken: "Power surge! The capsule is cracking…",
            appeared: "Genesect broke out of the capsule!",
            awakening: 3.2),
        preposition: "at")

    static let all = [birthIsland, newmoonIsland, farawayIsland, wishHill, flowerParadise,
                      libertyGarden, spearPillar, ilexForest, samiya, pledgeGrove, daharaCity, p2Laboratory]

    static func event(_ id: String) -> MythicalEvent? { all.first { $0.id == id } }

    /// The Ultra Balls you get to throw at it in its place, and the help they give.
    static let ultraBalls = 5
    static let ultraBallBonus = 0.1
    /// How long "Later" keeps the place waiting.
    static let laterSeconds: TimeInterval = 3600

    /// The calendar events it comes with.
    static func seasons(_ event: MythicalEvent) -> [EventRule] {
        event.seasons.compactMap { key in SeasonalEvents.festivals.first { $0.key == key } }
    }

    static func isOn(_ event: MythicalEvent, at date: Date, calendar: Calendar = .current) -> Bool {
        seasons(event).contains { $0.when.contains(date, calendar: calendar) }
    }

    /// When it comes, as the lines say it: "the Meteor Shower (August 11 to 14) and
    /// the Winter Meteors (December 12 to 15)".
    static func whenLine(_ event: MythicalEvent) -> String {
        seasons(event).map { rule in
            datesLine(rule.when).map { "the \(rule.name) (\($0))" } ?? "the \(rule.name)"
        }.joined(separator: " and ")
    }

    /// The Bag's hint for its ticket.
    static func ticketHint(_ event: MythicalEvent) -> String {
        "A gift during \(whenLine(event)), once you have eight badges."
    }

    /// A season's days: "August 11 to 14" (nil when it isn't a span of dates).
    static func datesLine(_ when: EventWhen) -> String? {
        guard case let .dates(first, last) = when else { return nil }
        let (m1, d1, m2, d2) = (first / 100, first % 100, last / 100, last % 100)
        return m1 == m2 ? "\(month(m1)) \(d1) to \(d2)" : "\(month(m1)) \(d1) to \(month(m2)) \(d2)"
    }

    private static func month(_ n: Int) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US")
        let names = format.monthSymbols ?? []
        return names.indices.contains(n - 1) ? names[n - 1] : "\(n)"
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

    /// The place open now: its event is on, you hold its ticket, you haven't been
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

    /// When it's on again after `date`: "tomorrow", or "on February 26, with the
    /// Partners' Birthday".
    static func nextLine(_ event: MythicalEvent, after date: Date, calendar: Calendar = .current) -> String? {
        guard let next = nextDay(event, after: date, calendar: calendar) else { return nil }
        if calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: next).day == 1 { return "tomorrow" }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US")
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.dateFormat = "MMMM d"
        let season = seasons(event).first { $0.when.contains(next, calendar: calendar) }
        return "on \(format.string(from: next))" + (season.map { ", with the \($0.name)" } ?? "")
    }

    /// What's said when it gets away: when it comes back.
    static func goneLine(_ event: MythicalEvent, at date: Date, calendar: Calendar = .current) -> String {
        let gone = "\(event.name) \(event.gone)."
        guard let next = nextLine(event, after: date, calendar: calendar) else { return gone }
        return next == "tomorrow" ? "\(gone) Come back to \(event.place) tomorrow!" : "\(gone) It may come back \(next)."
    }
}

/// Where the visit is. Pure value logic.
nonisolated enum MythicalPhase: Equatable, Sendable {
    /// The arrival's lines.
    case arrive(Int)
    /// Touching the thing that moves (touches so far).
    case puzzle(Int)
    /// The ritual is done and the Mythical is coming.
    case awaken
    /// It stands there: Fight, and it's the wild battle.
    case appeared

    func text(_ ritual: MythicalRitual) -> String {
        switch self {
        case let .arrive(line): ritual.intro[min(max(0, line), ritual.intro.count - 1)]
        case .puzzle(0): ritual.first
        case let .puzzle(n) where n >= ritual.touches - 2: ritual.close
        case .puzzle: ritual.moved
        case .awaken: ritual.awaken
        case .appeared: ritual.appeared
        }
    }

    /// It was touched.
    func touched(_ ritual: MythicalRitual) -> MythicalPhase {
        guard case let .puzzle(n) = self else { return self }
        return n + 1 < ritual.touches ? .puzzle(n + 1) : .awaken
    }

    /// Tapping the text box or Next: the next line (nil = the Mythical is met). The
    /// puzzle waits for the touches, and the awakening for its animation.
    func advanced(_ ritual: MythicalRitual) -> MythicalPhase? {
        switch self {
        case let .arrive(line): line + 1 < ritual.intro.count ? .arrive(line + 1) : .puzzle(0)
        case .puzzle, .awaken: self
        case .appeared: nil
        }
    }

    /// Where the thing to touch stands now (ritual.spots).
    func spot(_ ritual: MythicalRitual) -> Int {
        switch self {
        case .arrive: 0
        case let .puzzle(n): min(n, ritual.touches - 1)
        case .awaken, .appeared: ritual.touches - 1
        }
    }

    /// Touches made so far (all of them once it awakens).
    func touches(_ ritual: MythicalRitual) -> Int {
        switch self {
        case .arrive: 0
        case let .puzzle(n): n
        case .awaken, .appeared: ritual.touches
        }
    }

    var isPuzzle: Bool { if case .puzzle = self { true } else { false } }
}
