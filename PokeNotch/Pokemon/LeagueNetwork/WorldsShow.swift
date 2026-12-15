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
    /// Who hands over the trophy: the host region's Professor.
    let host: String
    let hostSprite: String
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
                    art: "sprites/gen6bgs/bg-elite4drake.jpg", host: "Professor Magnolia", hostSprite: "magnolia", focus: 0.55),
        WorldsVenue(id: "lumiose", name: "Lumiose City", city: "Lumiose", region: .kalos,
                    art: "sprites/gen6bgs/bg-darkcity.jpg", host: "Professor Sycamore", hostSprite: "sycamore", focus: 0.02, night: true),
        WorldsVenue(id: "sootopolis", name: "Sootopolis City", city: "Sootopolis", region: .hoenn,
                    art: "sprites/gen6bgs/bg-leaderwallace.jpg", host: "Professor Birch", hostSprite: "birch", focus: 0.25),
        WorldsVenue(id: "castelia", name: "Castelia City", city: "Castelia", region: .unova,
                    art: "fx/bg-city.png", host: "Professor Juniper", hostSprite: "juniper", focus: 0.3),
        WorldsVenue(id: "indigo", name: "the Indigo Plateau", city: "Indigo", region: .kanto,
                    art: "sprites/gen6bgs/bg-elite4drake.jpg", host: "Professor Oak", hostSprite: "oak", focus: 0.2, night: true),
        WorldsVenue(id: "mesagoza", name: "Mesagoza", city: "Mesagoza", region: .paldea,
                    art: "sprites/gen6bgs/bg-aquacordetown.jpg", host: "Professor Sada", hostSprite: "sada", focus: 0.25),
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
                             yourFirst: WorldsEntrant?, raced: Bool = false, holder: WorldsChampion? = nil,
                             titles: Int = 0) -> [String] {
        let name = WorldsRules.name(edition.id)
        var pages = ["\(announcer): Welcome to the World Championship of \(name), live from \(venue.name)!",
                     "Sixteen of the best trainers in the world came to battle. Only one leaves as World Champion."]
        if let top = edition.entrants.first, !top.isYou {
            pages.append("Seeded first is \(introduce(top)). Everyone wants to beat them!")
        }
        // Last month's champion, back to defend it (or not here this time).
        if let holder, !holder.isYou {
            let times = titles > 1 ? ", a \(titles)-time World Champion," : ""
            pages.append(edition.entrants.contains { $0.name == holder.name }
                         ? "\(holder.name)\(times) is here to defend the title!"
                         : "Last month's champion, \(holder.name), didn't make it this time. The title is up for grabs!")
        }
        if edition.youPlay {
            let seed = edition.seedNumber(WorldsEntrant.you)
            pages.append("\(announcer): And seeded \(ordinal(seed)), our very own \(you(edition))! The crowd goes wild!")
            if let yourFirst {
                pages.append("Your first battle is against \(yourFirst.name), on \(WorldsRules.day(WorldsRules.opens(edition.id, .sixteen))).")
            }
        } else {
            if raced {
                let place = yourPosition.map { "You finished the race #\($0), so" } ?? "This time"
                pages.append("\(place) you're watching from the stands. The race's best and the qualifier's winners play.")
            } else {
                let place = yourPosition.map { "You're #\($0) in the world ranking, so" } ?? "This time"
                pages.append("\(place) you're watching from the stands. Only the top \(WorldsRules.size) play.")
            }
            pages.append("You can watch the battles on the League's Worlds page while their round is on.")
        }
        pages.append("On the Worlds page, pick who you think will win each battle. Every right pick pays!")
        return pages
    }

    /// After a battle you picked.
    static func pickLine(_ match: WorldsMatch, pick: WorldsEntrant, right: Bool) -> String {
        right ? "Your pick was right! You got \(GymBuilding.money(WorldsRules.pickPrize(match.round))) and "
                + "\(WorldsRules.pickCandy(match.round)) candy."
            : "Your pick was \(pick.name). Better luck with the next one!"
    }

    /// How your picks went, at the crowning (nil: you didn't pick any).
    static func picksPage(_ edition: WorldsEdition) -> String? {
        let record = edition.pickRecord
        guard record.right + record.wrong > 0 else { return nil }
        if edition.perfectBracket {
            return "You called every battle right! The crystal trophy for a perfect bracket is in your gym."
        }
        return "Your picks: \(record.right) of \(record.right + record.wrong) right."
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

    /// The new World Champion: the podium, the trophy, how your picks went, and the
    /// race to the next one, which starts again from zero (or is already on, until
    /// `raceOn`: a first race that opened early).
    static func crownedPages(_ edition: WorldsEdition, venue: WorldsVenue, raceStart: Date, mvp: WorldsMVP? = nil,
                             raceOn: Date? = nil) -> [String] {
        guard let champion = edition.champion else { return [] }
        let name = WorldsRules.name(edition.id)
        let podium = self.podium(edition)
        var pages = [champion.isYou ? "\(announcer): We have a new World Champion! It's you, the champion of \(name)!"
                                    : "\(announcer): \(champion.name) is the World Champion of \(name)!"]
        if let silver = podium.silver {
            let beat = champion.isYou ? "You beat \(silver.name) in the final." : "\(champion.name) beat \(silver.name) in the final."
            let bronze = podium.bronze.map { $0.isYou ? "you" : $0.name }
            let medals = bronze.count == 2 ? " Silver for \(silver.isYou ? "you" : silver.name), and bronze for \(bronze[0]) and \(bronze[1])!" : ""
            pages.append(beat + medals)
        }
        pages.append(champion.isYou ? "\(venue.host) of \(venue.region.name) hands you the trophy. It goes on display in your gym!"
                                    : "\(venue.host) of \(venue.region.name) hands over the trophy. The crowd is on its feet!")
        if let mvp { pages.append(mvpPage(mvp)) }
        if !champion.isYou, let loss = edition.yourLoss, let foe = loss.foe {
            pages.append("Your run ended in the \(loss.round.name.lowercased()) against \(foe.name).")
        }
        if let picks = picksPage(edition) { pages.append(picks) }
        if let raceOn {
            let day = WorldsRules.day(raceOn)
            pages.append(champion.isYou ? "Next month you defend your title. The race to get back is on until \(day)!"
                                        : "The race to the next World Championship is already on, until \(day). Keep winning!")
        } else {
            let day = WorldsRules.day(raceStart)
            pages.append(champion.isYou ? "Next month you defend your title. The race to get back starts on \(day), from zero!"
                                        : "The race to the next World Championship starts on \(day). Everyone starts from zero!")
        }
        return pages
    }

    /// The championship's best Pokémon.
    static func mvpPage(_ mvp: WorldsMVP) -> String {
        let ko = "\(mvp.kos) knockout\(mvp.kos == 1 ? "" : "s")"
        if mvp.isYours {
            return "And the MVP of the World Championship is your \(mvp.name.isEmpty ? "ace" : mvp.name), with \(ko)!"
        }
        return "The MVP of the World Championship is \(mvp.trainerName)'s \(mvp.name.isEmpty ? "ace" : mvp.name), with \(ko)!"
    }

    /// The page where the trophy changes hands (the scene follows it).
    static func handoverPage(_ pages: [String], venue: WorldsVenue) -> Int? {
        pages.firstIndex { $0.hasPrefix(venue.host) }
    }

    /// Gold, silver, and the two who lost the semifinals (bronze).
    static func podium(_ edition: WorldsEdition) -> (gold: WorldsEntrant?, silver: WorldsEntrant?, bronze: [WorldsEntrant]) {
        let final = edition.matches(.final).first
        let gold = edition.champion
        let silver = final.flatMap { f in f.winner.map { $0 == f.a.id ? f.b : f.a } }
        let bronze = edition.matches(.semi).compactMap { m in m.winner.map { $0 == m.a.id ? m.b : m.a } }
        return (gold, silver, bronze)
    }

    /// Before your battle (BattleSession's intro).
    static func battleIntro(_ match: WorldsMatch, edition: WorldsEdition, venue: WorldsVenue) -> String {
        let stage = match.round == .final ? "the final" : "the \(match.round.match)"
        return "\(announcer): Live from \(venue.name), it's \(stage) of the World Championship!"
    }

    /// Before a qualifier battle of yours.
    static func qualifierIntro(round: Int, record: (wins: Int, losses: Int), venue: WorldsVenue) -> String {
        round == 0 ? "\(announcer): Welcome to the World Qualifier! Three wins and you're going to \(venue.name)!"
            : "\(announcer): Round \(round + 1) of the World Qualifier! You're \(record.wins)–\(record.losses) so far."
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
