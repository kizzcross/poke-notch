//
//  WorldsRaceViews.swift
//  PokeNotch
//
//  The Worlds page between championships: the race (your points, your place, who
//  goes straight in and who plays the qualifier), then the World Qualifier's
//  table with your battle of the day. Rules in WorldsCircuit.swift.
//

import SwiftUI

// MARK: - The race

struct WorldsRaceBoard: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.worldsNav) private var nav
    let region: GymRegion
    let race: WorldsRace
    let now: Date
    @State private var standings: [WorldsCircuit.Standing]

    /// Back to this month's championship (the race opened early).
    let onBack: (() -> Void)?

    init(region: GymRegion, race: WorldsRace, now: Date, standings: [WorldsCircuit.Standing] = [],
         onBack: (() -> Void)? = nil) {
        self.onBack = onBack
        self.region = region; self.race = race; self.now = now
        _standings = State(initialValue: standings)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            panel.frame(width: 190)
            table
        }
        .frame(maxHeight: .infinity)
        .task(id: "\(race.points)|\(WorldsCircuit.days(race, now: now))") {
            let network = game.network, name = game.trainerName, sprite = game.trainerSpriteID, region = region
            let race = race, now = now
            standings = await Task.detached(priority: .userInitiated) {
                let rows = WorldRanking.rows(network, career: region, playerName: name, playerSprite: sprite)
                return WorldsCircuit.standings(rows, race: race, now: now)
            }.value
        }
    }

    private var you: WorldsCircuit.Standing? { standings.first(where: \.entrant.isYou) }

    private var panel: some View {
        let closes = WorldsCircuit.raceCloses(race.id)
        let zone = you.map { WorldsCircuit.zone($0.position) }
        return VStack(alignment: .leading, spacing: 0) {
            Text("Race to Worlds").font(.poke(11.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
            Text("\(WorldsRules.name(race.id)) in \(WorldsShow.venue(race.id).city)")
                .font(.poke(8.5)).foregroundStyle(PokeUI.gold).lineLimit(1).minimumScaleFactor(0.7)
            Text("Closes \(WorldsRules.wait(until: closes, now: now)), on \(WorldsRules.day(closes))")
                .font(.poke(8.5)).foregroundStyle(PokeUI.dim).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 2)
            HStack(alignment: .bottom, spacing: 5) {
                TrainerSprite(id: game.trainerSpriteID, size: 50)
                VStack(alignment: .leading, spacing: 0) {
                    Text(you.map { "#\($0.position)" } ?? " ").font(.poke(26).monospacedDigit())
                        .foregroundStyle(zone.map(Self.tint) ?? PokeUI.text).pokeTextShadow()
                    Text("\(race.points) points").font(.poke(9).monospacedDigit()).foregroundStyle(PokeUI.text)
                }
            }
            Text(need).font(.poke(9)).foregroundStyle(zone.map(Self.tint) ?? PokeUI.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            Spacer(minLength: 2)
            Text("League wins: 5 points, 15 for a tough battle, 25 for a promotion. Any other battle you win: 3, up to 15 a day.")
                .font(.poke(8)).foregroundStyle(PokeUI.dim).fixedSize(horizontal: false, vertical: true)
            if let onBack {
                Button("Back to Worlds", action: onBack).buttonStyle(.game(PokeGameColors.run, compact: true))
                    .padding(.top, 3)
            } else if let stats = nav.stats {
                Button("Last Worlds: stats and MVP", action: stats).buttonStyle(.game(PokeGameColors.bag, compact: true))
                    .padding(.top, 3)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    static func tint(_ zone: WorldsCircuit.Zone) -> Color {
        switch zone {
        case .direct: PokeUI.green
        case .qualifier: PokeUI.gold
        case .out: PokeUI.text
        }
    }

    private var need: String {
        guard let you, standings.count > WorldsCircuit.direct + WorldsCircuit.qualifierSize else { return " " }
        let edge = WorldsCircuit.direct + WorldsCircuit.qualifierSize
        switch WorldsCircuit.zone(you.position) {
        case .direct:
            return "Top \(WorldsCircuit.direct): you go straight to the World Championship if you stay there."
        case .qualifier:
            let eighth = standings[WorldsCircuit.direct - 1]
            return "World Qualifier zone. \(max(1, eighth.points - you.points + 1)) more points to pass \(eighth.entrant.name)."
        case .out:
            let last = standings[edge - 1]
            return "Only the top \(edge) go on. \(max(1, last.points - you.points + 1)) more points to pass \(last.entrant.name)."
        }
    }

    private var table: some View {
        let edge = WorldsCircuit.direct + WorldsCircuit.qualifierSize
        let top = Array(standings.prefix(edge))
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("STRAIGHT TO WORLDS").foregroundStyle(PokeUI.green).frame(maxWidth: .infinity, alignment: .leading)
                Text("WORLD QUALIFIER").foregroundStyle(PokeUI.gold).frame(maxWidth: .infinity, alignment: .leading)
                Text(" ").frame(maxWidth: .infinity)
            }
            .font(.poke(8)).pokeTextShadow().padding(.leading, 3).frame(height: 14)
            HStack(alignment: .top, spacing: 6) {
                ForEach(0..<3, id: \.self) { column in
                    VStack(spacing: 0) {
                        ForEach(top.dropFirst(column * 8).prefix(8)) { row($0) }
                    }
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        if column == 0 {
                            Rectangle().fill(PokeUI.green.opacity(0.6)).frame(width: 1).offset(x: 3.5)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            if let you, you.position > edge { row(you).padding(.horizontal, 2) }
        }
        .padding(5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private func row(_ s: WorldsCircuit.Standing) -> some View {
        HStack(spacing: 3) {
            Text("\(s.position)").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim).frame(width: 14, alignment: .trailing)
            TrainerSprite(id: s.entrant.sprite, size: 16)
            Text(s.entrant.isYou ? "You" : s.entrant.name).font(.poke(9))
                .foregroundStyle(s.entrant.isYou ? PokeUI.gold : (s.entrant.isRival ? RivalColors.tag : PokeUI.text))
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 1)
            Text("\(s.points)").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.text).fixedSize()
        }
        .frame(height: 16)
        .padding(.trailing, 2)
        .background(s.entrant.isYou ? PokeUI.cell.opacity(0.8) : Color.clear)
        .worldsProfileLink(s.entrant.id, nav: nav)
    }
}

// MARK: - The qualifier

struct WorldsQualifierBoard: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.worldsNav) private var nav
    let region: GymRegion
    let race: WorldsRace
    let qualifier: WorldsQualifier
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            panel.frame(width: 190)
            table
        }
        .frame(maxHeight: .infinity)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("World Qualifier").font(.poke(11.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
            Text(subtitle).font(.poke(8.5)).foregroundStyle(PokeUI.gold).lineLimit(1).minimumScaleFactor(0.7)
            Text("Three wins and you're in. Three losses and you're out.")
                .font(.poke(8.5)).foregroundStyle(PokeUI.dim).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 3)
            content
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private var subtitle: String {
        if qualifier.isDone { return "Over: the World Championship starts \(WorldsRules.day(WorldsRules.opens(race.id, .sixteen)))" }
        return "Round \((qualifier.current ?? 0) + 1) of \(WorldsCircuit.rounds) · \(WorldsShow.venue(race.id).city)"
    }

    @ViewBuilder
    private var content: some View {
        let you = WorldsEntrant.you
        if qualifier.youGoDirect {
            note(sprite: game.trainerSpriteID, big: "Top \(WorldsCircuit.direct)", tint: PokeUI.green,
                 "You finished the race in the top \(WorldsCircuit.direct): you go straight to the World Championship.")
        } else if !qualifier.youPlay {
            note(sprite: game.trainerSpriteID, big: "Watching", tint: PokeUI.text,
                 "You didn't make the race's top \(WorldsCircuit.direct + WorldsCircuit.qualifierSize) this time. The next race starts \(WorldsRules.day(WorldsRules.raceStart(after: race.id))).")
        } else if qualifier.isQualified(you) {
            note(sprite: game.trainerSpriteID, big: record(you), tint: PokeUI.green,
                 "You qualified! See you at the World Championship in \(WorldsShow.venue(race.id).name).")
        } else if qualifier.isOut(you) {
            note(sprite: game.trainerSpriteID, big: record(you), tint: PokeUI.red,
                 "Three losses: your qualifier is over. The next race starts \(WorldsRules.day(WorldsRules.raceStart(after: race.id))).")
        } else if let mine = qualifier.yourBattle, let foe = qualifier.entrant(mine.battle.other(you)) {
            versus(mine.round, foe)
        } else {
            note(sprite: game.trainerSpriteID, big: record(you), tint: PokeUI.text, "Waiting for the next round.")
        }
    }

    private func record(_ id: String) -> String {
        let r = qualifier.record(id)
        return "\(r.wins)–\(r.losses)"
    }

    private func note(sprite: String, big: String, tint: Color, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .bottom, spacing: 5) {
                TrainerSprite(id: sprite, size: 46)
                Text(big).font(.poke(22).monospacedDigit()).foregroundStyle(tint).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            Text(text).font(.poke(9)).foregroundStyle(PokeUI.text).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func versus(_ round: Int, _ foe: WorldsEntrant) -> some View {
        let open = now >= WorldsCircuit.qualifierOpens(race.id, round: round)
        let last = WorldsCircuit.qualifierCloses(race.id, round: round).addingTimeInterval(-1)
        let block = game.leagueBattleBlockReason(region)
        let team = game.qualifierFoe(foe)
        return VStack(spacing: 2) {
            HStack(alignment: .bottom, spacing: 4) {
                TrainerSprite(id: game.trainerSpriteID, size: 40, flipped: true)
                VStack(spacing: 0) {
                    Text(record(WorldsEntrant.you)).font(.poke(9).monospacedDigit()).foregroundStyle(PokeUI.gold)
                    Text("VS").font(.poke(12)).foregroundStyle(PokeUI.red).pokeTextShadow()
                }
                .padding(.bottom, 10)
                TrainerSprite(id: foe.sprite, size: 40)
            }
            HStack(spacing: 3) {
                Text(foe.name).font(.poke(10)).foregroundStyle(PokeUI.text).lineLimit(1).minimumScaleFactor(0.7)
                if let team {
                    Text("Lv\(team.level)").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.dim)
                }
            }
            if open {
                Button("Battle") { Task { await game.startQualifierBattle() } }
                    .buttonStyle(.game(PokeGameColors.fight, compact: true))
                    .disabled(block != nil || game.isBusy)
                    .help(block ?? "No gym bonus here: it's neutral ground")
                Text("Open until \(WorldsRules.day(last)). Then your team fights on its own.")
                    .font(.poke(8)).foregroundStyle(PokeUI.dim).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("You battle \(WorldsRules.wait(until: WorldsCircuit.qualifierOpens(race.id, round: round), now: now)).")
                    .font(.poke(9)).foregroundStyle(PokeUI.gold)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Text("SIXTEEN PLAYERS, EIGHT PLACES").foregroundStyle(PokeUI.gold)
                Spacer()
                Text("Straight in: \(qualifier.direct.prefix(3).map(\.name).joined(separator: ", "))…")
                    .foregroundStyle(PokeUI.dim).lineLimit(1).minimumScaleFactor(0.7)
                    .help("The race's best \(WorldsCircuit.direct): \(qualifier.direct.map(\.name).joined(separator: ", "))")
            }
            .font(.poke(8)).pokeTextShadow().padding(.horizontal, 3).frame(height: 14)
            HStack(alignment: .top, spacing: 8) {
                ForEach(0..<2, id: \.self) { column in
                    VStack(spacing: 0) {
                        ForEach(qualifier.entrants.dropFirst(column * 8).prefix(8)) { row($0) }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private func row(_ e: WorldsEntrant) -> some View {
        let qualified = qualifier.isQualified(e.id), out = qualifier.isOut(e.id)
        return HStack(spacing: 3) {
            Text("\(qualifier.seed(e.id))").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim)
                .frame(width: 13, alignment: .trailing)
            TrainerSprite(id: e.sprite, size: 16)
            Text(e.isYou ? "You" : e.name).font(.poke(9))
                .foregroundStyle(e.isYou ? PokeUI.gold : (out ? PokeUI.dim : PokeUI.text))
                .lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 1)
            HStack(spacing: 1.5) {
                ForEach(results(e.id).indices, id: \.self) { i in
                    let result = results(e.id)[i]
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(result == true ? PokeUI.green : (result == false ? PokeUI.red : PokeUI.cell))
                        .frame(width: 6, height: 8)
                }
            }
            Text(qualified ? "IN" : (out ? "OUT" : "")).font(.poke(7.5))
                .foregroundStyle(qualified ? PokeUI.green : PokeUI.dim).frame(width: 20, alignment: .trailing)
        }
        .frame(height: 17)
        .padding(.trailing, 2)
        .background(e.isYou ? PokeUI.cell.opacity(0.8) : Color.clear)
        .opacity(out && !e.isYou ? 0.65 : 1)
        .worldsProfileLink(e.id, nav: nav)
    }

    /// Their battles in order: won, lost, or not yet.
    private func results(_ id: String) -> [Bool?] {
        var list: [Bool?] = qualifier.rounds.joined().filter { $0.has(id) && $0.decided }.map { $0.winner == id }
        let done = qualifier.isQualified(id) || qualifier.isOut(id)
        if !done { list += Array(repeating: nil, count: max(0, WorldsCircuit.winsToQualify * 2 - 1 - list.count)) }
        return list
    }
}
