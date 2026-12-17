//
//  GymSpar.swift
//  PokeNotch
//
//  Sparring in your League room: every few minutes (or when you pick Spar in the
//  room's Menu) two of your team meet in the middle of the room and trade three of
//  their real moves, with the battle's move animations at the room's size, the
//  one hit blinking like in battle, and the text box calling it. Everyone else
//  steps aside to watch.
//
//  Like the walking, it runs on the clock (Wander's steps): open the notch in the
//  middle of a spar and it's already going. The plan is pure and unit tested.
//

import SwiftUI

nonisolated enum GymSpar {
    /// Steps in a block; at most one spar per block.
    static let period: Int64 = 36
    /// Steps a spar lasts: walking in, three moves, the bow.
    static let length: Int64 = 5
    /// Chance a block has a spar (one every ~4 minutes, on average).
    static let chance = 0.5
    /// When each move starts, in seconds from the spar's start (after walking in).
    static let beats: [Double] = [3.6, 7.0, 10.4]
    /// The bow.
    static let closing: Double = 13.6
    /// Where the two stand (0…1 across the room).
    static let leftSpot = 0.3, rightSpot = 0.7
    /// How far back the fighters and the watchers stand (0 = front).
    static let fighterDepth = 0.35, audienceDepth = 1.0
    /// A move longer than this keeps the room's own animation instead of its own.
    static let longestOwnAnimation = 3.0

    struct Plan: Equatable, Sendable {
        var start: Int64
        var seed: Int64
        /// Started from the Menu: the moves come with cries.
        var loud = false

        func contains(_ tick: Int64) -> Bool { tick >= start && tick < start + GymSpar.length }
        var startDate: Date { Date(timeIntervalSince1970: Double(start) * Wander.step) }
    }

    /// The clock's spar at `tick`, if one is on.
    static func scheduled(at tick: Int64) -> Plan? {
        let block = tick >= 0 ? tick / period : (tick - period + 1) / period
        guard Wander.unit(9_173, block, salt: 1) < chance else { return nil }
        let offset = 3 + Int64(Wander.unit(9_173, block, salt: 2) * Double(period - length - 6))
        let plan = Plan(start: block * period + offset, seed: block)
        return plan.contains(tick) ? plan : nil
    }

    /// The one you started, while it lasts, else the clock's.
    static func current(at tick: Int64, manual: Plan?) -> Plan? {
        if let manual, manual.contains(tick) { return manual }
        return scheduled(at: tick)
    }

    /// Who fights: two different places among `count` (nil with fewer than two).
    static func pair(seed: Int64, count: Int) -> (Int, Int)? {
        guard count >= 2 else { return nil }
        let a = min(count - 1, Int(Wander.unit(Int(truncatingIfNeeded: seed), 0, salt: 21) * Double(count)))
        let step = 1 + min(count - 2, Int(Wander.unit(Int(truncatingIfNeeded: seed), 0, salt: 22) * Double(count - 1)))
        return (a, (a + step) % count)
    }

    /// Where the ones watching stand, left to right: at the edges, out of the way.
    static func audienceSpots(_ count: Int) -> [Double] {
        switch count {
        case ...0: []
        case 1: [0.03]
        case 2: [0.03, 0.97]
        case 3: [0.02, 0.12, 0.97]
        default: Array([0.02, 0.12, 0.88, 0.98].prefix(count)) + Array(repeating: 0.5, count: max(0, count - 4))
        }
    }

    /// Where someone stands while two spar.
    struct Place: Equatable, Sendable {
        var x: Double
        var depth: Double
        var facesRight: Bool
    }

    /// Everyone's place while two spar: the two in the middle, facing each other;
    /// everyone else at the edges in the order they stroll, facing the middle.
    /// `homes` as in the room (you first); `left` and `right` are places in it.
    static func places(homes: [Double], left: Int, right: Int) -> [Place] {
        let watching = homes.indices.filter { $0 != left && $0 != right }.sorted { homes[$0] < homes[$1] }
        var out = homes.map { _ in Place(x: 0.5, depth: audienceDepth, facesRight: true) }
        for (k, spot) in zip(watching, audienceSpots(watching.count)) {
            out[k] = Place(x: spot, depth: audienceDepth, facesRight: spot < 0.5)
        }
        if out.indices.contains(left) { out[left] = Place(x: leftSpot, depth: fighterDepth, facesRight: true) }
        if out.indices.contains(right) { out[right] = Place(x: rightSpot, depth: fighterDepth, facesRight: false) }
        return out
    }

    struct Fighter: Sendable {
        var name: String
        var types: [String]
        var moves: [BattleMove]
    }

    struct Attack: Equatable, Sendable {
        var fromLeft: Bool
        var move: BattleMove
        var at: Double
        /// Against the one it hits (TypeChart).
        var effectiveness: Double
    }

    /// Left, right, left: two of their moves, then the left one's best as the
    /// finisher. Moves that can't touch the other (a Ghost against Normal moves)
    /// are left out; nil when either has nothing to use.
    static func attacks(seed: Int64, left: Fighter, right: Fighter) -> [Attack]? {
        func usable(_ f: Fighter, against other: Fighter) -> [(BattleMove, Double)] {
            f.moves.filter { !$0.isStatus && $0.power >= 20 }
                .map { ($0, TypeChart.effectiveness(attack: $0.type, defender: other.types)) }
                .filter { $0.1 > 0 }
        }
        let l = usable(left, against: right), r = usable(right, against: left)
        guard !l.isEmpty, !r.isEmpty else { return nil }
        func roll(_ k: UInt64, _ n: Int) -> Int { min(n - 1, Int(Wander.unit(Int(truncatingIfNeeded: seed), 0, salt: 30 + k) * Double(n))) }
        let first = l[roll(0, l.count)], second = r[roll(1, r.count)]
        let best = l.max { Double($0.0.power) * $0.1 < Double($1.0.power) * $1.1 } ?? first
        return [Attack(fromLeft: true, move: first.0, at: beats[0], effectiveness: first.1),
                Attack(fromLeft: false, move: second.0, at: beats[1], effectiveness: second.1),
                Attack(fromLeft: true, move: best.0, at: beats[2], effectiveness: best.1)]
    }

    /// Who fights whom: the clock's pair if they can touch each other, else the next
    /// two who can. The one strolling more to the left stands on the left (and
    /// attacks first and last). nil when no two can.
    static func match(seed: Int64, fighters: [Fighter], homes: [Double]) -> (left: Int, right: Int, attacks: [Attack])? {
        guard let first = pair(seed: seed, count: fighters.count) else { return nil }
        var tries = [first]
        for a in fighters.indices {
            for b in fighters.indices where a < b && !(a == first.0 && b == first.1) && !(a == first.1 && b == first.0) {
                tries.append((a, b))
            }
        }
        for (a, b) in tries {
            let home = { (i: Int) in homes.indices.contains(i) ? homes[i] : Double(i) }
            let (l, r) = home(a) <= home(b) ? (a, b) : (b, a)
            if let attacks = attacks(seed: seed, left: fighters[l], right: fighters[r]) { return (l, r, attacks) }
        }
        return nil
    }

    /// The text box, in order: who's sparring, each move, how well it worked, the bow.
    static func narration(left: String, right: String, attacks: [Attack], impacts: [Double], seed: Int64)
        -> [(at: Double, text: String)] {
        var out: [(at: Double, text: String)] = [(0.2, "\(left) and \(right) are sparring!")]
        for (i, attack) in attacks.enumerated() {
            out.append((attack.at, "\(attack.fromLeft ? left : right) used \(attack.move.displayName)!"))
            let after = attack.at + (i < impacts.count ? impacts[i] : 0.6) + 0.5
            if attack.effectiveness >= 2 {
                out.append((after, "It's super effective!"))
            } else if attack.effectiveness < 1 {
                out.append((after, "It's not very effective…"))
            }
        }
        let bows = ["What a match! \(left) and \(right) gave it everything.",
                    "\(left) and \(right) finished their spar. Good match!",
                    "\(left) and \(right) caught their breath. What a spar!"]
        out.append((closing, bows[min(bows.count - 1, Int(Wander.unit(Int(truncatingIfNeeded: seed), 0, salt: 40) * 3))]))
        return out
    }

    // MARK: - Animations

    /// The move's own animation if it has one (Legendaries' signature moves), else
    /// one made for its type, physical or special, at the room's size.
    static func recipe(for move: BattleMove) -> MoveFXRecipe {
        if let own = MoveFXLibrary.recipe(for: move.id), own.duration <= longestOwnAnimation, !move.isStatus {
            return own
        }
        return move.physical ? contact(move) : ranged(move)
    }

    /// A physical move: a rush at the other one, then the type's own touch.
    private static func contact(_ move: BattleMove) -> MoveFXRecipe {
        let pal = palette(move.type)
        func rush(_ extra: [FXElement]) -> MoveFXRecipe {
            MoveFXRecipe(palette: pal, duration: 1.05, impact: 0.42,
                         elements: [.trail(FXWindow(0.05, 0.42))] + extra + [.burst(.target, at: 0.42, size: 0.75)],
                         pose: .dash, poseWindow: FXWindow(0.05, 0.62))
        }
        switch move.type {
        case "fire": return rush([.pillars(.target, FXWindow(0.4, 1.0), count: 3, kind: .flame, height: 0.75)])
        case "water": return rush([.rings(.target, FXWindow(0.42, 0.95), count: 2, inward: false, travel: false, size: 0.7)])
        case "electric": return rush([.bolts(FXWindow(0.36, 0.8), count: 1)])
        case "grass": return rush([.slashes(FXWindow(0.34, 0.66), kind: .v)])
        case "ice": return rush([.orbit(.target, FXWindow(0.42, 1.0), count: 5, shape: .flake)])
        case "fighting": return rush([.jabs(FXWindow(0.3, 0.72), count: 3)])
        case "poison": return rush([.slashes(FXWindow(0.34, 0.62), kind: .single)])
        case "ground":
            return MoveFXRecipe(palette: pal, duration: 1.1, impact: 0.45,
                                elements: [.pillars(.target, FXWindow(0.15, 0.95), count: 4, kind: .rock, height: 0.6),
                                           .burst(.target, at: 0.45, size: 0.6)])
        case "rock":
            return MoveFXRecipe(palette: pal, duration: 1.1, impact: 0.75,
                                elements: [.volley(FXWindow(0.05, 0.75), count: 3, shape: .boulder, path: .sky, size: 2.4),
                                           .burst(.target, at: 0.78, size: 0.7)])
        case "psychic": return rush([.rings(.target, FXWindow(0.42, 0.95), count: 2, inward: false, travel: false, size: 0.6)])
        case "bug": return rush([.slashes(FXWindow(0.32, 0.66), kind: .cross)])
        case "ghost", "dragon": return rush([.slashes(FXWindow(0.32, 0.66), kind: .claw)])
        case "dark": return rush([.slashes(FXWindow(0.32, 0.66), kind: .v)])
        case "steel": return rush([.orbit(.target, FXWindow(0.42, 1.0), count: 4, shape: .star)])
        case "fairy": return rush([.volley(FXWindow(0.42, 1.0), count: 5, shape: .star, path: .converge, size: 1.5)])
        default: return rush([])
        }
    }

    /// A special move: it flies, beams or bursts from afar.
    private static func ranged(_ move: BattleMove) -> MoveFXRecipe {
        let pal = palette(move.type)
        let big = move.power >= 100
        func shot(_ impact: Double, _ elements: [FXElement], duration: Double = 1.1) -> MoveFXRecipe {
            MoveFXRecipe(palette: pal, duration: duration, impact: impact, elements: elements)
        }
        switch move.type {
        case "fire":
            return shot(0.75, [.charge(.user, FXWindow(0, 0.25), size: 0.5),
                               .volley(FXWindow(0.15, 0.75), count: 8, shape: .flame, path: .straight, size: 1.8),
                               .burst(.target, at: 0.75, size: 0.75)]
                        + (big ? [.pillars(.target, FXWindow(0.7, 1.25), count: 3, kind: .flame, height: 0.8)] : []),
                        duration: big ? 1.3 : 1.1)
        case "water":
            return big || move.power >= 90
                ? shot(0.35, [.beam(FXWindow(0.1, 0.75), width: 0.7, style: .spiral), .burst(.target, at: 0.35, size: 0.6),
                              .rings(.target, FXWindow(0.4, 0.95), count: 2, inward: false, travel: false, size: 0.6)])
                : shot(0.75, [.volley(FXWindow(0.05, 0.7), count: 7, shape: .orb, path: .spiral, size: 1.4),
                              .burst(.target, at: 0.75, size: 0.6)])
        case "electric":
            return shot(0.5, [.charge(.user, FXWindow(0, 0.35), size: 0.6), .bolts(FXWindow(0.35, 0.9), count: big ? 3 : 2),
                              .burst(.target, at: 0.5, size: 0.7)])
        case "grass":
            return big
                ? shot(0.55, [.charge(.user, FXWindow(0, 0.35), size: 0.7), .beam(FXWindow(0.3, 0.85), width: 0.8, style: .solid),
                              .burst(.target, at: 0.55, size: 0.8)])
                : shot(0.8, [.volley(FXWindow(0.05, 0.75), count: 7, shape: .leaf, path: .spiral, size: 1.8),
                             .burst(.target, at: 0.8, size: 0.55)])
        case "ice":
            return big
                ? shot(0.8, [.gust(FXWindow(0.05, 0.8), shape: .flake), .iceblock(FXWindow(0.2, 0.8), size: 0.7),
                             .burst(.target, at: 0.8, size: 0.7)], duration: 1.2)
                : shot(0.75, [.volley(FXWindow(0.05, 0.7), count: 6, shape: .shard, path: .straight, size: 1.8),
                              .burst(.target, at: 0.75, size: 0.6)])
        case "fighting", "ghost":
            return shot(0.75, [.charge(.user, FXWindow(0, 0.3), size: 0.6),
                               .volley(FXWindow(0.25, 0.75), count: 1, shape: .orb, path: .straight, size: 3.0),
                               .burst(.target, at: 0.75, size: 0.85)])
        case "poison":
            return shot(0.8, [.volley(FXWindow(0.05, 0.75), count: 4, shape: .orb, path: .arc, size: 2.0),
                              .burst(.target, at: 0.8, size: 0.6)])
        case "ground":
            return shot(0.4, [.pillars(.target, FXWindow(0.15, 0.95), count: 4, kind: .rock, height: 0.6),
                              .burst(.target, at: 0.4, size: 0.6)])
        case "rock":
            return shot(0.75, [.volley(FXWindow(0.05, 0.7), count: 4, shape: .boulder, path: .sky, size: 2.2),
                               .burst(.target, at: 0.75, size: 0.6)])
        case "flying":
            return big
                ? shot(0.5, [.gust(FXWindow(0.05, 0.9), shape: .streak), .vortex(.target, FXWindow(0.4, 1.1), shape: .streak)],
                       duration: 1.2)
                : shot(0.65, [.volley(FXWindow(0.05, 0.6), count: 3, shape: .blade, path: .straight, size: 1.7),
                              .burst(.target, at: 0.65, size: 0.55)])
        case "psychic":
            return shot(0.7, [.rings(.target, FXWindow(0.05, 0.75), count: 3, inward: true, travel: false, size: 0.9),
                              .aura(.target, FXWindow(0.2, 0.95)), .burst(.target, at: 0.7, size: 0.5)])
        case "dragon":
            return shot(0.55, [.charge(.user, FXWindow(0, 0.3), size: 0.7), .beam(FXWindow(0.25, 0.8), width: 0.75, style: .pulse),
                               .burst(.target, at: 0.55, size: 0.85)])
        case "steel":
            return shot(0.5, [.charge(.user, FXWindow(0, 0.3), size: 0.6), .beam(FXWindow(0.25, 0.75), width: 0.7, style: .solid),
                              .burst(.target, at: 0.5, size: 0.7)])
        case "fairy":
            return shot(0.8, [.volley(FXWindow(0.05, 0.75), count: 6, shape: .star, path: .arc, size: 1.9),
                              .burst(.target, at: 0.8, size: 0.6)])
        default:
            // Normal, Bug and Dark: waves of sound or energy (Hyper Voice, Bug Buzz, Dark Pulse).
            return shot(0.6, [.rings(.user, FXWindow(0.05, 0.7), count: 3, inward: false, travel: true, size: 0.85),
                              .burst(.target, at: 0.6, size: 0.6)])
        }
    }

    /// How big the moves are drawn for a sprite this tall: a little smaller than in
    /// battle, so a slash fits the room.
    static func fxSize(height: CGFloat) -> CGFloat { min(50, max(32, height * 0.85)) }

    /// Core, main, deep, edge.
    static func palette(_ type: String) -> [UInt] {
        switch type {
        case "fire": [0xFFF3B0, 0xFFB347, 0xEE5A24, 0x9E2A12]
        case "water": [0xE6F4FF, 0x8EC5FF, 0x3D7BE0, 0x1F4C9A]
        case "electric": [0xFFFDE0, 0xFFF27A, 0xF7D02C, 0xB08F0A]
        case "grass": [0xEAFFD8, 0x9BE06A, 0x4E9A2E, 0x2E6118]
        case "ice": [0xFFFFFF, 0xD8F6FF, 0x7CC8E0, 0x3D8BA8]
        case "fighting": [0xFFE6D8, 0xFF8A6A, 0xC22E28, 0x7A1612]
        case "poison": [0xF6D8FF, 0xD58BEA, 0xA33EA1, 0x5E1F5C]
        case "ground": [0xFFF1C8, 0xE2BF65, 0xA4823A, 0x6B5222]
        case "rock": [0xF4EBC0, 0xC9B458, 0x8A7A2A, 0x55491A]
        case "flying": [0xFFFFFF, 0xD6CCFF, 0xA98FF3, 0x6A55B8]
        case "psychic": [0xFFE0EC, 0xFF8FB5, 0xF95587, 0xA82558]
        case "bug": [0xF4FFC8, 0xD6E65A, 0xA6B91A, 0x64700C]
        case "ghost": [0xEFE0FF, 0xB79BE0, 0x735797, 0x3E2C58]
        case "dragon": [0xEDE4FF, 0xA98BFF, 0x6F35FC, 0x3A1A9A]
        case "dark": [0xE8DCD2, 0xB59A88, 0x705746, 0x3A2A20]
        case "steel": [0xFFFFFF, 0xE2E2F0, 0xB7B7CE, 0x6E6E8A]
        case "fairy": [0xFFF0F8, 0xFFC7E3, 0xD685AD, 0x8E4A6C]
        default: [0xFFFFFF, 0xE8E4C8, 0xA8A77A, 0x6E6D50]
        }
    }

    /// The one hit: knocked back a little and blinking three times, like in battle.
    /// `dashing`: the one attacking, rushing in. Offsets are toward the other one.
    static func pose(attacks: [Attack], recipes: [MoveFXRecipe], isLeft: Bool, t: Double, distance: Double)
        -> (dx: Double, hidden: Bool) {
        var dx = 0.0, hidden = false
        let toward = isLeft ? 1.0 : -1.0
        for (attack, recipe) in zip(attacks, recipes) {
            let local = t - attack.at
            guard local >= 0, local < recipe.duration + 0.5 else { continue }
            if attack.fromLeft == isLeft {
                if recipe.pose == .dash {
                    dx += toward * recipe.dashAmount(local) * FXCurve.dashReach * distance
                } else if local < 0.3 {
                    // A little lunge as it lets go.
                    dx += toward * 3 * sin(local / 0.3 * .pi)
                }
            } else {
                let d = local - recipe.impact
                if d >= 0, d < 0.35 { dx -= toward * 5 * sin(d / 0.35 * .pi) }
                if d >= 0, d < 0.42, Int(d / 0.07) % 2 == 0 { hidden = true }
            }
        }
        return (dx, hidden)
    }
}

nonisolated extension Wander {
    /// The step a moment falls in (a hair of slack, so a step's own first instant
    /// counts as that step).
    static func tick(at date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 / step + 0.001).rounded(.down))
    }

    /// When the step `date` falls in began: a timeline from here changes steps on
    /// the clock's own beat, so a spar's walk-in starts on time.
    static func stepStart(_ date: Date) -> Date {
        Date(timeIntervalSince1970: Double(tick(at: date)) * step)
    }
}

// MARK: - Views

/// A spar going on in the room, ready to draw.
struct SparRun: Equatable {
    let plan: GymSpar.Plan
    let left: UUID
    let right: UUID
    let leftName: String
    let rightName: String
    /// Their cries (for a spar you started).
    let leftCry: Int
    let rightCry: Int
    let attacks: [GymSpar.Attack]
    let recipes: [MoveFXRecipe]
    /// Everyone's place (you first, then the walkers).
    let places: [GymSpar.Place]

    var start: Date { plan.startDate }

    func fighting(_ id: UUID) -> Bool { id == left || id == right }

    /// Walking to their places (the spar's first step), else standing still.
    func walking(at tick: Int64) -> Bool { tick == plan.start }

    var narration: [(at: Double, text: String)] {
        GymSpar.narration(left: leftName, right: rightName, attacks: attacks, impacts: recipes.map(\.impact), seed: plan.seed)
    }
}

/// The moves' light over the room while two of your team spar.
struct SparFXLayer: View {
    let run: SparRun?
    /// The left one as the player, the right one as the opponent.
    let stage: FXStage
    let reduced: Bool

    var body: some View {
        FXClock(start: run?.start, reduced: false, end: GymSpar.closing) { t in
            if let t, let run,
               let i = run.attacks.indices.first(where: { t >= run.attacks[$0].at && t < run.attacks[$0].at + run.recipes[$0].duration }) {
                Canvas { ctx, size in
                    let attack = run.attacks[i], recipe = run.recipes[i]
                    MoveFXDraw.draw(ctx, size: size, sides: stage.sides(user: attack.fromLeft ? .player : .opponent),
                                    recipe: recipe, colors: MoveFXDraw.colors(recipe, type: attack.move.type),
                                    t: t - attack.at, reduced: reduced)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A fighter's rush, the little lunge, and the blinking when it's hit.
struct SparPose: ViewModifier {
    let run: SparRun?
    let isLeft: Bool
    let distance: CGFloat

    func body(content: Content) -> some View {
        FXClock(start: run?.start, reduced: false, end: GymSpar.closing) { t in
            let pose = t.flatMap { t in
                run.map { GymSpar.pose(attacks: $0.attacks, recipes: $0.recipes, isLeft: isLeft, t: t, distance: Double(distance)) }
            } ?? (dx: 0, hidden: false)
            content
                .offset(x: CGFloat(pose.dx))
                .opacity(pose.hidden ? 0 : 1)
        }
    }
}
