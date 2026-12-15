//
//  TrainerCard.swift
//  PokeNotch
//
//  The weekly Trainer Card: your partner, team, badges, your records and the
//  last 7 days of work in the games' card style — saved as a PNG you can share.
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

nonisolated struct TrainerCardData: Sendable, Equatable {
    struct Member: Sendable, Equatable {
        let name: String
        let level: Int
        let spritePath: String?
        let shiny: Bool
    }

    var trainerName: String
    /// Your trainer sprite on disk (nil until downloaded).
    var trainerSpritePath: String? = nil
    var idNumber: String
    var startedAt: Date
    var weekStart: Date
    var weekEnd: Date
    var partner: Member?
    var partnerTypes: [String]
    /// The partner's real height (nil until it's been looked up once), so the
    /// photo stands it next to you to scale, like the notch card.
    var partnerMeters: Double? = nil
    /// The whole party, partner first (up to 6).
    var party: [Member]
    var characters: Int
    var commits: Int
    var xp: Int
    var week: DayLog
    var dexCaught: Int
    var dexSeen: Int
    var badges: Int
    /// The badge case shown on the card: one region's 8 gyms and which are earned.
    var caseRegion: String
    var caseGyms: [String]
    var caseEarned: [Bool]
    var champions: Int
    /// Your best run of League wins in a row.
    var leagueBestStreak: Int
    /// You played in a World Championship (the fourth star).
    var playedWorlds: Bool
    var streak: Int
    var hatched: Int
    var hasMegaRing: Bool
    var hasDiploma: Bool

    // The back of the card: your records, like the games' card.
    /// Your first entry in the Hall of Fame.
    var hallOfFameDebut: Date? = nil
    /// Your League career: rank title, region, LP and its wins and losses.
    var leagueRank: String? = nil
    var leagueRegion: String? = nil
    var leagueLP: Int? = nil
    var leagueWins = 0
    var leagueLosses = 0
    var trainersBeaten = 0
    var mythicals = 0
    var mythicalTotal = MythicalEvents.all.count
    /// Legendary and Mythical species you have.
    var legends = 0
    var shinies = 0
    var owned = 0
    var keyItems = 0
    var keyItemTotal = KeyItems.all.count
    /// World Championships won, and how many times one of your Pokémon was the MVP.
    var worldTitles = 0
    var worldMVPs = 0
    /// A Pokémon the card remembers: your first one, your best friend…
    struct Highlight: Sendable, Equatable {
        let title: String
        let member: Member
        let detail: String
        /// Friendship hearts (0…5) instead of a detail line.
        var hearts: Int? = nil
    }

    /// Every region's badge case (gym ids, earned or not), Kanto first.
    var allBadges: [RegionBadges] = []

    struct RegionBadges: Sendable, Equatable {
        let region: String
        let gyms: [String]
        let earned: [Bool]
        var count: Int { earned.filter { $0 }.count }
    }

    /// The Pokémon side of the card (from what the save already keeps).
    var highlights: [Highlight] = []
    /// Totals since you started, from your day logs.
    var allTime: [Stat] = []

    struct Stat: Sendable, Equatable {
        let label: String
        let value: String
    }

    /// The look you picked for the card.
    var cardColor: TrainerCardColor = .auto
    var cardPattern: TrainerCardPattern = .stripes

    /// The card's colours: your pick, or your stars' (a metal needs its stars).
    var palette: TrainerCardPalette {
        cardColor.starsNeeded > stars ? TrainerCardPalette(stars: stars) : cardColor.palette(stars: stars)
    }

    /// The back's records, two to a line: (label, value).
    var records: [(String, String)] {
        let debut = hallOfFameDebut.map { $0.formatted(.dateTime.day().month(.abbreviated).year()).uppercased() } ?? "—"
        let league = leagueRank.map { rank in leagueRegion.map { "\(rank) · \($0)" } ?? rank }?.uppercased() ?? "—"
        return [
            ("HALL OF FAME", debut), ("TITLES", "\(champions)"),
            ("LEAGUE", league), ("LP", leagueLP.map { $0.formatted() } ?? "—"),
            ("RECORD", leagueRank == nil ? "—" : "\(leagueWins)-\(leagueLosses)"), ("BEST STREAK", leagueBestStreak > 0 ? "\(leagueBestStreak) WINS" : "—"),
            ("MYTHICALS", "\(mythicals)/\(mythicalTotal)"), ("LEGENDS", "\(legends)"),
            ("SHINIES", "\(shinies)"), ("KEY ITEMS", "\(keyItems)/\(keyItemTotal)"),
            ("WORLD TITLES", worldTitles == 0 ? "—" : "\(worldTitles)"), ("WORLD MVP", worldMVPs == 0 ? "—" : "\(worldMVPs)"),
        ]
    }

    /// Stars, like the games' card: each one changes the card's colour.
    var stars: Int {
        [champions > 0, hasDiploma, playedWorlds, badges >= GymCatalog.all.count].filter { $0 }.count
    }

    /// Five-digit trainer ID derived from the save's creation date (stable, local).
    static func idNumber(from created: Date) -> String {
        String(format: "%05d", Int(created.timeIntervalSince1970) % 100_000)
    }
}

extension GameStore {
    func trainerCardData(now: Date = Date()) -> TrainerCardData {
        let calendar = Calendar.current
        let end = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -6, to: end) ?? end
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        let activity = days.compactMap { todayActivitySnapshot(now: $0) }
        let week = days.map { extras.state.dayLogs[DayKey.string(for: $0)] ?? DayLog() }.reduce(DayLog(), +)
        let progress = xp.playerProgress()
        let settings = xp.gameSettings()
        func member(_ mon: OwnedPokemon) -> TrainerCardData.Member {
            .init(name: mon.displayName, level: mon.level, spritePath: mon.spriteLocalPath, shiny: mon.isShiny)
        }
        let earned = extras.state.badges
        // Badge case: the region you're furthest into (latest region on ties).
        let regions = GymRegion.allCases
        let caseRegion = regions.max { a, b in
            let ca = GymCatalog.all.filter { $0.region == a && earned.contains($0.id) }.count
            let cb = GymCatalog.all.filter { $0.region == b && earned.contains($0.id) }.count
            return ca == cb ? (regions.firstIndex(of: a)! < regions.firstIndex(of: b)!) : ca < cb
        } ?? .kanto
        let caseGyms = GymCatalog.all.filter { $0.region == caseRegion }
        let partner = activePokemon()
        let party = ([partner].compactMap { $0 } + teamMembers().filter { !$0.isActive }).prefix(6)
        let everyone = allOwned()
        let career = leagueCareer
        let league = career.map(regionLeague)
        // Days since a date, today included.
        func daysSince(_ date: Date) -> Int {
            (calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: end).day ?? 0) + 1
        }
        let oldestFirst = everyone.sorted { $0.acquiredAt < $1.acquiredAt }
        var highlights: [TrainerCardData.Highlight] = []
        if let first = oldestFirst.first {
            let n = daysSince(first.acquiredAt)
            highlights.append(.init(title: "FIRST POKÉMON", member: member(first), detail: "\(n) DAY\(n == 1 ? "" : "S") TOGETHER"))
        }
        // Ties: the one that's been with you longest.
        if let friend = everyone.max(by: { (affection(of: $0), $1.acquiredAt) < (affection(of: $1), $0.acquiredAt) }) {
            highlights.append(.init(title: "BEST FRIEND", member: member(friend), detail: "",
                                    hearts: BondRules.hearts(affection(of: friend))))
        }
        if let trained = everyone.max(by: { $0.totalXP < $1.totalXP }) {
            highlights.append(.init(title: "MOST TRAINED", member: member(trained), detail: "\(trained.totalXP.formatted()) EXP"))
        }
        // A World Championship MVP takes the latest catch's place: it's the one to show off.
        if let mvp = yourWorldsMVPs.first, let mon = everyone.first(where: { $0.uuid.uuidString == mvp.mon }) {
            highlights.append(.init(title: "WORLD MVP", member: member(mon),
                                    detail: "\(WorldsRules.name(mvp.edition).uppercased()) · \(mvp.kos) KO"))
        } else if let latest = oldestFirst.last {
            highlights.append(.init(title: "LATEST CATCH", member: member(latest),
                                    detail: latest.acquiredAt.formatted(.dateTime.day().month(.abbreviated)).uppercased()))
        }
        let lifetime = extras.state.dayLogs.values.reduce(DayLog(), +)
        let allTime: [TrainerCardData.Stat] = [
            .init(label: "DAYS", value: "\(daysSince(progress.createdAt))"),
            .init(label: "CATCHES", value: lifetime.catches.formatted()),
            .init(label: "BATTLES WON", value: lifetime.battlesWon.formatted()),
            .init(label: "PRs", value: lifetime.prsMerged.formatted()),
            .init(label: "MEGAS", value: lifetime.megaEvolutions.formatted()),
        ]
        return TrainerCardData(
            trainerName: settings.githubUsername.isEmpty ? "Trainer" : settings.githubUsername,
            trainerSpritePath: TrainerArt.cachedPath(trainerSpriteID),
            idNumber: TrainerCardData.idNumber(from: progress.createdAt),
            startedAt: progress.createdAt, weekStart: start, weekEnd: end,
            partner: partner.map(member), partnerTypes: partner?.types ?? [],
            partnerMeters: partner.flatMap { heightMeters(pokemonID: $0.pokemonID) },
            party: party.map(member),
            characters: activity.reduce(0) { $0 + $1.characterCount },
            commits: activity.reduce(0) { $0 + $1.commitCount },
            xp: activity.reduce(0) { $0 + $1.xpEarned },
            week: week,
            dexCaught: extras.state.caughtSpecies.count,
            dexSeen: extras.state.seenSpecies.union(extras.state.caughtSpecies).count,
            badges: GymCatalog.all.filter { earned.contains($0.id) }.count,
            caseRegion: caseRegion.name,
            caseGyms: caseGyms.map(\.id),
            caseEarned: caseGyms.map { earned.contains($0.id) },
            champions: extras.state.champions.count,
            leagueBestStreak: network.bestStreak,
            playedWorlds: playedWorlds,
            streak: productivityStreak(),
            hatched: extras.state.nursery.hatchedTotal,
            hasMegaRing: hasMegaRing,
            hasDiploma: PokedexRegion.allCases.contains(where: hasDiploma),
            hallOfFameDebut: extras.state.hallOfFame.map(\.date).min(),
            leagueRank: league?.rank.title, leagueRegion: career?.name, leagueLP: league?.lp,
            leagueWins: league?.wins ?? 0, leagueLosses: league?.losses ?? 0,
            trainersBeaten: trainer.defeated,
            mythicals: mythical.caught.count,
            legends: Set(everyone.filter(isLegendary).map(\.speciesID)).count,
            shinies: everyone.filter(\.isShiny).count,
            owned: everyone.count,
            keyItems: KeyItems.all.filter { bag.items[$0.id] != nil }.count,
            worldTitles: network.career.worldTitles, worldMVPs: yourWorldsMVPs.count,
            allBadges: regions.map { region in
                let gyms = GymCatalog.gyms(in: region)
                return .init(region: region.name, gyms: gyms.map(\.id), earned: gyms.map { earned.contains($0.id) })
            },
            highlights: highlights, allTime: allTime,
            cardColor: TrainerCardColor(rawValue: trainer.cardColor) ?? .auto,
            cardPattern: TrainerCardPattern(rawValue: trainer.cardPattern) ?? .stripes)
    }

    /// Renders the card and asks where to save it. Returns a status line.
    func exportTrainerCard() async -> String {
        // The photo stands your partner next to you to scale: know its height first.
        if let id = activePokemon()?.pokemonID { await ensureHeights([id]) }
        let data = trainerCardData()
        let renderer = ImageRenderer(content: TrainerCardView(data: data).environment(\.colorScheme, .dark))
        renderer.scale = 2
        guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            return "Couldn't draw the Trainer Card."
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Trainer Card \(DayKey.string(for: Date())).png"
        panel.allowedContentTypes = [.png]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return "Trainer Card not saved." }
        do {
            try png.write(to: url, options: .atomic)
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return "Saved \(url.lastPathComponent)."
        } catch {
            return "Couldn't save: \(error.localizedDescription)"
        }
    }
}

/// The card, drawn like the games' Trainer Card: a coloured card (its colour rises
/// with your stars), a ruled ID sheet, your partner in a window, the badge case and
/// your party in Poké Ball slots.
/// The card's colour, like the games: it rises with your stars.
/// Blue → green → bronze → silver → gold, muted.
struct TrainerCardPalette {
    let card: Color
    let dark: Color
    let ink: Color
    let name: String
    /// The ruled ID sheet.
    static let sheet = Color(hex: 0xF7F5EE)
    static let sheetText = Color(hex: 0x1E2126)

    init(card: Color, dark: Color, ink: Color, name: String) {
        (self.card, self.dark, self.ink, self.name) = (card, dark, ink, name)
    }

    init(stars: Int) {
        switch stars {
        case 0: (card, dark, ink, name) = (Color(hex: 0x5B7FB0), Color(hex: 0x34507A), Color(hex: 0x23385A), "BLUE")
        case 1: (card, dark, ink, name) = (Color(hex: 0x5E9A72), Color(hex: 0x37664A), Color(hex: 0x244833), "GREEN")
        case 2: (card, dark, ink, name) = (Color(hex: 0xA97A55), Color(hex: 0x6E4A30), Color(hex: 0x4A3020), "BRONZE")
        case 3: (card, dark, ink, name) = (Color(hex: 0x9AA3AE), Color(hex: 0x5D6672), Color(hex: 0x3A414B), "SILVER")
        default: (card, dark, ink, name) = (Color(hex: 0xC6A94E), Color(hex: 0x86702C), Color(hex: 0x56461A), "GOLD")
        }
    }
}

/// The colours you can give your card, like customizing it in Black and White.
/// Auto follows your stars like the games; the metals need their stars.
nonisolated enum TrainerCardColor: String, CaseIterable, Sendable {
    case auto, blue, green, bronze, silver, gold, red, orange, yellow, mint, teal, sky, purple, pink, brown, black

    var name: String { self == .auto ? "Auto" : rawValue.capitalized }

    /// Stars it takes: Bronze 2, Silver 3, Gold 4 (the colours they give the card).
    var starsNeeded: Int {
        switch self {
        case .bronze: 2
        case .silver: 3
        case .gold: 4
        default: 0
        }
    }

    func palette(stars: Int) -> TrainerCardPalette {
        func p(_ card: UInt, _ dark: UInt, _ ink: UInt) -> TrainerCardPalette {
            TrainerCardPalette(card: Color(hex: card), dark: Color(hex: dark), ink: Color(hex: ink), name: rawValue.uppercased())
        }
        switch self {
        case .auto: return TrainerCardPalette(stars: stars)
        case .blue: return TrainerCardPalette(stars: 0)
        case .green: return TrainerCardPalette(stars: 1)
        case .bronze: return TrainerCardPalette(stars: 2)
        case .silver: return TrainerCardPalette(stars: 3)
        case .gold: return TrainerCardPalette(stars: 4)
        case .red: return p(0xB8605A, 0x7C3B36, 0x542522)
        case .orange: return p(0xD08A4E, 0x8E552A, 0x5E381B)
        case .yellow: return p(0xC9B24F, 0x87742A, 0x574A19)
        case .mint: return p(0x6DB29A, 0x3E7A66, 0x285244)
        case .teal: return p(0x4D9799, 0x2E6466, 0x1E4446)
        case .sky: return p(0x62A3C9, 0x376C8E, 0x23485F)
        case .purple: return p(0x8471B0, 0x53457B, 0x372D55)
        case .pink: return p(0xC27A9C, 0x87486A, 0x5C2F48)
        case .brown: return p(0x93745A, 0x5E4632, 0x3E2E20)
        case .black: return p(0x50555E, 0x2B2F36, 0x1C1F24)
        }
    }
}

/// The card's printed pattern.
nonisolated enum TrainerCardPattern: String, CaseIterable, Sendable {
    case stripes, dots, checks, diamonds, plain

    var name: String { rawValue.capitalized }
}

/// The card's four stars, drawn (no SF Symbols): earned ones gold.
struct TrainerCardStars: View {
    let stars: Int
    var size: CGFloat = 11
    var shadow: Color

    var body: some View {
        HStack(spacing: size * 0.25) {
            ForEach(0..<4, id: \.self) { i in
                CardStar()
                    .fill(i < stars ? Color(hex: 0xFFE27A) : Color.white.opacity(0.35))
                    .overlay(CardStar().stroke(shadow.opacity(0.8), lineWidth: 0.75))
                    .frame(width: size, height: size)
                    .shadow(color: shadow, radius: 0, x: 1, y: 1)
            }
        }
        .help("\(stars) of 4 stars: become a Champion, earn a Pokédex diploma, play in a World Championship, earn every badge")
    }
}

/// A five-pointed star, like the card's.
struct CardStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.04)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.45
        var p = Path()
        for i in 0..<10 {
            let r = i.isMultiple(of: 2) ? outer : inner
            let a = Double(i) * .pi / 5 - .pi / 2
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct TrainerCardView: View {
    let data: TrainerCardData

    private typealias Palette = TrainerCardPalette
    private var palette: Palette { data.palette }

    var body: some View {
        let p = palette
        VStack(spacing: 10) {
            header(p)
            HStack(alignment: .top, spacing: 12) {
                idSheet(p)
                portrait(p)
            }
            TrainerCardRecords(data: data, palette: p, labelSize: 11, valueSize: 13.5)
                .frame(height: 128)
            if !data.highlights.isEmpty {
                TrainerCardHighlights(data: data, palette: p, scale: 1.3) { path, size in
                    CardSprite(path: path, size: size, grounded: true)
                }
                .frame(height: 158)
            }
            TrainerCardBadgeCase(data: data, palette: p, scale: 1.18) { gym, earned, size in
                if let art = gym.badgeArtID, let path = BadgeArt.cachedPath(art) {
                    CardSprite(path: path, size: size)
                        .saturation(earned ? 1 : 0).brightness(earned ? 0 : -0.3).opacity(earned ? 1 : 0.35)
                } else {
                    BadgeMedallion(type: gym.type, earned: earned, size: size)
                }
            }
            .frame(height: 132)
            partyRow(p)
        }
        .padding(14)
        .frame(width: 640, height: data.highlights.isEmpty ? 672 : 840)
        .background {
            TrainerCardBackground(palette: p, pattern: data.cardPattern)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(p.dark, lineWidth: 5))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(Color.white.opacity(0.55), lineWidth: 2).padding(6))
    }

    // MARK: Parts

    private func header(_ p: Palette) -> some View {
        HStack {
            Text("TRAINER CARD")
                .font(.poke(22))
                .foregroundStyle(.white)
                .shadow(color: p.dark, radius: 0, x: 2, y: 2)
            Spacer()
            TrainerCardStars(stars: data.stars, size: 17, shadow: p.dark)
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.dark.opacity(0.85)))
    }

    private func idSheet(_ p: Palette) -> some View {
        let rows: [(String, String)] = [
            ("IDNo.", data.idNumber),
            ("NAME", data.trainerName.uppercased()),
            ("POKÉDEX", "\(data.dexCaught)"),
            ("BADGES", "\(data.badges)"),
            ("STREAK", "\(data.streak) DAY\(data.streak == 1 ? "" : "S")"),
            ("THIS WEEK", "\(data.characters.formatted()) KEYS"),
            ("", "\(data.commits) COMMITS · \(data.week.prsMerged) PRs"),
            ("STARTED", data.startedAt.formatted(.dateTime.day().month(.abbreviated).year()).uppercased()),
        ]
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack {
                    Text(row.0)
                        .font(.poke(12))
                        .foregroundStyle(p.ink.opacity(0.75))
                    Spacer(minLength: 8)
                    Text(row.1)
                        .font(.poke(14).monospacedDigit())
                        .foregroundStyle(Color(hex: 0x1E2126))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(height: 25)
                .overlay(alignment: .bottom) {
                    if index < rows.count - 1, !(rows[index + 1].0.isEmpty) {
                        Rectangle().fill(p.card.opacity(0.45)).frame(height: 1.5)
                    }
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: 0xF7F5EE)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(p.dark.opacity(0.6), lineWidth: 2))
    }

    /// You and your partner side by side, both standing on the ground and drawn to
    /// scale (a Rayquaza towers over you, a Pikachu reaches your knees), centred
    /// together like the notch card's photo.
    private var photoFigures: some View {
        let budget: CGFloat = 160 - 32
        let spacing: CGFloat = 8
        let paths = [data.trainerSpritePath, data.partner?.spritePath].compactMap { $0 }
        let heights: [CGFloat] = if paths.count == 2, let meters = data.partnerMeters {
            RealSize.heights([RealSize.trainerMeters, meters], budget: budget, minimum: 12)
        } else {
            // Height unknown (offline, never looked up): the sprites' own scale.
            RealSize.spriteScaleHeights(paths, budget: budget)
        }
        let aspects = paths.map { path in
            RealSize.trimmedNow(path).map { $0.size.width / max(1, $0.size.height) } ?? 1
        }
        let shown = RealSize.fit(heights, aspects: aspects, spacing: spacing, width: 164)
        return HStack(alignment: .bottom, spacing: spacing) {
            ForEach(Array(paths.enumerated()), id: \.offset) { i, path in
                CardFigure(path: path, height: shown[i], flipped: path == data.partner?.spritePath)
            }
        }
    }

    private func portrait(_ p: Palette) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                TrainerPhotoBackdrop(palette: p)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                photoFigures
                    // One shadow under everyone, its middle on their feet.
                    .background(alignment: .bottom) {
                        Ellipse().fill(Color.black.opacity(0.18))
                            .frame(height: 16).padding(.horizontal, -10).offset(y: 8)
                    }
                    .padding(.bottom, 14)
                if data.partner?.shiny == true {
                    ShinyStar().fill(Color(hex: 0xFFE27A)).frame(width: 14, height: 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(8)
                }
            }
            .frame(width: 190, height: 160)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.white.opacity(0.85), lineWidth: 2.5))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(p.dark.opacity(0.7), lineWidth: 1))
            if let partner = data.partner {
                HStack(spacing: 6) {
                    Text(partner.name.uppercased()).font(.poke(13))
                    Text("Lv\(partner.level)").font(.poke(12).monospacedDigit())
                }
                .foregroundStyle(Color(hex: 0x1E2126))
                .padding(.horizontal, 10).padding(.vertical, 3)
                .background(Capsule().fill(Color(hex: 0xF7F5EE)))
                .overlay(Capsule().strokeBorder(p.dark.opacity(0.6), lineWidth: 1.5))
            }
        }
    }

    private func partyRow(_ p: Palette) -> some View {
        HStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { i in
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(hex: 0xF7F5EE))
                    RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(p.dark.opacity(0.5), lineWidth: 1.5)
                    if i < data.party.count {
                        let mon = data.party[i]
                        VStack(spacing: 0) {
                            CardSprite(path: mon.spritePath, size: 40)
                            HStack(spacing: 3) {
                                Text(mon.name.uppercased()).font(.poke(8.5)).lineLimit(1).minimumScaleFactor(0.6)
                                Text("Lv\(mon.level)").font(.poke(8).monospacedDigit()).foregroundStyle(p.ink.opacity(0.8))
                            }
                            .foregroundStyle(TrainerCardPalette.sheetText)
                            .padding(.horizontal, 4)
                        }
                        if mon.shiny {
                            ShinyStar().fill(Color(hex: 0xE8B923)).frame(width: 9, height: 9)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                                .padding(5)
                        }
                    } else {
                        PokeballView(size: 14).opacity(0.25)
                    }
                }
                .frame(height: 62)
            }
        }
    }
}

/// A sprite read straight from disk while the card is drawn. The card is rendered
/// off-screen in one pass (no `.task`), and the app's shared sprite cache can evict
/// entries at any time when the PC Box has filled it — so it must not depend on it.
/// A sprite drawn `height` tall by the creature itself (its empty edges trimmed),
/// like the app's HeightSprite but read from disk right away: the saved image is
/// drawn in one go and can't wait for sprites to load.
private struct CardFigure: View {
    let path: String
    let height: CGFloat
    var flipped = false

    var body: some View {
        if let image = RealSize.trimmedNow(path) {
            Image(nsImage: image).interpolation(.none).resizable()
                .frame(width: height * image.size.width / max(1, image.size.height), height: height)
                .scaleEffect(x: flipped ? -1 : 1, y: 1)
        } else {
            PokeballView(size: height * 0.35).opacity(0.25).frame(width: height, height: height)
        }
    }
}

private struct CardSprite: View {
    let path: String?
    let size: CGFloat
    /// Feet on the frame's bottom edge (the sprite's empty rows below them skipped).
    var grounded = false

    var body: some View {
        Group {
            if let path, let data = FileManager.default.contents(atPath: path), let image = NSImage(data: data) {
                let ground = grounded ? SpriteImage.groundMetrics(data) : nil
                // scaledToFit letterboxes a wide sprite inside the square frame.
                let shown = ground.map { $0.aspect >= 1 ? size : size * $0.aspect } ?? size
                let drop = ground.map { (size - shown) / 2 + $0.bottomPad * shown } ?? 0
                Image(nsImage: image).interpolation(.none).resizable().scaledToFit()
                    .offset(y: drop.rounded())
            } else {
                PokeballView(size: size * 0.35).opacity(0.25)
            }
        }
        .frame(width: size, height: size)
    }
}

/// The back of the Trainer Card, like the games': your records on the ruled
/// sheet, two to a line. Shared by the notch card (flipped) and the saved image.
struct TrainerCardRecords: View {
    let data: TrainerCardData
    let palette: TrainerCardPalette
    var labelSize: CGFloat = 8.5
    var valueSize: CGFloat = 10.5

    /// The DS card's dark text has a soft grey shadow.
    private static let textShadow = Color(hex: 0xCFCBBE)

    var body: some View {
        let records = data.records
        let lines = stride(from: 0, to: records.count, by: 2).map { Array(records[$0..<min($0 + 2, records.count)]) }
        VStack(spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                HStack(spacing: 0) {
                    ForEach(Array(line.enumerated()), id: \.offset) { i, record in
                        if i > 0 {
                            Rectangle().fill(palette.card.opacity(0.45)).frame(width: 1.5).padding(.vertical, 3)
                        }
                        field(record.0, record.1)
                    }
                }
                .frame(maxHeight: .infinity)
                if index < lines.count - 1 {
                    Rectangle().fill(.clear).frame(height: 1)
                        .overlay(DottedRule().stroke(palette.card.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                        .padding(.horizontal, 6)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(TrainerCardPalette.sheet))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(palette.dark.opacity(0.7), lineWidth: 2))
    }

    private func field(_ name: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(name).font(.poke(labelSize)).foregroundStyle(palette.ink.opacity(0.85)).fixedSize()
            Spacer(minLength: 2)
            Text(value)
                .font(.poke(valueSize).monospacedDigit()).foregroundStyle(TrainerCardPalette.sheetText)
                .shadow(color: Self.textShadow, radius: 0, x: 1, y: 1)
                .lineLimit(1).minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
    }

    private struct DottedRule: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// The Pokémon side of the Trainer Card: your first Pokémon, your best friend, the
/// most trained and the latest catch, each standing on its shadow, then your
/// totals since you started. The sprite view is the caller's (the notch uses the
/// app's sprites, the saved image reads them from disk).
struct TrainerCardHighlights<Sprite: View>: View {
    let data: TrainerCardData
    let palette: TrainerCardPalette
    var scale: CGFloat = 1
    @ViewBuilder let sprite: (_ path: String?, _ size: CGFloat) -> Sprite

    var body: some View {
        VStack(spacing: 4 * scale) {
            HStack(spacing: 5 * scale) {
                ForEach(Array(data.highlights.enumerated()), id: \.offset) { _, h in tile(h) }
            }
            HStack(spacing: 0) {
                Text("SINCE YOU STARTED").font(.poke(7 * scale)).foregroundStyle(.white.opacity(0.8))
                Spacer(minLength: 6)
                ForEach(Array(data.allTime.enumerated()), id: \.offset) { i, stat in
                    if i > 0 { Spacer(minLength: 6) }
                    HStack(spacing: 3 * scale) {
                        Text(stat.label).font(.poke(7 * scale)).foregroundStyle(.white.opacity(0.7))
                        Text(stat.value).font(.poke(8.5 * scale).monospacedDigit()).foregroundStyle(.white)
                    }
                }
            }
            .shadow(color: palette.dark, radius: 0, x: 1, y: 1)
            .padding(.horizontal, 8 * scale)
            .frame(height: 16 * scale)
            .background(RoundedRectangle(cornerRadius: 6 * scale, style: .continuous).fill(palette.dark.opacity(0.85)))
        }
    }

    private func tile(_ h: TrainerCardData.Highlight) -> some View {
        let size = 54 * scale
        return VStack(spacing: 1 * scale) {
            Text(h.title).font(.poke(7.5 * scale)).foregroundStyle(palette.ink.opacity(0.85))
            ZStack(alignment: .bottom) {
                Ellipse().fill(Color.black.opacity(0.18)).frame(width: size * 0.85, height: 6 * scale).underFeet()
                sprite(h.member.spritePath, size)
                if h.member.shiny {
                    ShinyStar().fill(Color(hex: 0xE8B923)).frame(width: 7 * scale, height: 7 * scale)
                        .frame(width: size, height: size, alignment: .topTrailing)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 2 * scale)
            HStack(spacing: 3 * scale) {
                Text(h.member.name.uppercased()).font(.poke(8.5 * scale)).lineLimit(1).minimumScaleFactor(0.6)
                Text("Lv\(h.member.level)").font(.poke(7.5 * scale).monospacedDigit()).foregroundStyle(palette.ink.opacity(0.8))
            }
            .foregroundStyle(TrainerCardPalette.sheetText)
            if let hearts = h.hearts {
                HStack(spacing: 1.5 * scale) {
                    ForEach(0..<5, id: \.self) { i in
                        Image(systemName: i < hearts ? "heart.fill" : "heart")
                            .font(.system(size: 7 * scale, weight: .bold))
                            .foregroundStyle(i < hearts ? Color(hex: 0xE0628F) : palette.ink.opacity(0.35))
                    }
                }
                .frame(height: 10 * scale)
            } else {
                Text(h.detail).font(.poke(7.5 * scale).monospacedDigit()).foregroundStyle(palette.ink.opacity(0.85))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(height: 10 * scale)
            }
        }
        .padding(.horizontal, 4 * scale).padding(.vertical, 4 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7 * scale, style: .continuous).fill(TrainerCardPalette.sheet))
        .overlay(RoundedRectangle(cornerRadius: 7 * scale, style: .continuous).strokeBorder(palette.dark.opacity(0.7), lineWidth: 2))
        .help("\(h.title.capitalized): \(h.member.name)")
    }
}

/// Every region's badge case, two regions to a line: its name, its eight badges
/// (the ones you don't have yet greyed out) and how many you have. The badge view
/// is the caller's (the notch downloads missing art, the saved image reads disk).
struct TrainerCardBadgeCase<Badge: View>: View {
    let data: TrainerCardData
    let palette: TrainerCardPalette
    var scale: CGFloat = 1
    @ViewBuilder let badge: (_ gym: Gym, _ earned: Bool, _ size: CGFloat) -> Badge

    var body: some View {
        let cases = data.allBadges
        let total = cases.reduce(0) { $0 + $1.count }
        let slots = cases.reduce(0) { $0 + $1.gyms.count }
        VStack(spacing: 2 * scale) {
            HStack {
                Text("BADGES").font(.poke(9 * scale)).foregroundStyle(.white)
                Spacer()
                Text("\(total)/\(slots)").font(.poke(9 * scale).monospacedDigit()).foregroundStyle(.white.opacity(0.85))
            }
            .shadow(color: palette.dark, radius: 0, x: 1, y: 1)
            .padding(.horizontal, 4 * scale)
            ForEach(0..<((cases.count + 1) / 2), id: \.self) { line in
                HStack(spacing: 10 * scale) {
                    ForEach(cases.indices.filter { $0 / 2 == line }, id: \.self) { i in region(cases[i]) }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 8 * scale).padding(.vertical, 5 * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8 * scale, style: .continuous).fill(palette.dark.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 8 * scale, style: .continuous).strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
    }

    private func region(_ r: TrainerCardData.RegionBadges) -> some View {
        let size = 15 * scale
        return HStack(spacing: 3 * scale) {
            Text(r.region.uppercased()).font(.poke(7.5 * scale)).foregroundStyle(.white.opacity(0.9))
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: 44 * scale, alignment: .leading)
            ForEach(Array(r.gyms.enumerated()), id: \.offset) { i, id in
                ZStack {
                    Circle().fill(Color.black.opacity(0.3))
                    Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1.5)
                    if let gym = GymCatalog.gym(id: id) { badge(gym, r.earned[i], size) }
                }
                .frame(width: size + 3 * scale, height: size + 3 * scale)
                .frame(maxWidth: .infinity)
                .help(GymCatalog.gym(id: id).map { "\($0.badgeName) · \($0.leader)" } ?? "")
            }
            Text("\(r.count)/\(r.gyms.count)").font(.poke(7.5 * scale).monospacedDigit())
                .foregroundStyle(r.count == r.gyms.count ? Color(hex: 0xFFE27A) : .white.opacity(0.75))
                .frame(width: 22 * scale, alignment: .trailing)
        }
        .shadow(color: palette.dark, radius: 0, x: 1, y: 1)
        .frame(maxWidth: .infinity)
    }
}
