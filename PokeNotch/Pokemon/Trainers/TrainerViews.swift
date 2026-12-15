//
//  TrainerViews.swift
//  PokeNotch
//
//  The Trainer tab (your Trainer Card, drawn like the DS card, + picking your
//  look) and the "Youngster Joey wants to battle!" screen of a random trainer battle.
//

import SwiftUI

// MARK: - Trainer tab

/// Home tab: your Trainer Card, drawn like the DS games' card — a coloured card
/// (its colour rises with your stars) with a ruled ID sheet, your photo with your
/// partner, and the badge case. Flip it for your records and your whole party, then
/// for your Pokémon (your first, your best friend, the most trained, the latest),
/// then for every region's badges;
/// Style picks its colour and pattern (like Black and White). Click your photo to
/// change how you look.
struct TrainerTabView: View {
    @EnvironmentObject var game: GameStore
    @State private var picking = false
    @State private var cardMessage: String?

    var body: some View {
        Group {
            if picking {
                TrainerPicker(characters: game.trainerLooks, selected: game.trainerSpriteID) { id in
                    game.chooseTrainer(id)
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { picking = false }
                } onBack: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { picking = false }
                }
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    TrainerCardFace(data: game.trainerCardData(now: timeline.date), now: timeline.date,
                                    saveHelp: cardMessage ?? "Save your Trainer Card as an image",
                                    onChangeLook: {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { picking = true }
                                    },
                                    onSave: { Task { cardMessage = await game.exportTrainerCard() } })
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { if !game.hasChosenTrainer { picking = true } }
    }
}

/// The card itself, in the notch.
private struct TrainerCardFace: View {
    @EnvironmentObject var game: GameStore
    let data: TrainerCardData
    let now: Date
    let saveHelp: String
    let onChangeLook: () -> Void
    let onSave: () -> Void

    /// Half-turns so far: the side up is turns % 4 (front, records, Pokémon, badges).
    @State private var turns = 0
    /// Picking the card's colour and pattern.
    @State private var styling = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var p: TrainerCardPalette { data.palette }

    var body: some View {
        VStack(spacing: 5) {
            header
            ZStack {
                if styling {
                    stylePanel
                } else {
                    let turn = Double(turns) * 180
                    HStack(spacing: 7) {
                        sheet
                        photo.frame(width: 168)
                    }
                    .modifier(CardSide(turn: turn, face: 0))
                    HStack(spacing: 7) {
                        TrainerCardRecords(data: data, palette: p)
                        partyBox.frame(width: 168)
                    }
                    .modifier(CardSide(turn: turn, face: 1))
                    TrainerCardHighlights(data: data, palette: p) { path, size in
                        SpriteImage(path: path, size: size, grounded: true)
                    }
                    .modifier(CardSide(turn: turn, face: 2))
                    TrainerCardBadgeCase(data: data, palette: p) { gym, earned, size in
                        BadgeIcon(gym: gym, earned: earned, size: size)
                    }
                    .modifier(CardSide(turn: turn, face: 3))
                }
            }
            badgeCase.frame(height: 32)
                .contentShape(Rectangle())
                .onTapGesture(perform: showAllBadges)
        }
        .padding(.horizontal, 9).padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TrainerCardBackground(palette: p, pattern: data.cardPattern))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.dark, lineWidth: 3))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(Color.white.opacity(0.55), lineWidth: 1.5).padding(4))
    }

    // MARK: Header: TRAINER CARD · ★★★★ · Save

    private var header: some View {
        HStack(spacing: 8) {
            Text("TRAINER CARD")
                .font(.poke(13.5)).foregroundStyle(.white)
                .shadow(color: p.dark, radius: 0, x: 1.5, y: 1.5)
            Text(p.name)
                .font(.poke(8)).foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, 5).frame(height: 13)
                .background(Capsule().fill(p.dark.opacity(0.55)))
                .help(data.cardColor == .auto ? "Your card's colour: it rises with each star" : "Your card's colour")
            Spacer(minLength: 4)
            TrainerCardStars(stars: data.stars, size: 11, shadow: p.dark)
            if data.worldTitles > 0 {
                HStack(spacing: 2) {
                    Image(systemName: "trophy.fill").font(.system(size: 9.5, weight: .bold)).foregroundStyle(PokeUI.gold)
                    Text("×\(data.worldTitles)").font(.poke(9).monospacedDigit()).foregroundStyle(.white)
                }
                .shadow(color: p.dark, radius: 0, x: 1, y: 1)
                .help("World Champion \(data.worldTitles == 1 ? "once" : "\(data.worldTitles) times")")
            }
            Button(styling ? "Done" : "Style") {
                withAnimation(.easeInOut(duration: 0.2)) { styling.toggle() }
            }
            .buttonStyle(CardButtonStyle(palette: p))
            .help(styling ? "Keep this look" : "Pick your card's colour and pattern")
            if !styling {
                Button(turns % 4 == 3 ? "Front" : "Flip") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) { turns += 1 }
                }
                .buttonStyle(CardButtonStyle(palette: p))
                .help(["Turn your card over: your records and your party",
                       "Your Pokémon: your first, your best friend, the most trained, the latest catch",
                       "Every region's badges",
                       "Back to the front of your card"][turns % 4])
            }
            Button("Save", action: onSave)
                .buttonStyle(CardButtonStyle(palette: p))
                .help(saveHelp)
        }
        .padding(.horizontal, 4)
        .frame(height: 18)
    }

    // MARK: The ruled ID sheet

    private var sheet: some View {
        let boosts = game.activeBoosts(now: now)
        let items = boosts.isEmpty ? "—"
            : boosts.map { b in
                let minutes = max(1, Int((b.until.timeIntervalSince(now) / 60).rounded(.up)))
                return "\(b.kind.itemName) \(minutes)m"
            }.joined(separator: " · ")
        let rows: [(String, String, String)] = [
            ("IDNo.", data.idNumber, "NAME"),
            ("POKÉDEX", "\(data.dexCaught)", "BADGES"),
            ("TRAINERS", "\(game.trainer.defeated)", "EGGS"),
            ("STREAK", "\(data.streak) DAY\(data.streak == 1 ? "" : "S")", "STARTED"),
        ]
        let right: [String] = [
            game.trainerName.uppercased(),
            "\(data.badges)",
            "\(data.hatched)",
            data.startedAt.formatted(.dateTime.day().month(.abbreviated).year()).uppercased(),
        ]
        return VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 0) {
                    field(row.0, row.1)
                    Rectangle().fill(p.card.opacity(0.45)).frame(width: 1.5).padding(.vertical, 3)
                    field(row.2, right[index])
                }
                .frame(maxHeight: .infinity)
                ruled
            }
            HStack(spacing: 6) {
                label("ITEMS")
                Text(items.uppercased())
                    .font(.poke(9.5)).foregroundStyle(TrainerCardPalette.sheetText)
                    .shadow(color: Self.sheetShadow, radius: 0, x: 1, y: 1)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
            .help(boosts.isEmpty ? "Beat the trainers who challenge you for X Speed, X Attack, Lucky Eggs and Eggs"
                                 : boosts.map { "\($0.kind.itemName): \($0.kind.effect)" }.joined(separator: "\n"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(TrainerCardPalette.sheet))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(p.dark.opacity(0.7), lineWidth: 2))
    }

    /// The DS card's dark text has a soft grey shadow.
    private static let sheetShadow = Color(hex: 0xCFCBBE)

    private func label(_ text: String) -> some View {
        Text(text).font(.poke(8.5)).foregroundStyle(p.ink.opacity(0.85)).fixedSize()
    }

    private func field(_ name: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            label(name)
            Spacer(minLength: 2)
            Text(value)
                .font(.poke(10.5).monospacedDigit()).foregroundStyle(TrainerCardPalette.sheetText)
                .shadow(color: Self.sheetShadow, radius: 0, x: 1, y: 1)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
    }

    /// The sheet's dotted rule between lines.
    private var ruled: some View {
        Line()
            .stroke(p.card.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            .frame(height: 1)
            .padding(.horizontal, 6)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }

    // MARK: Your photo: you and your partner, to scale

    private var photo: some View {
        let partner = game.activePokemon()
        return GeometryReader { geo in
            ZStack(alignment: .bottom) {
                TrainerPhotoBackdrop(palette: p)
                Ellipse().fill(Color.black.opacity(0.2))
                    .frame(width: geo.size.width * 0.72, height: 12)
                    .padding(.bottom, 4)
                Group {
                    if let partner, let meters = game.heightMeters(pokemonID: partner.pokemonID) {
                        // Headroom under the corner tags.
                        let h = RealSize.heights([RealSize.trainerMeters, meters], budget: geo.size.height - 34)
                        HStack(alignment: .bottom, spacing: 6) {
                            TrainerSprite(id: game.trainerSpriteID, figureHeight: h[0])
                            HeightSprite(path: partner.spriteLocalPath, height: h[1], maxWidth: geo.size.width * 0.5, flipped: true)
                                .pokemonIdle(amplitude: 1, period: 1.8)
                                .help("\(partner.displayName): \(meters.formatted(.number.precision(.fractionLength(1)))) m")
                        }
                    } else {
                        // Until its height is known (first time, offline): the sprites' own scale.
                        let h = RealSize.spriteScaleHeights([TrainerArt.cachedPath(game.trainerSpriteID), partner?.spriteLocalPath],
                                                            budget: geo.size.height - 34)
                        HStack(alignment: .bottom, spacing: 6) {
                            TrainerSprite(id: game.trainerSpriteID, figureHeight: h[0])
                            if let partner {
                                HeightSprite(path: partner.spriteLocalPath, height: h[1], maxWidth: geo.size.width * 0.5, flipped: true)
                                    .pokemonIdle(amplitude: 1, period: 1.8)
                            }
                        }
                    }
                }
                .padding(.bottom, 10)
                if let partner {
                    HStack(spacing: 3) {
                        Text(partner.displayName.uppercased()).font(.poke(8))
                        Text("Lv\(partner.level)").font(.poke(7.5).monospacedDigit())
                    }
                    .foregroundStyle(TrainerCardPalette.sheetText)
                    .padding(.horizontal, 5).frame(height: 13)
                    .background(Capsule().fill(TrainerCardPalette.sheet.opacity(0.92)))
                    .overlay(Capsule().strokeBorder(p.dark.opacity(0.6), lineWidth: 1))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(5)
                }
                ChangeLookTag(palette: p)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(5)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.white.opacity(0.85), lineWidth: 2))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(p.dark.opacity(0.7), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture(perform: onChangeLook)
        .help("Change how you look")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Your trainer photo. Change how you look")
        .task(id: partner?.pokemonID) {
            if let id = partner?.pokemonID { await game.ensureHeights([id]) }
        }
    }

    /// Turns the card to the side with every region's badges (or back to the front).
    private func showAllBadges() {
        let steps = (3 - turns % 4 + 4) % 4
        styling = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45 + 0.1 * Double(max(0, steps - 1)))) {
            turns += steps == 0 ? 1 : steps
        }
    }

    // MARK: Style: the card's colour and pattern

    private var stylePanel: some View {
        let colors = TrainerCardColor.allCases
        let perRow = (colors.count + 1) / 2
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                label("COLOUR")
                Text(data.cardColor == .auto ? "AUTO · \(TrainerCardPalette(stars: data.stars).name)" : p.name)
                    .font(.poke(9)).foregroundStyle(TrainerCardPalette.sheetText)
                Spacer(minLength: 0)
                Text("BRONZE, SILVER AND GOLD COME WITH STARS")
                    .font(.poke(7)).foregroundStyle(p.ink.opacity(0.6))
            }
            VStack(spacing: 5) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 5) {
                        ForEach(colors[(row * perRow)..<min(colors.count, (row + 1) * perRow)], id: \.self) { swatch($0) }
                    }
                }
            }
            .padding(.horizontal, 3)
            label("PATTERN").padding(.top, 2)
            HStack(spacing: 6) {
                ForEach(TrainerCardPattern.allCases, id: \.self) { patternChip($0) }
            }
            .padding(.horizontal, 3)
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(TrainerCardPalette.sheet))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(p.dark.opacity(0.7), lineWidth: 2))
    }

    private func swatch(_ color: TrainerCardColor) -> some View {
        let locked = color.starsNeeded > data.stars
        let picked = data.cardColor == color
        let look = color.palette(stars: data.stars)
        return Button { game.setTrainerCard(color: color) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(look.card)
                LinearGradient(colors: [Color.white.opacity(0.25), .clear], startPoint: .top, endPoint: .center)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                if color == .auto {
                    Text("AUTO").font(.poke(7)).foregroundStyle(.white).shadow(color: look.dark, radius: 0, x: 1, y: 1)
                } else if locked {
                    HStack(spacing: 1) {
                        CardStar().fill(Color.white.opacity(0.9)).frame(width: 7, height: 7)
                        Text("\(color.starsNeeded)").font(.poke(7)).foregroundStyle(.white)
                    }
                    .shadow(color: look.dark, radius: 0, x: 1, y: 1)
                }
                RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(look.dark, lineWidth: 1.5)
            }
            .frame(maxWidth: .infinity).frame(height: 19)
            .opacity(locked ? 0.45 : 1)
            .padding(2)
            .overlay {
                if picked {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(PokeUI.red, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .help(locked ? "\(color.name): earn \(color.starsNeeded) stars" : color == .auto ? "Auto: your stars' colour" : color.name)
        .accessibilityLabel(color.name)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func patternChip(_ pattern: TrainerCardPattern) -> some View {
        let picked = data.cardPattern == pattern
        return Button { game.setTrainerCard(pattern: pattern) } label: {
            VStack(spacing: 2) {
                TrainerCardBackground(palette: p, pattern: pattern)
                    .frame(height: 20)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(p.dark, lineWidth: 1.5))
                    .padding(2)
                    .overlay {
                        if picked {
                            RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(PokeUI.red, lineWidth: 2)
                        }
                    }
                Text(pattern.name.uppercased()).font(.poke(7)).foregroundStyle(TrainerCardPalette.sheetText)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(pattern.name)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    // MARK: The back: your party, each on its patch of floor

    private var partyBox: some View {
        let party = data.party
        return ZStack {
            TrainerPhotoBackdrop(palette: p)
            VStack(spacing: 0) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { col in
                            let i = row * 3 + col
                            partySlot(i < party.count ? party[i] : nil)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding(.vertical, 3)
        }
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.white.opacity(0.85), lineWidth: 2))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(p.dark.opacity(0.7), lineWidth: 1))
    }

    private func partySlot(_ mon: TrainerCardData.Member?) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                if let mon {
                    Ellipse().fill(Color.black.opacity(0.22)).frame(width: 30, height: 6).underFeet()
                    SpriteImage(path: mon.spritePath, size: 34, grounded: true)
                    if mon.shiny {
                        ShinyStar().fill(Color(hex: 0xE8B923)).frame(width: 7, height: 7)
                            .frame(width: 34, height: 34, alignment: .topTrailing)
                    }
                } else {
                    PokeballView(size: 11).opacity(0.3).padding(.bottom, 4)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
            Text(mon.map { "Lv\($0.level)" } ?? " ")
                .font(.poke(7.5).monospacedDigit()).foregroundStyle(TrainerCardPalette.sheetText)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .help(mon.map { "\($0.name) · Lv\($0.level)" } ?? "")
    }

    // MARK: Badge case

    private var badgeCase: some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 0) {
                Text(data.caseRegion.uppercased()).font(.poke(9))
                Text("BADGES").font(.poke(7.5)).foregroundStyle(.white.opacity(0.7))
            }
            .foregroundStyle(.white)
            .shadow(color: p.dark, radius: 0, x: 1, y: 1)
            .frame(width: 58, alignment: .leading)
            ForEach(Array(data.caseGyms.enumerated()), id: \.offset) { index, id in
                ZStack {
                    Circle().fill(Color.black.opacity(0.3))
                    Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    // Inner shadow: the socket the badge sits in.
                    Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 2).padding(1.5)
                    if data.caseEarned[index], let gym = GymCatalog.gym(id: id) {
                        BadgeIcon(gym: gym, earned: true, size: 20)
                    }
                }
                .frame(width: 26, height: 26)
                .frame(maxWidth: .infinity)
                .help(GymCatalog.gym(id: id).map { "\($0.badgeName) · \($0.leader)" } ?? "")
            }
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(p.dark.opacity(0.88)))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(0.2), lineWidth: 1))
    }
}

/// The card's face: its colour, its printed pattern (fine stripes unless you pick
/// another), a light sheen across the top and a big Poké Ball pressed into the corner.
struct TrainerCardBackground: View {
    let palette: TrainerCardPalette
    var pattern: TrainerCardPattern = .stripes

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                palette.card
                Canvas { context, size in
                    let ink = GraphicsContext.Shading.color(.black.opacity(0.07))
                    switch pattern {
                    case .stripes:
                        var y: CGFloat = 0
                        while y < size.height {
                            context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1.5)), with: ink)
                            y += 4
                        }
                    case .dots:
                        var row = 0
                        var y: CGFloat = 3
                        while y < size.height {
                            var x: CGFloat = row.isMultiple(of: 2) ? 3 : 7.5
                            while x < size.width {
                                context.fill(Path(ellipseIn: CGRect(x: x - 1.4, y: y - 1.4, width: 2.8, height: 2.8)),
                                             with: .color(.black.opacity(0.09)))
                                x += 9
                            }
                            y += 7; row += 1
                        }
                    case .checks:
                        let step: CGFloat = 8
                        var y: CGFloat = 0, row = 0
                        while y < size.height {
                            var x: CGFloat = row.isMultiple(of: 2) ? 0 : step
                            while x < size.width {
                                context.fill(Path(CGRect(x: x, y: y, width: step, height: step)), with: ink)
                                x += step * 2
                            }
                            y += step; row += 1
                        }
                    case .diamonds:
                        let step: CGFloat = 10
                        var x: CGFloat = -size.height
                        while x < size.width + size.height {
                            var a = Path(); a.move(to: CGPoint(x: x, y: 0)); a.addLine(to: CGPoint(x: x + size.height, y: size.height))
                            var b = Path(); b.move(to: CGPoint(x: x + size.height, y: 0)); b.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(a, with: .color(.black.opacity(0.08)), lineWidth: 1.2)
                            context.stroke(b, with: .color(.black.opacity(0.08)), lineWidth: 1.2)
                            x += step
                        }
                    case .plain:
                        break
                    }
                }
                LinearGradient(colors: [Color.white.opacity(0.22), .clear], startPoint: .top, endPoint: .center)
                PokeballOutline()
                    .stroke(Color.white.opacity(0.1), lineWidth: 6)
                    .frame(width: h * 1.1, height: h * 1.1)
                    .position(x: w - h * 0.25, y: h * 0.2)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The photo's backdrop: a light wall with a soft diamond lattice, and a floor.
struct TrainerPhotoBackdrop: View {
    let palette: TrainerCardPalette

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            VStack(spacing: 0) {
                ZStack {
                    LinearGradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                    Canvas { context, size in
                        let step: CGFloat = 12
                        var x: CGFloat = -size.height
                        while x < size.width + size.height {
                            var a = Path(); a.move(to: CGPoint(x: x, y: 0)); a.addLine(to: CGPoint(x: x + size.height, y: size.height))
                            var b = Path(); b.move(to: CGPoint(x: x + size.height, y: 0)); b.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(a, with: .color(palette.card.opacity(0.22)), lineWidth: 1)
                            context.stroke(b, with: .color(palette.card.opacity(0.22)), lineWidth: 1)
                            x += step
                        }
                    }
                }
                .background(palette.card)
                .frame(height: h * 0.7)
                Rectangle().fill(palette.dark.opacity(0.5)).frame(height: 1.5)
                ZStack {
                    palette.card.opacity(0.85)
                    LinearGradient(colors: [Color.black.opacity(0.0), Color.black.opacity(0.15)], startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// "CHANGE" on the photo's corner, brighter while you point at it.
private struct ChangeLookTag: View {
    let palette: TrainerCardPalette
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 2) {
            Text("LOOK").font(.poke(7.5))
            PokeArrow(color: hovering ? PokeUI.red : palette.dark, size: 5)
        }
        .foregroundStyle(TrainerCardPalette.sheetText)
        .padding(.horizontal, 5).frame(height: 13)
        .background(Capsule().fill(TrainerCardPalette.sheet.opacity(hovering ? 1 : 0.8)))
        .overlay(Capsule().strokeBorder(palette.dark.opacity(0.6), lineWidth: 1))
        .onHover { hovering = $0 }
    }
}

/// A small button on the card: a cream plate with the card's dark edge.
private struct CardButtonStyle: ButtonStyle {
    let palette: TrainerCardPalette

    func makeBody(configuration: Configuration) -> some View {
        Plate(configuration: configuration, palette: palette)
    }

    private struct Plate: View {
        let configuration: ButtonStyleConfiguration
        let palette: TrainerCardPalette
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.poke(9))
                .foregroundStyle(TrainerCardPalette.sheetText)
                .padding(.horizontal, 7).frame(height: 15)
                .background(RoundedRectangle(cornerRadius: 4).fill(hovering || configuration.isPressed
                                                                  ? Color.white : TrainerCardPalette.sheet.opacity(0.9)))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(palette.dark, lineWidth: 1))
                .onHover { hovering = $0 }
        }
    }
}

// MARK: - Picking your look

struct TrainerPicker: View {
    let characters: [PlayerCharacter]
    let selected: String
    let onPick: (String) -> Void
    let onBack: () -> Void

    /// Always three rows, so the grid fits the tab however many looks there are.
    private var columns: [GridItem] {
        let count = max(7, (characters.count + 2) / 3)
        return Array(repeating: GridItem(.flexible(), spacing: 4), count: count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                SectionLabel(text: "Choose your look")
                Spacer()
                Button("Back", action: onBack).buttonStyle(PokeMiniButtonStyle())
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(characters) { character in
                    PickerCell(character: character, selected: character.id == selected) {
                        onPick(character.id)
                    }
                }
            }
        }
    }

    private struct PickerCell: View {
        let character: PlayerCharacter
        let selected: Bool
        let action: () -> Void
        @State private var hovering = false

        /// Your own looks get a gold edge.
        private var idleStroke: Color { character.exclusive ? PokeUI.gold.opacity(0.7) : PokeUI.keyline }

        var body: some View {
            Button(action: action) {
                ZStack(alignment: .bottom) {
                    TrainerSprite(id: character.id, size: 52)
                        .padding(.bottom, 1)
                    if hovering || selected {
                        Text(character.name.uppercased())
                            .font(.poke(7.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
                            .padding(.horizontal, 3)
                            .background(PokeUI.ink.opacity(0.55))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(RoundedRectangle(cornerRadius: 5).fill(selected ? PokeUI.cell : PokeUI.panel))
                .overlay(RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(selected ? PokeUI.red : (hovering ? PokeUI.frame.opacity(0.7) : idleStroke),
                                  lineWidth: selected ? 2 : 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .help(character.exclusive ? "\(character.name) (only yours)" : character.name)
            .accessibilityLabel("\(character.name)\(selected ? ", chosen" : "")")
        }
    }
}

// MARK: - "X wants to battle!"

/// Takes over the opened notch while a trainer is waiting; becomes the battle
/// itself once you accept.
struct TrainerChallengeView: View {
    @EnvironmentObject var game: GameStore
    /// Closes the notch (after "Not now").
    var onClose: () -> Void = {}

    var body: some View {
        if let session = game.battle, game.challenge?.phase == .fighting {
            BattleArenaView(session: session)
        } else if let challenge = game.challenge, challenge.phase == .waiting {
            ChallengeIntro(challenge: challenge, onClose: onClose)
                .id(challenge.id)
        }
    }
}

private struct ChallengeIntro: View {
    @EnvironmentObject var game: GameStore
    let challenge: TrainerChallenge
    let onClose: () -> Void

    @State private var page = 0
    @State private var spotted = false
    @State private var walkedIn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var challenger: TrainerChallenger { challenge.challenger }
    private var pages: [String] {
        ["\(challenger.title) wants to battle!", "\(challenger.name): \(challenger.trainerClass.greeting)"]
    }

    var body: some View {
        VStack(spacing: 6) {
            arena
            HStack(spacing: 8) {
                PokeDialogBox(text: pages[min(page, pages.count - 1)], hasMore: page < pages.count - 1) {
                    if page < pages.count - 1 { page += 1 }
                }
                VStack(spacing: 4) {
                    Button("Battle") { Task { await game.startChallengeBattle() } }
                        .buttonStyle(.game(PokeGameColors.fight, compact: true))
                        .disabled(game.isBusy)
                    Button("Not now") { game.declineChallenge(); onClose() }
                        .buttonStyle(.gameSecondary(PokeGameColors.run, compact: true))
                }
                .frame(width: 92)
            }
            .frame(height: 50)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            if reduceMotion { walkedIn = true; spotted = true; return }
            withAnimation(.easeOut(duration: 0.45)) { walkedIn = true }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { spotted = true }
            try? await Task.sleep(for: .milliseconds(1800))
            if page == 0 { page = 1 }
        }
    }

    private var arena: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let partner = game.activePokemon()
            let partnerColor = partner?.typeColor ?? PokeUI.blue
            ZStack {
                ArenaBackground(left: partnerColor, right: PokeUI.red)
                    .frame(width: w, height: h)

                // The trainer who spotted you, with the "!" over their head.
                BattlePlatform(color: PokeUI.red, width: 120)
                    .position(x: w * 0.72, y: h * 0.80)
                // To scale with your partner when its height is known (see RealSize).
                let scaled = partner.flatMap { game.heightMeters(pokemonID: $0.pokemonID) }
                    .map { RealSize.heights([RealSize.trainerMeters, $0], budget: 92) }
                Group {
                    if let scaled {
                        TrainerSprite(id: challenger.trainerClass.sprite, flipped: false, figureHeight: scaled[0])
                            .frame(width: 120, height: 92, alignment: .bottom)
                            .position(x: w * 0.72, y: h * 0.80 - 46)
                    } else {
                        TrainerSprite(id: challenger.trainerClass.sprite, size: 104, flipped: false)
                            .position(x: w * 0.72, y: h * 0.80 - 52)
                    }
                }
                    .offset(x: walkedIn ? 0 : 160)
                    .opacity(walkedIn ? 1 : 0)
                EmoteBalloon(kind: .exclaim, size: 32)
                    .scaleEffect(spotted ? 1 : 0.1, anchor: UnitPoint(x: 0.25, y: 1))
                    .opacity(spotted ? 1 : 0)
                    .position(x: w * 0.72 + 34, y: h * 0.80 - 100)

                // You (your partner), facing them.
                BattlePlatform(color: partnerColor, width: 96)
                    .position(x: w * 0.22, y: h * 0.92)
                if let partner, let scaled {
                    HeightSprite(path: partner.spriteLocalPath, height: scaled[1], maxWidth: 130, flipped: true)
                        .pokemonIdle(amplitude: 1.2, period: 1.4)
                        .frame(width: 130, height: 92, alignment: .bottom)
                        .position(x: w * 0.22, y: h * 0.92 - 46)
                } else if let partner {
                    SpriteImage(path: partner.spriteLocalPath, size: 58, grounded: true)
                        .scaleEffect(x: -1, y: 1)
                        .pokemonIdle(amplitude: 1.2, period: 1.4)
                        .position(x: w * 0.22, y: h * 0.92 - 29)
                }

                trainerPlate
                    .position(x: w * 0.27, y: 26)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(PokeUI.frame.opacity(0.85), lineWidth: 1.5))
        }
    }

    /// Name, party (as Poké Balls) and level — like the games' trainer intro.
    private var trainerPlate: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let left = max(1, Int((challenge.expiresAt.timeIntervalSince(timeline.date) / 60).rounded(.up)))
            VStack(alignment: .leading, spacing: 3) {
                Text(challenger.title.uppercased())
                    .font(.poke(11)).foregroundStyle(PokeUI.text).pokeTextShadow()
                    .lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 3) {
                    ForEach(0..<challenger.team.count, id: \.self) { _ in PokeballView(size: 10) }
                    Text("Lv\(challenger.level)").font(.poke(9.5).monospacedDigit())
                        .foregroundStyle(PokeUI.text).pokeTextShadow()
                        .padding(.leading, 4)
                    Spacer(minLength: 4)
                    Text("Leaves in \(left)m").font(.poke(8.5).monospacedDigit()).foregroundStyle(PokeUI.dim)
                }
            }
            .padding(.horizontal, 9).padding(.vertical, 5)
            .frame(width: 200, alignment: .leading)
            .pokeWindow(fill: PokeUI.panel.opacity(0.92))
        }
    }
}

/// Turns the card over like the DS card, side after side: each spins with it and
/// shows only while it faces you.
private struct CardSide: ViewModifier, Animatable {
    /// Degrees turned so far (180 per side).
    var turn: Double
    let face: Int
    var faces = 4

    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    func body(content: Content) -> some View {
        let halfTurns = ((turn + 90) / 180).rounded(.down)
        let facing = Int(halfTurns) % faces == face
        content
            .rotation3DEffect(.degrees(turn - halfTurns * 180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
            .opacity(facing ? 1 : 0)
            .allowsHitTesting(facing)
            .accessibilityHidden(!facing)
    }
}
