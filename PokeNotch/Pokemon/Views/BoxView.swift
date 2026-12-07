//
//  BoxView.swift
//  PokeNotch
//
//  The PC Box, laid out like the games: on the left the selected Pokémon (name,
//  level, No., sprite, types) with a command menu (Withdraw or Deposit, Make
//  Partner, Give Candy, Transfer); on the right the box itself — the "◀ BOX 1 ▶"
//  plate over a wallpaper and 30 slots (6×5) of the games' small icons, in National
//  Dex order or another one you pick (BoxOrder: party first, level, newest, name,
//  type, favorites). Withdrawing into a full party asks who goes to the Box.
//

import SwiftUI

struct BoxView: View {
    @EnvironmentObject var game: GameStore

    static let columns = 6
    static let rows = 5
    static var perBox: Int { columns * rows }

    @State private var boxIndex = 0
    @State private var selectedID: UUID?
    @State private var query = ""
    @State private var confirmTransfer = false
    /// The Pokémon whose Summary is open (replaces the box meanwhile).
    @State private var summaryFor: UUID?
    /// The Summary's page, kept while ▲ ▼ steps through the Box.
    @State private var summaryPage: PokemonSummaryView.Page = .info
    /// The Box's order, kept between launches.
    @AppStorage("box.order") private var orderRaw = BoxOrder.dex.rawValue
    private var order: BoxOrder { BoxOrder(rawValue: orderRaw) ?? .dex }
    /// The order list under the order button is open.
    @State private var showOrders = false
    /// A Pokémon being withdrawn into a full party: the party opens to pick who
    /// goes to the Box in its place.
    @State private var swapping: UUID?

    var body: some View {
        let all = order.apply(game.ownedInDexOrder(), party: game.teamMembers().map(\.uuid))
        let filtered = TeamRosterFilter.apply(all, query: query)
        let boxCount = max(1, Int((Double(filtered.count) / Double(Self.perBox)).rounded(.up)))
        let box = min(boxIndex, boxCount - 1)
        let slice = Array(filtered.dropFirst(box * Self.perBox).prefix(Self.perBox))
        let selected = slice.first { $0.uuid == selectedID } ?? all.first { $0.uuid == selectedID } ?? slice.first

        Group {
            if let id = summaryFor, let index = filtered.firstIndex(where: { $0.uuid == id }) {
                // ▲ ▼ step through the Box in its order (search included).
                PokemonSummaryView(mon: filtered[index], page: $summaryPage,
                                   onBack: { summaryFor = nil; summaryPage = .info }) { step in
                    let next = filtered[(index + step + filtered.count) % filtered.count]
                    summaryFor = next.uuid
                    selectedID = next.uuid
                    boxIndex = (filtered.firstIndex { $0.uuid == next.uuid } ?? 0) / Self.perBox
                }
                .id(id)
            } else {
                HStack(alignment: .top, spacing: 6) {
                    BoxPreviewPanel(mon: selected, onSummary: { summaryFor = $0.uuid }, onWithdraw: withdraw)
                        .frame(width: 184)
                    boxWindow(slice, selected: selected, box: box, boxCount: boxCount)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: query) { _, _ in boxIndex = 0 }
        // A new order keeps the selected Pokémon in sight: open the box it moved to.
        .onChange(of: orderRaw) { _, _ in
            let filtered = TeamRosterFilter.apply(order.apply(game.ownedInDexOrder(), party: game.teamMembers().map(\.uuid)),
                                                  query: query)
            boxIndex = (filtered.firstIndex { $0.uuid == selectedID } ?? 0) / Self.perBox
        }
        .confirmationDialog(transferTitle, isPresented: $confirmTransfer) {
            Button("Transfer", role: .destructive) { game.transferAllDuplicates() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your best copy of each species, team members, favorites and shinies are kept.")
        }
    }

    /// Box → party. A full party opens so you pick who goes to the Box instead.
    private func withdraw(_ mon: OwnedPokemon) {
        showOrders = false
        if game.isTeamFull {
            swapping = mon.uuid
        } else {
            game.setInTeam(mon, true)
        }
    }

    private var transferTitle: String {
        let dupes = game.transferableDuplicates()
        return "Transfer \(dupes.count) duplicates for \(dupes.reduce(0) { $0 + CandyRules.transferValue(level: $1.level) }) candy?"
    }

    // MARK: Box window

    private func boxWindow(_ slice: [OwnedPokemon], selected: OwnedPokemon?, box: Int, boxCount: Int) -> some View {
        let wallpaper = BoxWallpaper.Theme.forBox(box)
        let dupes = game.transferableDuplicates().count
        return VStack(spacing: 0) {
            // ◀ BOX 1 ▶ like every page plate in the app; order, search and dupes on the right.
            HStack(spacing: 6) {
                PokePagePlate(title: "BOX \(box + 1)", detail: "/\(boxCount)", accent: wallpaper.banner, width: 116,
                              onPrevious: { boxIndex = (box - 1 + boxCount) % boxCount; showOrders = false },
                              onNext: { boxIndex = (box + 1) % boxCount; showOrders = false })
                Spacer(minLength: 4)
                BoxOrderButton(order: order, isOpen: $showOrders)
                // The search gives up some width when the Dupes button is there.
                SearchField(text: $query, prompt: "Name or #")
                    .frame(minWidth: 60, maxWidth: 96)
                    .layoutPriority(1)
                if dupes > 0 {
                    Button("Dupes \(dupes)") { confirmTransfer = true }
                        .buttonStyle(PokeMiniButtonStyle())
                        .help("Transfer duplicates for candy (keeps your best copy of each species)")
                }
            }
            .padding(.horizontal, 6)
            .frame(height: 30)
            .background(PokeUI.ink.opacity(0.45))

            // Rows share whatever height the window has, so the last row is never cut.
            GeometryReader { geo in
                let spacing: CGFloat = 2
                // Top 4, bottom 7: the window's frame takes ~5pt inside its edge.
                let rowHeight = floor((geo.size.height - 11 - spacing * CGFloat(Self.rows - 1)) / CGFloat(Self.rows))
                let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: Self.columns)
                LazyVGrid(columns: columns, spacing: spacing) {
                    ForEach(0..<Self.perBox, id: \.self) { index in
                        if index < slice.count {
                            let mon = slice[index]
                            BoxSlot(mon: mon, selected: mon.uuid == selected?.uuid, height: rowHeight)
                                .accessibilityElement()
                                .accessibilityLabel("\(mon.displayName), level \(mon.level)\(mon.isShiny ? ", shiny" : "")\(mon.inTeam ? ", in team" : "")")
                                .accessibilityAddTraits(mon.uuid == selected?.uuid ? [.isButton, .isSelected] : .isButton)
                                // One tap only: a double-tap gesture made every click wait.
                                // Everything you can do with it is in the panel on the left
                                // (no right-click menu).
                                .onTapGesture { selectedID = mon.uuid; showOrders = false; swapping = nil }
                        } else {
                            Color.clear.frame(height: rowHeight)
                        }
                    }
                }
                .padding(.horizontal, 6).padding(.top, 4)
            }
            .overlay {
                if slice.isEmpty {
                    Text(query.isEmpty ? "This Box is empty." : "No Pokémon match “\(query)”.")
                        .font(.poke(10)).foregroundStyle(PokeUI.text).pokeTextShadow()
                }
            }
        }
        .frame(maxHeight: .infinity)
        .background(BoxWallpaper(theme: wallpaper))
        .pokeWindow(fill: .clear, radius: 7)
        // The order list drops under the header, over the slots.
        .overlay(alignment: .topTrailing) {
            if showOrders {
                BoxOrderMenu(order: order) {
                    orderRaw = $0.rawValue
                    showOrders = false
                }
                .padding(.top, 30).padding(.trailing, 6)
            }
        }
        // Withdrawing into a full party: the party, to pick who goes to the Box.
        .overlay(alignment: .top) {
            if let id = swapping, let incoming = game.allOwned().first(where: { $0.uuid == id }), !incoming.inTeam {
                PartySwapPanel(incoming: incoming, party: game.teamMembers()) { outgoing in
                    game.swapPartyMember(outgoing, for: incoming)
                    swapping = nil
                } onCancel: {
                    swapping = nil
                }
                .padding(.top, 32)
            }
        }
    }
}

/// The Box's order. A click opens the list of orders (BoxOrderMenu); there are no
/// right-click menus in the Box. Also on the party's "Add from Box" list.
struct BoxOrderButton: View {
    let order: BoxOrder
    @Binding var isOpen: Bool
    /// Just the icon (the order is in the tooltip and, gold, in the list).
    var compact = false

    var body: some View {
        Button { isOpen.toggle() } label: {
            if compact {
                Image(systemName: "arrow.up.arrow.down").imageScale(.small)
            } else {
                Label(order.label, systemImage: "arrow.up.arrow.down")
                    .labelStyle(CompactIconLabelStyle())
            }
        }
        .buttonStyle(PokeMiniButtonStyle())
        .help("Order: \(order.label), \(order.detail)")
    }
}

/// The orders, in a game menu of two columns (ten in one column ran past the
/// Box); the current one in gold, and the last line says what the one under the
/// pointer does.
struct BoxOrderMenu: View {
    let order: BoxOrder
    /// The orders offered (the party's "Add from Box" list has no use for Party).
    var options: [BoxOrder] = BoxOrder.allCases
    let onPick: (BoxOrder) -> Void
    @State private var pointed: BoxOrder?

    var body: some View {
        let detail = (pointed ?? order).detail
        VStack(alignment: .leading, spacing: 3) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 2), GridItem(.flexible(), spacing: 2)], spacing: 0) {
                ForEach(options) { option in
                    Button(option.label) { onPick(option) }
                        .buttonStyle(PokeMenuItemStyle(size: 10.5, color: option == order ? PokeUI.gold : PokeUI.text))
                        .onHover { inside in
                            if inside { pointed = option } else if pointed == option { pointed = nil }
                        }
                }
            }
            Rectangle().fill(PokeUI.frame.opacity(0.15)).frame(height: 1)
            Text(detail.prefix(1).uppercased() + detail.dropFirst())
                .font(.poke(8.5)).foregroundStyle(PokeUI.dim)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 5)
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .frame(width: 214)
        .pokeWindow()
        .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
    }
}

/// Withdrawing into a full party, like the games: your party, to pick who goes to
/// the Box. The newcomer takes that place. The partner stays (and so does anyone
/// away on an expedition).
private struct PartySwapPanel: View {
    let incoming: OwnedPokemon
    let party: [OwnedPokemon]
    let onPick: (OwnedPokemon) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top, spacing: 6) {
                Text("Your party is full. Who goes to the Box so \(incoming.displayName) can join?")
                    .font(.poke(9.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Cancel", action: onCancel)
                    .buttonStyle(PokeMiniButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                ForEach(party, id: \.uuid) { mon in
                    let stays = mon.isActive || mon.expeditionID != nil
                    Button { onPick(mon) } label: {
                        HStack(spacing: 2) {
                            PokemonIcon(pokemonID: mon.pokemonID, spritePath: mon.spriteLocalPath, scale: 0.75)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(mon.displayName).font(.poke(8.5)).foregroundStyle(PokeUI.text)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                Text(mon.isActive ? "Partner" : "Lv \(mon.level)").font(.poke(8))
                                    .foregroundStyle(mon.isActive ? PokeUI.gold : PokeUI.dim)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .buttonStyle(SwapSlotStyle())
                    .disabled(stays)
                    .help(mon.isActive ? "Your partner stays in the party"
                          : mon.expeditionID != nil ? "Away on an expedition"
                          : "\(mon.displayName) goes to the Box, \(incoming.displayName) takes its place")
                }
            }
        }
        .padding(8)
        .frame(width: 300)
        .pokeWindow()
        .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
    }
}

/// A party slot in the swap panel: lights up with the ▶ cursor on hover.
private struct SwapSlotStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Slot(configuration: configuration)
    }

    private struct Slot: View {
        @Environment(\.isEnabled) private var isEnabled
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false

        var body: some View {
            let active = (hovering || configuration.isPressed) && isEnabled
            configuration.label
                .padding(.horizontal, 4)
                .frame(height: 32)
                .background(RoundedRectangle(cornerRadius: 4).fill(active ? PokeUI.red.opacity(0.35) : PokeUI.panelAlt))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(PokeUI.frame.opacity(active ? 1 : 0.3), lineWidth: 1))
                .overlay(alignment: .leading) { if active { PokeArrow(size: 6).offset(x: -5) } }
                .opacity(isEnabled ? 1 : 0.4)
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
        }
    }
}

/// A Box slot: the Pokémon's small menu icon (the games' Box look), with markers
/// for party / favorite / shiny.
private struct BoxSlot: View {
    let mon: OwnedPokemon
    let selected: Bool
    let height: CGFloat

    var body: some View {
        ZStack {
            if selected {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.14))
                RoundedRectangle(cornerRadius: 4).strokeBorder(PokeUI.frame, lineWidth: 2)
            }
            PokemonIcon(pokemonID: mon.pokemonID, spritePath: mon.spriteLocalPath,
                        scale: min(1, max(0.6, (height - 2) / PokemonIconArt.pixelSize.height)))
                .offset(y: selected ? -1 : 0)
        }
        .frame(height: height)
        .overlay(alignment: .topLeading) {
            if mon.inTeam { PokeballView(size: 6).padding(2).help("In your party") }
        }
        .overlay(alignment: .topTrailing) {
            if mon.favorite { Image(systemName: "star.fill").font(.system(size: 6)).foregroundStyle(PokeUI.gold).padding(2) }
        }
        .overlay(alignment: .bottomTrailing) {
            if mon.isShiny { ShinyStar().fill(PokeUI.gold).frame(width: 6, height: 6).padding(2) }
        }
        .overlay(alignment: .leading) {
            if selected { PokeArrow(size: 7).offset(x: -4) }
        }
        .contentShape(Rectangle())
        .help(mon.displayName)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: selected)
    }
}

/// Box wallpapers: each box gets its own flat, dark theme with a Poké Ball
/// pattern — like the games' Forest / City / Desert… wallpapers.
struct BoxWallpaper: View {
    struct Theme {
        let base: Color
        let banner: Color

        static let all: [Theme] = [
            Theme(base: Color(hex: 0x1C3526), banner: Color(hex: 0x2F6B45)), // forest
            Theme(base: Color(hex: 0x172B40), banner: Color(hex: 0x2B5C8C)), // seafloor
            Theme(base: Color(hex: 0x382D1B), banner: Color(hex: 0x7A5C2C)), // desert
            Theme(base: Color(hex: 0x3A1D1D), banner: Color(hex: 0x8A3328)), // volcano
            Theme(base: Color(hex: 0x252A33), banner: Color(hex: 0x56606F)), // city
            Theme(base: Color(hex: 0x2A2138), banner: Color(hex: 0x5E4580)), // cave
        ]

        static func forBox(_ index: Int) -> Theme { all[index % all.count] }
    }

    var theme: Theme = Theme.all[0]

    var body: some View {
        ZStack {
            theme.base
            Canvas { context, size in
                let step: CGFloat = 24
                var y: CGFloat = 0
                var row = 0
                while y < size.height + step {
                    var x: CGFloat = row.isMultiple(of: 2) ? 0 : step / 2
                    while x < size.width + step {
                        let rect = CGRect(x: x - 6, y: y - 6, width: 12, height: 12)
                        context.stroke(PokeballOutline().path(in: rect), with: .color(.white.opacity(0.07)), lineWidth: 1)
                        x += step
                    }
                    y += step
                    row += 1
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The selected Pokémon, like the games' Box preview: name and level, the
/// sprite on its stage, types, then a command menu with the ▶ cursor.
private struct BoxPreviewPanel: View {
    @EnvironmentObject var game: GameStore
    let mon: OwnedPokemon?
    let onSummary: (OwnedPokemon) -> Void
    /// Box → party (BoxView asks who goes to the Box when the party is full).
    let onWithdraw: (OwnedPokemon) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let mon {
                HStack(spacing: 4) {
                    Text(mon.displayName).font(.poke(13)).foregroundStyle(PokeUI.text).pokeTextShadow()
                        .lineLimit(1).minimumScaleFactor(0.7)
                    if mon.isShiny { ShinyStar().fill(PokeUI.gold).frame(width: 8, height: 8) }
                    let regions = game.championRegions(of: mon)
                    if !regions.isEmpty { ChampionRibbon(regions: regions, size: 11) }
                    Spacer(minLength: 2)
                    LevelText(level: mon.level, size: 11.5)
                }
                PokemonStage(path: mon.spriteLocalPath, types: mon.types, size: 50)
                    .frame(maxWidth: .infinity)
                    // No. (and "in party") and the favorite star ride on the stage's top
                    // corners, so the commands keep their room.
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(String(format: "No.%03d", mon.speciesID)).font(.poke(9)).foregroundStyle(PokeUI.dim)
                            if mon.inTeam && !mon.isActive {
                                Text("IN PARTY").font(.poke(8)).foregroundStyle(PokeUI.gold)
                            }
                        }
                    }
                    .overlay(alignment: .topTrailing) {
                        Button { game.toggleFavorite(mon) } label: {
                            Image(systemName: mon.favorite ? "star.fill" : "star")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(mon.favorite ? PokeUI.gold : PokeUI.dim)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(mon.favorite ? "Unmark favorite" : "Mark as favorite")
                        .help(mon.favorite ? "Unmark" : "Mark as favorite (protects it from transfer)")
                    }
                HStack(spacing: 3) {
                    ForEach(mon.types, id: \.self) { TypeChip(type: $0) }
                    Spacer(minLength: 0)
                    if mon.prestige > 0 {
                        HStack(spacing: 1) {
                            Image(systemName: "star.fill").font(.system(size: 7, weight: .bold))
                            Text("\(mon.prestige)").font(.poke(9))
                        }
                        .foregroundStyle(PokeUI.gold)
                    }
                }
                Rectangle().fill(PokeUI.frame.opacity(0.15)).frame(height: 1).padding(.vertical, 1)
                commands(mon)
            } else {
                Spacer()
                Text("Your Box is empty.\nWild Pokémon appear as you stay productive.")
                    .font(.poke(10)).foregroundStyle(PokeUI.dim).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer()
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxHeight: .infinity, alignment: .top)
        .pokeWindow()
    }

    @ViewBuilder
    private func commands(_ mon: OwnedPokemon) -> some View {
        VStack(spacing: 0) {
            Button("Summary") { onSummary(mon) }
                .buttonStyle(PokeMenuItemStyle())
                .help("See its info, stats and moves")
            if mon.isActive {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill").font(.system(size: 8)).foregroundStyle(PokeUI.gold)
                    Text("Your partner").font(.poke(11)).foregroundStyle(PokeUI.gold).pokeTextShadow()
                    Spacer()
                }
                .padding(.leading, 6).frame(height: 18)
            } else if mon.inTeam {
                // In the party: it can become the partner, or go back to the Box.
                Button("Make Partner") { game.setActive(mon) }
                    .buttonStyle(PokeMenuItemStyle())
                    .help("Make it the Pokémon that lives in your notch")
                Button("Deposit") { game.setInTeam(mon, false) }
                    .buttonStyle(PokeMenuItemStyle())
                    .disabled(mon.expeditionID != nil)
                    .help(mon.expeditionID != nil ? "It's away on an expedition" : "Send it from your party to the Box")
            } else {
                Button("Withdraw") { onWithdraw(mon) }
                    .buttonStyle(PokeMenuItemStyle())
                    .help(game.isTeamFull ? "Your party is full: pick who goes to the Box in its place"
                                          : "Add it to your party")
            }
            if mon.level < LevelService().maxLevel {
                Button { game.feedCandy(mon) } label: {
                    HStack(spacing: 4) {
                        Text("Give Candy")
                        Spacer(minLength: 2)
                        Text("×\(game.feedCost(mon))").font(.poke(9))
                        CandyIcon(size: 8)
                    }
                }
                .buttonStyle(PokeMenuItemStyle())
                .disabled(!game.canFeed(mon))
                .help("+1 level for \(game.feedCost(mon)) candy (you have \(game.candy))")
            } else {
                Button("Prestige") { game.prestige(mon) }
                    .buttonStyle(PokeMenuItemStyle(color: PokeUI.gold))
                    .help("Start over at Lv. 1 for a prestige star (+1% XP each)")
            }
            if game.canTransfer(mon) {
                Button { game.transfer(mon) } label: {
                    HStack(spacing: 4) {
                        Text("Transfer")
                        Spacer(minLength: 2)
                        Text("+\(CandyRules.transferValue(level: mon.level))").font(.poke(9))
                        CandyIcon(size: 8)
                    }
                }
                .buttonStyle(PokeMenuItemStyle(color: Color(hex: 0xF19A8C)))
                .help("Send it to the professor for \(CandyRules.transferValue(level: mon.level)) candy")
            }
        }
    }
}

struct FeedCandyButton: View {
    let cost: Int
    let enabled: Bool
    var compact: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                CandyIcon(size: compact ? 9 : 11)
                Text(compact ? "+1 · \(cost)" : "Feed candy · +1 Lv (\(cost))")
            }
            .lineLimit(1)
            .fixedSize()
        }
        .buttonStyle(GameButtonStyle(tint: PokeColors.primary, prominent: false, compact: true))
        .disabled(!enabled)
        .help(enabled ? "Spend \(cost) candy to give +1 level"
                      : "Needs \(cost) candy — earn it from daily tasks, gym and raid wins, and Box transfers")
    }
}

/// Icon + text tightly packed (e.g. a prestige star with its count).
struct CompactIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 1) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}
