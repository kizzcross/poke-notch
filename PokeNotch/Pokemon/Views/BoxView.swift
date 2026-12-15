//
//  BoxView.swift
//  PokeNotch
//
//  The PC Box, laid out like the games: on the left the selected Pokémon (name,
//  level, No., sprite, types) with a command menu (Withdraw or Deposit, Make
//  Partner, Give Candy, Transfer); on the right the box itself — the "◀ BOX 1 ▶"
//  plate over a wallpaper and 30 slots (6×5) of the games' small icons, in National
//  Dex order or another one you pick (BoxOrder: party first, level, newest, name,
//  type, favorites, legendaries, mythicals, starters). Under the slots, the type
//  bar: the 18 types' round icons; a click shows only that type's Pokémon and tints
//  the Box in its color, a second click shows them all again.
//
//  The party moves like the games' Move Pokémon: the Party button swaps the left
//  panel for the party tray, a click picks a Pokémon up (it follows the pointer)
//  and the next click lets go of it (GameStore.letGo): on another Pokémon the two
//  swap, on a free party slot it joins, on the Box it goes back to the Box.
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
    /// The type the Box shows (nil: every type), picked on the type bar.
    @State private var typeFilter: String?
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
    /// The party tray is out in place of the preview panel (the games' Party
    /// Pokémon button): clicks pick Pokémon up and let go of them.
    @State private var showParty = false
    /// The Pokémon in the hand.
    @State private var held: UUID?
    /// Why the hand couldn't let go ("… is your partner and stays in the party.").
    @State private var handNote: String?
    /// Where the pointer is, for the Pokémon in the hand to follow. Its own object,
    /// so a moving pointer redraws the held Pokémon and not the whole Box.
    @State private var hand = PCHand()

    var body: some View {
        let all = order.apply(game.ownedInDexOrder(), party: game.teamMembers().map(\.uuid))
        let filtered = shown(all)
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
                let heldMon = held.flatMap { id in all.first { $0.uuid == id } }
                HStack(alignment: .top, spacing: 6) {
                    Group {
                        if showParty {
                            PartyTray(party: game.teamMembers(), held: heldMon, note: handNote,
                                      onSlot: tapParty, onSpace: tapPartySpace, onToBox: tapBoxSpace) {
                                // Esc / the button: put back what's in the hand, else put the party away.
                                if held != nil { held = nil; handNote = nil } else { closeTray() }
                            }
                        } else {
                            BoxPreviewPanel(mon: selected, onSummary: { summaryFor = $0.uuid }, onWithdraw: withdraw)
                        }
                    }
                    .frame(width: 184)
                    boxWindow(slice, selected: selected, box: box, boxCount: boxCount,
                              typeCounts: BoxTypeFilter.counts(all))
                }
                .overlay { HeldPokemonCursor(hand: hand, mon: heldMon) }
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): hand.point = point
                    case .ended: hand.point = nil
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: query) { _, _ in boxIndex = 0 }
        // A new order keeps the selected Pokémon in sight: open the box it moved to.
        .onChange(of: orderRaw) { _, _ in
            let filtered = shown(order.apply(game.ownedInDexOrder(), party: game.teamMembers().map(\.uuid)))
            boxIndex = (filtered.firstIndex { $0.uuid == selectedID } ?? 0) / Self.perBox
        }
        // A new type keeps the selected Pokémon if it has that type, else picks the
        // first one shown.
        .onChange(of: typeFilter) { _, _ in
            showOrders = false
            let filtered = shown(order.apply(game.ownedInDexOrder(), party: game.teamMembers().map(\.uuid)))
            if let index = filtered.firstIndex(where: { $0.uuid == selectedID }) {
                boxIndex = index / Self.perBox
            } else {
                boxIndex = 0
                if !showParty { selectedID = filtered.first?.uuid }
            }
        }
        .confirmationDialog(transferTitle, isPresented: $confirmTransfer) {
            Button("Transfer", role: .destructive) { game.transferAllDuplicates() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your best copy of each species, team members, favorites and shinies are kept.")
        }
    }

    /// What the Box shows: `ordered` cut down to the type picked and the search.
    private func shown(_ ordered: [OwnedPokemon]) -> [OwnedPokemon] {
        TeamRosterFilter.apply(BoxTypeFilter.apply(ordered, type: typeFilter), query: query)
    }

    /// Box → party. Into a full party it comes out in the hand, with the party
    /// tray open: the click on a party member says who goes to the Box.
    private func withdraw(_ mon: OwnedPokemon) {
        showOrders = false
        if game.isTeamFull {
            showParty = true
            held = mon.uuid
            handNote = "Your party is full. Click the one that goes to the Box so \(mon.displayName) can join."
        } else {
            game.setInTeam(mon, true)
        }
    }

    // MARK: The hand

    private var heldPokemon: OwnedPokemon? {
        held.flatMap { id in game.allOwned().first { $0.uuid == id } }
    }

    private func toggleParty() {
        showOrders = false
        if showParty { closeTray() } else { showParty = true }
    }

    private func closeTray() {
        showParty = false
        held = nil
        handNote = nil
    }

    private func pickUp(_ mon: OwnedPokemon) {
        held = mon.uuid
        selectedID = mon.uuid
        handNote = nil
    }

    /// A click on a Box slot: select it, or (party tray out) pick it up / let go on it.
    private func tapBox(_ mon: OwnedPokemon) {
        showOrders = false
        guard showParty else { selectedID = mon.uuid; return }
        if let heldMon = heldPokemon {
            letGo(game.letGo(heldMon, on: mon, toParty: false))
        } else {
            pickUp(mon)
        }
    }

    /// A click on the Box away from any Pokémon: a party member goes to the Box.
    private func tapBoxSpace() {
        showOrders = false
        guard showParty, let heldMon = heldPokemon else { return }
        letGo(game.letGo(heldMon, on: nil, toParty: false))
    }

    private func tapParty(_ mon: OwnedPokemon) {
        if let heldMon = heldPokemon {
            letGo(game.letGo(heldMon, on: mon, toParty: true))
        } else {
            pickUp(mon)
        }
    }

    private func tapPartySpace() {
        guard let heldMon = heldPokemon else { return }
        letGo(game.letGo(heldMon, on: nil, toParty: true))
    }

    private func letGo(_ result: GameStore.PCHandResult) {
        switch result {
        case .placed, .putBack:
            held = nil
            handNote = nil
        case .refused(let why):
            handNote = why
        }
    }

    /// What an empty Box says.
    private var emptyLine: String {
        let kind = typeFilter.map { "\($0.capitalized)-type " } ?? ""
        if !query.isEmpty { return "No \(kind)Pokémon match “\(query)”." }
        return kind.isEmpty ? "This Box is empty." : "No \(kind)Pokémon here."
    }

    private var transferTitle: String {
        let dupes = game.transferableDuplicates()
        return "Transfer \(dupes.count) duplicates for \(dupes.reduce(0) { $0 + CandyRules.transferValue(level: $1.level) }) candy?"
    }

    // MARK: Box window

    private func boxWindow(_ slice: [OwnedPokemon], selected: OwnedPokemon?, box: Int, boxCount: Int,
                           typeCounts: [String: Int]) -> some View {
        // A type picked: the Box takes its color, and the plate its name.
        let wallpaper = typeFilter.map(BoxWallpaper.Theme.forType) ?? BoxWallpaper.Theme.forBox(box)
        let dupes = game.transferableDuplicates().count
        return VStack(spacing: 0) {
            // ◀ BOX 1 ▶ like every page plate in the app (◀ FIRE 1/2 ▶ with a type
            // picked); order, search and dupes on the right.
            HStack(spacing: 6) {
                PokePagePlate(title: typeFilter?.uppercased() ?? "BOX \(box + 1)",
                              detail: typeFilter == nil ? "/\(boxCount)" : (boxCount > 1 ? "\(box + 1)/\(boxCount)" : nil),
                              accent: wallpaper.banner, width: 104,
                              onPrevious: { boxIndex = (box - 1 + boxCount) % boxCount; showOrders = false },
                              onNext: { boxIndex = (box + 1) % boxCount; showOrders = false })
                Button("Party", action: toggleParty)
                    .buttonStyle(PokeMiniButtonStyle())
                    .help(showParty ? "Put the party away" : "Take out your party, to move Pokémon between it and the Box")
                Spacer(minLength: 2)
                // Just the icon when the Dupes button needs the room.
                BoxOrderButton(order: order, isOpen: $showOrders, compact: dupes > 0)
                // The search gives up some width when the Dupes button is there.
                SearchField(text: $query, prompt: "Name or #")
                    .frame(minWidth: 48, maxWidth: 96)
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
                // Top 4, bottom 3 (the type bar is under the last row).
                let rowHeight = floor((geo.size.height - 7 - spacing * CGFloat(Self.rows - 1)) / CGFloat(Self.rows))
                let columns = Array(repeating: GridItem(.flexible(), spacing: spacing), count: Self.columns)
                LazyVGrid(columns: columns, spacing: spacing) {
                    ForEach(0..<Self.perBox, id: \.self) { index in
                        if index < slice.count {
                            let mon = slice[index]
                            BoxSlot(mon: mon, selected: mon.uuid == selected?.uuid, lifted: mon.uuid == held,
                                    pointing: showParty, height: rowHeight)
                                .accessibilityElement()
                                .accessibilityLabel("\(mon.displayName), level \(mon.level)\(mon.isShiny ? ", shiny" : "")\(mon.inTeam ? ", in team" : "")")
                                .accessibilityAddTraits(mon.uuid == selected?.uuid ? [.isButton, .isSelected] : .isButton)
                                // One tap only: a double-tap gesture made every click wait.
                                // Everything you can do with it is in the panel on the left
                                // (no right-click menu).
                                .onTapGesture { tapBox(mon) }
                        } else {
                            Color.clear.frame(height: rowHeight)
                                .contentShape(Rectangle())
                                .onTapGesture(perform: tapBoxSpace)
                        }
                    }
                }
                .padding(.horizontal, 6).padding(.top, 4)
            }
            // Between the slots counts as the Box too.
            .background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: tapBoxSpace) }
            .pointerStyle(showParty ? (held == nil ? .grabIdle : .grabActive) : nil)
            .overlay {
                if slice.isEmpty {
                    Text(emptyLine)
                        .font(.poke(10)).foregroundStyle(PokeUI.text).pokeTextShadow()
                }
            }

            BoxTypeBar(counts: typeCounts, selection: $typeFilter)
        }
        .frame(maxHeight: .infinity)
        .background(BoxWallpaper(theme: wallpaper))
        .pokeWindow(fill: .clear, radius: 7)
        .animation(.easeOut(duration: 0.15), value: typeFilter)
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

/// Where the pointer is over the Box, for the Pokémon in the hand to follow.
@Observable
final class PCHand {
    var point: CGPoint?
}

/// The Pokémon in the hand, just under the pointer (the grab cursor holds it).
private struct HeldPokemonCursor: View {
    let hand: PCHand
    let mon: OwnedPokemon?

    var body: some View {
        GeometryReader { _ in
            if let mon, let point = hand.point {
                PokemonIcon(pokemonID: mon.pokemonID, spritePath: mon.spriteLocalPath, scale: 0.9)
                    .shadow(color: .black.opacity(0.55), radius: 2, y: 2)
                    .position(x: point.x + 2, y: point.y + 13)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The party tray, like the games' Party Pokémon: your six in two columns. A
/// click picks one up; the next click lets go of it, here or in the Box.
private struct PartyTray: View {
    let party: [OwnedPokemon]
    let held: OwnedPokemon?
    /// Why the hand couldn't let go, if it couldn't.
    let note: String?
    let onSlot: (OwnedPokemon) -> Void
    let onSpace: () -> Void
    let onToBox: () -> Void
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("PARTY").font(.poke(12.5)).foregroundStyle(PokeUI.text).pokeTextShadow()
                Text("\(party.count)/\(GameStore.maxPartySize)").font(.poke(9)).foregroundStyle(PokeUI.dim)
                Spacer(minLength: 2)
                Button(held == nil ? "Done" : "Put back", action: onBack)
                    .buttonStyle(PokeMiniButtonStyle())
                    .keyboardShortcut(.cancelAction)
                    .help(held == nil ? "Put the party away" : "Put \(held?.displayName ?? "it") back where it was")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 2), spacing: 4) {
                ForEach(0..<GameStore.maxPartySize, id: \.self) { index in
                    if index < party.count {
                        let mon = party[index]
                        Button { onSlot(mon) } label: {
                            TraySlotLabel(mon: mon, lifted: mon.uuid == held?.uuid)
                        }
                        .buttonStyle(TraySlotStyle())
                        .accessibilityLabel("\(mon.displayName), level \(mon.level)\(mon.isActive ? ", partner" : "")")
                    } else {
                        Button(action: onSpace) {
                            PokeballOutline().stroke(PokeUI.frame.opacity(0.25), lineWidth: 1)
                                .frame(width: 12, height: 12)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(TraySlotStyle(empty: true))
                        .accessibilityLabel("Free party slot")
                    }
                }
            }
            .pointerStyle(held == nil ? .grabIdle : .grabActive)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 4) {
                Text(note ?? hint)
                    .font(.poke(9)).foregroundStyle(note == nil ? PokeUI.dim : PokeUI.gold)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let held, held.inTeam {
                    Button("To Box", action: onToBox)
                        .buttonStyle(PokeMiniButtonStyle())
                        .help("Send \(held.displayName) to the Box")
                }
            }
        }
        .padding(.horizontal, 9).padding(.vertical, 7)
        .frame(maxHeight: .infinity, alignment: .top)
        .pokeWindow()
    }

    private var hint: String {
        guard let held else { return "Click a Pokémon to pick it up." }
        return "Holding \(held.displayName). Click where it goes."
    }
}

/// A party member in the tray: its icon, name and level (a heart for the partner).
private struct TraySlotLabel: View {
    let mon: OwnedPokemon
    /// Up in the hand: only its shadow stays.
    let lifted: Bool

    var body: some View {
        HStack(spacing: 1) {
            PokemonIcon(pokemonID: mon.pokemonID, spritePath: mon.spriteLocalPath, scale: 0.75)
                .opacity(lifted ? 0.25 : 1)
            VStack(alignment: .leading, spacing: 1) {
                Text(mon.displayName).font(.poke(8.5)).foregroundStyle(PokeUI.text)
                    .lineLimit(1).minimumScaleFactor(0.65)
                HStack(spacing: 2) {
                    LevelText(level: mon.level, size: 8)
                    if mon.isActive {
                        Image(systemName: "heart.fill").font(.system(size: 6.5)).foregroundStyle(PokeUI.gold)
                    }
                }
            }
            .opacity(lifted ? 0.4 : 1)
            Spacer(minLength: 0)
        }
    }
}

/// A tray slot: lights up with the ▶ cursor under the pointer.
private struct TraySlotStyle: ButtonStyle {
    var empty = false

    func makeBody(configuration: Configuration) -> some View {
        Slot(configuration: configuration, empty: empty)
    }

    private struct Slot: View {
        let configuration: ButtonStyleConfiguration
        let empty: Bool
        @State private var hovering = false

        var body: some View {
            let active = hovering || configuration.isPressed
            configuration.label
                .padding(.horizontal, 3)
                .frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 4)
                    .fill(active ? PokeUI.red.opacity(0.35) : (empty ? PokeUI.ink.opacity(0.35) : PokeUI.panelAlt)))
                .overlay(RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(PokeUI.frame.opacity(active ? 1 : 0.3), style: StrokeStyle(lineWidth: 1, dash: empty && !active ? [3, 2] : [])))
                .overlay(alignment: .leading) { if active { PokeArrow(size: 6).offset(x: -5) } }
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
    /// Up in the hand: only a faint copy stays in its slot.
    var lifted = false
    /// The party tray is out: the cursor follows the pointer, not the selection.
    var pointing = false
    let height: CGFloat
    @State private var hovering = false

    var body: some View {
        let lit = pointing ? hovering : selected
        ZStack {
            if lit {
                RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.14))
                RoundedRectangle(cornerRadius: 4).strokeBorder(PokeUI.frame, lineWidth: 2)
            }
            PokemonIcon(pokemonID: mon.pokemonID, spritePath: mon.spriteLocalPath,
                        scale: min(1, max(0.6, (height - 2) / PokemonIconArt.pixelSize.height)))
                .offset(y: lit ? -1 : 0)
                .opacity(lifted ? 0.25 : 1)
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
            if lit { PokeArrow(size: 7).offset(x: -4) }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .help(mon.displayName)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: lit)
    }
}

/// The type bar under the Box's slots: the 18 types' round icons (HOME / Scarlet
/// & Violet), in the games' order, always in the same place. A click shows only
/// that type's Pokémon; a click on the picked one shows them all again. Types you
/// have none of are faded.
private struct BoxTypeBar: View {
    let counts: [String: Int]
    @Binding var selection: String?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TypeChart.allTypes, id: \.self) { type in
                BoxTypeButton(type: type, count: counts[type] ?? 0, picked: selection == type,
                              faded: selection != nil && selection != type) {
                    selection = selection == type ? nil : type
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 3)   // the window's frame
        .frame(height: 24)
        .background(PokeUI.ink.opacity(0.45))
    }
}

/// One type on the type bar.
private struct BoxTypeButton: View {
    let type: String
    let count: Int
    let picked: Bool
    /// Another type is picked.
    let faded: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let none = count == 0 && !picked
        Button(action: action) {
            ZStack {
                Circle().fill(TypeArt.color(type))
                TypeGlyph(type: type, size: 9)
                    .shadow(color: .black.opacity(0.18), radius: 0.5, y: 0.5)
            }
            .frame(width: 14, height: 14)
            // The picked one: the white ring of the games' cursor.
            .padding(2)
            .overlay { if picked { Circle().strokeBorder(PokeUI.frame, lineWidth: 1.5) } }
            .scaleEffect(picked ? 1.1 : (hovering && !none ? 1.15 : 1))
            .opacity(none ? 0.2 : (faded && !hovering ? 0.4 : 1))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(none)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(picked ? .isSelected : [])
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hovering)
    }

    private var help: String {
        let name = type.capitalized
        if picked { return "\(name): \(count). Click again to show every type." }
        if count == 0 { return "No \(name)-type Pokémon yet" }
        return "\(name): \(count) Pokémon"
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

        /// A type's own wallpaper: its color, darkened like the others.
        static func forType(_ type: String) -> Theme {
            let color = TypeArt.color(type)
            return Theme(base: color.mix(with: .black, by: 0.72), banner: color.mix(with: .black, by: 0.2))
        }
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
    /// Box → party (into a full party it comes out in the hand, with the tray open).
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
                    .help(game.isTeamFull ? "Your party is full: it comes out in your hand, to drop on the one that goes to the Box"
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
