//
//  MoveFXView.swift
//  PokeNotch
//
//  Draws the move animations of MoveFX.swift in pixel-art light: one Canvas over the
//  arena (behind the HP boxes), the arena's tint behind the Pokémon, the user's
//  rush/swell/shiver, and the stat stripes inside a Pokémon's sprite. Everything
//  runs on a TimelineView that's paused unless a move is playing.
//

import SwiftUI

/// Where the two Pokémon stand on the arena (creature centers, drawn heights, feet).
struct FXStage {
    let player: CGPoint
    let opponent: CGPoint
    let playerSize: CGFloat
    let opponentSize: CGFloat
    let playerFeet: CGFloat
    let opponentFeet: CGFloat

    /// Seen from the side that uses the move.
    struct Sides {
        let user: CGPoint, target: CGPoint
        let userSize: CGFloat, targetSize: CGFloat
        let userFeet: CGFloat, targetFeet: CGFloat

        func point(_ a: FXAnchor) -> CGPoint { a == .user ? user : target }
        func scale(_ a: FXAnchor) -> CGFloat { a == .user ? userSize : targetSize }
        func feet(_ a: FXAnchor) -> CGFloat { a == .user ? userFeet : targetFeet }

        /// Unit vector from the user to the target.
        var direction: CGVector {
            let dx = target.x - user.x, dy = target.y - user.y
            let length = max(1, sqrt(dx * dx + dy * dy))
            return CGVector(dx: dx / length, dy: dy / length)
        }

        var distance: CGFloat { hypot(target.x - user.x, target.y - user.y) }

        /// The front of the user, where beams and volleys start.
        var muzzle: CGPoint {
            CGPoint(x: user.x + direction.dx * userSize * 0.35, y: user.y + direction.dy * userSize * 0.35)
        }
    }

    func sides(user: BattleSide) -> Sides {
        user == .player
            ? Sides(user: player, target: opponent, userSize: playerSize, targetSize: opponentSize,
                    userFeet: playerFeet, targetFeet: opponentFeet)
            : Sides(user: opponent, target: player, userSize: opponentSize, targetSize: playerSize,
                    userFeet: opponentFeet, targetFeet: playerFeet)
    }
}

// MARK: - Clock

/// Gives `content` the animation's time while one plays (nil otherwise). The
/// TimelineView is always there, paused when idle, so nothing changes identity.
struct FXClock<Content: View>: View {
    let start: Date?
    let reduced: Bool
    let end: Double
    @ViewBuilder let content: (Double?) -> Content

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: start == nil)) { timeline in
            content(start.flatMap { start -> Double? in
                let t = max(0, timeline.date.timeIntervalSince(start)) * (reduced ? 2 : 1)
                return t < end ? t : nil
            })
        }
    }
}

extension MoveFXScene {
    var end: Double { recipe?.duration ?? 0 }
}

// MARK: - Views

/// The move's light, over the whole arena.
struct MoveFXLayer: View {
    let scene: MoveFXScene?
    let stage: FXStage

    var body: some View {
        FXClock(start: scene?.start, reduced: scene?.reduced ?? false, end: scene?.end ?? 0) { t in
            if let t, let scene, let recipe = scene.recipe {
                Canvas { ctx, size in
                    MoveFXDraw.draw(ctx, size: size, sides: stage.sides(user: scene.user), recipe: recipe,
                                    colors: MoveFXDraw.colors(recipe, type: scene.type), t: t, reduced: scene.reduced)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The arena darkening behind the Pokémon while a move plays.
struct MoveFXTint: View {
    let scene: MoveFXScene?

    var body: some View {
        FXClock(start: scene?.start, reduced: scene?.reduced ?? false, end: scene?.end ?? 0) { t in
            if let t, let recipe = scene?.recipe, let tint = recipe.tint {
                Color(hex: tint).opacity(recipe.tintLevel(t))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Shakes the arena when the move says so.
struct MoveFXShake: ViewModifier {
    let scene: MoveFXScene?

    func body(content: Content) -> some View {
        // Only a move that shakes (and not with Reduce Motion) runs the clock here.
        let shaking = scene?.recipe?.shake != nil && scene?.reduced == false ? scene : nil
        return FXClock(start: shaking?.start, reduced: false, end: shaking?.end ?? 0) { t in
            content.offset(x: CGFloat(t.flatMap { shaking?.recipe?.shakeOffset($0) } ?? 0))
        }
    }
}

/// The user's sprite during its move: rushing at the target, swelling, shivering.
struct MoveFXPose: ViewModifier {
    let scene: MoveFXScene?
    let side: BattleSide
    let stage: FXStage

    func body(content: Content) -> some View {
        let mine = scene?.user == side && scene?.recipe?.pose != FXPose.none ? scene : nil
        return FXClock(start: mine?.start, reduced: mine?.reduced ?? false, end: mine?.end ?? 0) { t in
            let recipe = mine?.recipe
            let sides = stage.sides(user: side)
            let reach = t.flatMap { recipe?.dashAmount($0) } ?? 0
            let run = CGFloat(reach * FXCurve.dashReach) * sides.distance
            let ascent = t.flatMap { recipe?.ascent($0) } ?? (lift: 0, visible: 1)
            content
                .scaleEffect(CGFloat(t.flatMap { recipe?.pumpScale($0) } ?? 1), anchor: .bottom)
                .offset(x: sides.direction.dx * run + CGFloat(t.flatMap { recipe?.shiverOffset($0) } ?? 0),
                        y: sides.direction.dy * run - CGFloat(ascent.lift) * 70)
                .opacity(ascent.visible)
        }
    }
}

/// The stat stripes, drawn only inside the sprite (`.sourceAtop` over it).
struct StatFXOverlay: View {
    let scene: StatFXScene?

    var body: some View {
        FXClock(start: scene?.start, reduced: scene?.reduced ?? false, end: StatFXScene.duration) { t in
            if let t, let scene {
                Canvas { ctx, size in
                    let k = StatFXScene.strength(t)
                    let color = Color(hex: scene.color)
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color.opacity(0.22 * k)))
                    // Stripes 3 pt tall every 7 pt, rising (or sinking) 70 pt a second.
                    let spacing: CGFloat = 7
                    let shift = CGFloat(t * 70).truncatingRemainder(dividingBy: spacing)
                    var y = (scene.up ? -shift : shift) - spacing
                    while y < size.height + spacing {
                        ctx.fill(Path(CGRect(x: 0, y: y.rounded(), width: size.width, height: 3)),
                                 with: .color(color.opacity((scene.up ? 0.7 : 0.6) * k)))
                        y += spacing
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Drawing

enum MoveFXDraw {
    static func colors(_ recipe: MoveFXRecipe, type: String) -> [Color] {
        guard recipe.typed else { return recipe.palette.map { Color(hex: $0) } }
        let main = TypePalette.color(type)
        return [.white, main.opacity(0.95), main, main.opacity(0.8)]
    }

    static func draw(_ ctx: GraphicsContext, size: CGSize, sides: FXStage.Sides, recipe: MoveFXRecipe,
                     colors: [Color], t: Double, reduced: Bool) {
        // While the user rushes at the target, what's drawn on it goes along.
        let run = CGFloat(recipe.dashAmount(t) * FXCurve.dashReach) * sides.distance
        let moved = FXStage.Sides(user: CGPoint(x: sides.user.x + sides.direction.dx * run, y: sides.user.y + sides.direction.dy * run),
                                  target: sides.target, userSize: sides.userSize, targetSize: sides.targetSize,
                                  userFeet: sides.userFeet + sides.direction.dy * run, targetFeet: sides.targetFeet)
        let fx = Painter(ctx: ctx, size: size, s: moved, home: sides, colors: colors, t: t, reduced: reduced)
        for element in recipe.elements {
            switch element {
            case let .charge(anchor, w, size): fx.charge(anchor, w, size)
            case let .beam(w, width, style): fx.beam(w, width, style)
            case let .volley(w, count, shape, path, size): fx.volley(w, count, shape, path, size)
            case let .pillars(anchor, w, count, kind, height): fx.pillars(anchor, w, count, kind, height)
            case let .vortex(anchor, w, shape): fx.vortex(anchor, w, shape)
            case let .slashes(w, kind): fx.slashes(w, kind)
            case let .rings(anchor, w, count, inward, travel, size): fx.rings(anchor, w, count, inward, travel, size)
            case let .burst(anchor, at, size): fx.burst(anchor, at, size)
            case let .trail(w): fx.trail(w)
            case let .bolts(w, count): fx.bolts(w, count)
            case let .aura(anchor, w): fx.aura(anchor, w)
            case let .orbit(anchor, w, count, shape): fx.orbit(anchor, w, count, shape)
            case let .streaks(anchor, w): fx.streaks(anchor, w)
            case let .arcs(anchor, w, count): fx.arcs(anchor, w, count)
            case let .thunderclap(at, size): fx.thunderclap(at, size)
            case let .firestorm(w): fx.firestorm(w)
            case let .clock(w): fx.clock(w)
            case let .portal(anchor, w): fx.portal(anchor, w)
            case let .meteor(w, size): fx.meteor(w, size)
            case let .vflame(w): fx.vflame(w)
            case let .gust(w, shape): fx.gust(w, shape)
            case let .iceblock(w, size): fx.iceblock(w, size)
            case let .drift(w): fx.drift(w)
            case let .greatsword(w): fx.greatsword(w)
            case let .jabs(w, count): fx.jabs(w, count)
            case let .darkvoid(w): fx.darkvoid(w)
            case let .snooze(anchor, w): fx.snooze(anchor, w)
            case let .zdome(at, size): fx.zdome(at, size)
            case let .blackhole(w): fx.blackhole(w)
            }
        }
        let flash = recipe.flashLevel(t)
        if flash > 0 {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(reduced ? flash * 0.5 : flash)))
        }
    }

    /// Draws one frame's blocks. Light is added (`plusLighter`), like the games'.
    struct Painter {
        let ctx: GraphicsContext
        let size: CGSize
        let s: FXStage.Sides
        /// Where the Pokémon stand, before any rush.
        let home: FXStage.Sides
        let colors: [Color]
        let t: Double
        let reduced: Bool

        var light: GraphicsContext {
            var c = ctx
            c.blendMode = .plusLighter
            return c
        }

        var core: Color { colors.first ?? .white }
        var main: Color { colors.count > 1 ? colors[1] : core }
        var deep: Color { colors.count > 2 ? colors[2] : main }
        var edge: Color { colors.count > 3 ? colors[3] : deep }
        /// Cycles through the palette past the core (particles).
        func color(_ i: Int) -> Color {
            guard colors.count > 1 else { return core }
            let n = colors.count - 1
            return colors[1 + ((i % n) + n) % n]
        }

        func noise(_ i: Int, _ salt: Double) -> Double { MegaFX.noise(i, salt) }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * CGFloat(k), y: a.y + (b.y - a.y) * CGFloat(k))
        }
        func circle(_ c: CGPoint, _ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        }
        func glow(_ c: CGPoint, _ r: CGFloat, _ color: Color, _ alpha: Double) {
            guard r > 0, alpha > 0 else { return }
            light.fill(circle(c, r), with: .radialGradient(Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                                                         center: c, startRadius: 0, endRadius: r))
        }
        /// Fades in over the first `fadeIn` and out over the last `fadeOut` of a window.
        func envelope(_ p: Double, _ fadeIn: Double = 0.15, _ fadeOut: Double = 0.25) -> Double {
            min(FXCurve.clamp01(p / fadeIn), FXCurve.clamp01((1 - p) / fadeOut))
        }

        // MARK: Shapes

        /// One particle at `c`, pointing along `angle`, about `r` points in radius. Solid
        /// colors (like the games' sprites), so they read on bright arenas too; the
        /// glowing ones get a halo of light behind.
        func shape(_ kind: FXShape, at c: CGPoint, angle: Double, r: CGFloat, color: Color, alpha: Double) {
            guard alpha > 0, r > 0 else { return }
            if [.orb, .star, .wisp, .lance].contains(kind) { glow(c, r * 2.4, color, 0.55 * alpha) }
            var g = ctx
            g.translateBy(x: c.x, y: c.y)
            g.rotate(by: .radians(angle))
            switch kind {
            case .pixel:
                let side = max(2, (r * 1.2).rounded())
                g.fill(Path(CGRect(x: -side / 2, y: -side / 2, width: side, height: side)), with: .color(color.opacity(alpha)))
            case .orb:
                g.fill(circle(.zero, r * 1.8), with: .radialGradient(Gradient(colors: [color.opacity(0.7 * alpha), color.opacity(0)]),
                                                                   center: .zero, startRadius: 0, endRadius: r * 1.8))
                g.fill(circle(.zero, r * 0.9), with: .radialGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha)]),
                                                                   center: .zero, startRadius: 0, endRadius: r * 0.9))
            case .shard:
                var p = Path()
                p.move(to: CGPoint(x: r * 1.7, y: 0))
                p.addLine(to: CGPoint(x: 0, y: r * 0.6))
                p.addLine(to: CGPoint(x: -r * 1.1, y: 0))
                p.addLine(to: CGPoint(x: 0, y: -r * 0.6))
                p.closeSubpath()
                g.fill(p, with: .linearGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha)]),
                                                startPoint: CGPoint(x: r * 1.7, y: 0), endPoint: CGPoint(x: -r * 1.1, y: 0)))
                g.stroke(p, with: .color(edgeColor.opacity(0.8 * alpha)), lineWidth: 1)
            case .flame:
                var p = Path()
                p.move(to: CGPoint(x: r, y: 0))
                p.addQuadCurve(to: CGPoint(x: -r * 2.6, y: 0), control: CGPoint(x: -r * 0.6, y: r * 1.4))
                p.addQuadCurve(to: CGPoint(x: r, y: 0), control: CGPoint(x: -r * 0.6, y: -r * 1.4))
                g.fill(p, with: .linearGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha), color.opacity(0)]),
                                                startPoint: CGPoint(x: r, y: 0), endPoint: CGPoint(x: -r * 2.6, y: 0)))
            case .star:
                g.fill(MegaFX.twinkle(.zero, arm: r * 1.7), with: .color(color.opacity(alpha)))
                g.fill(MegaFX.twinkle(.zero, arm: r * 0.8), with: .color(Color.white.opacity(alpha)))
            case .blade:
                var p = Path()
                p.move(to: CGPoint(x: r * 3, y: 0))
                p.addLine(to: CGPoint(x: 0, y: r * 0.42))
                p.addLine(to: CGPoint(x: -r * 0.9, y: 0))
                p.addLine(to: CGPoint(x: 0, y: -r * 0.42))
                p.closeSubpath()
                g.fill(p, with: .linearGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha)]),
                                                startPoint: CGPoint(x: r * 3, y: 0), endPoint: CGPoint(x: -r, y: 0)))
                g.stroke(p, with: .color(edgeColor.opacity(alpha)), lineWidth: 1)
                // The hilt and its guard.
                g.fill(Path(CGRect(x: -r * 1.3, y: -r * 0.65, width: r * 0.4, height: r * 1.3)), with: .color(deep.opacity(alpha)))
                g.fill(Path(CGRect(x: -r * 2.1, y: -r * 0.18, width: r * 0.8, height: r * 0.36)), with: .color(edgeColor.opacity(alpha)))
            case .leaf:
                g.rotate(by: .radians(t * 6))
                let leaf = Path(ellipseIn: CGRect(x: -r * 1.3, y: -r * 0.55, width: r * 2.6, height: r * 1.1))
                g.fill(leaf, with: .color(color.opacity(alpha)))
                g.stroke(leaf, with: .color(edgeColor.opacity(0.7 * alpha)), lineWidth: 1)
                g.fill(Path(ellipseIn: CGRect(x: -r * 0.5, y: -r * 0.2, width: r, height: r * 0.4)),
                       with: .color(Color.white.opacity(0.7 * alpha)))
            case .arrow:
                var shaft = Path()
                shaft.move(to: CGPoint(x: -r * 3.2, y: 0))
                shaft.addLine(to: .zero)
                g.stroke(shaft, with: .color(color.opacity(alpha)), lineWidth: max(1.5, r * 0.35))
                var head = Path()
                head.move(to: CGPoint(x: r * 1.1, y: 0))
                head.addLine(to: CGPoint(x: -r * 0.3, y: r * 0.6))
                head.addLine(to: CGPoint(x: -r * 0.3, y: -r * 0.6))
                head.closeSubpath()
                g.fill(head, with: .color(Color.white.opacity(alpha)))
            case .wisp:
                for k in 0..<4 {
                    let back = CGFloat(k) * r * 0.9
                    g.fill(circle(CGPoint(x: -back, y: CGFloat(sin(t * 20 + Double(k))) * r * 0.3), r * (1 - CGFloat(k) * 0.2)),
                           with: .color((k == 0 ? Color.white : color).opacity(alpha * (1 - Double(k) * 0.22))))
                }
            case .lance:
                var p = Path()
                p.move(to: CGPoint(x: r * 4.5, y: 0))
                p.addLine(to: CGPoint(x: 0, y: r * 0.8))
                p.addLine(to: CGPoint(x: -r * 2.2, y: 0))
                p.addLine(to: CGPoint(x: 0, y: -r * 0.8))
                p.closeSubpath()
                g.fill(p, with: .linearGradient(Gradient(colors: [Color.white.opacity(alpha), color.opacity(alpha), edgeColor.opacity(alpha)]),
                                                startPoint: CGPoint(x: r * 4.5, y: 0), endPoint: CGPoint(x: -r * 2.2, y: 0)))
                g.stroke(p, with: .color(Color.white.opacity(alpha)), lineWidth: 1.5)
            case .flake:
                var arms = Path()
                for k in 0..<3 {
                    let a = Double(k) * .pi / 3
                    let dx = CGFloat(cos(a)) * r * 1.4, dy = CGFloat(sin(a)) * r * 1.4
                    arms.move(to: CGPoint(x: -dx, y: -dy))
                    arms.addLine(to: CGPoint(x: dx, y: dy))
                    // The little branches near each tip.
                    for tip in [CGFloat(1), -1] {
                        let base = CGPoint(x: dx * 0.6 * tip, y: dy * 0.6 * tip)
                        for side in [0.5, -0.5] {
                            let b = a + side + (tip < 0 ? .pi : 0)
                            arms.move(to: base)
                            arms.addLine(to: CGPoint(x: base.x + CGFloat(cos(b)) * r * 0.45, y: base.y + CGFloat(sin(b)) * r * 0.45))
                        }
                    }
                }
                g.stroke(arms, with: .color(edgeColor.opacity(0.6 * alpha)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                g.stroke(arms, with: .color(Color.white.opacity(alpha)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            case .streak:
                var p = Path()
                p.move(to: CGPoint(x: -r * 2.5, y: 0))
                p.addLine(to: CGPoint(x: r * 2.5, y: 0))
                g.stroke(p, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: max(1.5, r * 0.4), lineCap: .round))
            case .boulder:
                // A lumpy rock, lit from the top left, tumbling as it falls.
                g.rotate(by: .radians(t * 3))
                var rock = Path()
                for k in 0..<9 {
                    let a = Double(k) / 9 * 2 * .pi
                    let rr = r * CGFloat(0.8 + 0.25 * MegaFX.noise(k, 70))
                    let point = CGPoint(x: CGFloat(cos(a)) * rr, y: CGFloat(sin(a)) * rr * 0.85)
                    if k == 0 { rock.move(to: point) } else { rock.addLine(to: point) }
                }
                rock.closeSubpath()
                g.fill(rock, with: .linearGradient(Gradient(colors: [core.opacity(alpha), color.opacity(alpha), edgeColor.opacity(alpha)]),
                                                   startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
                g.stroke(rock, with: .color(edgeColor.opacity(alpha)), lineWidth: 2)
                // Cracks.
                var cracks = Path()
                cracks.move(to: CGPoint(x: -r * 0.3, y: -r * 0.5))
                cracks.addLine(to: CGPoint(x: r * 0.05, y: -r * 0.05))
                cracks.addLine(to: CGPoint(x: -r * 0.15, y: r * 0.45))
                cracks.move(to: CGPoint(x: r * 0.05, y: -r * 0.05))
                cracks.addLine(to: CGPoint(x: r * 0.5, y: r * 0.1))
                g.stroke(cracks, with: .color(edgeColor.opacity(0.8 * alpha)), lineWidth: 1.5)
            }
        }

        var edgeColor: Color { edge }

        // MARK: Blocks

        func charge(_ anchor: FXAnchor, _ w: FXWindow, _ size: Double) {
            guard let p = w.progress(t) else { return }
            let c = anchor == .user ? s.muzzle : s.target
            let sc = s.scale(anchor)
            let fade = p > 0.85 ? 1 - (p - 0.85) / 0.15 : 1
            if !reduced {
                // Light pouring in from all around.
                for i in 0..<20 {
                    let q = (p * 1.7 + noise(i, 1)).truncatingRemainder(dividingBy: 1)
                    let a = noise(i, 2) * 2 * .pi + q * 1.6
                    let r = sc * 1.3 * CGFloat(1 - q)
                    let point = MegaFX.point(c, a, r)
                    shape(.pixel, at: point, angle: 0, r: q > 0.6 ? 3 : 2, color: color(i), alpha: fade * q)
                }
            }
            let grow = FXCurve.easeOut(p / 0.7)
            let r = max(1, sc * 0.26 * CGFloat(size * grow) * CGFloat(1 + 0.08 * sin(t * 40)))
            glow(c, r * 2.6, main, 0.5 * fade)
            light.fill(circle(c, r), with: .radialGradient(Gradient(colors: [Color.white.opacity(fade), core.opacity(fade), main.opacity(0)]),
                                                         center: c, startRadius: 0, endRadius: r))
            light.fill(MegaFX.twinkle(c, arm: r * 1.4), with: .color(Color.white.opacity(0.8 * fade)))
        }

        func beam(_ w: FXWindow, _ width: Double, _ style: FXBeam) {
            guard let p = w.progress(t) else { return }
            let a = s.muzzle, b = s.target
            let head = FXCurve.easeOut(p / 0.22)
            let end = lerp(a, b, head)
            let thin = p > 0.72 ? 1 - (p - 0.72) / 0.28 : 1
            let bw = max(0.5, s.userSize * 0.15 * CGFloat(width * thin) * CGFloat(1 + 0.1 * sin(t * 50)))
            var line = Path()
            line.move(to: a)
            line.addLine(to: end)
            light.stroke(line, with: .color(deep.opacity(0.4)), style: StrokeStyle(lineWidth: bw * 2.6, lineCap: .round))
            light.stroke(line, with: .color(main), style: StrokeStyle(lineWidth: bw, lineCap: .round))
            light.stroke(line, with: .color(Color.white.opacity(0.9)), style: StrokeStyle(lineWidth: bw * 0.38, lineCap: .round))
            let length = max(1, hypot(end.x - a.x, end.y - a.y))
            let dir = s.direction
            switch style {
            case .solid:
                break
            case .spiral:
                for strand in 0..<2 {
                    var helix = Path()
                    let steps = max(2, Int(length / 4))
                    for k in 0...steps {
                        let u = Double(k) / Double(steps)
                        let along = lerp(a, end, u)
                        let wave = CGFloat(sin(u * Double(length) / 9 - t * 26 + Double(strand) * .pi)) * bw * 1.25
                        let point = CGPoint(x: along.x - dir.dy * wave, y: along.y + dir.dx * wave)
                        if k == 0 { helix.move(to: point) } else { helix.addLine(to: point) }
                    }
                    light.stroke(helix, with: .color(color(2 + strand).opacity(0.9)), lineWidth: 2)
                }
            case .pulse:
                for k in 0..<4 {
                    let u = (t * 2.4 + Double(k) / 4).truncatingRemainder(dividingBy: 1)
                    guard u <= head else { continue }
                    glow(lerp(a, b, u), bw * 1.6, core, 0.9 * thin)
                }
            }
            // The flare where it hits.
            if head >= 0.99 {
                let r = s.targetSize * 0.38 * CGFloat(thin) * CGFloat(1 + 0.15 * sin(t * 35))
                glow(b, r, main, 0.8)
                light.fill(MegaFX.twinkle(b, arm: r * 0.9), with: .color(Color.white.opacity(0.85 * thin)))
            }
        }

        func volley(_ w: FXWindow, _ count: Int, _ kind: FXShape, _ path: FXPath, _ size: Double) {
            guard t >= w.from, t <= w.to + 0.3, count > 0 else { return }
            let span = w.to - w.from
            let flight = max(0.12, span * (count == 1 ? 0.9 : (path == .sky ? 0.4 : 0.45)))
            let r = s.targetSize * 0.1 * CGFloat(size)
            for i in 0..<count {
                let launch = w.from + (span - flight) * (count > 1 ? Double(i) / Double(count - 1) : 0)
                let q = (t - launch) / flight
                guard q >= 0, q < 1.3 else { continue }
                let spread: CGFloat = path == .converge ? 0.25 : 1
                let goal = count == 1 ? s.target
                    : CGPoint(x: s.target.x + CGFloat(noise(i, 3) - 0.5) * s.targetSize * 0.9 * spread,
                              y: s.target.y + CGFloat(noise(i, 4) - 0.5) * s.targetSize * 0.6 * spread)
                if q < 1 {
                    let pos = position(i, q, goal, path), prev = position(i, max(0, q - 0.05), goal, path)
                    let angle = atan2(Double(pos.y - prev.y), Double(pos.x - prev.x))
                    if reduced && count > 3 && i % 2 == 1 { continue }
                    shape(kind, at: pos, angle: angle, r: r, color: color(i), alpha: min(1, q * 6))
                } else if path != .rise {
                    // A little spark where it lands.
                    let k = (q - 1) / 0.3
                    light.stroke(circle(goal, r * (1 + 2.5 * CGFloat(k))), with: .color(core.opacity(1 - k)), lineWidth: 1.5)
                }
            }
        }

        func position(_ i: Int, _ q: Double, _ goal: CGPoint, _ path: FXPath) -> CGPoint {
            switch path {
            case .straight:
                return lerp(s.muzzle, goal, q)
            case .arc:
                let p = lerp(s.muzzle, goal, q)
                return CGPoint(x: p.x, y: p.y - CGFloat(sin(q * .pi)) * s.distance * 0.28)
            case .sky:
                let start = CGPoint(x: goal.x + CGFloat(noise(i, 5) - 0.3) * 70, y: -12)
                return lerp(start, goal, FXCurve.easeIn(q))
            case .spiral:
                let p = lerp(s.muzzle, goal, q)
                let dir = s.direction
                let wave = CGFloat(sin(q * .pi * 3 + Double(i) * 1.7)) * s.userSize * 0.3 * CGFloat(1 - q)
                return CGPoint(x: p.x - dir.dy * wave, y: p.y + dir.dx * wave)
            case .converge:
                // Appearing all round the target, then crashing in.
                let a = Double(i) * 2.4 + 0.4
                let start = CGPoint(x: goal.x + CGFloat(cos(a)) * s.targetSize * 1.5,
                                    y: goal.y + CGFloat(sin(a)) * s.targetSize * 1.0)
                return lerp(start, goal, FXCurve.easeIn(q))
            case .rise:
                // Shot up from the ground round the user, out of sight.
                let foot = CGPoint(x: s.user.x + CGFloat(noise(i, 6) - 0.5) * s.userSize * 1.4, y: s.userFeet)
                let top = CGPoint(x: foot.x + CGFloat(noise(i, 7) - 0.5) * 30, y: -24)
                return lerp(foot, top, FXCurve.easeOut(q))
            }
        }

        func pillars(_ anchor: FXAnchor, _ w: FXWindow, _ count: Int, _ kind: FXPillar, _ height: Double) {
            guard let p = w.progress(t), count > 0 else { return }
            let base = CGPoint(x: s.point(anchor).x, y: s.feet(anchor))
            let sc = s.scale(anchor)
            // Ground glow under them.
            let groundAlpha = envelope(p, 0.1, 0.3)
            light.fill(Path(ellipseIn: CGRect(x: base.x - sc, y: base.y - sc * 0.14, width: sc * 2, height: sc * 0.28)),
                       with: .radialGradient(Gradient(colors: [main.opacity(0.55 * groundAlpha), main.opacity(0)]),
                                             center: base, startRadius: 0, endRadius: sc))
            // Back pillars first, so the middle ones stand in front.
            let order = (0..<count).sorted { abs(Double($0) - Double(count - 1) / 2) > abs(Double($1) - Double(count - 1) / 2) }
            for i in order {
                let x = base.x + (count == 1 ? 0 : CGFloat(Double(i) / Double(count - 1) - 0.5) * sc * 1.5)
                    + CGFloat(noise(i, 6) - 0.5) * sc * 0.15
                let delay = count == 1 ? 0 : noise(i, 7) * 0.3
                let q = FXCurve.clamp01((p - delay) / (1 - delay))
                guard q > 0 else { continue }
                let rise = FXCurve.easeOutBack(q / 0.28)
                let fade = q > 0.65 ? 1 - (q - 0.65) / 0.35 : 1
                let tall = sc * CGFloat(height * (0.75 + 0.45 * noise(i, 8)) * rise)
                let wide = sc * (count == 1 ? 0.55 : 0.2) * CGFloat(0.85 + 0.3 * noise(i, 9))
                let foot = CGPoint(x: x, y: base.y)
                switch kind {
                case .flame: flameColumn(foot, tall, wide, i, fade)
                case .rock, .ice: spike(foot, tall, wide, i, fade, ice: kind == .ice)
                case .light: lightColumn(foot, tall, wide, fade)
                case .steam: steamColumn(foot, tall, wide, i, q, fade)
                }
            }
        }

        func flameColumn(_ foot: CGPoint, _ tall: CGFloat, _ wide: CGFloat, _ i: Int, _ fade: Double) {
            guard tall > 2 else { return }
            var p = Path()
            let steps = 10
            p.move(to: CGPoint(x: foot.x - wide / 2, y: foot.y))
            for k in 1...steps {
                let u = Double(k) / Double(steps)
                let half = wide / 2 * CGFloat(1 - u * 0.85)
                let sway = CGFloat(sin(u * 7 + t * 28 + Double(i))) * wide * 0.18
                p.addLine(to: CGPoint(x: foot.x - half + sway, y: foot.y - tall * CGFloat(u)))
            }
            for k in stride(from: steps, through: 0, by: -1) {
                let u = Double(k) / Double(steps)
                let half = wide / 2 * CGFloat(1 - u * 0.85)
                let sway = CGFloat(sin(u * 7 + t * 28 + Double(i) + 1.3)) * wide * 0.18
                p.addLine(to: CGPoint(x: foot.x + half + sway, y: foot.y - tall * CGFloat(u)))
            }
            p.closeSubpath()
            light.fill(p, with: .linearGradient(Gradient(colors: [edge.opacity(0.9 * fade), deep.opacity(fade), main.opacity(fade), core.opacity(fade)]),
                                                startPoint: foot, endPoint: CGPoint(x: foot.x, y: foot.y - tall)))
            // A white-hot heart.
            light.fill(Path(ellipseIn: CGRect(x: foot.x - wide * 0.18, y: foot.y - tall * 0.75, width: wide * 0.36, height: tall * 0.7)),
                       with: .color(Color.white.opacity(0.55 * fade)))
            guard !reduced else { return }
            // Embers flying off the top.
            for k in 0..<4 {
                let cycle = (t * 1.6 + noise(i * 4 + k, 10)).truncatingRemainder(dividingBy: 1)
                let pos = CGPoint(x: foot.x + CGFloat(noise(i * 4 + k, 11) - 0.5) * wide * 1.6,
                                  y: foot.y - tall * CGFloat(0.6 + cycle * 0.7))
                shape(.pixel, at: pos, angle: 0, r: 2, color: color(k), alpha: fade * (1 - cycle))
            }
        }

        func spike(_ foot: CGPoint, _ tall: CGFloat, _ wide: CGFloat, _ i: Int, _ fade: Double, ice: Bool) {
            guard tall > 2 else { return }
            let lean = CGFloat(noise(i, 12) - 0.5) * wide * 0.8
            var p = Path()
            p.move(to: CGPoint(x: foot.x - wide * 0.75, y: foot.y))
            p.addLine(to: CGPoint(x: foot.x - wide * 0.45, y: foot.y - tall * 0.45))
            p.addLine(to: CGPoint(x: foot.x - wide * 0.2 + lean * 0.6, y: foot.y - tall * 0.62))
            p.addLine(to: CGPoint(x: foot.x + lean, y: foot.y - tall))
            p.addLine(to: CGPoint(x: foot.x + wide * 0.3 + lean * 0.5, y: foot.y - tall * 0.5))
            p.addLine(to: CGPoint(x: foot.x + wide * 0.75, y: foot.y))
            p.closeSubpath()
            var solid = ctx
            solid.opacity = fade
            let top = CGPoint(x: foot.x + lean, y: foot.y - tall)
            solid.fill(p, with: .linearGradient(Gradient(colors: ice ? [Color.white, main, deep] : [main, deep, edge]),
                                                startPoint: top, endPoint: foot))
            solid.stroke(p, with: .color(ice ? Color.white : core), lineWidth: 1)
            // The shine (ice) or glowing cracks (lava) down its middle.
            var seam = Path()
            seam.move(to: CGPoint(x: foot.x + lean * 0.8, y: foot.y - tall * 0.92))
            seam.addLine(to: CGPoint(x: foot.x - wide * 0.05, y: foot.y - tall * 0.4))
            seam.addLine(to: CGPoint(x: foot.x + wide * 0.1, y: foot.y))
            light.stroke(seam, with: .color((ice ? Color.white : main).opacity(0.85 * fade)), lineWidth: 1.5)
        }

        func lightColumn(_ foot: CGPoint, _ tall: CGFloat, _ wide: CGFloat, _ fade: Double) {
            guard tall > 2 else { return }
            let pulse = CGFloat(1 + 0.12 * sin(t * 45))
            let rect = CGRect(x: foot.x - wide / 2 * pulse, y: foot.y - tall, width: wide * pulse, height: tall)
            light.fill(Path(rect), with: .linearGradient(Gradient(colors: [main.opacity(0), main.opacity(0.85 * fade), core.opacity(fade)]),
                                                         startPoint: CGPoint(x: foot.x, y: foot.y - tall), endPoint: foot))
            let heart = CGRect(x: foot.x - wide * 0.15, y: foot.y - tall, width: wide * 0.3, height: tall)
            light.fill(Path(heart), with: .linearGradient(Gradient(colors: [Color.white.opacity(0), Color.white.opacity(fade)]),
                                                          startPoint: CGPoint(x: foot.x, y: foot.y - tall), endPoint: foot))
            glow(CGPoint(x: foot.x, y: foot.y - tall * 0.15), wide * 1.4, core, 0.6 * fade)
        }

        func steamColumn(_ foot: CGPoint, _ tall: CGFloat, _ wide: CGFloat, _ i: Int, _ q: Double, _ fade: Double) {
            var puffs = ctx
            puffs.opacity = fade * 0.9
            for k in 0..<6 {
                let u = CGFloat(k) / 5
                let wobble = CGFloat(sin(t * 9 + Double(k + i))) * wide * 0.25
                let r = wide * (0.45 + u * 0.75)
                let c = CGPoint(x: foot.x + wobble, y: foot.y - tall * u)
                puffs.fill(circle(c, r), with: .radialGradient(Gradient(colors: [core, main.opacity(0.85), main.opacity(0)]),
                                                             center: c, startRadius: 0, endRadius: r))
            }
            // The hot spray at its foot.
            glow(foot, wide * 1.2, edge, 0.5 * fade)
        }

        func vortex(_ anchor: FXAnchor, _ w: FXWindow, _ kind: FXShape) {
            guard let p = w.progress(t) else { return }
            let c = s.point(anchor), sc = s.scale(anchor), feet = s.feet(anchor)
            let fade = envelope(p, 0.12, 0.25)
            for ring in 0..<4 {
                let y = feet - sc * CGFloat(0.1 + 0.32 * Double(ring)) - sc * 0.15 * CGFloat(p)
                let rx = sc * CGFloat(0.72 - 0.06 * Double(ring) + 0.08 * sin(t * 3 + Double(ring)))
                let ry = rx * 0.3
                light.stroke(Path(ellipseIn: CGRect(x: c.x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)),
                             with: .color(main.opacity(0.35 * fade)), lineWidth: 2)
                let count = reduced ? 5 : 10
                for k in 0..<count {
                    let a = t * (7 + Double(ring)) + Double(k) / Double(count) * 2 * .pi + Double(ring)
                    let pos = CGPoint(x: c.x + CGFloat(cos(a)) * rx, y: y + CGFloat(sin(a)) * ry)
                    let front = sin(a) > 0
                    shape(kind, at: pos, angle: a + .pi / 2, r: sc * (front ? 0.07 : 0.05),
                          color: color(k + ring), alpha: fade * (front ? 1 : 0.5))
                }
            }
            glow(CGPoint(x: c.x, y: feet - sc * 0.5), sc * 0.9, deep, 0.35 * fade)
        }

        func slashes(_ w: FXWindow, _ kind: FXSlash) {
            guard let p = w.progress(t) else { return }
            let c = s.target, sc = s.targetSize
            if kind == .rift { rift(c, sc, p); return }
            let lines: [(CGPoint, CGPoint)]
            switch kind {
            case .single:
                lines = [(CGPoint(x: c.x - sc * 0.9, y: c.y - sc * 0.8), CGPoint(x: c.x + sc * 0.9, y: c.y + sc * 0.7))]
            case .cross:
                lines = [(CGPoint(x: c.x - sc * 0.8, y: c.y - sc * 0.7), CGPoint(x: c.x + sc * 0.8, y: c.y + sc * 0.7)),
                         (CGPoint(x: c.x + sc * 0.8, y: c.y - sc * 0.7), CGPoint(x: c.x - sc * 0.8, y: c.y + sc * 0.7))]
            case .v:
                lines = [(CGPoint(x: c.x - sc * 0.7, y: c.y - sc * 0.8), CGPoint(x: c.x, y: c.y + sc * 0.55)),
                         (CGPoint(x: c.x + sc * 0.7, y: c.y - sc * 0.8), CGPoint(x: c.x, y: c.y + sc * 0.55))]
            case .claw:
                lines = (0..<3).map { k in
                    let dx = CGFloat(k - 1) * sc * 0.28
                    return (CGPoint(x: c.x - sc * 0.45 + dx, y: c.y - sc * 0.6), CGPoint(x: c.x + sc * 0.35 + dx, y: c.y + sc * 0.6))
                }
            case .rift:
                lines = []
            }
            for (i, line) in lines.enumerated() {
                let q = FXCurve.clamp01((p - Double(i) * 0.15) / 0.85)
                guard q > 0 else { continue }
                let drawn = FXCurve.easeOut(q / 0.3)
                let fade = q > 0.45 ? 1 - (q - 0.45) / 0.55 : 1
                let end = lerp(line.0, line.1, drawn)
                var path = Path()
                path.move(to: line.0)
                path.addLine(to: end)
                light.stroke(path, with: .color(main.opacity(0.55 * fade)), style: StrokeStyle(lineWidth: 9 * CGFloat(fade), lineCap: .round))
                light.stroke(path, with: .color(core.opacity(fade)), style: StrokeStyle(lineWidth: 4 * CGFloat(fade), lineCap: .round))
                light.stroke(path, with: .color(Color.white.opacity(fade)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
        }

        /// Spacial Rend: space tears open across the target, stars inside, then closes.
        func rift(_ c: CGPoint, _ sc: CGFloat, _ p: Double) {
            let open = CGFloat(sin(FXCurve.clamp01(p) * .pi))
            let a = CGPoint(x: c.x - sc * 1.1, y: c.y - sc * 0.75), b = CGPoint(x: c.x + sc * 1.1, y: c.y + sc * 0.75)
            let dx = b.x - a.x, dy = b.y - a.y, length = max(1, hypot(dx, dy))
            let nx = -dy / length, ny = dx / length
            var tear = Path()
            let steps = 12
            var top: [CGPoint] = [], bottom: [CGPoint] = []
            for k in 0...steps {
                let u = Double(k) / Double(steps)
                let along = lerp(a, b, u)
                let width = sc * 0.32 * open * CGFloat(sin(u * .pi)) * CGFloat(0.65 + 0.35 * noise(k, 13))
                top.append(CGPoint(x: along.x + nx * width, y: along.y + ny * width))
                bottom.append(CGPoint(x: along.x - nx * width * 0.8, y: along.y - ny * width * 0.8))
            }
            tear.move(to: top[0])
            for point in top.dropFirst() { tear.addLine(to: point) }
            for point in bottom.reversed() { tear.addLine(to: point) }
            tear.closeSubpath()
            ctx.fill(tear, with: .color(Color(hex: 0x12062A).opacity(0.95)))
            // Stars in the void.
            if !reduced {
                var inside = light
                inside.clip(to: tear)
                for k in 0..<14 {
                    let pos = CGPoint(x: c.x + CGFloat(noise(k, 14) - 0.5) * sc * 2, y: c.y + CGFloat(noise(k, 15) - 0.5) * sc * 1.4)
                    let twinkle = 0.5 + 0.5 * sin(t * 12 + Double(k))
                    inside.fill(MegaFX.pixel(pos, 2), with: .color(color(k).opacity(twinkle)))
                }
            }
            light.stroke(tear, with: .color(main.opacity(0.9)), lineWidth: 3)
            light.stroke(tear, with: .color(Color.white.opacity(0.8)), lineWidth: 1)
        }

        func rings(_ anchor: FXAnchor, _ w: FXWindow, _ count: Int, _ inward: Bool, _ travel: Bool, _ size: Double) {
            guard let p = w.progress(t), count > 0 else { return }
            for i in 0..<count {
                let delay = Double(i) / Double(count) * 0.5
                let q = FXCurve.clamp01((p - delay) / 0.5)
                guard q > 0, q < 1 else { continue }
                let c = travel ? lerp(s.muzzle, s.target, q) : s.point(anchor)
                let sc = travel ? s.userSize + (s.targetSize - s.userSize) * CGFloat(q) : s.scale(anchor)
                let grow = travel ? 0.55 - 0.15 * q : (inward ? 1.6 - 1.45 * q : 0.2 + 1.4 * FXCurve.easeOut(q))
                let r = sc * CGFloat(size * grow)
                let ry = r * (travel ? 1 : 0.8)
                let alpha = sin(q * .pi)
                let ring = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - ry, width: 2 * r, height: 2 * ry))
                ctx.stroke(ring, with: .color(color(i).opacity(0.9 * alpha)), lineWidth: CGFloat(3.5 * (1 - q) + 1.2))
                let inner = Path(ellipseIn: CGRect(x: c.x - r * 0.9, y: c.y - ry * 0.9, width: 1.8 * r, height: 1.8 * ry))
                light.stroke(inner, with: .color(core.opacity(0.55 * alpha)), lineWidth: 1)
            }
        }

        func burst(_ anchor: FXAnchor, _ at: Double, _ size: Double) {
            let d = t - at
            guard d >= 0, d < 0.85 else { return }
            let c = s.point(anchor), sc = s.scale(anchor) * CGFloat(size)
            // The flash.
            let fr = sc * CGFloat(0.3 + 0.8 * FXCurve.easeOut(d / 0.22))
            let fa = 1 - FXCurve.clamp01(d / 0.35)
            light.fill(circle(c, fr), with: .radialGradient(Gradient(colors: [Color.white.opacity(fa), core.opacity(fa), main.opacity(0)]),
                                                          center: c, startRadius: 0, endRadius: fr))
            // Rays.
            let ra = 1 - FXCurve.clamp01(d / 0.45)
            if ra > 0 {
                let length = sc * CGFloat(0.6 + 0.9 * FXCurve.easeOut(d / 0.3))
                for i in 0..<10 {
                    let a = Double(i) / 10 * 2 * .pi + d * 2 + noise(i, 16) * 0.3
                    var ray = Path()
                    ray.move(to: MegaFX.point(c, a - 0.07, sc * 0.15))
                    ray.addLine(to: MegaFX.point(c, a, length * CGFloat(0.7 + 0.5 * noise(i, 17))))
                    ray.addLine(to: MegaFX.point(c, a + 0.07, sc * 0.15))
                    ray.closeSubpath()
                    light.fill(ray, with: .color(color(i).opacity(ra)))
                }
            }
            // The shock ring.
            let k = FXCurve.clamp01(d / 0.6)
            if k < 1 {
                let r = sc * CGFloat(0.3 + 0.85 * FXCurve.easeOut(k))
                light.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * 0.75, width: 2 * r, height: 1.5 * r)),
                             with: .color(main.opacity(1 - k)), lineWidth: CGFloat(3.5 * (1 - k) + 0.8))
            }
            guard !reduced else { return }
            // Pieces flying, falling as they go.
            for i in 0..<16 {
                let a = Double(i) / 16 * 2 * .pi + noise(i, 18) * 0.4
                let v = sc * CGFloat(1.4 + noise(i, 19) * 1.3)
                let pos = CGPoint(x: c.x + CGFloat(cos(a)) * v * CGFloat(d),
                                  y: c.y + CGFloat(sin(a)) * v * CGFloat(d) + sc * 1.4 * CGFloat(d * d))
                shape(.pixel, at: pos, angle: 0, r: noise(i, 20) > 0.5 ? 3 : 2,
                      color: i % 3 == 0 ? .white : color(i), alpha: 1 - FXCurve.clamp01(d / 0.8))
            }
        }

        /// The user wrapped in energy as it rushes (it's drawn where the sprite is).
        func trail(_ w: FXWindow) {
            guard let p = w.progress(t) else { return }
            let fade = envelope(p, 0.15, 0.3)
            let c = s.user, dir = s.direction, r = s.userSize * 0.5
            glow(c, r * 1.4, main, 0.45 * fade)
            // A bright bow in front, cutting the air.
            let front = CGPoint(x: c.x + dir.dx * r * 1.5, y: c.y + dir.dy * r * 1.5)
            var bow = Path()
            bow.move(to: CGPoint(x: c.x - dir.dy * r, y: c.y + dir.dx * r))
            bow.addQuadCurve(to: CGPoint(x: c.x + dir.dy * r, y: c.y - dir.dx * r), control: front)
            ctx.stroke(bow, with: .color(main.opacity(0.9 * fade)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            light.stroke(bow, with: .color(Color.white.opacity(fade)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            // Speed lines streaming off behind.
            for i in 0..<(reduced ? 5 : 9) {
                let cycle = (t * 4 + noise(i, 21)).truncatingRemainder(dividingBy: 1)
                let side = CGFloat(noise(i, 22) - 0.5) * r * 1.8
                let back = r * (0.4 + CGFloat(cycle) * 1.4)
                let length = r * CGFloat(0.5 + noise(i, 23) * 0.7)
                let from = CGPoint(x: c.x - dir.dx * back - dir.dy * side, y: c.y - dir.dy * back + dir.dx * side)
                var line = Path()
                line.move(to: from)
                line.addLine(to: CGPoint(x: from.x - dir.dx * length, y: from.y - dir.dy * length))
                ctx.stroke(line, with: .color(color(i).opacity(fade * (1 - cycle))),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
        }

        func bolts(_ w: FXWindow, _ count: Int) {
            guard let p = w.progress(t), count > 0 else { return }
            let sc = s.targetSize
            for i in 0..<count {
                let start = count > 1 ? Double(i) / Double(count) * 0.6 : 0
                let q = (p - start) / 0.4
                guard q >= 0, q < 1 else { continue }
                // A new jagged shape every few frames, like the games' flicker.
                let seed = Int(t * 16) + i * 31
                let top = CGPoint(x: s.target.x + CGFloat(noise(i, 24) - 0.5) * sc * 1.2, y: -6)
                let bottom = CGPoint(x: s.target.x + CGFloat(noise(i, 25) - 0.5) * sc * 0.5, y: s.target.y)
                var bolt = Path()
                bolt.move(to: top)
                for k in 1..<7 {
                    let u = Double(k) / 7
                    let along = lerp(top, bottom, u)
                    bolt.addLine(to: CGPoint(x: along.x + CGFloat(noise(seed + k, 26) - 0.5) * sc * 0.55, y: along.y))
                }
                bolt.addLine(to: bottom)
                let alpha = q < 0.2 ? 1 : 1 - (q - 0.2) / 0.8
                light.stroke(bolt, with: .color(main.opacity(0.55 * alpha)), style: StrokeStyle(lineWidth: 8, lineJoin: .miter))
                light.stroke(bolt, with: .color(core.opacity(alpha)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .miter))
                glow(bottom, sc * 0.55, main, 0.8 * alpha)
            }
        }

        func aura(_ anchor: FXAnchor, _ w: FXWindow) {
            guard let p = w.progress(t) else { return }
            let c = s.point(anchor), sc = s.scale(anchor), feet = s.feet(anchor)
            let fade = envelope(p, 0.2, 0.25)
            glow(c, sc * 0.85, main, 0.5 * fade)
            let count = reduced ? 8 : 16
            for i in 0..<count {
                let cycle = (t * 1.7 + noise(i, 27)).truncatingRemainder(dividingBy: 1)
                let a = noise(i, 28) * 2 * .pi
                let x = c.x + CGFloat(cos(a)) * sc * 0.42
                let y = feet - CGFloat(cycle) * sc * 1.25 + CGFloat(sin(a)) * sc * 0.08
                // A tongue of light pointing up.
                shape(.flame, at: CGPoint(x: x, y: y), angle: -.pi / 2, r: sc * 0.1 * CGFloat(1 - cycle * 0.6),
                      color: color(i), alpha: fade * (1 - cycle))
            }
        }

        func orbit(_ anchor: FXAnchor, _ w: FXWindow, _ count: Int, _ kind: FXShape) {
            guard let p = w.progress(t), count > 0 else { return }
            let c = s.point(anchor), sc = s.scale(anchor)
            let fade = envelope(p, 0.15, 0.2)
            let rx = sc * 0.7 * CGFloat(1 - 0.35 * p), ry = rx * 0.32
            let y = c.y + sc * 0.2 - sc * 0.55 * CGFloat(FXCurve.easeInOut(p))
            for i in 0..<count {
                let a = t * 7 + Double(i) / Double(count) * 2 * .pi
                let pos = CGPoint(x: c.x + CGFloat(cos(a)) * rx, y: y + CGFloat(sin(a)) * ry)
                let front = sin(a) > 0
                // Swords stand point up; the rest turn as they go round.
                let angle = kind == .blade ? -.pi / 2 : a + .pi / 2
                shape(kind, at: pos, angle: angle, r: sc * (kind == .blade ? 0.17 : 0.09),
                      color: color(i), alpha: fade * (front ? 1 : 0.55))
            }
        }

        func streaks(_ anchor: FXAnchor, _ w: FXWindow) {
            guard let p = w.progress(t) else { return }
            let c = s.point(anchor), sc = s.scale(anchor)
            let fade = envelope(p, 0.15, 0.25)
            // They rush past backwards, away from where it's facing.
            let back: CGFloat = s.direction.dx >= 0 ? -1 : 1
            for i in 0..<(reduced ? 5 : 10) {
                let cycle = (t * 3.2 + noise(i, 29)).truncatingRemainder(dividingBy: 1)
                let y = c.y + CGFloat(noise(i, 30) - 0.5) * sc * 1.2
                let x = c.x - back * sc * 0.9 + back * CGFloat(cycle) * sc * 1.8
                var line = Path()
                line.move(to: CGPoint(x: x, y: y))
                line.addLine(to: CGPoint(x: x - back * sc * 0.55, y: y))
                light.stroke(line, with: .color(color(i).opacity(fade * (1 - cycle))),
                             style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }
}
