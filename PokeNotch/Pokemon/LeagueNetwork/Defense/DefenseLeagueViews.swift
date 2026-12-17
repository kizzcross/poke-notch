//
//  DefenseLeagueViews.swift
//  PokeNotch
//
//  The League's Defense page: the wanted board of the evil team's current story (its
//  title, a poster for the grunts, the admins in it and the boss, a dark shape until
//  they show up, stamped once you beat them, over the street they last hit), the
//  cards the towns you saved sent you (a red one first while someone waits at your
//  gym), and the text box
//  with the last calls or a card's thank-you. The call itself opens on the notch
//  (DefenseSOSView).
//

import SwiftUI

struct DefenseScreen: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion
    /// The card whose thank-you the text box shows.
    @State private var picked: DefensePostcard?

    var body: some View {
        let arc = game.defense.arc(region)
        let incident = game.defense.incident.flatMap { $0.gymRegion == region ? $0 : nil }
        let waiting = incident.flatMap { $0.isCleared ? nil : $0 }
        VStack(spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                if let story = DefenseRules.story(region, arc: arc), let team = DefenseRules.team(region, arc: arc) {
                    WantedBoard(team: team, story: story, arc: arc, incident: incident)
                        .frame(width: 250)
                }
                TownCards(cards: DefenseRules.postcards(game.defense.log, region: region), waiting: waiting,
                          picked: $picked) { game.callBackSOS() }
            }
            .frame(height: 131)
            TimelineView(.periodic(from: .now, by: 3)) { timeline in
                if let picked {
                    PokeDialogBox(text: game.postcardLine(picked), hasMore: true) { self.picked = nil }
                        .id(picked.id)
                } else {
                    let lines = boxLines(waiting, now: timeline.date)
                    let line = lines[StatusRotation.turn(at: timeline.date, of: lines.count)]
                    PokeDialogBox(text: line.text, hasMore: line.action != nil, onAdvance: line.action)
                }
            }
            .frame(height: 32)
        }
    }

    private struct BoxLine {
        let text: String
        var action: (() -> Void)?
    }

    /// Who's waiting, then the last calls (newest first).
    private func boxLines(_ waiting: DefenseIncident?, now: Date) -> [BoxLine] {
        var lines: [BoxLine] = []
        if let waiting {
            let who = waiting.caller?.name ?? "Someone"
            lines.append(BoxLine(text: "\(who) came to your gym for help. Click to hear them out.",
                                 action: { game.callBackSOS() }))
        }
        for entry in game.defense.log.prefix(3) where entry.region == region.rawValue {
            lines.append(BoxLine(text: "\(WorldsRules.day(entry.date)): \(entry.text)"))
        }
        if lines.isEmpty {
            lines.append(BoxLine(text: "It's quiet in \(region.name) for now. When people need help, they'll come to you."))
        }
        return lines
    }
}

// MARK: - The wanted board

/// The current story's posters, pinned over the street the team last hit: their
/// grunts, the admins in it and the boss (bigger). Its title is at the top, its three
/// chapters run along the bottom.
private struct WantedBoard: View {
    let team: VillainTeam
    let story: ThreatArc
    let arc: DefenseArc
    let incident: DefenseIncident?

    /// Pinned a little crooked, each its own way.
    private static let tilts: [Double] = [-3, 2, -1.5, 2.5]

    private struct Person {
        let foe: ThreatFoe
        let sprite: String
        let name: String
        let title: String
    }

    var body: some View {
        let marks = DefenseRules.chapterMarks(arc, incident: incident)
        let chapters = story.chapters
        let shown = marks.lastIndex { $0 != .later } ?? 0
        let place = chapters.indices.contains(shown) ? chapters[shown] : chapters.first
        ZStack {
            DSBackdrop(art: place?.art ?? "fx/bg-city.png", focus: place?.focus ?? 0.4)
                .colorMultiply(place?.night == true ? Color(hex: 0x6E7ACC) : .white)
                .saturation(0.45)
                .brightness(-0.3)
            LinearGradient(colors: [Color(hex: team.color).opacity(0.2), Color(hex: team.color).opacity(0.55)],
                           startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text(team.name.uppercased())
                        .font(.poke(8)).tracking(0.6).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(SlantedShape(slant: 0.5).fill(Color(hex: team.color)))
                    Text(story.title)
                        .font(.poke(8)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 6).padding(.top, 5)
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(people.enumerated()), id: \.offset) { i, person in
                        WantedPoster(sprite: person.sprite, name: person.name, title: person.title,
                                     reward: DefenseBalance.prize(person.foe, rogue: false),
                                     state: DefenseRules.wanted(person.foe, chapters: chapters, marks: marks, incident: incident),
                                     big: person.foe == .boss)
                            .rotationEffect(.degrees(Self.tilts[i % Self.tilts.count]))
                    }
                }
                Spacer(minLength: 0)
                chapterRow(marks: marks, chapters: chapters)
                    .frame(maxWidth: .infinity)
                    .frame(height: 18)
                    .background(Color.black.opacity(0.55))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: team.color), lineWidth: 2))
        .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
    }

    /// The story's grunts, its admins, the boss.
    private var people: [Person] {
        story.cast.compactMap { foe in
            switch foe {
            case .grunt:
                return Person(foe: foe, sprite: team.grunts.sprites.first ?? "", name: "Grunts", title: team.grunts.title)
            case let .admin(i):
                guard team.admins.indices.contains(i) else { return nil }
                let admin = team.admins[i]
                return Person(foe: foe, sprite: admin.sprite, name: admin.name, title: admin.title)
            case .boss:
                return Person(foe: foe, sprite: team.boss.sprite, name: team.boss.name, title: team.boss.title)
            }
        }
    }

    private func chapterRow(marks: [ChapterMark], chapters: [ThreatChapter]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(marks.enumerated()), id: \.offset) { k, mark in
                HStack(spacing: 3) {
                    Text("\(k + 1)")
                        .font(.poke(7.5)).foregroundStyle(mark == .later ? PokeUI.dim : .white)
                        .frame(width: 11, height: 11)
                        .background(RoundedRectangle(cornerRadius: 2).fill(color(mark)))
                    Text(mark == .later ? "???" : (chapters.indices.contains(k) ? chapters[k].place : ""))
                        .font(.poke(7.5)).foregroundStyle(mark == .later ? PokeUI.dim : PokeUI.text)
                        .lineLimit(1)
                }
                .help(help(mark))
            }
        }
        .padding(.horizontal, 6)
    }

    private func color(_ mark: ChapterMark) -> Color {
        switch mark {
        case .done: PokeUI.green.opacity(0.85)
        case .now: PokeGameColors.fight
        case .next: PokeUI.keyline
        case .later: PokeUI.panel
        }
    }

    private func help(_ mark: ChapterMark) -> String {
        switch mark {
        case .done: "You stopped them here"
        case .now: "Happening now: someone asked for your help"
        case .next: "What they're planning next"
        case .later: "Not yet known"
        }
    }
}

/// One poster: WANTED, their face, their name and what beating them pays. A dark
/// shape and "???" until they show up; stamped DEFEATED once you beat them.
private struct WantedPoster: View {
    let sprite: String
    let name: String
    let title: String
    let reward: Int
    let state: WantedState
    let big: Bool

    private static let paper = Color(hex: 0xEFE3C4)
    private static let edge = Color(hex: 0xB59D6A)
    private static let ink = Color(hex: 0x4A3420)
    private static let red = Color(hex: 0xB3261E)

    var body: some View {
        let width: CGFloat = big ? 62 : 50
        let photo = CGSize(width: width - 10, height: big ? 40 : 32)
        let unknown = state == .unknown
        VStack(spacing: 1) {
            Text("WANTED")
                .font(.poke(big ? 8 : 7)).tracking(0.4).foregroundStyle(Self.red)
                .lineLimit(1)
            // A mugshot: head and shoulders.
            TrainerSprite(id: sprite, figureHeight: photo.height * 1.8)
                .colorMultiply(unknown ? .black : .white)
                .saturation(state == .defeated ? 0.3 : 1)
                .frame(width: photo.width, height: photo.height * 1.8, alignment: .top)
                .offset(y: 3)
                .frame(width: photo.width, height: photo.height, alignment: .top)
                .background(Color(hex: 0xD6C496))
                .clipped()
                .overlay(Rectangle().strokeBorder(Self.ink.opacity(0.55), lineWidth: 1))
            Text(unknown ? "???" : name.uppercased())
                .font(.poke(big ? 7.5 : 6.5)).foregroundStyle(Self.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(unknown ? "₽???" : GymBuilding.money(reward))
                .font(.poke(big ? 7 : 6)).foregroundStyle(Self.ink.opacity(0.75))
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 4).padding(.top, 4).padding(.bottom, 3)
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 2).fill(Self.paper))
        .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Self.edge, lineWidth: 1))
        .brightness(unknown ? -0.12 : 0)
        .overlay {
            if state == .defeated {
                Text("DEFEATED")
                    .font(.poke(big ? 8 : 7)).tracking(0.4).foregroundStyle(Self.red)
                    .padding(.horizontal, 3).padding(.vertical, 1)
                    .background(RoundedRectangle(cornerRadius: 2).fill(Self.paper.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Self.red, lineWidth: 1.5))
                    .rotationEffect(.degrees(-18))
                    .opacity(0.9)
            }
        }
        // The pin.
        .overlay(alignment: .top) {
            Circle().fill(Color(hex: 0xD93A3A)).frame(width: 5, height: 5)
                .overlay(Circle().fill(.white.opacity(0.7)).frame(width: 1.5, height: 1.5).offset(x: -1, y: -1))
                .offset(y: -2)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.5), radius: 0, x: 1, y: 2)
        .help(help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(help)
    }

    private var help: String {
        switch state {
        case .unknown: "Nobody has seen this one yet"
        case .wanted: "\(name), \(title). Wanted"
        case .defeated: "\(name), \(title). You beat them"
        }
    }
}

// MARK: - The towns you saved

/// The cards the towns you saved sent you, newest first; a red one first while
/// someone waits at your gym. Click a card to read its thank-you.
private struct TownCards: View {
    @EnvironmentObject var game: GameStore
    let cards: [DefensePostcard]
    let waiting: DefenseIncident?
    @Binding var picked: DefensePostcard?
    let onSOS: () -> Void

    var body: some View {
        let d = game.defense
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text("TOWNS YOU SAVED")
                    .font(.poke(8)).tracking(0.5).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    .fixedSize()
                Spacer(minLength: 2)
                tally("Saved", d.saved)
                tally("Bosses", d.bosses)
                tally("Calmed", d.calmed)
                tally("Missed", d.missed, warn: true)
            }
            .padding(.horizontal, 8).padding(.top, 6)
            if cards.isEmpty && waiting == nil {
                VStack(spacing: 3) {
                    Text("Every town you save will send you a card.")
                        .font(.poke(8.5)).foregroundStyle(PokeUI.text)
                    Text("When people need help, they'll come to your gym.")
                        .font(.poke(8)).foregroundStyle(PokeUI.dim)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) { row }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pokeWindow()
    }

    /// At most DefenseBalance.maxLog cards: a plain row.
    private var row: some View {
        HStack(alignment: .top, spacing: 6) {
            if let waiting { SOSCard(incident: waiting, action: onSOS) }
            ForEach(cards) { card in
                Button { picked = picked?.id == card.id ? nil : card } label: {
                    Postcard(card: card, picked: picked?.id == card.id)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8).padding(.bottom, 4)
    }

    private func tally(_ label: String, _ value: Int, warn: Bool = false) -> some View {
        HStack(spacing: 2) {
            Text(label).foregroundStyle(PokeUI.dim)
            Text("\(value)").monospacedDigit().foregroundStyle(warn && value > 0 ? PokeUI.red : PokeUI.text)
        }
        .font(.poke(7))
        .fixedSize()
    }
}

/// A card from a town you saved: the place in daylight, the one who called you
/// (and the Pokémon you calmed there), the town's name and the day.
private struct Postcard: View {
    @EnvironmentObject var game: GameStore
    let card: DefensePostcard
    let picked: Bool
    @State private var rogueSprite: String?

    private static let paper = Color(hex: 0xF7F2E6)
    private static let ink = Color(hex: 0x3B3226)

    var body: some View {
        let boss = card.entry.outcome == .boss
        VStack(spacing: 1) {
            ZStack(alignment: .bottom) {
                DSBackdrop(art: card.art, focus: card.focus)
                    .colorMultiply(card.night ? Color(hex: 0x9AA3E0) : .white)
                HStack(alignment: .bottom, spacing: -2) {
                    if let caller = card.caller {
                        TrainerSprite(id: caller.sprite, figureHeight: 34)
                            .frame(width: 30, height: 34, alignment: .bottom)
                    }
                    if card.rogue != nil, let rogueSprite {
                        HeightSprite(path: rogueSprite, height: 30, maxWidth: 46)
                    }
                }
                .padding(.bottom, 2)
                if boss {
                    Text("BOSS")
                        .font(.poke(7)).foregroundStyle(Color(hex: 0x3A2A00))
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(SlantedShape(slant: 0.5).fill(PokeUI.gold))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(3)
                }
            }
            .frame(width: 86, height: 66)
            .clipped()
            Text(card.entry.place.capitalizedFirst)
                .font(.poke(7.5)).foregroundStyle(Self.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.top, 1)
            Text(WorldsRules.day(card.entry.date))
                .font(.poke(6.5)).foregroundStyle(Self.ink.opacity(0.55))
                .lineLimit(1)
        }
        .padding(3)
        .frame(width: 92)
        .background(RoundedRectangle(cornerRadius: 2).fill(Self.paper))
        .overlay(RoundedRectangle(cornerRadius: 2)
            .strokeBorder(boss ? PokeUI.gold : (picked ? PokeGameColors.run : Color.clear), lineWidth: 2))
        .contentShape(Rectangle())
        .help("\(card.entry.text) Click to read their card.")
        .task(id: card.rogue?.id) {
            guard let rogue = card.rogue, rogueSprite == nil, let path = await game.rogueSpritePath(rogue) else { return }
            _ = await SpriteImage.decoded(path, trimmed: true)
            rogueSprite = path
        }
    }
}

/// The town that needs you right now, first in the row: their street under the
/// team's colour, the one who came to your gym, and a blinking SOS.
private struct SOSCard: View {
    let incident: DefenseIncident
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tint = DefenseRules.villainTeam(incident).map { Color(hex: $0.color) } ?? PokeGameColors.fight
        Button(action: action) {
            VStack(spacing: 1) {
                ZStack(alignment: .bottom) {
                    DSBackdrop(art: incident.art, focus: incident.focus)
                        .colorMultiply(incident.night ? Color(hex: 0x6E7ACC) : .white)
                        .saturation(0.5)
                        .brightness(-0.25)
                    LinearGradient(colors: [.clear, tint.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                    if let caller = incident.caller {
                        TrainerSprite(id: caller.sprite, flipped: true, figureHeight: 34)
                            .frame(width: 30, height: 34, alignment: .bottom)
                            .overlay(alignment: .top) { MoodBubble(mood: .exclaim, size: 13).offset(y: -15) }
                            .padding(.bottom, 2)
                    }
                    LoopingPhase(period: 1, curve: .pulse, active: !reduceMotion) { p in
                        Text("SOS")
                            .font(.poke(8)).tracking(0.5).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(SlantedShape(slant: 0.5).fill(PokeGameColors.fight))
                            .opacity(0.55 + 0.45 * p)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(3)
                }
                .frame(width: 86, height: 66)
                .clipped()
                Text(incident.place.capitalizedFirst)
                    .font(.poke(7.5)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .padding(.top, 1)
                Text("Needs you now")
                    .font(.poke(6.5)).foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
            .padding(3)
            .frame(width: 92)
            .background(RoundedRectangle(cornerRadius: 2).fill(PokeGameColors.fight))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(incident.caller?.name ?? "Someone") is waiting at your gym. Click to hear them out.")
    }
}
