//
//  GymSparTests.swift
//  PokeNotchTests
//
//  Two of your team sparring in your League room: when it happens, who fights,
//  which moves, where everyone stands, how the one hit reacts, and every line
//  fits the text box.
//

import AppKit
import Foundation
import SwiftUI
import Testing
@testable import PokeNotch

@MainActor
struct GymSparTests {
    private func move(_ id: String, _ type: String, _ power: Int, physical: Bool = true) -> BattleMove {
        BattleMove(id: id, type: type, power: power, physical: physical)
    }

    @Test func aboutHalfTheBlocksHaveOneSparThatFitsInside() {
        var blocks = 0
        for block in Int64(0)..<400 {
            let ticks = (block * GymSpar.period)..<((block + 1) * GymSpar.period)
            let plans = Set(ticks.compactMap { GymSpar.scheduled(at: $0)?.start })
            #expect(plans.count <= 1)
            guard let start = plans.first else { continue }
            blocks += 1
            // It lasts its length, all inside its block, and leaves a moment before and after.
            #expect(ticks.filter { GymSpar.scheduled(at: $0) != nil }.count == Int(GymSpar.length))
            #expect(start >= ticks.lowerBound + 1)
            #expect(start + GymSpar.length <= ticks.upperBound - 1)
        }
        #expect(blocks > 150 && blocks < 250)
    }

    @Test func aSparYouStartComesFirstAndEndsOnTime() {
        let tick: Int64 = 1_000_003
        let manual = GymSpar.Plan(start: tick + 1, seed: 9, loud: true)
        #expect(GymSpar.current(at: tick, manual: manual) == GymSpar.scheduled(at: tick))
        #expect(GymSpar.current(at: tick + 1, manual: manual) == manual)
        #expect(GymSpar.current(at: tick + GymSpar.length, manual: manual) == manual)
        #expect(GymSpar.current(at: tick + 1 + GymSpar.length, manual: manual) != manual)
    }

    @Test func theClockAndTheTimelineAgreeOnTheStep() {
        // A step's first instant is that step, not the one before it.
        for tick in [Int64(552_197_351), 552_197_352, 600_000_001] {
            let start = Date(timeIntervalSince1970: Double(tick) * Wander.step)
            #expect(Wander.tick(at: start) == tick)
            #expect(Wander.tick(at: start.addingTimeInterval(Wander.step - 0.01)) == tick)
            #expect(Wander.stepStart(start.addingTimeInterval(1.5)) == start)
        }
    }

    @Test func thePairIsTwoDifferentOnes() {
        #expect(GymSpar.pair(seed: 1, count: 1) == nil)
        for count in 2...4 {
            for seed in Int64(0)..<200 {
                let pair = GymSpar.pair(seed: seed, count: count)!
                #expect(pair.0 != pair.1)
                #expect((0..<count).contains(pair.0) && (0..<count).contains(pair.1))
            }
        }
    }

    @Test func threeMovesLeftRightLeftWithTheBestLast() {
        let left = GymSpar.Fighter(name: "Scizor", types: ["bug", "steel"],
                                   moves: [move("bullet-punch", "steel", 40), move("x-scissor", "bug", 80),
                                           move("swords-dance", "normal", 0), move("brick-break", "fighting", 75)])
        let right = GymSpar.Fighter(name: "Tyranitar", types: ["rock", "dark"],
                                    moves: [move("crunch", "dark", 80), move("stone-edge", "rock", 100)])
        for seed in Int64(0)..<50 {
            let attacks = GymSpar.attacks(seed: seed, left: left, right: right)!
            #expect(attacks.map(\.fromLeft) == [true, false, true])
            #expect(attacks.map(\.at) == GymSpar.beats)
            // Never a status move; the finisher hits hardest (Brick Break: 75 × 4).
            #expect(!attacks.contains { $0.move.isStatus })
            #expect(attacks[2].move.id == "brick-break")
            #expect(attacks[2].effectiveness == 4)
        }
    }

    @Test func movesThatCantTouchTheOtherAreLeftOut() {
        let normal = GymSpar.Fighter(name: "Snorlax", types: ["normal"],
                                     moves: [move("body-slam", "normal", 85), move("crunch", "dark", 80)])
        let ghost = GymSpar.Fighter(name: "Gengar", types: ["ghost", "poison"],
                                    moves: [move("shadow-ball", "ghost", 80, physical: false), move("sludge-bomb", "poison", 90, physical: false)])
        for seed in Int64(0)..<50 {
            let attacks = GymSpar.attacks(seed: seed, left: normal, right: ghost)!
            #expect(attacks.filter(\.fromLeft).allSatisfy { $0.move.id == "crunch" })
            #expect(attacks.filter { !$0.fromLeft }.allSatisfy { $0.move.id == "sludge-bomb" })
        }
        // Nothing that can touch it: no spar between these two.
        let onlyNormal = GymSpar.Fighter(name: "Kangaskhan", types: ["normal"], moves: [move("return", "normal", 102)])
        #expect(GymSpar.attacks(seed: 1, left: onlyNormal, right: ghost) == nil)
    }

    @Test func aMatchFindsTwoWhoCanFightAndPutsTheLeftOneOnTheLeft() {
        let onlyNormal = GymSpar.Fighter(name: "Kangaskhan", types: ["normal"], moves: [move("return", "normal", 102)])
        let ghost = GymSpar.Fighter(name: "Gengar", types: ["ghost"], moves: [move("shadow-ball", "ghost", 80)])
        let ghost2 = GymSpar.Fighter(name: "Mismagius", types: ["ghost"], moves: [move("shadow-ball", "ghost", 80)])
        for seed in Int64(0)..<60 {
            // Only the two Ghosts can touch each other.
            let match = GymSpar.match(seed: seed, fighters: [onlyNormal, ghost, ghost2], homes: [0.2, 0.8, 0.4])!
            #expect(Set([match.left, match.right]) == [1, 2])
            #expect(match.left == 2)
        }
        #expect(GymSpar.match(seed: 3, fighters: [onlyNormal, ghost], homes: [0.1, 0.9]) == nil)
        #expect(GymSpar.match(seed: 3, fighters: [ghost], homes: [0.1]) == nil)
    }

    @Test func everyoneTakesTheirPlace() {
        for count in 3...5 {
            let homes = (0..<count).map { Double($0) / Double(count - 1) }.shuffled()
            let left = 1, right = count - 1
            let places = GymSpar.places(homes: homes, left: left, right: right)
            #expect(places[left] == GymSpar.Place(x: GymSpar.leftSpot, depth: GymSpar.fighterDepth, facesRight: true))
            #expect(places[right] == GymSpar.Place(x: GymSpar.rightSpot, depth: GymSpar.fighterDepth, facesRight: false))
            let watching = homes.indices.filter { $0 != left && $0 != right }
            for k in watching {
                // Out of the way at the edges, at the back, looking at the middle.
                #expect(places[k].x < GymSpar.leftSpot - 0.1 || places[k].x > GymSpar.rightSpot + 0.1)
                #expect(places[k].depth == GymSpar.audienceDepth)
                #expect(places[k].facesRight == (places[k].x < 0.5))
            }
            // In the order they stroll, so nobody walks through anybody.
            let byHome = watching.sorted { homes[$0] < homes[$1] }
            #expect(byHome.map { places[$0].x } == byHome.map { places[$0].x }.sorted())
        }
    }

    @Test(arguments: ["normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison", "ground",
                      "flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"])
    func everyTypeHasItsMovesAndTheyEndBeforeTheNext(type: String) {
        for physical in [true, false] {
            for power in [40, 90, 120] {
                let recipe = GymSpar.recipe(for: move("\(type)-move", type, power, physical: physical))
                #expect(!recipe.elements.isEmpty)
                #expect(recipe.impact > 0 && recipe.impact < recipe.duration)
                // Its light and the hit's blinking are over before the next move starts.
                #expect(recipe.duration + 0.5 < GymSpar.beats[1] - GymSpar.beats[0])
                #expect(GymSpar.beats[2] + recipe.duration + 0.5 <= GymSpar.closing + 0.4)
            }
        }
        #expect(GymSpar.palette(type).count == 4)
    }

    @Test func aLegendarysOwnMoveKeepsItsOwnLight() {
        let move = move("spacial-rend", "dragon", 100, physical: false)
        if let own = MoveFXLibrary.recipe(for: move.id), own.duration <= GymSpar.longestOwnAnimation {
            #expect(GymSpar.recipe(for: move) == own)
        }
    }

    @Test func theOneHitBlinksAndIsKnockedBack() {
        let attack = GymSpar.Attack(fromLeft: true, move: move("x-scissor", "bug", 80), at: 2, effectiveness: 1)
        let recipe = GymSpar.recipe(for: attack.move)
        let pose = { (isLeft: Bool, t: Double) in
            GymSpar.pose(attacks: [attack], recipes: [recipe], isLeft: isLeft, t: t, distance: 120)
        }
        // At rest before and after.
        for t in [0.0, 1.9, 2 + recipe.duration + 0.6] {
            #expect(pose(true, t).dx == 0 && !pose(true, t).hidden)
            #expect(pose(false, t).dx == 0 && !pose(false, t).hidden)
        }
        // The attacker rushes in toward the right; the one hit is pushed right, away.
        let samples = stride(from: 2.0, to: 2 + recipe.duration, by: 0.01)
        #expect(samples.map { pose(true, $0).dx }.max()! > 20)
        let after = stride(from: 2 + recipe.impact, to: 2 + recipe.impact + 0.42, by: 0.005).map { pose(false, $0) }
        #expect(after.map(\.dx).max()! > 3)
        #expect(after.map(\.dx).min()! >= 0)
        // Three blinks, like in battle.
        var blinks = 0, wasHidden = false
        for sample in after {
            if sample.hidden && !wasHidden { blinks += 1 }
            wasHidden = sample.hidden
        }
        #expect(blinks == 3)
    }

    @Test func theTextBoxCallsTheMatch() {
        let attacks = [
            GymSpar.Attack(fromLeft: true, move: move("flamethrower", "fire", 90, physical: false), at: GymSpar.beats[0], effectiveness: 2),
            GymSpar.Attack(fromLeft: false, move: move("bullet-punch", "steel", 40), at: GymSpar.beats[1], effectiveness: 0.5),
            GymSpar.Attack(fromLeft: true, move: move("flare-blitz", "fire", 120), at: GymSpar.beats[2], effectiveness: 1),
        ]
        let lines = GymSpar.narration(left: "Charizard", right: "Scizor", attacks: attacks, impacts: [0.75, 0.42, 0.42], seed: 4)
        #expect(lines.first?.text == "Charizard and Scizor are sparring!")
        #expect(lines.map(\.text).contains("Charizard used Flamethrower!"))
        #expect(lines.map(\.text).contains("Scizor used Bullet Punch!"))
        #expect(lines.filter { $0.text == "It's super effective!" }.count == 1)
        #expect(lines.filter { $0.text == "It's not very effective…" }.count == 1)
        #expect(lines.last?.at == GymSpar.closing)
        #expect(lines.map(\.at) == lines.map(\.at).sorted())
    }

    @Test func everyLineFitsTheTextBox() {
        let name = "Crabominable", other = "Fletchinder"
        let longMoves = ["parabolic-charge", "draining-kiss", "dragon-hammer", "thousand-arrows", "high-horsepower"]
        var lines: [String] = []
        for seed in Int64(0)..<6 {
            let attacks = longMoves.prefix(3).enumerated().map { i, id in
                GymSpar.Attack(fromLeft: i != 1, move: move(id, "normal", 90), at: GymSpar.beats[i], effectiveness: 2)
            }
            lines += GymSpar.narration(left: name, right: other, attacks: attacks, impacts: [0.5, 0.5, 0.5], seed: seed).map(\.text)
        }
        lines += longMoves.map { "\(name) used \(move($0, "normal", 90).displayName)!" }
        lines.append("\(name) is too focused on the match to notice you.")
        lines.append("\(name) and \(other), let's see a sparring match!")
        // On one line, like everything said in the room.
        let space = LeagueHomeLayout.content - 24
        for line in Set(lines) {
            let w = NSHostingView(rootView: Text(line).font(.poke(12.5))).fittingSize.width
            #expect(w <= space, "\(w) pt: \(line)")
        }
    }
}
