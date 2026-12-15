//
//  DefenseLeagueViews.swift
//  PokeNotch
//
//  The League's Defense page: the evil team's file (its grunts, admins and boss on
//  the street they last hit, the ones you haven't faced yet as dark shapes, the
//  three chapters of their plan), what you've done for the region, and the text
//  box with the last calls. The call itself opens on the notch (DefenseSOSView).
//

import SwiftUI

struct DefenseScreen: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion

    var body: some View {
        let arc = game.defense.arc(region)
        let incident = game.defense.incident.flatMap { $0.gymRegion == region ? $0 : nil }
        VStack(spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                if let team = DefenseRules.team(region, arc: arc) {
                    VillainFile(region: region, team: team, arc: arc, incident: incident,
                                disbanded: game.defense.disbanded.contains(team.id))
                        .frame(width: 250)
                }
                panel(incident)
            }
            .frame(height: 131)
            TimelineView(.periodic(from: .now, by: 3)) { timeline in
                let lines = boxLines(incident, now: timeline.date)
                let line = lines[StatusRotation.turn(at: timeline.date, of: lines.count)]
                PokeDialogBox(text: line.text, hasMore: line.action != nil, onAdvance: line.action)
            }
            .frame(height: 32)
        }
    }

    private func panel(_ incident: DefenseIncident?) -> some View {
        let d = game.defense
        return VStack(spacing: 0) {
            InfoLine(label: "Towns saved", index: 0) { Text("\(d.saved)").monospacedDigit() }
            InfoLine(label: "Bosses", index: 1) { Text("\(d.bosses)").monospacedDigit() }
            InfoLine(label: "Calmed", index: 2) { Text("\(d.calmed)").monospacedDigit() }
            InfoLine(label: "Missed", index: 3) {
                Text("\(d.missed)").monospacedDigit().foregroundStyle(d.missed > 0 ? PokeUI.red : PokeUI.text)
            }
            Spacer(minLength: 4)
            if let incident, !incident.isCleared {
                Button {
                    game.callBackSOS()
                } label: {
                    Text("SOS: \(incident.place)")
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
                .padding(.horizontal, 6)
                .help("\(incident.caller?.name ?? "Someone") is waiting at your gym")
            } else {
                Text("\(game.defenseAddress) keeps \(region.name) safe.")
                    .font(.poke(8.5)).foregroundStyle(PokeUI.dim)
                    .lineLimit(2).multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            Spacer(minLength: 4)
        }
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pokeWindow()
    }

    private struct BoxLine {
        let text: String
        var action: (() -> Void)?
    }

    /// Who's waiting, then the last calls (newest first).
    private func boxLines(_ incident: DefenseIncident?, now: Date) -> [BoxLine] {
        var lines: [BoxLine] = []
        if let incident, !incident.isCleared {
            let who = incident.caller?.name ?? "Someone"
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

/// The evil team's file: its people on the street they last hit, the ones you
/// haven't met as dark shapes, and their plan's three chapters.
private struct VillainFile: View {
    let region: GymRegion
    let team: VillainTeam
    let arc: DefenseArc
    let incident: DefenseIncident?
    /// You've beaten their boss before (they came back).
    let disbanded: Bool

    var body: some View {
        let marks = DefenseRules.chapterMarks(arc, incident: incident)
        let chapters = DefenseCatalog.threats(region).chapters[team.id] ?? []
        let shown = marks.lastIndex { $0 != .later } ?? 0
        let place = chapters.indices.contains(shown) ? chapters[shown] : chapters.first
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let feet = h - 22
            ZStack(alignment: .topLeading) {
                DSBackdrop(art: place?.art ?? "fx/bg-city.png", focus: place?.focus ?? 0.4)
                    .colorMultiply(place?.night == true ? Color(hex: 0x6E7ACC) : .white)
                    .saturation(0.6)
                    .brightness(-0.18)
                LinearGradient(colors: [.clear, Color(hex: team.color).opacity(0.45)], startPoint: .top, endPoint: .bottom)

                // The lineup: a grunt, the admins, the boss.
                lineup(w: w, feet: feet, height: h, marks: marks)

                HStack(spacing: 4) {
                    Text(team.name.uppercased())
                        .font(.poke(8)).tracking(0.6).foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(SlantedShape(slant: 0.5).fill(Color(hex: team.color)))
                    if disbanded {
                        Text("BACK AGAIN").font(.poke(7)).tracking(0.5).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    }
                }
                .padding(6)

                chapterRow(marks: marks, chapters: chapters)
                    .frame(width: w, height: 18)
                    .background(Color.black.opacity(0.55))
                    .position(x: w / 2, y: h - 9)
            }
            .frame(width: w, height: h)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: team.color), lineWidth: 2))
        .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
    }

    private func lineup(w: CGFloat, feet: CGFloat, height h: CGFloat, marks: [ChapterMark]) -> some View {
        let people: [(foe: ThreatFoe, sprite: String, x: CGFloat, size: CGFloat)] =
            [(.grunt, team.grunts.sprites.first ?? "", 0.13, 0.42)]
            + team.admins.enumerated().map { i, admin in (ThreatFoe.admin(i), admin.sprite, 0.36 + 0.2 * CGFloat(i), 0.48) }
            + [(.boss, team.boss.sprite, 0.82, 0.6)]
        return ZStack {
            ForEach(Array(people.enumerated()), id: \.offset) { _, person in
                let met = DefenseRules.met(person.foe, marks: marks, incident: incident)
                let height = h * person.size
                ZStack {
                    TrainerSprite(id: person.sprite, flipped: true, figureHeight: height)
                        // Not met yet: a dark shape.
                        .colorMultiply(met ? .white : .black)
                        .opacity(met ? 1 : 0.85)
                        .frame(width: 80, height: height, alignment: .bottom)
                        .position(x: w * person.x, y: feet - height / 2)
                    if !met, person.foe == .boss {
                        MoodBubble(mood: .question, size: 13)
                            .position(x: w * person.x - 14, y: feet - height - 8)
                    }
                }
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
