//
//  LegendaryClock.swift
//  PokeNotch
//
//  How often wild legendaries come. They're meant to be an event, so:
//   • after one appears they rest for a week: no surprise or milestone one, no
//     legendary reward roll (a guaranteed legendary reward still comes);
//   • the sure one (the "milestone") comes after 20,000 EXP of work since the last
//     one: typing, commits, pull requests, quests. Battle and candy EXP don't count,
//     since six team members each earn it in every battle;
//   • an ordinary wild Pokémon is a legendary 1% of the time.
//  They also wait for eight badges (WildProgress.legendariesUnlocked).
//
//  Pure value logic — unit tested.
//

import Foundation

nonisolated struct LegendaryClock: Codable, Sendable, Equatable {
    /// When the last wild legendary appeared (nil = none yet).
    var lastAt: Date?
    /// Your work EXP then (XPService.workXP).
    var workMark = 0

    /// Days the wild legendaries rest after one appears.
    static let restDays = 7
    /// Work EXP after the last one that brings the next for sure.
    static let milestoneWorkXP = 20_000
    /// Chance an ordinary wild Pokémon is a legendary (when they're not resting).
    static let surpriseChance = 0.01

    /// Whether the last wild legendary was under `restDays` ago.
    func isResting(now: Date) -> Bool {
        guard let lastAt else { return false }
        return now.timeIntervalSince(lastAt) < Double(Self.restDays) * 86_400
    }

    /// Whether the sure legendary is due: rested, and 20,000 EXP of work since the last.
    func milestoneDue(workXP: Int, now: Date) -> Bool {
        !isResting(now: now) && workXP - workMark >= Self.milestoneWorkXP
    }

    /// A wild legendary appeared: the rest starts, and the work EXP counts from here.
    mutating func met(at now: Date, workXP: Int) {
        lastAt = now
        workMark = workXP
    }
}
