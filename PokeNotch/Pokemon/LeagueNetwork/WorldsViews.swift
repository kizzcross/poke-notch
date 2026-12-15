//
//  WorldsViews.swift
//  PokeNotch
//
//  The Worlds page (League): until it starts, who would be in it and where you are;
//  while it's on, the bracket with your battle in the middle.
//

import SwiftUI

struct WorldsScreen: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion
    /// Fixed for pictures of the screen.
    var fixedNow: Date?
    /// A trainer's profile, or the last championship's stats, over the page.
    @State private var profile: String?
    @State private var stats = false
    /// The race over this month's championship (a first race opened early).
    @State private var race = false
    @Environment(\.worldsPicture) private var picture

    var body: some View {
        let now = fixedNow ?? picture?.now ?? Date()
        let shownProfile = profile ?? picture?.profile
        let showsStats = stats || picture?.stats == true
        let raceBehind = worldsOn(now) && game.worldsRace?.id == game.liveRaceID(now)
        let nav = WorldsNavigation(profile: { id in withAnimation(.easeOut(duration: 0.15)) { profile = id } },
                                   stats: game.worlds?.champion == nil ? nil : { withAnimation(.easeOut(duration: 0.15)) { stats = true } },
                                   race: raceBehind ? { withAnimation(.easeOut(duration: 0.15)) { race = true } } : nil)
        Group {
            if let profile = shownProfile {
                WorldsProfileView(id: profile, now: now, onBack: { withAnimation(.easeOut(duration: 0.15)) { self.profile = nil } },
                                  profile: picture == nil ? nil : game.worldsProfile(profile, now: now))
                    .id(profile)
            } else if showsStats, let edition = game.worlds, edition.champion != nil {
                WorldsStatsBoard(edition: edition) { withAnimation(.easeOut(duration: 0.15)) { stats = false } }
            } else {
                page(now)
            }
        }
        .environment(\.worldsNav, nav)
    }

    /// This month's championship is on (or just over), until the next race's usual day.
    private func worldsOn(_ now: Date) -> Bool {
        guard let edition = game.worlds, edition.id == WorldsRules.editionID(now) else { return false }
        return now < WorldsRules.raceStart(after: edition.id)
    }

    @ViewBuilder
    private func page(_ now: Date) -> some View {
        let raceID = game.liveRaceID(now)
        let behind = worldsOn(now)
        if let race = game.worldsRace, race.id == raceID, !behind || self.race {
            WorldsRaceBoard(region: region, race: race, now: now,
                            standings: picture == nil ? [] : game.raceStandings(now: now),
                            onBack: behind ? { withAnimation(.easeOut(duration: 0.15)) { self.race = false } } : nil)
        } else if let race = game.worldsRace, race.id == WorldsRules.editionID(now), let qualifier = race.qualifier,
                  game.worlds?.id != race.id {
            WorldsQualifierBoard(region: region, race: race, qualifier: qualifier, now: now)
        } else if let edition = game.worlds, !edition.isOver || edition.id == WorldsRules.editionID(now) {
            WorldsBracket(region: region, edition: edition, now: now)
        } else {
            WorldsWaiting(region: region, now: now)
        }
    }
}

// MARK: - Before it starts

private struct WorldsWaiting: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.worldsNav) private var nav
    let region: GymRegion
    let now: Date
    @State private var rows: [WorldRanking.Row] = []

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            panel.frame(width: 190)
            field
        }
        .frame(maxHeight: .infinity)
        .task(id: game.regionLeague(region).lp) {
            let network = game.network, name = game.trainerName, sprite = game.trainerSpriteID, region = region
            rows = await Task.detached(priority: .userInitiated) {
                WorldRanking.rows(network, career: region, playerName: name, playerSprite: sprite)
            }.value
        }
    }

    private var panel: some View {
        let start = WorldsRules.nextStart(after: now)
        let you = rows.first(where: \.isPlayer)
        let inside = WorldsRules.qualifies(you?.position)
        return VStack(alignment: .leading, spacing: 0) {
            Text("World Championship").font(.poke(11.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
            Text("Starts \(WorldsRules.wait(until: start, now: now)), on \(WorldsRules.day(start))")
                .font(.poke(8.5)).foregroundStyle(PokeUI.dim).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.top, 1)
            Text("Hosted by \(WorldsShow.venue(WorldsRules.editionID(start)).name)")
                .font(.poke(8.5)).foregroundStyle(PokeUI.gold).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 2)
            HStack(alignment: .bottom, spacing: 5) {
                TrainerSprite(id: game.trainerSpriteID, size: 52)
                VStack(alignment: .leading, spacing: 0) {
                    Text(you.map { "#\($0.position)" } ?? " ").font(.poke(26).monospacedDigit())
                        .foregroundStyle(inside ? PokeUI.green : PokeUI.text).pokeTextShadow()
                    Text("in the world ranking").font(.poke(8.5)).foregroundStyle(PokeUI.dim)
                }
            }
            Text(need(you, inside: inside)).font(.poke(9)).foregroundStyle(inside ? PokeUI.green : PokeUI.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            Spacer(minLength: 2)
            if let last = game.network.worlds.champions.first {
                HStack(spacing: 5) {
                    TrainerSprite(id: last.sprite, size: 24)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Last champion").font(.poke(8)).foregroundStyle(PokeUI.dim)
                        Text("\(last.name), \(WorldsRules.name(last.id))").font(.poke(9)).foregroundStyle(PokeUI.gold)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private func need(_ you: WorldRanking.Row?, inside: Bool) -> String {
        guard you != nil, rows.count >= WorldsRules.size else { return " " }
        if inside { return "You're in if you're still in the top \(WorldsRules.size) that day." }
        return "Only the top \(WorldsRules.size) play. Pass \(rows[WorldsRules.size - 1].name) to get in."
    }

    private var field: some View {
        let entrants = WorldsRules.field(rows, rivals: game.network.rivals)
        return VStack(alignment: .leading, spacing: 0) {
            Text("IF IT STARTED TODAY").font(.poke(8.5)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                .padding(.leading, 3).frame(height: 14)
            HStack(alignment: .top, spacing: 8) {
                ForEach(0..<2, id: \.self) { column in
                    VStack(spacing: 0) {
                        ForEach(Array(entrants.enumerated().dropFirst(column * 8).prefix(8)), id: \.element.id) { i, e in
                            row(i + 1, e)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private func row(_ seed: Int, _ e: WorldsEntrant) -> some View {
        HStack(spacing: 4) {
            Text("\(seed)").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.dim).frame(width: 14, alignment: .trailing)
            TrainerSprite(id: e.sprite, size: 17)
            Text(e.name).font(.poke(9.5)).foregroundStyle(e.isYou ? PokeUI.gold : PokeUI.text)
                .lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 2)
            Text(e.isRival ? "Wild card" : (GymRegion(rawValue: e.region)?.name ?? ""))
                .font(.poke(8)).foregroundStyle(e.isRival ? RivalColors.tag : (e.rank == .champion ? PokeUI.gold : PokeUI.dim))
                .fixedSize()
        }
        .frame(height: 17)
        .padding(.trailing, 3)
        .background(e.isYou ? PokeUI.cell.opacity(0.7) : Color.clear)
        .worldsProfileLink(e.id, nav: nav)
    }
}

// MARK: - The bracket

private struct WorldsBracket: View {
    @EnvironmentObject var game: GameStore
    let region: GymRegion
    let edition: WorldsEdition
    let now: Date

    var body: some View {
        HStack(spacing: 6) {
            BracketSide(edition: edition, right: false) { game.pickWorlds($0, winner: $1) }
            WorldsCenter(region: region, edition: edition, now: now)
            BracketSide(edition: edition, right: true) { game.pickWorlds($0, winner: $1) }
        }
        .frame(maxHeight: .infinity)
    }
}

/// Half of the bracket: eight names, then who went through, toward the middle.
private struct BracketSide: View {
    @Environment(\.worldsNav) private var nav
    let edition: WorldsEdition
    let right: Bool
    /// You picked someone to win a battle.
    let onPick: (WorldsMatch, String) -> Void

    private static let row: CGFloat = 20
    private static let height: CGFloat = row * 8
    private static let names: CGFloat = 92
    private static let gap: CGFloat = 8
    private static let cell: CGFloat = 24

    var body: some View {
        let sixteen = half(.sixteen), quarter = half(.quarter), semi = half(.semi)
        HStack(spacing: 0) {
            if right { column(semi, round: .semi); lines(from: 4); column(quarter, round: .quarter); lines(from: 8) }
            VStack(spacing: 0) {
                ForEach(Array(sixteen.enumerated()), id: \.offset) { i, e in
                    if let e { name(e, below: !i.isMultiple(of: 2)) }
                }
            }
            .frame(width: Self.names, height: Self.height)
            if !right { lines(from: 8); column(quarter, round: .quarter); lines(from: 4); column(semi, round: .semi) }
        }
        .frame(height: Self.height)
    }

    /// The players of a round on this side.
    private func half(_ round: WorldsRound) -> [WorldsEntrant?] {
        let all = edition.players(round)
        return Array(right ? all.suffix(all.count / 2) : all.prefix(all.count / 2))
    }

    /// They lost a battle that's already decided.
    private func isOut(_ e: WorldsEntrant) -> Bool {
        WorldsRound.allCases.contains { round in
            edition.matches(round).contains { ($0.a.id == e.id || $0.b.id == e.id) && $0.winner != nil && $0.winner != e.id }
        }
    }

    private func name(_ e: WorldsEntrant, below: Bool) -> some View {
        let out = isOut(e)
        let picked = isPicked(e, .sixteen)
        return pickable(e, .sixteen) {
            HStack(spacing: 3) {
                Text("\(edition.seedNumber(e.id))").font(.poke(7.5).monospacedDigit()).foregroundStyle(PokeUI.dim)
                    .frame(width: 11, alignment: .trailing)
                TrainerSprite(id: e.sprite, size: 16)
                Text(e.name).font(.poke(9)).foregroundStyle(e.isYou ? PokeUI.gold : (e.isRival ? RivalColors.tag : PokeUI.text))
                    .lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: 0)
                mark(e, .sixteen)
            }
            .opacity(out ? 0.4 : 1)
            .padding(.horizontal, 3)
            .frame(width: Self.names, height: 18)
            .background(Rectangle().fill(e.isYou || picked ? PokeUI.cell : PokeUI.panel))
            .overlay(Rectangle().strokeBorder(e.isYou || picked ? PokeUI.gold.opacity(0.8) : PokeUI.keyline, lineWidth: 1))
        }
        .frame(height: Self.row, alignment: below ? .top : .bottom)
    }

    // MARK: Picks

    /// The battle of `round` this trainer is in.
    private func match(_ e: WorldsEntrant, _ round: WorldsRound) -> WorldsMatch? {
        edition.matches(round).first { $0.a.id == e.id || $0.b.id == e.id }
    }

    private func isPicked(_ e: WorldsEntrant, _ round: WorldsRound) -> Bool {
        match(e, round).flatMap(edition.pick) == e.id
    }

    /// Your pick on this trainer: gold while their battle is on, then right or wrong.
    @ViewBuilder private func mark(_ e: WorldsEntrant, _ round: WorldsRound) -> some View {
        if let m = match(e, round), edition.pick(m) == e.id {
            PickMark(result: m.winner.map { $0 == e.id })
        }
    }

    /// A trainer you can tap to pick them to win.
    @ViewBuilder
    private func pickable<V: View>(_ e: WorldsEntrant, _ round: WorldsRound, @ViewBuilder _ label: () -> V) -> some View {
        if let m = match(e, round), WorldsRules.canPick(m) {
            Button { onPick(m, e.id) } label: { label() }
                .buttonStyle(.plain)
                .help(isPicked(e, round) ? "Your pick: \(e.name), \(e.title)" : "Pick \(e.name) to win (\(e.title))")
                .contextMenu { Button("See \(e.isYou ? "your" : e.name + "'s") profile") { nav.profile(e.id) } }
        } else {
            label().worldsProfileLink(e.id, nav: nav)
                .contextMenu { Button("See \(e.isYou ? "your" : e.name + "'s") profile") { nav.profile(e.id) } }
        }
    }

    /// Who went through to a round, each level with the two it came from.
    private func column(_ players: [WorldsEntrant?], round: WorldsRound) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(players.enumerated()), id: \.offset) { _, e in
                cell(e, round: round).frame(height: Self.height / CGFloat(players.count))
            }
        }
        .frame(width: Self.cell, height: Self.height)
    }

    @ViewBuilder
    private func cell(_ e: WorldsEntrant?, round: WorldsRound) -> some View {
        if let e {
            let lit = e.isYou || isPicked(e, round)
            pickable(e, round) {
                ZStack {
                    Rectangle().fill(lit ? PokeUI.cell : PokeUI.panel)
                    TrainerSprite(id: e.sprite, size: 22).opacity(isOut(e) ? 0.4 : 1)
                }
                .frame(width: Self.cell, height: Self.cell)
                .overlay(Rectangle().strokeBorder(lit ? PokeUI.gold.opacity(0.8) : PokeUI.keyline, lineWidth: 1))
                .overlay(alignment: right ? .topLeading : .topTrailing) { mark(e, round).offset(x: right ? -3 : 3, y: -3) }
            }
        } else {
            Rectangle().fill(PokeUI.ink.opacity(0.5))
                .frame(width: Self.cell, height: Self.cell)
                .overlay(Rectangle().strokeBorder(PokeUI.keyline, lineWidth: 1))
                .help("To be decided")
        }
    }

    /// From `count` trainers to half as many.
    private func lines(from count: Int) -> some View {
        Canvas { context, size in
            let step = Self.height / CGFloat(count)
            for i in 0..<(count / 2) {
                var p = Path()
                let top = (CGFloat(i * 2) + 0.5) * step, bottom = (CGFloat(i * 2) + 1.5) * step
                let near: CGFloat = right ? size.width : 0, far: CGFloat = right ? 0 : size.width, mid = size.width / 2
                p.move(to: CGPoint(x: near, y: top)); p.addLine(to: CGPoint(x: mid, y: top))
                p.addLine(to: CGPoint(x: mid, y: bottom)); p.addLine(to: CGPoint(x: near, y: bottom))
                p.move(to: CGPoint(x: mid, y: (top + bottom) / 2)); p.addLine(to: CGPoint(x: far, y: (top + bottom) / 2))
                context.stroke(p, with: .color(PokeUI.dim.opacity(0.6)), lineWidth: 1)
            }
        }
        .frame(width: Self.gap, height: Self.height)
        .accessibilityHidden(true)
    }
}

// MARK: - The middle

private struct WorldsCenter: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.worldsNav) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let region: GymRegion
    let edition: WorldsEdition
    let now: Date

    var body: some View {
        VStack(spacing: 2) {
            banner
            Spacer(minLength: 0)
            content
            Spacer(minLength: 0)
            picks
        }
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pokeWindow()
    }

    /// The host city at night, flashes going off.
    private var banner: some View {
        let venue = WorldsShow.venue(edition.id)
        return ZStack {
            DSBackdrop(art: venue.art, focus: venue.focus)
                .colorMultiply(Color(hex: 0x6E7ACC))
                .brightness(-0.12)
            StadiumFlashes(final: edition.round == .final || edition.isOver, reduced: reduceMotion)
            VStack(spacing: 0) {
                Text("World Championship").font(.poke(11)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text(subtitle).font(.poke(8.5)).foregroundStyle(.white).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .frame(height: 36)
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6))
        .help("This month's World Championship is played in \(venue.name)")
    }

    /// How your picks are going, and the way to the next race when it's already on.
    @ViewBuilder private var picks: some View {
        let record = edition.pickRecord
        HStack(spacing: 6) {
            if record.right + record.wrong + record.open > 0 {
                HStack(spacing: 6) {
                    Text(nav.race == nil ? "YOUR PICKS" : "PICKS").font(.poke(7.5)).tracking(0.4).foregroundStyle(PokeUI.gold)
                    HStack(spacing: 2) { PickMark(result: true); Text("\(record.right)") }
                    HStack(spacing: 2) { PickMark(result: false); Text("\(record.wrong)") }
                    if record.open > 0 { HStack(spacing: 2) { PickMark(result: nil); Text("\(record.open)") } }
                }
                .font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.text)
                .help("Every right pick pays money and candy. Call them all for the crystal trophy.")
            }
            if let race = nav.race {
                Button(action: race) {
                    HStack(spacing: 3) {
                        Image(systemName: "flag.checkered").font(.system(size: 8, weight: .bold))
                        Text("Race")
                    }
                    .font(.poke(8.5)).foregroundStyle(PokeUI.gold)
                    .padding(.horizontal, 5).padding(.vertical, 1.5)
                    .background(Capsule().fill(PokeUI.ink.opacity(0.7)))
                    .overlay(Capsule().strokeBorder(PokeUI.gold.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("The race to the next World Championship is already on")
            }
        }
    }

    private var subtitle: String {
        let place = WorldsShow.venue(edition.id).city
        return edition.round.map { "\(place) · \($0.name)" } ?? "\(place) · \(WorldsRules.name(edition.id))"
    }

    @ViewBuilder
    private var content: some View {
        if let champion = edition.champion {
            champ(champion)
        } else if let match = edition.yourMatch, let foe = match.foe {
            versus(match, foe)
        } else if !game.watchableWorlds(now: now).isEmpty {
            WorldsLive(edition: edition, now: now)
        } else {
            status
        }
    }

    private func champ(_ e: WorldsEntrant) -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .bottom, spacing: 6) {
                TrainerSprite(id: e.sprite, size: 62)
                PixelArtView(art: GymArt.trophy, tint: 0xF5CB5C, scale: 1.5)
            }
            Text(e.isYou ? "You're the World Champion!" : "\(e.name) is the World Champion")
                .font(.poke(10)).foregroundStyle(PokeUI.gold).pokeTextShadow().lineLimit(1).minimumScaleFactor(0.7)
            Text(e.isYou ? "The trophy is in your gym." : yourEnd).font(.poke(8.5)).foregroundStyle(PokeUI.dim)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            if let stats = nav.stats {
                Button("Stats and MVP", action: stats).buttonStyle(.game(PokeGameColors.bag, compact: true))
                    .help("The championship's best Pokémon, the most knockouts and the biggest upset")
            }
        }
    }

    private func versus(_ match: WorldsMatch, _ foe: WorldsEntrant) -> some View {
        let open = now >= WorldsRules.opens(edition.id, match.round)
        let last = WorldsRules.closes(edition.id, match.round).addingTimeInterval(-1)
        let block = game.leagueBattleBlockReason(region)
        let team = game.worldsFoe(match)
        return VStack(spacing: 3) {
            HStack(alignment: .bottom, spacing: 4) {
                TrainerSprite(id: game.trainerSpriteID, size: 46, flipped: true)
                Text("VS").font(.poke(12)).foregroundStyle(PokeUI.red).pokeTextShadow().padding(.bottom, 14)
                TrainerSprite(id: foe.sprite, size: 46)
            }
            Text(foe.name).font(.poke(10.5)).foregroundStyle(PokeUI.text).pokeTextShadow().lineLimit(1)
            HStack(spacing: 3) {
                Text(foe.title).font(.poke(8.5)).foregroundStyle(foe.isRival ? RivalColors.tag : PokeUI.dim).lineLimit(1)
                if let team {
                    ForEach(0..<team.team.count, id: \.self) { _ in PokeballView(size: 8) }
                    Text("Lv\(team.level)").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.text)
                }
            }
            if open {
                Button("Battle") { Task { await game.startWorldsBattle() } }
                    .buttonStyle(.game(PokeGameColors.fight, compact: true))
                    .disabled(block != nil || game.isBusy)
                    .help(block ?? "No gym bonus here: it's neutral ground")
                    .padding(.top, 2)
                Text("Open until \(WorldsRules.day(last)). Then your team fights on its own.")
                    .font(.poke(8)).foregroundStyle(PokeUI.dim).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("You battle \(WorldsRules.wait(until: WorldsRules.opens(edition.id, match.round), now: now)).")
                    .font(.poke(9)).foregroundStyle(PokeUI.gold).padding(.top, 2)
            }
        }
    }

    /// Waiting for a result, out, or never in.
    private var status: some View {
        VStack(spacing: 4) {
            if edition.youAreIn {
                TrainerSprite(id: game.trainerSpriteID, size: 56)
                Text("You're still in!").font(.poke(10.5)).foregroundStyle(PokeUI.green).pokeTextShadow()
            } else {
                PixelArtView(art: GymArt.trophy, tint: 0xF5CB5C, scale: 1.5)
            }
            Text(edition.youAreIn ? "Waiting for the others to finish." : yourEnd)
                .font(.poke(9)).foregroundStyle(PokeUI.text)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if let round = edition.round {
                let opens = WorldsRules.opens(edition.id, round)
                Text(now < opens ? "\(round.name) \(WorldsRules.wait(until: opens, now: now))"
                     : "Results come in \(WorldsRules.wait(until: WorldsRules.results(edition.id, round), now: now))")
                    .font(.poke(8.5)).foregroundStyle(PokeUI.dim)
            }
        }
    }

    /// How it went for you.
    private var yourEnd: String {
        if let loss = edition.yourLoss, let foe = loss.foe { return "\(foe.name) beat you in the \(loss.round.match)." }
        if game.worldsRace?.id == edition.id { return "You didn't make it this time. The next race starts from zero!" }
        if let race = game.worldsRace, race.id == WorldsCircuit.next(edition.id), race.opened != nil {
            return "The race to the next one is already on. Every League win counts!"
        }
        return "Only the top \(WorldsRules.size) of the world ranking play. Climb for the next one!"
    }
}

// MARK: - Watching

/// The others' battles of the round that's on: pick one and watch it. Whoever
/// wins in front of you goes through.
private struct WorldsLive: View {
    @EnvironmentObject var game: GameStore
    let edition: WorldsEdition
    let now: Date
    @State private var index: Int?

    var body: some View {
        let matches = game.watchableWorlds(now: now)
        let featured = game.featuredWorlds(now: now).flatMap { f in matches.firstIndex(of: f) } ?? 0
        let i = min(index ?? featured, matches.count - 1)
        let match = matches[i]
        let block = game.watchBlockReason(match, now: now)
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Rectangle().fill(PokeGameColors.fight).frame(width: 4, height: 4)
                Text(matches.count == 1 ? "LIVE NOW" : "LIVE NOW · \(i + 1) OF \(matches.count)")
                    .font(.poke(8)).tracking(0.5).foregroundStyle(PokeGameColors.fight)
            }
            HStack(alignment: .bottom, spacing: 2) {
                side(match.a, match: match, flipped: false)
                Text("VS").font(.poke(11)).foregroundStyle(PokeUI.red).pokeTextShadow().padding(.bottom, 20)
                side(match.b, match: match, flipped: true)
            }
            HStack(spacing: 4) {
                if matches.count > 1 {
                    Button("<") { index = (i + matches.count - 1) % matches.count }
                        .buttonStyle(.gameSecondary(compact: true))
                        .help("The battle before")
                }
                Button("Watch") { Task { await game.watchWorldsMatch(match) } }
                    .buttonStyle(.game(PokeGameColors.fight, compact: true))
                    .disabled(block != nil)
                    .help(block ?? "Watch \(match.a.name) and \(match.b.name) battle. The winner goes through.")
                if matches.count > 1 {
                    Button(">") { index = (i + 1) % matches.count }
                        .buttonStyle(.gameSecondary(compact: true))
                        .help("The next battle")
                }
            }
            if game.worlds?.pick(match) == nil {
                Text("Tap who you think will win. Every right pick pays!")
                    .font(.poke(8)).foregroundStyle(PokeUI.gold).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            } else if let round = edition.round {
                Text("The ones nobody watches are decided on \(WorldsRules.day(WorldsRules.results(edition.id, round))).")
                    .font(.poke(8)).foregroundStyle(PokeUI.dim).multilineTextAlignment(.center)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }
        }
    }

    /// One of the two: tap them to pick them.
    private func side(_ e: WorldsEntrant, match: WorldsMatch, flipped: Bool) -> some View {
        let picked = game.worlds?.pick(match) == e.id
        return Button { game.pickWorlds(match, winner: e.id) } label: {
            VStack(spacing: 0) {
                Text("YOUR PICK").font(.poke(6.5)).tracking(0.4).foregroundStyle(Color(hex: 0x3A2A06))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(SlantedShape(slant: 0.4).fill(PokeUI.gold))
                    .opacity(picked ? 1 : 0)
                TrainerSprite(id: e.sprite, size: 40, flipped: flipped)
                Text(e.name).font(.poke(9)).foregroundStyle(picked ? PokeUI.gold : (e.isRival ? RivalColors.tag : PokeUI.text))
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text("#\(edition.seedNumber(e.id))").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim)
            }
            .frame(width: 66)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(picked ? PokeUI.cell : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(picked ? PokeUI.gold.opacity(0.8) : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(picked ? "Your pick: \(e.name), \(e.title)" : "Pick \(e.name) to win (\(e.title))")
    }
}

/// Your pick: gold while the battle is on, then a green check or a red cross.
struct PickMark: View {
    /// nil: not decided yet.
    let result: Bool?

    var body: some View {
        ZStack {
            Circle().fill(result.map { $0 ? PokeUI.green : PokeUI.red } ?? PokeUI.gold)
            if let result {
                Image(systemName: result ? "checkmark" : "xmark").font(.system(size: 5, weight: .black)).foregroundStyle(.white)
            } else {
                Circle().fill(Color(hex: 0x3A2A06)).frame(width: 3, height: 3)
            }
        }
        .frame(width: 9, height: 9)
        .overlay(Circle().strokeBorder(PokeUI.ink.opacity(0.8), lineWidth: 1))
        .accessibilityLabel(result.map { $0 ? "Right pick" : "Wrong pick" } ?? "Your pick")
    }
}
