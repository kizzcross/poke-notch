//
//  TeamView.swift
//  PokeNotch
//
//  The Party tab: your six are the star. They're also your League team (party
//  order = battle order), and each one's moves are picked from here (Moves).
//  Managing (add/remove/feed) stays out of the way until you ask for it. What the
//  party's makeup does is up to the rotation (Rotation button).
//

import SwiftUI
import UniformTypeIdentifiers

struct TeamView: View {
    @EnvironmentObject var game: GameStore
    @State private var editing = false

    /// The member whose moves you're picking (replaces the party screen meanwhile).
    @State private var movesFor: UUID?
    /// The member whose Summary is open (replaces the party screen meanwhile).
    @State private var summaryFor: UUID?
    /// The Summary's page, kept while ▲ ▼ steps through the team.
    @State private var summaryPage: PokemonSummaryView.Page = .info
    /// The rotation's rules (replace the party screen meanwhile).
    @State private var showRotation = false

    var body: some View {
        if let id = movesFor, let mon = game.teamMembers().first(where: { $0.uuid == id }) {
            MovePicker(mon: mon) { movesFor = nil }
                .id(mon.uuid)
                .padding(.horizontal, 14)
                .padding(.top, 2)
        } else if let id = summaryFor {
            let team = game.teamMembers()
            if let index = team.firstIndex(where: { $0.uuid == id }) {
                PokemonSummaryView(mon: team[index], page: $summaryPage,
                                   onBack: { summaryFor = nil; summaryPage = .info }) { step in
                    summaryFor = team[(index + step + team.count) % team.count].uuid
                }
                .id(id)
                .padding(.horizontal, 14)
                .padding(.top, 2)
            }
        } else if showRotation {
            RotationScreen { showRotation = false }
                .padding(.horizontal, 14)
                .padding(.top, 2)
        } else {
            party
        }
    }

    private var party: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                PartyScreen(editing: $editing, onMoves: { movesFor = $0.uuid }, onSummary: { summaryFor = $0.uuid },
                            onRotation: { showRotation = true })
                if editing {
                    BenchPicker()
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                NurserySection()
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 12)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: editing)
        }
        // No scroll bar: with a mouse attached macOS reserves its width and the
        // party stops short of the menu's edge. The fade below says it scrolls.
        .scrollIndicators(.never)
        // The list fades out at the bottom (it scrolls on to the eggs)
        // instead of ending on a hard, sliced-off edge.
        .mask {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 8)
            }
        }
    }
}

// MARK: - Roster + add from box

/// A grid cell: a team member or an open slot. Stable ids so
/// SwiftUI diffs cleanly when the counts change (avoids `ForEach(0..<n)` glitches).
struct TeamSlotItem: Identifiable {
    enum Kind { case member(OwnedPokemon); case open }
    let id: String
    let kind: Kind
}

/// Live reorder: hovering a dragged member over another moves it into that spot.
struct TeamReorderDropDelegate: DropDelegate {
    let target: UUID
    @Binding var dragging: UUID?
    let game: GameStore

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            game.moveTeamMember(dragging, to: target)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

/// Shown only while managing the team: pick from the Box.
private struct BenchPicker: View {
    @EnvironmentObject var game: GameStore

    /// Bench cells rendered per "page"; more load as you scroll to the end.
    static let pageSize = 24
    @State private var query = ""
    @State private var visibleCount = pageSize
    /// The same order as the PC Box (one setting for both).
    @AppStorage("box.order") private var orderRaw = BoxOrder.dex.rawValue
    private var order: BoxOrder { BoxOrder(rawValue: orderRaw) ?? .dex }
    @State private var showOrders = false

    var body: some View {
        let team = game.teamMembers()
        // Computed ONCE per render — per-cell calls used to refetch the whole store
        // for every benched Pokémon, which is what made this tab stutter.
        let teamFull = team.count >= GameStore.maxPartySize
        let benched = order.apply(game.ownedInDexOrder()).filter { !$0.inTeam }
        let filtered = TeamRosterFilter.apply(benched, query: query)
        let visible = filtered.prefix(visibleCount)

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                SectionLabel(text: teamFull ? "Team full — remove one to swap" : "Add from Box",
                             icon: "tray.full.fill", color: .secondary)
                Spacer()
                BoxOrderButton(order: order, isOpen: $showOrders)
                SearchField(text: $query, prompt: "Filter by name or #")
                    .frame(maxWidth: 180)
            }
            .onChange(of: query) { _, _ in visibleCount = Self.pageSize }
            .onChange(of: orderRaw) { _, _ in visibleCount = Self.pageSize }

            if filtered.isEmpty {
                Text(benched.isEmpty ? "Every Pokémon you own is on the team." : "No Pokémon match “\(query)”")
                    .font(.poke(10)).foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }

            // A wrapping grid (like the Box) instead of a horizontal scroll — the
            // notch's constant-envelope panel breaks horizontal scrolling, which
            // hid Pokémon past the right edge with no way to reach them.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56), spacing: 6)], spacing: 6) {
                ForEach(visible, id: \.uuid) { mon in
                    let legendary = game.isLegendary(mon)
                    let blocked: String? = teamFull ? "Team full: take one out first" : nil
                    BenchCell(mon: mon, isLegendary: legendary, blockReason: blocked) {
                        game.setInTeam(mon, true)
                    }
                    .onAppear {
                        // Infinite scroll: reaching the last cell loads the next page.
                        if mon.uuid == visible.last?.uuid, visibleCount < filtered.count {
                            visibleCount += Self.pageSize
                        }
                    }
                }
            }
            if visibleCount < filtered.count {
                Button("Show more (\(filtered.count - visibleCount) left)") {
                    visibleCount += Self.pageSize
                }
                .buttonStyle(.gameSecondary(compact: true))
                .frame(maxWidth: .infinity)
            }
        }
        .padding(10)
        .gameTile(tint: PokeColors.primary)
        // The orders drop under the header, over the list.
        .overlay(alignment: .topTrailing) {
            if showOrders {
                BoxOrderMenu(order: order, options: BoxOrder.allCases.filter { $0 != .party }) {
                    orderRaw = $0.rawValue
                    showOrders = false
                }
                .padding(.top, 30).padding(.trailing, 10)
            }
        }
    }
}

/// Name (nickname or species) substring match, or "#25" / "25" for a Dex number.
enum TeamRosterFilter {
    static func apply(_ mons: [OwnedPokemon], query: String) -> [OwnedPokemon] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return mons }
        let digits = q.hasPrefix("#") ? String(q.dropFirst()) : q
        if let number = Int(digits) { return mons.filter { $0.speciesID == number } }
        return mons.filter { $0.displayName.lowercased().contains(q) || $0.name.lowercased().contains(q) }
    }
}

private struct BenchCell: View {
    let mon: OwnedPokemon
    let isLegendary: Bool
    let blockReason: String?
    let onAdd: () -> Void

    var body: some View {
        Button(action: onAdd) {
            VStack(spacing: 1) {
                ZStack(alignment: .topTrailing) {
                    ZStack(alignment: .bottom) {
                        BattlePlatform(color: mon.typeColor, width: 34).offset(y: 3)
                        SpriteImage(path: mon.spriteLocalPath, size: 32, grounded: true)
                    }
                    .frame(maxWidth: .infinity)
                    if isLegendary {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 7))
                            .foregroundStyle(PokeColors.sparkle)
                    }
                }
                Text(mon.displayName).font(.poke(8)).lineLimit(1).minimumScaleFactor(0.7)
                Text("Lv \(mon.level)").font(.poke(7)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(4)
            .gameTile(tint: mon.typeColor, radius: 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(blockReason != nil)
        .opacity(blockReason != nil ? 0.4 : 1)
        .help(blockReason ?? "Add to team")
    }
}

/// A compact search field for the notch (plain TextField + magnifier + clear).
struct SearchField: View {
    @Binding var text: String
    var prompt: String = "Filter"

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass").font(.system(size: 9)).foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.poke(10))
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 9)).foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6).frame(height: 18)
        .background(RoundedRectangle(cornerRadius: 4).fill(PokeUI.ink.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(PokeUI.frame.opacity(0.2), lineWidth: 1))
    }
}

// MARK: - Simple wrapping layout for chips

struct FlowRow: Layout {
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth == .infinity ? x : maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for sub in subviews {
            let size = sub.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX; y += rowHeight + spacing; rowHeight = 0
            }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
