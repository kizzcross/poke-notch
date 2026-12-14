//
//  LeagueChallengersViews.swift
//  PokeNotch
//
//  League ▸ Challengers: your room with whoever is waiting for you in it (or the
//  shadow of the next one), what happened around the region next to it, and the
//  text box with what they say and the commands.
//

import SwiftUI

// MARK: - The log (pure)

/// One line of the region's log: a fight in your gym, or a piece of news.
nonisolated enum LeagueLogEntry: Sendable, Equatable {
    case fight(LeagueResult)
    /// With the trainer it talks about, when we know who that is.
    case news(LeagueNewsItem, sprite: String?)

    var date: Date {
        switch self {
        case let .fight(r): r.date
        case let .news(n, _): n.date
        }
    }
}

nonisolated enum LeagueLog {
    /// Newest first. Every fight is also in the news, in one long sentence: only the
    /// fight itself is kept. `faces` are the people news may name (name → sprite).
    static func entries(recent: [LeagueResult], news: [LeagueNewsItem], faces: [(name: String, sprite: String)]) -> [LeagueLogEntry] {
        let others = news.filter { n in
            !recent.contains { $0.date == n.date && n.text.hasPrefix($0.summary) }
        }
        let all = recent.map(LeagueLogEntry.fight)
            + others.map { n in .news(n, sprite: faces.first { mentions(n.text, $0.name) }?.sprite) }
        // Stable: what happened at the same moment keeps its order.
        return all.enumerated().sorted { a, b in
            a.element.date != b.element.date ? a.element.date > b.element.date : a.offset < b.offset
        }.map(\.element)
    }

    /// Whole names only ("Ren" isn't in "Trent").
    static func mentions(_ text: String, _ name: String) -> Bool {
        guard !name.isEmpty, let r = text.range(of: name) else { return false }
        let before = r.lowerBound == text.startIndex ? nil : text[text.index(before: r.lowerBound)]
        let after = r.upperBound == text.endIndex ? nil : text[r.upperBound]
        return !(before?.isLetter ?? false) && !(after?.isLetter ?? false)
    }

    /// A row is short: long news keep their first sentence (the rest is in the tooltip).
    static func headline(_ text: String) -> String {
        guard text.count > 60, let end = text.range(of: ". ") else { return text }
        return String(text[..<end.lowerBound]) + "."
    }

    /// "now", "25m", "2h", "3d".
    static func age(_ date: Date, now: Date) -> String {
        let minutes = Int(max(0, now.timeIntervalSince(date)) / 60)
        if minutes < 1 { return "now" }
        if minutes < 60 { return "\(minutes)m" }
        if minutes < 24 * 60 { return "\(minutes / 60)h" }
        return "\(minutes / (24 * 60))d"
    }

    /// How long until the next challenger: "in about 2 h", "in about 40 min".
    static func nextArrival(last: Date?, now: Date) -> String {
        let left = (last ?? now).addingTimeInterval(LeagueBalance.arrivalInterval).timeIntervalSince(now)
        let minutes = Int((left / 60).rounded(.up))
        if minutes <= 5 { return "any minute now" }
        if minutes < 60 { return "in about \((minutes + 4) / 5 * 5) min" }
        return "in about \(Int((Double(minutes) / 60).rounded())) h"
    }
}

// MARK: - The screen

struct ChallengesScreen: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion
    @State private var showsFriends = false
    /// Who you're looking at when more than one is waiting (the first until you pick).
    @State private var selected: UUID?

    var body: some View {
        if showsFriends { FriendsScreen(region: region) { showsFriends = false } } else { room }
    }

    private var room: some View {
        let r = game.regionLeague(region)
        let pending = r.pending.sorted { order($0.kind) < order($1.kind) }
        let current = pending.first { $0.id == selected } ?? pending.first
        return VStack(spacing: 5) {
            HStack(spacing: 6) {
                ChallengerStage(region: region, challenge: current)
                    .frame(width: 250)
                log(r, pending: pending, current: current)
            }
            .frame(height: 125)
            PokeCommandRow {
                if let current {
                    quote(game.challengeFoe(current, region: region))
                } else {
                    PokeTextBox(text: "No one is waiting for you right now.") {
                        Text("Your gym handles most challengers. The big fights wait here.")
                    }
                }
            } commands: {
                Button(game.friends.isEmpty ? "Friends" : "Friends · \(game.friends.count)") { showsFriends = true }
                    .buttonStyle(.game(PokeGameColors.run, compact: true))
                    .help("Battle your friends' teams with a code")
                if let current {
                    let block = game.leagueBattleBlockReason(region)
                    Button("Battle") { Task { await game.startLeagueNetworkBattle(region: region, challengeID: current.id) } }
                        .buttonStyle(.game(PokeGameColors.fight, compact: true))
                        .disabled(block != nil || game.isBusy)
                        .help(block ?? "Fight \(current.foe.name) with your party")
                }
            }
        }
    }

    /// What they say as they wait. Rivals talk more: two lines.
    private func quote(_ foe: LeagueFoe) -> some View {
        Text(foe.rivalID == nil ? foe.line : "“\(foe.line)”")
            .font(.poke(10)).foregroundStyle(PokeUI.text).pokeTextShadow()
            .lineLimit(2).minimumScaleFactor(0.8)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .pokeWindow(fill: Color(hex: 0x1A2438), radius: 8)
    }

    private func log(_ r: RegionLeagueState, pending: [LeagueChallenge], current: LeagueChallenge?) -> some View {
        let now = Date()
        return ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 2) {
                if pending.count > 1 {
                    ForEach(pending) { c in
                        WaitingRow(foe: game.challengeFoe(c, region: region), challenge: c, isSelected: c.id == current?.id) { selected = c.id }
                    }
                }
                Text("AROUND \(region.name.uppercased())").font(.poke(8.5)).tracking(0.4).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    .padding(.leading, 3).padding(.top, 1)
                let entries = LeagueLog.entries(recent: r.recent, news: r.news, faces: faces(r))
                ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in LogRow(entry: entry, now: now) }
                if entries.isEmpty {
                    Text("Quiet for now.").font(.poke(9)).foregroundStyle(PokeUI.dim).padding(.leading, 3)
                }
            }
            .padding(.vertical, 1)
        }
        .padding(5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pokeWindow()
    }

    /// Everyone the region's news can be about: challengers, your rivals, the League's
    /// members, and you.
    private func faces(_ r: RegionLeagueState) -> [(name: String, sprite: String)] {
        r.pending.map { ($0.foe.fullName, $0.foe.sprite) } + r.recent.map { ($0.foeName, $0.foeSprite) }
            + game.network.rivals.map { ($0.name, $0.look) }
            + LeagueHierarchy.seats(region: region, state: r).map { ($0.name, $0.sprite) }
            + (r.gym.map { [($0.name, game.trainerSpriteID)] } ?? [])
    }

    private func order(_ kind: LeagueChallengeKind) -> Int {
        switch kind {
        case .promotion: 0
        case .permanence: 1
        case .title: 2
        case .rival: 3
        default: 4
        }
    }
}

// MARK: - Your room

/// You and your partner on one side; on the other, the challenger (or a shadow).
private struct ChallengerStage: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion
    let challenge: LeagueChallenge?

    /// People come first here: you and the challenger are always this tall…
    private static let person: CGFloat = 56
    /// …and your partner is to scale with you, up to this (a Rayquaza would fill the gym).
    private static let tallest: CGFloat = 66

    var body: some View {
        let r = game.regionLeague(region)
        let partner = game.activePokemon()
        let look = partner.map { game.gymLook(of: $0, revealed: true) }
        let meters = look.flatMap { game.heightMeters(pokemonID: $0.pokemonID) } ?? 1
        let partnerHeight = min(Self.tallest, max(16, Self.person * meters / RealSize.trainerMeters))
        ZStack(alignment: .topLeading) {
            if let gym = r.gym {
                LeagueRoomBackdrop(rank: r.rank, room: gym.room(for: r.rank), color: TypeArt.color(gym.type))
            }
            VStack(spacing: 0) {
                LinearGradient(stops: [.init(color: PokeUI.ink.opacity(0.9), location: 0), .init(color: PokeUI.ink.opacity(0.7), location: 0.55),
                                       .init(color: PokeUI.ink.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 56)
                Spacer(minLength: 0)
            }
            HStack(alignment: .bottom, spacing: 0) {
                if let look {
                    HeightSprite(path: look.spritePath, height: partnerHeight, maxWidth: 84, flipped: true)
                }
                TrainerSprite(id: game.trainerSpriteID, flipped: true, figureHeight: Self.person)
                    .frame(width: 44, alignment: .bottom)
                    .padding(.leading, look == nil ? 0 : -4)
                Spacer(minLength: 0)
                rival(height: Self.person)
            }
            .padding(.leading, 10).padding(.trailing, 16).padding(.bottom, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            header.padding(.horizontal, 9).padding(.top, 7)
            footer.frame(maxHeight: .infinity, alignment: .bottom)
        }
        .clipped()
        .pokeWindow()
        .task(id: look?.pokemonID) { if let look { await game.ensureHeights([look.pokemonID]) } }
    }

    @ViewBuilder private func rival(height: CGFloat) -> some View {
        if let challenge {
            TrainerSprite(id: game.challengeFoe(challenge, region: region).sprite, figureHeight: height)
                .frame(width: 60, alignment: .bottom)
        } else {
            // Who's next? Nobody knows until they walk in.
            PokeUI.ink.opacity(0.75)
                .frame(width: 60, height: height)
                .mask(alignment: .bottom) { TrainerSprite(id: "acetrainer-gen4dp", figureHeight: height) }
                .overlay {
                    Text("?").font(.poke(22)).foregroundStyle(PokeUI.gold).pokeTextShadow().offset(y: -2)
                }
        }
    }

    @ViewBuilder private var header: some View {
        if let challenge {
            let foe = game.challengeFoe(challenge, region: region)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(foe.fullName).font(.poke(12)).foregroundStyle(PokeUI.text).pokeTextShadow()
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 2)
                    Text("Lv\(foe.level)").font(.poke(11).monospacedDigit()).foregroundStyle(PokeUI.text).pokeTextShadow().fixedSize()
                }
                HStack(spacing: 4) {
                    ChallengeTag(challenge: challenge)
                    HStack(spacing: 1) {
                        ForEach(0..<5, id: \.self) { i in
                            RatingStar().fill(i < foe.stars ? PokeUI.gold : PokeUI.keyline).frame(width: 8, height: 8)
                        }
                    }
                    Spacer(minLength: 2)
                    HStack(spacing: 2) { ForEach(0..<foe.team.count, id: \.self) { _ in PokeballView(size: 8) } }
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("NEXT CHALLENGER").font(.poke(8.5)).tracking(0.5).foregroundStyle(PokeUI.gold).pokeTextShadow()
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    Text(LeagueLog.nextArrival(last: game.network.lastArrivalAt, now: timeline.date))
                        .font(.poke(12)).foregroundStyle(PokeUI.text).pokeTextShadow()
                }
            }
        }
    }

    /// What's at stake, or your gym's run when nobody is here.
    private var footer: some View {
        let r = game.regionLeague(region)
        return HStack(spacing: 6) {
            if let challenge {
                stakes(challenge)
                Spacer(minLength: 2)
                if let expires = challenge.expiresAt {
                    TimelineView(.periodic(from: .now, by: 60)) { timeline in
                        Text("\(LeagueLog.age(timeline.date, now: expires)) left").foregroundStyle(PokeUI.text)
                            .help("They leave if you don't fight them by then. It costs you nothing.")
                    }
                }
            } else {
                Text("\(r.wins)W \(r.losses)L").foregroundStyle(PokeUI.text)
                if r.streak > 1 { Text("\(r.streak) in a row").foregroundStyle(PokeUI.green) }
                Spacer(minLength: 2)
                HStack(spacing: 2) {
                    ForEach(Array(r.recent.prefix(5).reversed().enumerated()), id: \.offset) { _, result in
                        WinLossPlate(won: result.won, size: 12)
                    }
                }
            }
        }
        .font(.poke(9).monospacedDigit()).pokeTextShadow().lineLimit(1)
        .padding(.horizontal, 9)
        .frame(height: 21)
        .background(PokeUI.ink.opacity(0.72))
    }

    @ViewBuilder private func stakes(_ challenge: LeagueChallenge) -> some View {
        switch challenge.kind {
        case .promotion:
            // The one defending the seat always brings a special move.
            Text("Win: move up").foregroundStyle(PokeUI.green)
            Text("They use " + DynamaxRules.signature(
                region: region, type: challenge.foe.npcID.flatMap { LeagueHierarchy.npc($0, in: region) }?.type,
                team: challenge.foe.team.map(\.species)).mechanic.short).foregroundStyle(PokeUI.dim)
        case .permanence:
            Text("Lose: step down").foregroundStyle(PokeUI.red)
        default:
            let build = game.regionLeague(region).build
            let loss = -GymBuilding.lp(LeagueBalance.lpDelta(kind: challenge.kind, won: false), build: build)
            Text("Win +\(LeagueBalance.hardWinLP) LP").foregroundStyle(PokeUI.green)
            Text(GymBuilding.money(game.gymPrize(region, kind: challenge.kind, won: true))).foregroundStyle(PokeUI.gold)
            Text("Lose −\(loss)").foregroundStyle(PokeUI.red)
        }
    }
}

// MARK: - Rows

/// "RIVAL 4–1": the kind of fight, with the score between you once you've fought.
private struct ChallengeTag: View {
    @EnvironmentObject var game: GameStore
    let challenge: LeagueChallenge

    var body: some View {
        Text(text).font(.poke(7.5).monospacedDigit()).foregroundStyle(.white).fixedSize()
            .padding(.horizontal, 4).padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 3).fill(color))
    }

    private var text: String {
        let label = challenge.kind.label.uppercased()
        guard let rival = game.rival(challenge.foe.rivalID), rival.meetings > 0 else { return label }
        return "\(label) \(rival.playerWins)–\(rival.rivalWins)"
    }

    private var color: Color {
        switch challenge.kind {
        case .promotion: PokeUI.gold.opacity(0.85)
        case .permanence, .title: PokeUI.red
        case .rival: RivalColors.fill
        default: PokeUI.blue.opacity(0.8)
        }
    }
}

/// One of several challengers waiting: click to look at them.
private struct WaitingRow: View {
    let foe: LeagueFoe
    let challenge: LeagueChallenge
    let isSelected: Bool
    let onPick: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: onPick) {
            HStack(spacing: 5) {
                PokeArrow(size: 7).opacity(isSelected || hovering ? 1 : 0).frame(width: 8)
                TrainerSprite(id: foe.sprite, size: 22)
                Text(foe.fullName).font(.poke(9.5)).foregroundStyle(PokeUI.text).pokeTextShadow().lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 2)
                ChallengeTag(challenge: challenge)
            }
            .padding(.horizontal, 4)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: 4).fill(isSelected ? PokeUI.cell : PokeUI.panelAlt))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("\(foe.fullName) is waiting for you")
    }
}

/// A fight (result, who, LP) or a piece of news, with the trainer's face.
private struct LogRow: View {
    let entry: LeagueLogEntry
    let now: Date

    var body: some View {
        HStack(spacing: 5) {
            switch entry {
            case let .fight(r):
                WinLossPlate(won: r.won, size: 16)
                TrainerSprite(id: r.foeSprite, size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(r.foeName).font(.poke(9)).foregroundStyle(PokeUI.text).lineLimit(1).minimumScaleFactor(0.75)
                    Text(how(r)).font(.poke(8)).foregroundStyle(PokeUI.dim).lineLimit(1)
                }
                Spacer(minLength: 2)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(r.lpDelta == 0 ? " " : "\(r.lpDelta > 0 ? "+" : "−")\(abs(r.lpDelta)) LP")
                        .font(.poke(8.5).monospacedDigit()).foregroundStyle(r.lpDelta < 0 ? PokeUI.red : PokeUI.green)
                    age(r.date)
                }
                .fixedSize()
            case let .news(n, sprite):
                LogPlate(text: "!", color: n.personal ? PokeUI.gold.opacity(0.8) : PokeUI.keyline, size: 16)
                Group {
                    if let sprite { TrainerSprite(id: sprite, size: 22) } else { PokeballView(size: 10) }
                }
                .frame(width: 22)
                Text(LeagueLog.headline(n.text)).font(.poke(8.5)).foregroundStyle(n.personal ? PokeUI.text : PokeUI.dim)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                age(n.date).fixedSize()
            }
        }
        .padding(.horizontal, 4).padding(.vertical, 2)
        .frame(minHeight: 28)
        .background(RoundedRectangle(cornerRadius: 4).fill(PokeUI.panelAlt))
        .help(full)
    }

    private func age(_ date: Date) -> some View {
        Text(LeagueLog.age(date, now: now)).font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim)
    }

    private func how(_ r: LeagueResult) -> String {
        if r.manual { return r.kind == .tough ? "You fought" : r.kind.label }
        return r.won ? "Your gym held" : "Took your badge"
    }

    private var full: String {
        switch entry {
        case let .fight(r): r.summary
        case let .news(n, _): n.text
        }
    }
}

private struct WinLossPlate: View {
    let won: Bool
    let size: CGFloat

    var body: some View {
        LogPlate(text: won ? "W" : "L", color: won ? PokeUI.green.opacity(0.75) : PokeUI.red.opacity(0.8), size: size)
    }
}

/// The small square that starts each line: W, L or "!" for news.
private struct LogPlate: View {
    let text: String
    let color: Color
    let size: CGFloat

    var body: some View {
        Text(text).font(.poke(size * 0.6)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: 3).fill(color))
    }
}
