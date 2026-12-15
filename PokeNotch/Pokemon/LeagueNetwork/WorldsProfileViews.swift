//
//  WorldsProfileViews.swift
//  PokeNotch
//
//  The Worlds page's two deeper screens: a championship's stats once it's over
//  (its MVP, the most knockouts, the cleanest win, the biggest upset), and any
//  trainer's profile, like an esports stats site: where they are in the race
//  today, how they got there, their World Championship history and their team.
//

import SwiftUI

/// Opens a profile or the stats from anywhere on the Worlds page.
struct WorldsNavigation {
    var profile: (String) -> Void = { _ in }
    var stats: (() -> Void)?
    /// The next race, while this month's championship is still on the page.
    var race: (() -> Void)?
}

private struct WorldsNavigationKey: EnvironmentKey {
    static let defaultValue = WorldsNavigation()
}

/// For pictures of the screen (the README): a fixed day, and what's open.
struct WorldsPicture {
    var now: Date
    var profile: String?
    var stats = false
}

private struct WorldsPictureKey: EnvironmentKey {
    static let defaultValue: WorldsPicture? = nil
}

extension EnvironmentValues {
    var worldsNav: WorldsNavigation {
        get { self[WorldsNavigationKey.self] }
        set { self[WorldsNavigationKey.self] = newValue }
    }

    var worldsPicture: WorldsPicture? {
        get { self[WorldsPictureKey.self] }
        set { self[WorldsPictureKey.self] = newValue }
    }
}

extension View {
    /// Tapping opens this trainer's profile.
    func worldsProfileLink(_ id: String, nav: WorldsNavigation) -> some View {
        contentShape(Rectangle())
            .onTapGesture { nav.profile(id) }
            .help("See their profile")
    }
}

// MARK: - Bits

/// A small number with its label, like a stats site's boxes.
private struct StatBox: View {
    let value: String
    let label: String
    var tint: Color = PokeUI.text

    var body: some View {
        VStack(spacing: 0) {
            Text(value).font(.poke(12).monospacedDigit()).foregroundStyle(tint).pokeTextShadow()
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.poke(7)).tracking(0.3).foregroundStyle(PokeUI.dim).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity).frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 4).fill(PokeUI.cell.opacity(0.75)))
    }
}

/// Won, lost: green and red chips, oldest first.
struct WorldsFormChips: View {
    let form: [Bool]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(form.suffix(5).enumerated()), id: \.offset) { _, won in
                Text(won ? "W" : "L").font(.poke(7.5)).foregroundStyle(.white)
                    .frame(width: 12, height: 11)
                    .background(RoundedRectangle(cornerRadius: 2).fill(won ? PokeUI.green : PokeUI.red))
            }
        }
    }
}

/// Points day by day: a little pixel line, the last day lit.
private struct RaceSparkline: View {
    let curve: [Int]

    var body: some View {
        Canvas { ctx, size in
            guard curve.count > 1, let top = curve.max(), top > 0 else { return }
            let step = size.width / CGFloat(curve.count - 1)
            func point(_ i: Int) -> CGPoint {
                CGPoint(x: CGFloat(i) * step, y: size.height - 2 - CGFloat(curve[i]) / CGFloat(top) * (size.height - 4))
            }
            var area = Path()
            area.move(to: CGPoint(x: 0, y: size.height))
            for i in curve.indices { area.addLine(to: point(i)) }
            area.addLine(to: CGPoint(x: size.width, y: size.height))
            ctx.fill(area, with: .color(PokeUI.gold.opacity(0.16)))
            var line = Path()
            line.move(to: point(0))
            for i in curve.indices.dropFirst() { line.addLine(to: point(i)) }
            ctx.stroke(line, with: .color(PokeUI.gold), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            let last = point(curve.count - 1)
            ctx.fill(Path(CGRect(x: last.x - 2, y: last.y - 2, width: 4, height: 4)), with: .color(.white))
        }
    }
}

/// A Pokémon at the championship: yours from your box, theirs from the Pokédex.
private struct WorldsMonSprite: View {
    @EnvironmentObject var game: GameStore
    let line: WorldsKO
    let height: CGFloat
    @State private var path: String?

    var body: some View {
        let mine = line.mon.flatMap { id in game.allOwned().first { $0.uuid.uuidString == id }?.spriteLocalPath }
        HeightSprite(path: mine ?? path ?? game.cachedSpeciesSprite(line.species), height: height, maxWidth: height * 1.4)
            .frame(height: height, alignment: .bottom)
            .task(id: line.species) {
                guard mine == nil, game.cachedSpeciesSprite(line.species) == nil else { return }
                path = await game.loadSpeciesSprite(line.species)
            }
    }
}

/// A species' name once it's known (the box score keeps it when it can).
private struct WorldsMonName: View {
    @EnvironmentObject var game: GameStore
    let line: WorldsKO
    @State private var loaded: String?

    var body: some View {
        Text(line.name.isEmpty ? (loaded ?? "…") : line.name)
            .task(id: line.species) {
                guard line.name.isEmpty else { return }
                loaded = await game.dexEntry(speciesID: line.species)?.name
            }
    }
}

// MARK: - A championship's stats

struct WorldsStatsBoard: View {
    @EnvironmentObject var game: GameStore
    @Environment(\.worldsNav) private var nav
    let edition: WorldsEdition
    let onBack: () -> Void

    var body: some View {
        let leaders = WorldsStats.leaders(edition)
        let mvp = WorldsStats.mvp(edition)
        HStack(alignment: .top, spacing: 6) {
            mvpPanel(mvp, leaders: leaders).frame(width: 190)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("MOST KNOCKOUTS").font(.poke(8)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    Spacer()
                    Button("Back", action: onBack).buttonStyle(.game(PokeGameColors.run, compact: true)).fixedSize()
                }
                .frame(height: 16)
                ForEach(Array(leaders.prefix(5).enumerated()), id: \.offset) { i, line in leader(i + 1, line) }
                Spacer(minLength: 2)
                facts
            }
            .padding(5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .pokeWindow()
        }
        .frame(maxHeight: .infinity)
    }

    private func mvpPanel(_ mvp: WorldsKO?, leaders: [WorldsKO]) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                WorldsTag(text: "MVP", gold: true)
                Text(WorldsRules.name(edition.id)).font(.poke(8.5)).foregroundStyle(PokeUI.dim).lineLimit(1)
                Spacer(minLength: 0)
            }
            if let mvp, let owner = edition.entrant(mvp.trainer) {
                Spacer(minLength: 0)
                ZStack(alignment: .bottomTrailing) {
                    WorldsMonSprite(line: mvp, height: 62)
                    TrainerSprite(id: owner.isYou ? game.trainerSpriteID : owner.sprite, size: 30).offset(x: 34, y: 2)
                }
                .frame(height: 64)
                WorldsMonName(line: mvp).font(.poke(12)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                Text(owner.isYou ? "Your Pokémon" : "\(owner.name)'s Pokémon").font(.poke(8.5)).foregroundStyle(PokeUI.text)
                let battles = WorldsStats.form(owner.id, in: edition).count
                Text("\(mvp.kos) knockouts in \(battles) battle\(battles == 1 ? "" : "s")")
                    .font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.dim)
                Spacer(minLength: 0)
            } else {
                Spacer()
                Text("The MVP is named when the final is over.").font(.poke(9)).foregroundStyle(PokeUI.dim)
                    .multilineTextAlignment(.center)
                Spacer()
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .pokeWindow()
        .worldsProfileLink(mvp?.trainer ?? edition.champion?.id ?? "", nav: nav)
    }

    private func leader(_ place: Int, _ line: WorldsKO) -> some View {
        let owner = edition.entrant(line.trainer)
        return HStack(spacing: 4) {
            Text("\(place)").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim).frame(width: 10, alignment: .trailing)
            PokemonIcon(pokemonID: line.species, spritePath: nil, scale: 0.55)
            WorldsMonName(line: line).font(.poke(9)).foregroundStyle(PokeUI.text).lineLimit(1)
            Text(owner?.isYou == true ? "yours" : (owner?.name ?? "")).font(.poke(8))
                .foregroundStyle(owner?.isYou == true ? PokeUI.gold : PokeUI.dim).lineLimit(1)
            Spacer(minLength: 2)
            Text("\(line.kos) KO").font(.poke(9).monospacedDigit()).foregroundStyle(place == 1 ? PokeUI.gold : PokeUI.text)
        }
        .frame(height: 17)
        .worldsProfileLink(line.trainer, nav: nav)
    }

    /// The rest of the story in a few lines.
    private var facts: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let clean = cleanest {
                fact("CLEANEST WIN", "\(clean.winner) \(clean.box.score) \(clean.loser), \(clean.round)")
            }
            if let upset = biggestUpset { fact("BIGGEST UPSET", upset) }
            if edition.youPlay {
                let finish = WorldsStats.finish(WorldsEntrant.you, in: edition)
                let form = WorldsStats.form(WorldsEntrant.you, in: edition)
                fact("YOUR RUN", "\(finish.name), \(form.filter { $0 }.count)–\(form.filter { !$0 }.count)")
            }
            let picks = edition.pickRecord
            if picks.right + picks.wrong > 0 { fact("YOUR PICKS", "\(picks.right) of \(picks.right + picks.wrong) right") }
        }
    }

    private func fact(_ label: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Text(label).font(.poke(7.5)).tracking(0.3).foregroundStyle(PokeUI.gold).frame(width: 82, alignment: .leading)
            Text(text).font(.poke(8.5)).foregroundStyle(PokeUI.text).lineLimit(1).minimumScaleFactor(0.7)
        }
    }

    private var cleanest: (winner: String, loser: String, box: WorldsBox, round: String)? {
        var best: (winner: String, loser: String, box: WorldsBox, round: String)?
        for round in WorldsRound.allCases.reversed() {
            for m in edition.matches(round) {
                guard let box = edition.boxes[WorldsEdition.key(m)], box.left > (best?.box.left ?? 0) else { continue }
                let won = m.a.id == box.winner ? m.a : m.b, lost = m.a.id == box.winner ? m.b : m.a
                best = (won.isYou ? "You" : won.name, lost.isYou ? "you" : lost.name, box, round.name)
            }
        }
        return best
    }

    private var biggestUpset: String? {
        var best: (gap: Int, text: String)?
        for m in WorldsRound.allCases.flatMap(edition.matches) {
            guard let w = m.winner else { continue }
            let won = m.a.id == w ? m.a : m.b, lost = m.a.id == w ? m.b : m.a
            let gap = edition.seedNumber(won.id) - edition.seedNumber(lost.id)
            guard gap > (best?.gap ?? 3) else { continue }
            best = (gap, "#\(edition.seedNumber(won.id)) \(won.isYou ? "You" : won.name) over #\(edition.seedNumber(lost.id)) \(lost.isYou ? "you" : lost.name)")
        }
        return best?.text
    }
}

// MARK: - A trainer's profile

struct WorldsProfileView: View {
    @EnvironmentObject var game: GameStore
    let id: String
    let now: Date
    let onBack: () -> Void
    @State private var profile: GameStore.WorldsProfile?

    init(id: String, now: Date, onBack: @escaping () -> Void, profile: GameStore.WorldsProfile? = nil) {
        self.id = id; self.now = now; self.onBack = onBack
        _profile = State(initialValue: profile)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if let p = profile {
                identity(p).frame(width: 190)
                details(p)
            } else {
                Color.clear
            }
        }
        .frame(maxHeight: .infinity)
        .onAppear { if profile == nil { profile = game.worldsProfile(id, now: now) } }
        .onChange(of: id) { _, id in profile = game.worldsProfile(id, now: now) }
    }

    // Who they are, where they stand, what they say.
    private func identity(_ p: GameStore.WorldsProfile) -> some View {
        let e = p.entrant
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .bottom, spacing: 6) {
                TrainerSprite(id: e.sprite, size: 54)
                VStack(alignment: .leading, spacing: 0) {
                    if p.reigning || p.career.titles > 0 {
                        WorldsTag(text: p.reigning ? (p.career.titles > 1 ? "World Champion ×\(p.career.titles)" : "World Champion")
                                                   : "Champion ×\(p.career.titles)", gold: true)
                            .padding(.bottom, 2)
                    }
                    Text(e.isYou ? "You" : e.name).font(.poke(12.5)).foregroundStyle(e.isYou ? PokeUI.gold : PokeUI.text)
                        .pokeTextShadow().lineLimit(1).minimumScaleFactor(0.7)
                    Text(e.isRival ? "Rival" : e.title).font(.poke(8.5))
                        .foregroundStyle(e.isRival ? RivalColors.tag : PokeUI.dim).lineLimit(1).minimumScaleFactor(0.7)
                    HStack(spacing: 6) {
                        if let pos = p.worldPosition {
                            Text("World #\(pos)").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.text)
                        }
                        Text("Rating \(String(format: "%.2f", p.rating))").font(.poke(8.5).monospacedDigit())
                            .foregroundStyle(p.rating >= 1.1 ? PokeUI.green : (p.rating < 0.9 ? PokeUI.red : PokeUI.text))
                            .help("How strong they are right now, from the world ranking: 1.00 is average")
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Text(p.headline).font(.poke(9)).foregroundStyle(PokeUI.gold)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 3)
            let c = p.career
            // One line of history (the right side has the rest).
            if let best = c.best, best != .qualifier {
                fact("BEST", "\(best.place), \(best.name)" + (c.winRate.map { " · \($0)%" } ?? ""))
            } else if c.qualifierWins + c.qualifierLosses > 0 {
                fact("QUALIFIERS", "\(c.qualifierWins)–\(c.qualifierLosses)")
            }
            Spacer(minLength: 2)
            if let quote = p.quote {
                Text("\(e.name): \(quote)").font(.poke(8.5)).foregroundStyle(PokeUI.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(5).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 4).fill(PokeUI.cell.opacity(0.75)))
            } else if e.isYou, let partner = game.activePokemon() {
                // Your partner is in it with you.
                HStack(alignment: .bottom, spacing: 6) {
                    HeightSprite(path: partner.spriteLocalPath, height: 30, maxWidth: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("PARTNER").font(.poke(7)).foregroundStyle(PokeUI.dim)
                        Text(partner.displayName).font(.poke(9.5)).foregroundStyle(PokeUI.text).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(5).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 4).fill(PokeUI.cell.opacity(0.75)))
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack(spacing: 5) {
            Text(label).font(.poke(7.5)).tracking(0.3).foregroundStyle(PokeUI.dim).frame(width: 64, alignment: .leading)
            Text(value).font(.poke(8.5)).foregroundStyle(PokeUI.text).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.top, 1)
    }

    // The numbers.
    private func details(_ p: GameStore.WorldsProfile) -> some View {
        let c = p.career
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                StatBox(value: "\(c.played)", label: "WORLDS")
                StatBox(value: "\(c.titles)", label: "TITLES", tint: c.titles > 0 ? PokeUI.gold : PokeUI.text)
                StatBox(value: "\(c.finals)", label: "FINALS")
                StatBox(value: "\(c.mvps)", label: "MVP", tint: c.mvps > 0 ? PokeUI.gold : PokeUI.text)
                StatBox(value: c.wins + c.losses == 0 ? "—" : "\(c.wins)–\(c.losses)", label: "RECORD")
                StatBox(value: "\(c.kos)", label: "KOs")
                Button("Back", action: onBack).buttonStyle(.game(PokeGameColors.run, compact: true)).fixedSize()
            }
            HStack(alignment: .center, spacing: 6) {
                race(p)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FORM").font(.poke(7.5)).foregroundStyle(PokeUI.dim)
                    let form = p.thisMonth.isEmpty ? (c.events.first.map { Array(repeating: true, count: $0.wins) + Array(repeating: false, count: $0.losses) } ?? []) : p.thisMonth
                    if form.isEmpty {
                        Text("—").font(.poke(8.5)).foregroundStyle(PokeUI.dim)
                    } else {
                        WorldsFormChips(form: form)
                    }
                }
                .frame(width: 70, alignment: .leading)
            }
            HStack(spacing: 4) {
                Text("TEAM").font(.poke(7.5)).foregroundStyle(PokeUI.dim).frame(width: 32, alignment: .leading)
                ForEach(Array(p.team.prefix(6).enumerated()), id: \.offset) { i, species in
                    PokemonIcon(pokemonID: species, spritePath: nil, scale: 0.6)
                        .overlay(alignment: .bottomTrailing) {
                            if i == min(p.team.count, 6) - 1 && !p.entrant.isYou {
                                Text("ACE").font(.poke(6)).foregroundStyle(PokeUI.gold).offset(y: 3)
                            }
                        }
                }
                Spacer(minLength: 0)
            }
            events(p)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .pokeWindow()
    }

    @ViewBuilder
    private func race(_ p: GameStore.WorldsProfile) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if let s = p.race {
                HStack(spacing: 5) {
                    Text("RACE").font(.poke(7.5)).foregroundStyle(PokeUI.dim)
                    Text("#\(s.position)").font(.poke(10).monospacedDigit())
                        .foregroundStyle(WorldsRaceBoard.tint(WorldsCircuit.zone(s.position)))
                    if p.move != 0 {
                        Text(p.move > 0 ? "▲\(p.move)" : "▼\(-p.move)").font(.poke(8).monospacedDigit())
                            .foregroundStyle(p.move > 0 ? PokeUI.green : PokeUI.red)
                    }
                    Text("\(s.points) pts").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.text)
                    if p.today > 0 {
                        Text("+\(p.today) today").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.green)
                    }
                    Spacer(minLength: 0)
                }
                RaceSparkline(curve: p.curve).frame(height: 22)
            } else if let q = p.qualifier {
                Text("WORLD QUALIFIER").font(.poke(7.5)).foregroundStyle(PokeUI.dim)
                Text("\(q.wins)–\(q.losses)").font(.poke(14).monospacedDigit()).foregroundStyle(PokeUI.text)
            } else {
                Text("RACE").font(.poke(7.5)).foregroundStyle(PokeUI.dim)
                Text("The race starts the day after the World Championship.").font(.poke(8)).foregroundStyle(PokeUI.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Their last championships, and the latest news about them.
    @ViewBuilder
    private func events(_ p: GameStore.WorldsProfile) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(p.career.events.prefix(p.news.isEmpty ? 4 : 3)) { r in
                HStack(spacing: 5) {
                    Text(WorldsRules.name(r.edition).uppercased()).font(.poke(7.5)).foregroundStyle(PokeUI.dim)
                        .frame(width: 84, alignment: .leading)
                    let finish = WorldsStats.Finish(rawValue: r.finish) ?? .qualifier
                    Text(finish == .qualifier ? "Qualifier \(r.qualifierWins ?? 0)–\(r.qualifierLosses ?? 0)" : "\(finish.place) · \(finish.name)")
                        .font(.poke(8.5)).foregroundStyle(finish == .champion ? PokeUI.gold : PokeUI.text)
                    if finish != .qualifier {
                        Text("\(r.wins)–\(r.losses), \(r.kos) KO").font(.poke(8).monospacedDigit()).foregroundStyle(PokeUI.dim)
                    }
                    if r.mvp { WorldsTag(text: "MVP", gold: true) }
                }
            }
            if p.career.events.isEmpty {
                Text(p.entrant.isYou ? "Your first World Championship is waiting." : "No World Championship played yet.")
                    .font(.poke(8)).foregroundStyle(PokeUI.dim)
            }
            // What the League is saying about them.
            if !p.news.isEmpty {
                Text("IN THE NEWS").font(.poke(7.5)).foregroundStyle(PokeUI.dim).padding(.top, 3)
                ForEach(p.news.prefix(p.career.events.count >= 3 ? 1 : 2), id: \.self) { text in
                    Text(text).font(.poke(8.5)).foregroundStyle(PokeUI.text).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
    }
}
