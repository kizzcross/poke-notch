//
//  BoxOrder.swift
//  PokeNotch
//
//  The orders the PC Box can be in: the National Dex (the games' order), your
//  party first, and a few that help find one Pokémon in a big Box (legendaries,
//  mythicals or starters first, as the rotations count them). Ties keep the Dex
//  order.
//

import Foundation

enum BoxOrder: String, CaseIterable, Identifiable {
    case dex, party, level, newest, name, type, favorites, legendary, mythical, starter

    var id: String { rawValue }

    /// The button's word.
    var label: String {
        switch self {
        case .dex: "No."
        case .party: "Party"
        case .level: "Level"
        case .newest: "Newest"
        case .name: "Name"
        case .type: "Type"
        case .favorites: "Favorites"
        case .legendary: "Legends"
        case .mythical: "Mythicals"
        case .starter: "Starters"
        }
    }

    /// What the order is, for the button's tooltip and its menu.
    var detail: String {
        switch self {
        case .dex: "National Dex number"
        case .party: "your party first"
        case .level: "highest level first"
        case .newest: "last caught first"
        case .name: "name, A to Z"
        case .type: "by type, Normal to Fairy"
        case .favorites: "favorites first"
        case .legendary: "legendaries first"
        case .mythical: "mythicals first"
        case .starter: "starters and their evolutions first"
        }
    }

    /// The order after this one (the button steps through them).
    var next: BoxOrder {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// `mons` in this order. They should come in Dex order (`ownedInDexOrder`),
    /// which then settles every tie. `party`: your party's ids in party order.
    func apply(_ mons: [OwnedPokemon], party: [UUID] = []) -> [OwnedPokemon] {
        guard self != .dex else { return mons }
        let place = Dictionary(party.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return mons.enumerated()
            .sorted { a, b in
                switch compare(a.element, b.element, place: place) {
                case .orderedAscending: true
                case .orderedDescending: false
                case .orderedSame: a.offset < b.offset
                }
            }
            .map(\.element)
    }

    private func compare(_ a: OwnedPokemon, _ b: OwnedPokemon, place: [UUID: Int]) -> ComparisonResult {
        switch self {
        case .dex:
            return .orderedSame
        case .party:
            return Self.compare(place[a.uuid] ?? Int.max, place[b.uuid] ?? Int.max)
        case .level:
            return Self.compare(b.level, a.level)
        case .newest:
            return Self.compare(b.acquiredAt, a.acquiredAt)
        case .name:
            return a.displayName.localizedStandardCompare(b.displayName)
        case .type:
            let first = Self.compare(Self.typeRank(a.types.first), Self.typeRank(b.types.first))
            guard first == .orderedSame else { return first }
            // Pure types before dual types, then by the second type.
            return Self.compare(Self.typeRank(a.types.dropFirst().first, missing: -1),
                                Self.typeRank(b.types.dropFirst().first, missing: -1))
        case .favorites:
            return Self.compare(b.favorite ? 1 : 0, a.favorite ? 1 : 0)
        case .legendary:
            return Self.first(a, b, in: .legendary)
        case .mythical:
            return Self.first(a, b, in: .mythical)
        case .starter:
            return Self.first(a, b, in: .starter)
        }
    }

    /// The group's Pokémon before the rest (the same groups the rotations count).
    private static func first(_ a: OwnedPokemon, _ b: OwnedPokemon, in group: RotationGroup) -> ComparisonResult {
        compare(RotationRules.belongs(a.speciesID, to: group) ? 0 : 1,
                RotationRules.belongs(b.speciesID, to: group) ? 0 : 1)
    }

    private static func compare<T: Comparable>(_ x: T, _ y: T) -> ComparisonResult {
        x < y ? .orderedAscending : (x > y ? .orderedDescending : .orderedSame)
    }

    /// A type's place in the games' type order (Normal, Fire, Water…).
    private static func typeRank(_ type: String?, missing: Int = TypeChart.allTypes.count) -> Int {
        guard let type else { return missing }
        return TypeChart.allTypes.firstIndex(of: type) ?? TypeChart.allTypes.count
    }
}

/// The Box's type filter (the type bar under the slots): only the Pokémon with
/// that type, as their first type or their second, in the Box's order.
enum BoxTypeFilter {
    /// `mons` that have `type`; all of them when there's no type.
    static func apply(_ mons: [OwnedPokemon], type: String?) -> [OwnedPokemon] {
        guard let type = type?.lowercased() else { return mons }
        return mons.filter { mon in mon.types.contains { $0.lowercased() == type } }
    }

    /// How many of `mons` have each type. A dual type counts for both of its types.
    static func counts(_ mons: [OwnedPokemon]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for mon in mons {
            for type in Set(mon.types.map { $0.lowercased() }) { counts[type, default: 0] += 1 }
        }
        return counts
    }
}
