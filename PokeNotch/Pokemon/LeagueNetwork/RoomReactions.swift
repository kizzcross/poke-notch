//
//  RoomReactions.swift
//  PokeNotch
//
//  Click anyone in your League room and they answer, like talking to your
//  follower in HGSS: they turn to you, cry, hop (or spin, float, doze off), pop a
//  bubble and show off a little of their type, and the text box says how they
//  feel. Click the same one again and again and it spins for joy, then gets
//  annoyed. Click yourself and everyone turns to look at you.
//
//  The rules are pure (rolls passed in, unit tested); the views only play them.
//

import SwiftUI

/// How a Pokémon moves when you click it.
nonisolated enum RoomMotion: Sendable, Equatable, CaseIterable {
    /// One little jump.
    case hop
    /// Two jumps, the second smaller: delighted.
    case bounce
    /// Turns around twice on the spot (a sprite's spin) with a small jump.
    case spin
    /// Shakes sideways: confused, then cross.
    case shake
    /// Rises slowly and settles back (psychic, ghost and flying types).
    case float
    /// A slow, sleepy sag: it's dozing.
    case doze

    var duration: Double {
        switch self {
        case .hop: 0.45
        case .bounce: 0.8
        case .spin: 0.7
        case .shake: 0.5
        case .float: 1.2
        case .doze: 1.4
        }
    }

    /// Where the sprite is `t` seconds in. Rest before 0 and from `duration` on.
    func pose(_ t: Double) -> RoomPose {
        guard t > 0, t < duration else { return .rest }
        let p = t / duration
        switch self {
        case .hop:
            return RoomPose(lift: sin(p * .pi) * 6)
        case .bounce:
            return RoomPose(lift: p < 0.5 ? sin(p * 2 * .pi) * 7 : sin((p * 2 - 1) * .pi) * 4)
        case .spin:
            return RoomPose(lift: sin(p * .pi) * 4, turn: cos(p * 4 * .pi))
        case .shake:
            return RoomPose(sway: sin(t * 60) * 2.5 * (1 - p))
        case .float:
            return RoomPose(lift: FXCurve.easeInOut(sin(p * .pi)) * 10)
        case .doze:
            return RoomPose(squash: 1 - 0.05 * sin(p * .pi))
        }
    }
}

/// A sprite's offsets while it reacts.
nonisolated struct RoomPose: Sendable, Equatable {
    /// Points up from the floor.
    var lift: Double = 0
    /// Horizontal scale: 1 = as it faces, -1 = turned around (spinning).
    var turn: Double = 1
    /// Points sideways.
    var sway: Double = 0
    /// Vertical scale from the feet.
    var squash: Double = 1

    static let rest = RoomPose()
}

/// The little show of its type: flames, bubbles, sparks, leaves…
nonisolated struct RoomPuff: Sendable, Equatable {
    enum Style: Sendable, Equatable {
        /// Up from its body (flames, bubbles, wisps).
        case rise
        /// Down from above it (snow, feathers).
        case fall
        /// Out from its body in every direction (sparks, punches, scales, leaves).
        case burst
        /// Round it (psychic orbs, bugs, fairy stars).
        case orbit
        /// Along the floor from its feet (ground and rock).
        case dust
        /// Glints here and there on its body (steel, a shiny's colors).
        case glint
    }

    var shape: FXShape
    var style: Style
    /// Main and deep colors (0xRRGGBB); white is the core.
    var colors: [UInt]

    static let duration: Double = 1.1
    static let count = 7

    static func of(type: String) -> RoomPuff {
        switch type {
        case "fire": RoomPuff(shape: .flame, style: .rise, colors: [0xFFB347, 0xEE5A24])
        case "water": RoomPuff(shape: .orb, style: .rise, colors: [0x8EC5FF, 0x3D7BE0])
        case "electric": RoomPuff(shape: .streak, style: .burst, colors: [0xFFF27A, 0xF7D02C])
        case "grass": RoomPuff(shape: .leaf, style: .burst, colors: [0x9BE06A, 0x4E9A2E])
        case "ice": RoomPuff(shape: .flake, style: .fall, colors: [0xD8F6FF, 0x7CC8E0])
        case "fighting": RoomPuff(shape: .streak, style: .burst, colors: [0xFFFFFF, 0xE0523B])
        case "poison": RoomPuff(shape: .orb, style: .rise, colors: [0xD58BEA, 0xA33EA1])
        case "ground": RoomPuff(shape: .pixel, style: .dust, colors: [0xE2BF65, 0xA4823A])
        case "rock": RoomPuff(shape: .pixel, style: .dust, colors: [0xC9B458, 0x8A7A2A])
        case "flying": RoomPuff(shape: .leaf, style: .fall, colors: [0xFFFFFF, 0xC8C0F5])
        case "psychic": RoomPuff(shape: .orb, style: .orbit, colors: [0xFF8FB5, 0xF95587])
        case "bug": RoomPuff(shape: .pixel, style: .orbit, colors: [0xD6E65A, 0xA6B91A])
        case "ghost": RoomPuff(shape: .wisp, style: .rise, colors: [0xB79BE0, 0x735797])
        case "dragon": RoomPuff(shape: .shard, style: .burst, colors: [0xA98BFF, 0x6F35FC])
        case "dark": RoomPuff(shape: .wisp, style: .rise, colors: [0xB59A88, 0x705746])
        case "steel": RoomPuff(shape: .star, style: .glint, colors: [0xFFFFFF, 0xB7B7CE])
        case "fairy": RoomPuff(shape: .star, style: .orbit, colors: [0xFFC7E3, 0xD685AD])
        default: RoomPuff(shape: .star, style: .burst, colors: [0xFFFFFF, 0xD8D6B0])
        }
    }

    /// A shiny's colors catching the light.
    static let shiny = RoomPuff(shape: .star, style: .glint, colors: [0xFFE16B, 0xFFF6C8])
}

/// What one click does.
nonisolated struct RoomReaction: Sendable, Equatable {
    var emote: EmoteKind
    var motion: RoomMotion
    /// For the text box.
    var line: String
    var puff: RoomPuff?
}

/// Who was clicked and how things stand.
nonisolated struct RoomPokeContext: Sendable {
    var name: String
    var types: [String]
    var affection: Int
    /// Your partner, asleep or napping (the rest of the team is always up).
    var resting = false
    var night = false
    var shiny = false
    /// Clicks in a row on it, this one included (1 = the first).
    var streak = 1
}

nonisolated enum RoomReactions {
    /// Clicks closer together than this count as a row.
    static let streakWindow: TimeInterval = 2.5
    /// How long the bubble stays (and it keeps looking at you).
    static let bubbleDuration: TimeInterval = 2.6

    /// `rolls` are three numbers in 0..<1: the bubble, which kind of answer, which line.
    static func react(_ c: RoomPokeContext, rolls: (Double, Double, Double)) -> RoomReaction {
        let n = c.name
        let (emoteRoll, kindRoll, lineRoll) = (clamp(rolls.0), clamp(rolls.1), clamp(rolls.2))
        func pick(_ lines: [String]) -> String { lines[min(lines.count - 1, Int(lineRoll * Double(lines.count)))] }

        if c.resting {
            return RoomReaction(emote: .sleep, motion: .doze, line: pick([
                "\(n) is fast asleep. It mumbled something in its sleep.",
                "\(n) stirred a little, but it's still asleep.",
            ]))
        }
        if c.streak >= 5 {
            return RoomReaction(emote: .angry, motion: .shake, line: pick([
                "\(n) is getting annoyed. Maybe give it some space.",
                "\(n) huffed at you. That's enough for now!",
            ]))
        }
        if c.streak >= 3 {
            return c.affection >= 100
                ? RoomReaction(emote: .music, motion: .spin, line: pick([
                    "\(n) spun around happily!",
                    "\(n) is twirling around for you!",
                ]))
                : RoomReaction(emote: .sweat, motion: .shake, line: "\(n) seems a little confused.")
        }

        let warm = ReactionRules.petEmote(affection: c.affection, roll: emoteRoll)
        let nocturnal = CompanionMoodEngine.isNocturnal(types: c.types)
        if c.night, kindRoll < 0.3 {
            return nocturnal
                ? RoomReaction(emote: .music, motion: .bounce, line: "\(n) is wide awake tonight!",
                               puff: c.types.first.map(RoomPuff.of(type:)))
                : RoomReaction(emote: .ellipsis, motion: .doze, line: pick([
                    "\(n) is getting sleepy.",
                    "\(n) yawned. It's getting late.",
                ]))
        }
        if c.shiny, kindRoll < 0.15 {
            return RoomReaction(emote: warm, motion: .hop, line: "\(n)'s colors sparkled in the light!", puff: .shiny)
        }
        // It shows off its type, once it trusts you a little.
        if c.affection >= 50, kindRoll < 0.6, !c.types.isEmpty {
            let type = c.types[min(c.types.count - 1, Int(lineRoll * Double(c.types.count)))]
            return RoomReaction(emote: warm, motion: motion(showingOff: type), line: typeLine(type, name: n),
                                puff: .of(type: type))
        }
        return RoomReaction(emote: warm, motion: c.affection >= 200 ? .bounce : .hop,
                            line: pick(bondLines(c.affection, name: n)))
    }

    /// You clicked yourself: everyone turns to look at you.
    static func rollCall(_ c: RoomPokeContext, emoteRoll: Double) -> RoomReaction {
        if c.resting { return RoomReaction(emote: .sleep, motion: .doze, line: "") }
        return RoomReaction(emote: ReactionRules.petEmote(affection: c.affection, roll: clamp(emoteRoll)), motion: .hop, line: "")
    }

    static func rollCallLine(names: [String]) -> String {
        switch names.count {
        case 0: "It's just you in here."
        case 1: "\(names[0]) turned to look at you."
        default: "Everyone turned to look at you."
        }
    }

    static func typeLine(_ type: String, name n: String) -> String {
        switch type {
        case "fire": "\(n) puffed out a little flame!"
        case "water": "\(n) blew a few bubbles!"
        case "electric": "Sparks crackled around \(n)!"
        case "grass": "\(n) shook off a few leaves."
        case "ice": "\(n) let out a chilly breath."
        case "fighting": "\(n) threw a few punches to show off!"
        case "poison": "\(n) bubbled happily."
        case "ground": "\(n) stomped on the floor!"
        case "rock": "\(n) stood firm as a rock."
        case "flying": "\(n) flapped its wings."
        case "psychic": "\(n) floated up for a moment."
        case "bug": "\(n) buzzed around happily."
        case "ghost": "\(n) faded away and came back with a grin!"
        case "dragon": "\(n) let out a proud roar!"
        case "dark": "\(n) grinned mischievously."
        case "steel": "\(n)'s body gleamed in the light."
        case "fairy": "\(n) is sparkling!"
        default: "\(n) stretched out happily."
        }
    }

    /// The lines by friendship, warmest last (Pokémon's own friendship tiers).
    static func bondLines(_ affection: Int, name n: String) -> [String] {
        switch BondRules.clamp(affection) {
        case BondRules.maxAffection...:
            ["\(n) is so happy to be with you!", "\(n) snuggled up close to you.", "\(n) beamed at you. You two are inseparable."]
        case 200...:
            ["\(n) is happy to see you.", "\(n) gave you a friendly nudge.", "\(n) is looking at you with a big smile."]
        case 100...:
            ["\(n) is in a good mood.", "\(n) looked up at you cheerfully.", "\(n) seems to be having fun."]
        case 50...:
            ["\(n) glanced at you.", "\(n) is still getting used to you.", "\(n) tilted its head at you."]
        default:
            ["\(n) turned away from you.", "\(n) doesn't quite trust you yet.", "\(n) is keeping its distance."]
        }
    }

    static func motion(showingOff type: String) -> RoomMotion {
        switch type {
        case "psychic", "ghost", "flying": .float
        case "fighting", "dragon": .bounce
        default: .hop
        }
    }

    private static func clamp(_ x: Double) -> Double { min(max(x, 0), 0.999) }
}

/// One click being answered in the room.
struct RoomPoke: Equatable {
    var serial: Int
    /// The click.
    var at: Date
    var reaction: RoomReaction
    var streak: Int
    /// Seconds before it moves (a roll call staggers everyone a little).
    var delay: Double = 0

    var start: Date { at.addingTimeInterval(delay) }

    /// Pops right away, whatever the delay (nothing redraws the bubble later).
    var bubble: PartnerReaction {
        PartnerReaction(kind: reaction.emote, at: at, duration: RoomReactions.bubbleDuration, serial: serial)
    }
}

// MARK: - Views

/// The hop, spin, float… of whoever you clicked (still with Reduce Motion).
struct RoomPokeMotion: ViewModifier {
    let poke: RoomPoke?
    let reduced: Bool

    func body(content: Content) -> some View {
        let motion = reduced ? nil : poke?.reaction.motion
        FXClock(start: motion == nil ? nil : poke?.start, reduced: false, end: motion?.duration ?? 0) { t in
            let pose = t.flatMap { motion?.pose($0) } ?? .rest
            content
                .scaleEffect(x: CGFloat(pose.turn), y: CGFloat(pose.squash), anchor: .bottom)
                .offset(x: CGFloat(pose.sway), y: -CGFloat(pose.lift))
        }
    }
}

/// The little show of its type, drawn round the sprite (`inset` points of room on
/// each side of it).
struct RoomPuffView: View {
    let poke: RoomPoke?
    let reduced: Bool
    var inset: CGFloat = 18

    var body: some View {
        let puff = reduced ? nil : poke?.reaction.puff
        FXClock(start: puff == nil ? nil : poke?.start, reduced: false, end: RoomPuff.duration) { t in
            if let t, let puff {
                Canvas { ctx, size in
                    RoomPuffDraw.draw(puff, ctx: ctx, body: CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset), t: t)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

enum RoomPuffDraw {
    static func draw(_ puff: RoomPuff, ctx: GraphicsContext, body: CGRect, t: Double) {
        let c = CGPoint(x: body.midX, y: body.midY)
        let w = body.width, h = body.height
        let sides = FXStage.Sides(user: c, target: c, userSize: h, targetSize: h, userFeet: body.maxY, targetFeet: body.maxY)
        let colors = [Color.white] + puff.colors.map { Color(hex: $0) }
        let fx = MoveFXDraw.Painter(ctx: ctx, size: CGSize(width: body.maxX + body.minX, height: body.maxY + body.minY),
                                    s: sides, home: sides, colors: colors, t: t, reduced: false)
        // Small things (bugs, leaves, flames) a little bigger, so they read at the
        // room's size.
        let scale: CGFloat = switch puff.shape {
        case .flame: 1.7
        case .leaf, .shard: 1.35
        case .wisp: 1.2
        case .orb: 1.15
        case .pixel: puff.style == .orbit ? 1.4 : 1
        default: 1
        }
        let r = max(1.8, min(3.2, h * 0.055)) * scale
        for i in 0..<RoomPuff.count {
            let n1 = MegaFX.noise(i, 31), n2 = MegaFX.noise(i, 47)
            let delay = Double(i) * 0.06
            let p = (t - delay) / (RoomPuff.duration - 0.4)
            guard p > 0, p < 1 else { continue }
            let alpha = min(FXCurve.clamp01(p / 0.15), FXCurve.clamp01((1 - p) / 0.35))
            let color = fx.color(i)
            switch puff.style {
            case .rise:
                let x = c.x + CGFloat(n1 - 0.5) * w * 0.7 + CGFloat(sin(p * 6 + Double(i))) * 2
                let y = c.y + h * 0.15 - CGFloat(FXCurve.easeOut(p)) * h * 0.75
                fx.shape(puff.shape, at: CGPoint(x: x, y: y), angle: -.pi / 2, r: r * (1 - CGFloat(p) * 0.3), color: color, alpha: alpha)
            case .fall:
                let x = c.x + CGFloat(n1 - 0.5) * w * 0.9 + CGFloat(sin(p * 5 + Double(i))) * 4
                let y = body.minY - 6 - CGFloat(n2) * 8 + CGFloat(p) * h * 0.7
                fx.shape(puff.shape, at: CGPoint(x: x, y: y), angle: p * 3 + n1 * 6, r: r, color: color, alpha: alpha)
            case .burst:
                let a = Double(i) / Double(RoomPuff.count) * 2 * .pi + n1 * 0.6
                let d = CGFloat(FXCurve.easeOut(p)) * max(w, h) * 0.55
                let drop = puff.shape == .leaf ? CGFloat(p * p) * 10 : 0
                let start = CGPoint(x: c.x, y: c.y - h * 0.1)
                fx.shape(puff.shape, at: CGPoint(x: start.x + CGFloat(cos(a)) * d, y: start.y + CGFloat(sin(a)) * d * 0.8 + drop),
                         angle: a, r: r, color: color, alpha: alpha)
            case .orbit:
                let a = Double(i) / Double(RoomPuff.count) * 2 * .pi + t * 5
                let point = CGPoint(x: c.x + CGFloat(cos(a)) * w * 0.55, y: c.y - h * 0.05 + CGFloat(sin(a)) * h * 0.2)
                // Behind it (the top of the ellipse) they dim a little.
                fx.shape(puff.shape, at: point, angle: a, r: r, color: color, alpha: alpha * (sin(a) < 0 ? 0.55 : 1))
            case .dust:
                let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                let d = CGFloat(FXCurve.easeOut(p)) * w * (0.35 + 0.35 * CGFloat(n1))
                let y = body.maxY - 2 - CGFloat(sin(p * .pi)) * (3 + CGFloat(n2) * 5)
                fx.shape(.pixel, at: CGPoint(x: c.x + side * (w * 0.15 + d), y: y), angle: 0, r: r * 1.1, color: color, alpha: alpha)
            case .glint:
                let life = sin(FXCurve.clamp01(p) * .pi)
                let point = CGPoint(x: body.minX + CGFloat(n1) * w, y: body.minY + h * 0.1 + CGFloat(n2) * h * 0.75)
                fx.shape(.star, at: point, angle: 0, r: r * 1.3 * CGFloat(life), color: color, alpha: alpha)
            }
        }
    }
}
