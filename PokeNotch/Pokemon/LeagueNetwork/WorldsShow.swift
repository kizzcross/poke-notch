//
//  WorldsShow.swift
//  PokeNotch
//
//  The World Championship as a show: a different city hosts it every month, the
//  announcer calls everything, and the big moments open on the notch (the opening
//  ceremony, your battle, the final, the new World Champion). Pure rules; the
//  scene is WorldsMomentView, the game side GameStore+WorldsShow.
//

import Foundation

/// The city and stadium of one month's championship.
nonisolated struct WorldsVenue: Sendable, Equatable, Identifiable {
    let id: String
    /// "Wyndon Stadium".
    let name: String
    /// "Wyndon" (the arena's plate).
    let city: String
    let region: GymRegion
    /// A Showdown battle background.
    let art: String
    var focus: Double = 0.4
    var night = false
}

/// A big moment of the championship, shown once on the notch.
nonisolated enum WorldsMoment: Sendable, Equatable {
    /// The sixteen walk out on the first day.
    case opening
    /// Your battle of a round is open.
    case yourMatch(WorldsMatch)
    /// The final is on today, and you're watching.
    case final(WorldsMatch)
    /// There's a new World Champion.
    case crowned

    /// What the edition remembers about it (WorldsEdition.seen).
    var key: String {
        switch self {
        case .opening: "opening"
        case let .yourMatch(match): "match-\(match.round.rawValue)"
        case .final: "final"
        case .crowned: "crowned"
        }
    }
}

nonisolated enum WorldsShow {
    // MARK: Where

    /// One a month, in turn: never the same city twice in a row.
    static let venues: [WorldsVenue] = [
        WorldsVenue(id: "wyndon", name: "Wyndon Stadium", city: "Wyndon", region: .galar,
                    art: "sprites/gen6bgs/bg-elite4drake.jpg", focus: 0.55),
        WorldsVenue(id: "lumiose", name: "Lumiose City", city: "Lumiose", region: .kalos,
                    art: "sprites/gen6bgs/bg-darkcity.jpg", focus: 0.02, night: true),
        WorldsVenue(id: "sootopolis", name: "Sootopolis City", city: "Sootopolis", region: .hoenn,
                    art: "sprites/gen6bgs/bg-leaderwallace.jpg", focus: 0.25),
        WorldsVenue(id: "castelia", name: "Castelia City", city: "Castelia", region: .unova,
                    art: "fx/bg-city.png", focus: 0.3),
        WorldsVenue(id: "indigo", name: "the Indigo Plateau", city: "Indigo", region: .kanto,
                    art: "sprites/gen6bgs/bg-elite4drake.jpg", focus: 0.2, night: true),
        WorldsVenue(id: "mesagoza", name: "Mesagoza", city: "Mesagoza", region: .paldea,
                    art: "sprites/gen6bgs/bg-aquacordetown.jpg", focus: 0.25),
    ]

    /// "2026-12" → where December 2026's is played.
    static func venue(_ editionID: String) -> WorldsVenue {
        let parts = editionID.split(separator: "-").compactMap { Int($0) }
        let month = parts.count == 2 ? parts[0] * 12 + parts[1] - 1 : 0
        return venues[((month % venues.count) + venues.count) % venues.count]
    }

    // MARK: When

    /// The moment the notch should show now, if any (nil: nothing new). The ones
    /// already seen, and those no longer worth showing, are skipped.
    static func moment(_ edition: WorldsEdition, now: Date, yourMatch: WorldsMatch?,
                       calendar: Calendar = .current) -> WorldsMoment? {
        guard edition.id == WorldsRules.editionID(now, calendar: calendar) else { return nil }
        if edition.isOver { return edition.seen.contains("crowned") ? nil : .crowned }
        if !edition.seen.contains("opening") { return .opening }
        if let yourMatch {
            let moment = WorldsMoment.yourMatch(yourMatch)
            return edition.seen.contains(moment.key) ? nil : moment
        }
        guard edition.round == .final, now >= WorldsRules.opens(edition.id, .final, calendar: calendar),
              let final = edition.matches(.final).first, final.winner == nil, !final.hasYou,
              !edition.seen.contains("final") else { return nil }
        return .final(final)
    }

    // MARK: Upsets

    /// The winner was seeded well below the one they beat.
    static let upsetGap = 5

    static func isUpset(_ match: WorldsMatch, winner: String, in edition: WorldsEdition) -> Bool {
        let loser = winner == match.a.id ? match.b.id : match.a.id
        return edition.seedNumber(winner) - edition.seedNumber(loser) >= upsetGap
    }

    // MARK: The announcer

    static let announcer = "Announcer"

    /// "1st", "2nd", "13th".
    static func ordinal(_ n: Int) -> String {
        let tens = n % 100
        if (11...13).contains(tens) { return "\(n)th" }
        switch n % 10 {
        case 1: return "\(n)st"
        case 2: return "\(n)nd"
        case 3: return "\(n)rd"
        default: return "\(n)th"
        }
    }

    /// "the Johto Champion Lance", "Gym Leader Kizz of Unova", "the rival Barry".
    static func introduce(_ e: WorldsEntrant) -> String {
        if e.isRival { return "\(e.name), invited as a wild card" }
        let region = GymRegion(rawValue: e.region)?.name ?? ""
        return e.rank == .champion ? "the \(region) Champion \(e.name)" : "\(e.rank.title) \(e.name) of \(region)"
    }

    /// What's said when the sixteen walk out.
    static func openingPages(_ edition: WorldsEdition, venue: WorldsVenue, yourPosition: Int?,
                             yourFirst: WorldsEntrant?) -> [String] {
        let name = WorldsRules.name(edition.id)
        var pages = ["\(announcer): Welcome to the World Championship of \(name), live from \(venue.name)!",
                     "Sixteen of the best trainers in the world came to battle. Only one leaves as World Champion."]
        if let top = edition.entrants.first, !top.isYou {
            pages.append("Seeded first is \(introduce(top)). Everyone wants to beat them!")
        }
        if edition.youPlay {
            let seed = edition.seedNumber(WorldsEntrant.you)
            pages.append("\(announcer): And seeded \(ordinal(seed)), our very own \(you(edition))! The crowd goes wild!")
            if let yourFirst {
                pages.append("Your first battle is against \(yourFirst.name), on \(WorldsRules.day(WorldsRules.opens(edition.id, .sixteen))).")
            }
        } else {
            let place = yourPosition.map { "You're #\($0) in the world ranking, so" } ?? "This time"
            pages.append("\(place) you're watching from the stands. Only the top \(WorldsRules.size) play.")
            pages.append("You can watch the battles on the League's Worlds page while their round is on.")
        }
        return pages
    }

    private static func you(_ edition: WorldsEdition) -> String {
        guard let you = edition.entrant(WorldsEntrant.you) else { return "you" }
        let region = GymRegion(rawValue: you.region)?.name ?? ""
        return "\(you.rank.title) \(you.name) of \(region)"
    }

    /// Your battle is open: the walkout.
    static func matchPages(_ match: WorldsMatch, edition: WorldsEdition, venue: WorldsVenue, foeLine: String?) -> [String] {
        guard let foe = match.foe else { return [] }
        var pages: [String] = []
        if match.round == .final {
            pages.append("\(announcer): This is it! The final of the World Championship, here in \(venue.name)!")
            pages.append("On one side, you. On the other, \(introduce(foe))! Only one becomes World Champion.")
        } else {
            pages.append("\(announcer): It's time for the \(match.round.match) in \(venue.name)!")
            pages.append("You battle \(introduce(foe)), the \(ordinal(edition.seedNumber(foe.id))) seed.")
        }
        if let foeLine { pages.append(foeLine) }
        return pages
    }

    /// The final, for you in the stands.
    static func finalPages(_ final: WorldsMatch, edition: WorldsEdition, venue: WorldsVenue) -> [String] {
        var pages = ["\(announcer): The final is today in \(venue.name)! \(final.a.name) and \(final.b.name) battle for the title!"]
        let beaten = [final.a, final.b].compactMap { e -> String? in
            guard let semi = edition.matches(.semi).first(where: { $0.a.id == e.id || $0.b.id == e.id }) else { return nil }
            let other = semi.a.id == e.id ? semi.b : semi.a
            return "\(e.name) beat \(other.name)"
        }
        if beaten.count == 2 { pages.append("In the semifinals, \(beaten[0]), and \(beaten[1]).") }
        pages.append("The winner becomes the World Champion. Will you watch the final?")
        return pages
    }

    /// The new World Champion.
    static func crownedPages(_ edition: WorldsEdition, venue: WorldsVenue, nextStart: Date) -> [String] {
        guard let champion = edition.champion else { return [] }
        let name = WorldsRules.name(edition.id)
        let final = edition.matches(.final).first
        let runnerUp = final.flatMap { $0.a.id == champion.id ? $0.b : $0.a }
        if champion.isYou {
            var pages = ["\(announcer): We have a new World Champion! It's you, the champion of \(name)!"]
            if let runnerUp { pages.append("You beat \(runnerUp.name) in the final in front of everyone in \(venue.name).") }
            pages.append("The trophy is yours, and it's on display in your gym. Congratulations!")
            return pages
        }
        var pages = ["\(announcer): \(champion.name) is the World Champion of \(name)!"]
        if let runnerUp { pages.append("\(champion.name) beat \(runnerUp.name) in the final in \(venue.name).") }
        if let loss = edition.yourLoss, let foe = loss.foe {
            pages.append("Your run ended in the \(loss.round.name.lowercased()) against \(foe.name). There's another one next month.")
        } else if edition.youPlay {
            pages.append("What a championship! There's another one next month.")
        } else {
            pages.append("The next World Championship starts on \(WorldsRules.day(nextStart)). Climb into the top \(WorldsRules.size) to play!")
        }
        return pages
    }

    /// Before your battle (BattleSession's intro).
    static func battleIntro(_ match: WorldsMatch, edition: WorldsEdition, venue: WorldsVenue) -> String {
        let stage = match.round == .final ? "the final" : "the \(match.round.match)"
        return "\(announcer): Live from \(venue.name), it's \(stage) of the World Championship!"
    }

    /// Before a battle you watch.
    static func watchIntro(_ match: WorldsMatch, venue: WorldsVenue) -> [String] {
        let stage = match.round == .final ? "the final" : "a \(match.round.match)"
        return ["\(announcer): Live from \(venue.name), it's \(stage) of the World Championship!",
                "\(introduce(match.a).capitalizedFirst) against \(introduce(match.b))!"]
    }

    /// After a battle you watched.
    static func watchedPages(_ match: WorldsMatch, winner: WorldsEntrant) -> [String] {
        guard match.round != .final else {
            return ["\(announcer): \(winner.name) is the new World Champion!", "What a final! The crowd is on its feet."]
        }
        let next = match.round.next?.name.lowercased() ?? "next round"
        return ["\(announcer): \(winner.name) wins and goes through to the \(next)!"]
    }

    /// The news after a surprise.
    static func upsetNews(_ match: WorldsMatch, winner: WorldsEntrant, loser: WorldsEntrant, edition: WorldsEdition) -> String {
        "Upset at Worlds! #\(edition.seedNumber(winner.id)) \(winner.name) beat #\(edition.seedNumber(loser.id)) "
            + "\(loser.name) in the \(match.round.name.lowercased())."
    }
}

extension String {
    /// "the Johto Champion" → "The Johto Champion".
    nonisolated var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
