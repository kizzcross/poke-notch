//
//  WorldsCommentary.swift
//  PokeNotch
//
//  The announcer during a World Championship battle: after a turn with something
//  worth shouting about (a trainer down to their last Pokémon, a Mega Evolution, a
//  huge hit, a Pokémon hanging on), one line in the text box. Never the same line
//  twice in a battle, and never two turns in a row. Narration only: the battle
//  itself doesn't change.
//

import Foundation

nonisolated struct WorldsCommentary: Sendable {
    /// What was already said in this battle.
    private(set) var said: Set<String> = []
    /// The last turn had a line: this one stays quiet (unless it's big).
    private var spokeLastTurn = false
    private var hits = 0

    /// After a turn: the announcer's line, or nil. `left` is your side's trainer (nil
    /// when it's you), `right` the other one.
    mutating func line(after events: [BattleEvent], player: [Combatant], opponent: [Combatant],
                       left: String?, right: String) -> String? {
        let line = pick(events, player: player, opponent: opponent, left: left, right: right)
        spokeLastTurn = line != nil
        return line
    }

    private mutating func pick(_ events: [BattleEvent], player: [Combatant], opponent: [Combatant],
                               left: String?, right: String) -> String? {
        let alive = (player: player.filter { !$0.isFainted }.count, opponent: opponent.filter { !$0.isFainted }.count)
        // The battle is over: the result says it all.
        guard alive.player > 0, alive.opponent > 0 else { return nil }
        let fainted = Set(events.compactMap { e -> BattleSide? in
            if case let .faint(side, _) = e { return side }
            return nil
        })

        // Big: always worth a line.
        for side in [BattleSide.opponent, .player] where fainted.contains(side) {
            let count = side == .player ? alive.player : alive.opponent
            guard count == 1, once("last-\(side)") else { continue }
            if side == .player, left == nil { return "You're down to your last Pokémon! Can you turn it around?" }
            return "\(side == .player ? left ?? "" : right) is down to their last Pokémon!"
        }
        if !fainted.isEmpty, alive.player == alive.opponent, once("even-\(alive.player)") {
            return alive.player == 1 ? "It's one against one! Whoever lands the next hit wins!"
                : "It's \(alive.player) against \(alive.player)! Anyone could win this!"
        }
        for event in events {
            switch event {
            case let .megaEvolve(side, _, _, _) where once("mega-\(side)"):
                return "A Mega Evolution at the World Championship! The crowd is on its feet!"
            case let .dynamax(side, _, _) where once("dynamax-\(side)"):
                return "It's huge! The whole stadium is shaking!"
            case let .zPower(side, _) where once("z-\(side)"):
                return "A Z-Move! Nobody here can believe their eyes!"
            default: continue
            }
        }

        // Smaller: not right after another line.
        guard !spokeLastTurn else { return nil }
        for event in events {
            guard case let .attack(side, _, target, _, _, effectiveness, critical, hp) = event else { continue }
            let team = side == .player ? opponent : player
            if hp > 0, hp <= 0.1, team.indices.contains(target), once("stand-\(side.other)-\(target)") {
                return "\(team[target].name) is still standing! What a fighter!"
            }
            if critical, effectiveness > 1, hits < Self.hitLines.count {
                defer { hits += 1 }
                return Self.hitLines[hits]
            }
        }
        return nil
    }

    private static let hitLines = ["What a hit! Right where it hurts!", "Another huge hit! The crowd loves it!"]

    /// True the first time only.
    private mutating func once(_ key: String) -> Bool { said.insert(key).inserted }
}
