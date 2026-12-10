//
//  BirthIslandView.swift
//  PokeNotch
//
//  Birth Island during the meteor showers (MythicalEvents): a night sky full of
//  shooting stars and an aurora, the island in the sea, and on it the triangle from
//  FireRed and LeafGreen. Touch it and it hops somewhere else; after the last touch
//  it shines, a meteor falls on it, it shatters and Deoxys comes down from space.
//  Next, and it's the wild battle (Ultra Balls).
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum BirthIslandTimeline {
    /// The triangle shines brighter and brighter, and the sky fills with meteors.
    static let meteorStart = 0.75
    /// The big meteor hits the triangle: a flash, and it shatters.
    static let impact = 1.6
    /// Deoxys comes down…
    static let descentStart = 1.85
    /// …and lands.
    static let landing = 2.8
    static let end = 3.2

    /// The white flash of the impact (0…1).
    static func flash(_ t: Double) -> Double {
        guard t >= impact else { return 0 }
        return 0.85 * max(0, 1 - (t - impact) / 0.6)
    }

    /// How far Deoxys still is from the ground (1 = out of sight above, 0 = landed).
    static func descent(_ t: Double) -> Double {
        let p = min(1, max(0, (t - descentStart) / (landing - descentStart)))
        return pow(1 - p, 2.2)
    }
}

/// Where things stand on the island, for a scene of `size`.
struct BirthIslandLayout {
    let size: CGSize

    var horizon: CGFloat { size.height * 0.5 }
    var islandWidth: CGFloat { min(size.width * 0.62, size.height * 2.6) }
    /// The island's top face: an ellipse seen from the side.
    var topCenter: CGPoint { CGPoint(x: size.width * 0.5, y: size.height * 0.64) }
    var topRadii: CGSize { CGSize(width: islandWidth * 0.36, height: size.height * 0.12) }
    /// The triangle's height.
    var triangle: CGFloat { max(20, size.height * 0.22) }

    /// The foot of the triangle at spot `i` (BirthIsland.spots).
    func spot(_ i: Int) -> CGPoint {
        let s = BirthIsland.spots[min(max(0, i), BirthIsland.spots.count - 1)]
        return CGPoint(x: topCenter.x + (s.x - 0.5) * topRadii.width * 2 * 0.8,
                       y: topCenter.y - topRadii.height * 0.35 + s.y * topRadii.height * 1.05)
    }
}

struct BirthIslandView: View {
    let event: MythicalEvent
    let loadSprite: (Int) async -> String?
    let onLater: () -> Void
    let onMeet: () async -> Void
    let onCry: () -> Void

    @State private var phase: BirthIslandPhase
    @State private var awakenedAt: Date?
    @State private var spritePath: String?
    @State private var finishing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `phase` and `awakenedAt` start somewhere else only for previews and snapshots.
    init(event: MythicalEvent, phase: BirthIslandPhase = .arrive(0), awakenedAt: Date? = nil, spritePath: String? = nil,
         loadSprite: @escaping (Int) async -> String?, onLater: @escaping () -> Void,
         onMeet: @escaping () async -> Void, onCry: @escaping () -> Void) {
        self.event = event
        self.loadSprite = loadSprite
        self.onLater = onLater
        self.onMeet = onMeet
        self.onCry = onCry
        _phase = State(initialValue: phase)
        _awakenedAt = State(initialValue: awakenedAt)
        _spritePath = State(initialValue: spritePath)
    }

    var body: some View {
        VStack(spacing: 6) {
            header
            BirthIslandScene(phase: phase, awakenedAt: awakenedAt, spritePath: spritePath,
                             reduced: reduceMotion, onTouch: touch)
                .frame(maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(hex: 0x7FA3FF), lineWidth: 2))
                .overlay(RoundedRectangle(cornerRadius: 8).inset(by: 2)
                    .strokeBorder(Color.white.opacity(0.3), lineWidth: 1))

            PokeCommandRow(height: 44) {
                PokeDialogBox(text: phase.text, hasMore: phase.advanced() != phase, light: true, onAdvance: advance)
            } commands: {
                commands
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .task { if spritePath == nil { spritePath = await loadSprite(event.speciesID) } }
        .task(id: awakenedAt) { await awaken() }
    }

    private var header: some View {
        HStack(spacing: 5) {
            PokeArrow(size: 6)
            Text(event.place.uppercased())
                .font(.poke(10)).tracking(0.3)
                .foregroundStyle(PokeUI.gold)
                .pokeTextShadow()
            Text("Aurora Ticket")
                .font(.poke(10))
                .foregroundStyle(PokeUI.text)
                .pokeTextShadow()
            Spacer(minLength: 0)
        }
        .frame(height: 14)
    }

    @ViewBuilder private var commands: some View {
        switch phase {
        case .arrive:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("Birth Island waits for you today")
            Button("Next", action: advance)
                .buttonStyle(.gameSecondary(compact: true))
        case .puzzle:
            Button("Later", action: onLater)
                .buttonStyle(.gameSecondary(compact: true))
                .help("Birth Island waits for you today")
        case .awaken:
            Button("Next", action: {})
                .buttonStyle(.gameSecondary(compact: true))
                .disabled(true)
        case .appeared:
            Button("Fight", action: advance)
                .buttonStyle(.game(PokeGameColors.fight, compact: true))
                .disabled(finishing)
        }
    }

    private func touch() {
        guard case .puzzle = phase else { return }
        let next = phase.touched()
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.6)) { phase = next }
        if next == .awaken { awakenedAt = Date() }
    }

    private func advance() {
        guard !finishing else { return }
        if let next = phase.advanced() {
            phase = next
        } else {
            finishing = true
            Task { await onMeet() }
        }
    }

    /// The meteor falls; Deoxys lands, cries, and waits.
    private func awaken() async {
        guard let start = awakenedAt, phase == .awaken else { return }
        let end = reduceMotion ? 0.8 : BirthIslandTimeline.end
        let left = end - Date().timeIntervalSince(start)
        if left > 0 { try? await Task.sleep(for: .milliseconds(Int(left * 1000))) }
        guard !Task.isCancelled, phase == .awaken else { return }
        onCry()
        phase = .appeared
    }
}

// MARK: - The scene

/// The night, the island, the triangle and, after the awakening, Deoxys.
private struct BirthIslandScene: View {
    let phase: BirthIslandPhase
    let awakenedAt: Date?
    let spritePath: String?
    let reduced: Bool
    let onTouch: () -> Void

    var body: some View {
        GeometryReader { geo in
            let layout = BirthIslandLayout(size: geo.size)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduced && phase != .awaken)) { context in
                let now = context.date.timeIntervalSinceReferenceDate
                let t = awakenedAt.map { context.date.timeIntervalSince($0) } ?? (phase == .appeared ? 99 : -1)
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in
                        let draw = BirthIslandPainter(ctx: ctx, layout: layout, now: reduced ? 0 : now, t: t,
                                                      phase: phase, reduced: reduced)
                        draw.night()
                        draw.island()
                        draw.awakening()
                    }
                    triangle(layout, now: now, t: t)
                    deoxys(layout, t: t)
                    Color.white.opacity(BirthIslandTimeline.flash(reduced ? max(t, BirthIslandTimeline.impact + 0.3) : t))
                        .allowsHitTesting(false)
                }
            }
        }
    }

    /// Touchable until the meteor hits it.
    @ViewBuilder private func triangle(_ layout: BirthIslandLayout, now: Double, t: Double) -> some View {
        if phase != .appeared, t < BirthIslandTimeline.impact {
            let foot = layout.spot(phase.spot)
            let size = layout.triangle
            let touches: Double = if case let .puzzle(n) = phase { Double(n) } else { phase == .awaken ? 8 : 0 }
            let glow = min(1, touches / Double(BirthIsland.touches) + max(0, t) / BirthIslandTimeline.impact)
            let bob = reduced ? 0 : sin(now * 2.4) * 1.5
            let shake = t > 0 && !reduced ? sin(now * 60) * 1.2 * min(1, t) : 0
            let shine = t > 0 ? min(1, t / BirthIslandTimeline.impact) : 0
            Button(action: onTouch) {
                TriangleStone(glow: glow, pulse: reduced ? 0.5 : 0.5 + 0.5 * sin(now * (3 + glow * 6)), shine: shine)
                    .frame(width: size * 1.6, height: size * 1.4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!(phase.isPuzzle))
            .id(phase.spot)
            .transition(.scale(scale: 0.2).combined(with: .opacity))
            .position(x: foot.x + shake, y: foot.y - size * 0.62 + bob)
            .accessibilityLabel("Strange triangle")
            .accessibilityHint(phase.isPuzzle ? "Touch it" : "")
        }
    }

    /// Deoxys coming down from space and standing where the triangle was.
    @ViewBuilder private func deoxys(_ layout: BirthIslandLayout, t: Double) -> some View {
        if t >= BirthIslandTimeline.descentStart || phase == .appeared {
            let fall = phase == .appeared ? 0 : BirthIslandTimeline.descent(reduced ? 9 : t)
            let foot = layout.spot(BirthIsland.spots.count - 1)
            let size = layout.size.height * 0.62
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFF8A3D).opacity(0.55), Color(hex: 0x3DE0FF).opacity(0.2), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.55))
                    .frame(width: size * 1.2, height: size * 1.1)
                    .offset(y: -size * 0.1)
                    .opacity(1 - fall * 0.5)
                SpriteImage(path: spritePath, size: size, grounded: true)
            }
            .frame(width: size * 1.3, height: size * 1.2, alignment: .bottom)
            .position(x: foot.x, y: foot.y - size * 0.6 - fall * layout.size.height * 1.1)
            .opacity(min(1, (1 - fall) * 3))
            .allowsHitTesting(false)
        }
    }
}

private extension BirthIslandPhase {
    var isPuzzle: Bool { if case .puzzle = self { true } else { false } }
}

/// The triangle: a stone of pale blue light, glowing more with every touch.
private struct TriangleStone: View {
    /// 0…1: how close it is to shining.
    let glow: Double
    /// 0…1, for its breathing light.
    let pulse: Double
    /// 0…1: it shines white before the meteor hits.
    var shine: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tri = CGRect(x: w * 0.19, y: h * 0.12, width: w * 0.62, height: h * 0.76)
            ZStack {
                Ellipse()
                    .fill(Color.black.opacity(0.35))
                    .frame(width: tri.width * 0.9, height: h * 0.1)
                    .position(x: w / 2, y: tri.maxY)
                Triangle()
                    .fill(Color(hex: 0x9EE7FF))
                    .frame(width: tri.width * (1.25 + 0.7 * shine), height: tri.height * (1.2 + 0.7 * shine))
                    .position(x: w / 2, y: tri.midY)
                    .blur(radius: 6 + glow * 6 + shine * 6)
                    .opacity(min(1, 0.2 + 0.45 * glow + 0.15 * pulse + 0.4 * shine))
                Triangle()
                    .fill(LinearGradient(colors: [Color(hex: 0xB8C8FF), Color(hex: 0x5866C2)], startPoint: .top, endPoint: .bottom))
                    .overlay(Triangle().stroke(Color(hex: 0x1C2248), lineWidth: 2))
                    .frame(width: tri.width, height: tri.height)
                    .position(x: w / 2, y: tri.midY)
                Triangle()
                    .fill(Color.white.opacity(0.35 + 0.4 * glow * pulse))
                    .frame(width: tri.width * 0.42, height: tri.height * 0.42)
                    .position(x: w / 2, y: tri.minY + tri.height * 0.58)
                Triangle()
                    .fill(Color.white)
                    .frame(width: tri.width, height: tri.height)
                    .position(x: w / 2, y: tri.midY)
                    .opacity(shine * 0.85)
            }
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Painting

/// Draws the night and the island on a Canvas.
private struct BirthIslandPainter {
    let ctx: GraphicsContext
    let layout: BirthIslandLayout
    /// Seconds, for the twinkling and the shooting stars (0 = still).
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    let phase: BirthIslandPhase
    let reduced: Bool

    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }

    /// A steady pseudo-random number in 0..<1 for `i`.
    private func rand(_ i: Int, _ salt: Int = 0) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 2_654_435_761 &+ salt &* 40_503 &+ 12_345)
        x ^= x >> 13; x = x &* 0x5851_F42D_4C95_7F2D; x ^= x >> 29
        return Double(x % 10_000) / 10_000
    }

    func night() {
        let sky = Path(CGRect(x: 0, y: 0, width: w, height: layout.horizon + 1))
        ctx.fill(sky, with: .linearGradient(Gradient(colors: [Color(hex: 0x070A24), Color(hex: 0x16205A), Color(hex: 0x2B3A7A)]),
                                            startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.horizon)))
        aurora()
        stars()
        moon()
        shootingStars()
        sea()
    }

    private func aurora() {
        var layer = ctx
        layer.addFilter(.blur(radius: 2.5))
        for band in 0..<2 {
            let color = band == 0 ? Color(hex: 0x5CF2B5) : Color(hex: 0xC48BFF)
            let y0 = h * (0.06 + 0.1 * Double(band))
            let fall = h * (band == 0 ? 0.24 : 0.16)
            var x: CGFloat = w * (band == 0 ? 0.22 : 0.4)
            let stop = w * (band == 0 ? 0.98 : 0.85)
            while x < stop {
                let u = Double(x / w)
                let top = y0 + sin(u * 9 + now * 0.35 + Double(band) * 2) * h * 0.05
                let edge = min(1, min(u - (band == 0 ? 0.22 : 0.4), (band == 0 ? 0.98 : 0.85) - u) * 8)
                let flicker = 0.55 + 0.45 * sin(u * 37 + now * 1.1 + Double(band))
                let alpha = (band == 0 ? 0.42 : 0.26) * edge * flicker
                let rect = CGRect(x: x, y: top, width: 2.2, height: fall * (0.7 + 0.3 * sin(u * 13 + now * 0.5)))
                layer.fill(Path(rect), with: .linearGradient(Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                                                             startPoint: CGPoint(x: x, y: rect.minY),
                                                             endPoint: CGPoint(x: x, y: rect.maxY)))
                x += 3
            }
        }
    }

    private func stars() {
        for i in 0..<48 {
            let x = w * rand(i), y = layout.horizon * 0.95 * rand(i, 1)
            let twinkle = 0.45 + 0.55 * (0.5 + 0.5 * sin(now * (1.5 + rand(i, 2) * 2) + rand(i, 3) * 6))
            let s: CGFloat = rand(i, 4) > 0.8 ? 2 : 1
            ctx.fill(Path(CGRect(x: x, y: y, width: s, height: s)), with: .color(.white.opacity(twinkle)))
        }
    }

    private func moon() {
        let c = CGPoint(x: w * 0.12, y: h * 0.2), r = h * 0.06
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 2.4, y: c.y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF6D0).opacity(0.25), .clear]),
                                       center: c, startRadius: r, endRadius: r * 2.4))
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF6D0)))
    }

    /// Shooting stars, more and more of them while the triangle shines.
    private func shootingStars() {
        guard !reduced else { return }
        let rush = t > 0 && t < BirthIslandTimeline.impact
        let period = rush ? 0.22 : 0.85
        let life = 0.7
        let first = Int((now - life) / period)
        for n in first...Int(now / period) {
            let age = now - Double(n) * period
            guard age >= 0, age < life else { continue }
            let p = age / life
            let start = CGPoint(x: w * (0.25 + 0.8 * rand(n, 7)), y: layout.horizon * (0.02 + 0.4 * rand(n, 8)))
            let length = h * (0.25 + 0.25 * rand(n, 9))
            let dir = CGVector(dx: -0.86, dy: 0.5)
            let head = CGPoint(x: start.x + dir.dx * length * 1.6 * p, y: start.y + dir.dy * length * 1.6 * p)
            let tail = CGPoint(x: head.x - dir.dx * length * min(1, p * 2.5), y: head.y - dir.dy * length * min(1, p * 2.5))
            let fade = sin(p * .pi)
            var streak = Path()
            streak.move(to: tail)
            streak.addLine(to: head)
            ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.9 * fade)]),
                                                     startPoint: tail, endPoint: head), lineWidth: 1.5)
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - 1.5, y: head.y - 1.5, width: 3, height: 3)),
                     with: .color(.white.opacity(fade)))
        }
    }

    private func sea() {
        let top = layout.horizon
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x1E2F66), Color(hex: 0x0B1434)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        // The moon on the water, and the waves catching the starlight.
        for i in 0..<16 {
            let y = top + (h - top) * CGFloat(i) / 16 + 2
            let wobble = sin(now * 1.3 + Double(i)) * 3
            let width = 6 + CGFloat(i) * 1.4
            ctx.fill(Path(CGRect(x: w * 0.12 - width / 2 + wobble, y: y, width: width, height: 1.5)),
                     with: .color(Color(hex: 0xFFF6D0).opacity(0.35 - Double(i) * 0.015)))
        }
        for i in 0..<22 {
            let x = w * rand(i, 20), y = top + (h - top) * (0.1 + 0.85 * rand(i, 21))
            let shimmer = 0.5 + 0.5 * sin(now * 1.7 + rand(i, 22) * 6)
            ctx.fill(Path(CGRect(x: x, y: y, width: 5 + 6 * rand(i, 23), height: 1)),
                     with: .color(Color(hex: 0x7FA3FF).opacity(0.25 * shimmer)))
        }
    }

    func island() {
        let c = layout.topCenter, r = layout.topRadii, half = layout.islandWidth / 2
        let water = h * 0.97
        // The cliff: rocky sides from the edge of the top down into the sea.
        func side(_ dir: CGFloat) -> [CGPoint] {
            (0...6).map { k in
                let f = CGFloat(k) / 6
                let jag = k == 0 || k == 6 ? 0 : CGFloat(rand(k, dir > 0 ? 50 : 51) - 0.5) * half * 0.1
                return CGPoint(x: c.x + dir * (r.width + (half - r.width) * pow(f, 0.8)) + dir * jag,
                               y: c.y + (water - c.y) * f)
            }
        }
        let left = side(-1), right = side(1)
        var cliff = Path()
        cliff.move(to: left[0])
        for p in left.dropFirst() { cliff.addLine(to: p) }
        for p in right.reversed() { cliff.addLine(to: p) }
        cliff.closeSubpath()
        ctx.fill(cliff, with: .linearGradient(Gradient(colors: [Color(hex: 0x6A6086), Color(hex: 0x2A2440)]),
                                              startPoint: CGPoint(x: 0, y: c.y), endPoint: CGPoint(x: 0, y: water)))
        // Moonlight on the left faces, shadow on the right.
        var lit = Path()
        lit.move(to: left[0])
        for p in left.dropFirst() { lit.addLine(to: p) }
        lit.addLine(to: CGPoint(x: c.x - half * 0.35, y: water))
        lit.addLine(to: CGPoint(x: c.x - r.width * 0.45, y: c.y))
        lit.closeSubpath()
        ctx.fill(lit, with: .color(Color(hex: 0xB9B2DA).opacity(0.18)))
        var shade = Path()
        shade.move(to: right[0])
        for p in right.dropFirst() { shade.addLine(to: p) }
        shade.addLine(to: CGPoint(x: c.x + half * 0.3, y: water))
        shade.addLine(to: CGPoint(x: c.x + r.width * 0.5, y: c.y))
        shade.closeSubpath()
        ctx.fill(shade, with: .color(Color(hex: 0x0E0A1E).opacity(0.3)))
        // Cracks running down the rock.
        for i in 0..<7 {
            let x0 = c.x + CGFloat(rand(i, 60) - 0.5) * r.width * 1.7
            var crack = Path()
            crack.move(to: CGPoint(x: x0, y: c.y + r.height * 0.6))
            var p = CGPoint(x: x0, y: c.y + r.height * 0.6)
            for k in 0..<4 {
                p = CGPoint(x: p.x + CGFloat(rand(i * 4 + k, 61) - 0.5) * 10 + (x0 - c.x) * 0.06,
                            y: p.y + (water - c.y) * (0.1 + 0.08 * CGFloat(rand(i * 4 + k, 62))))
                crack.addLine(to: p)
            }
            ctx.stroke(crack, with: .color(Color(hex: 0x15112A).opacity(0.55)), lineWidth: 1.5)
        }
        ctx.stroke(cliff, with: .color(Color(hex: 0x15112A)), lineWidth: 2)
        // Foam where it meets the sea.
        for i in 0..<8 {
            let x = c.x - half + layout.islandWidth * (CGFloat(i) + 0.5) / 8
            let lift = sin(now * 1.6 + Double(i)) * 1.5
            ctx.fill(Path(ellipseIn: CGRect(x: x - 10, y: water - 2 + lift, width: 20, height: 3)),
                     with: .color(.white.opacity(0.35)))
        }
        // The top, lit by the moon: rock, grass at its rim and a few stones.
        let topRect = CGRect(x: c.x - r.width, y: c.y - r.height, width: r.width * 2, height: r.height * 2)
        let top = Path(ellipseIn: topRect)
        ctx.fill(top, with: .linearGradient(Gradient(colors: [Color(hex: 0xA59EC6), Color(hex: 0x7A739C)]),
                                            startPoint: CGPoint(x: 0, y: topRect.minY), endPoint: CGPoint(x: 0, y: topRect.maxY)))
        var inner = ctx
        inner.clip(to: top)
        for i in 0..<10 {
            let a = Double.pi * 2 * Double(i) / 10 + rand(i, 70)
            let p = CGPoint(x: c.x + cos(a) * r.width * 0.92, y: c.y + sin(a) * r.height * 0.9)
            inner.fill(Path(ellipseIn: CGRect(x: p.x - 14, y: p.y - 5, width: 28, height: 10)),
                       with: .color(Color(hex: 0x4E8A5A).opacity(0.8)))
        }
        for i in 0..<5 {
            let p = CGPoint(x: c.x + CGFloat(rand(i, 80) - 0.5) * r.width * 1.3,
                            y: c.y + CGFloat(rand(i, 81) - 0.3) * r.height * 0.9)
            inner.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 1.5, width: 6, height: 3)),
                       with: .color(Color(hex: 0x5A5276)))
        }
        ctx.stroke(top, with: .color(Color(hex: 0x15112A)), lineWidth: 2)
    }

    /// The big meteor, the impact and the triangle's shards.
    func awakening() {
        guard t > 0 else { return }
        let foot = layout.spot(BirthIsland.spots.count - 1)
        let target = CGPoint(x: foot.x, y: foot.y - layout.triangle * 0.6)
        if !reduced, t >= BirthIslandTimeline.meteorStart, t < BirthIslandTimeline.impact {
            let p = (t - BirthIslandTimeline.meteorStart) / (BirthIslandTimeline.impact - BirthIslandTimeline.meteorStart)
            let from = CGPoint(x: w * 0.92, y: -h * 0.08)
            let e = pow(p, 1.6)
            let head = CGPoint(x: from.x + (target.x - from.x) * e, y: from.y + (target.y - from.y) * e)
            let tail = CGPoint(x: head.x + (from.x - target.x) * 0.45, y: head.y + (from.y - target.y) * 0.45)
            var streak = Path()
            streak.move(to: tail)
            streak.addLine(to: head)
            ctx.stroke(streak, with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFF6A2B).opacity(0.8), Color(hex: 0xFFE9A8)]),
                                                     startPoint: tail, endPoint: head), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            let r: CGFloat = 8 + 4 * p
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - r * 2.5, y: head.y - r * 2.5, width: r * 5, height: r * 5)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0xFFB45A).opacity(0.7), .clear]),
                                           center: head, startRadius: r * 0.5, endRadius: r * 2.5))
            ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)), with: .color(.white))
        }
        if !reduced, t < BirthIslandTimeline.impact {
            let strength = min(1, t / BirthIslandTimeline.impact)
            for i in 0..<10 {
                let a = Double(i) / 10 * 2 * .pi + now * 0.8
                let len = layout.triangle * (1.2 + 1.4 * strength) * (0.7 + 0.3 * rand(i, 90))
                var ray = Path()
                ray.move(to: target)
                ray.addLine(to: CGPoint(x: target.x + cos(a) * len, y: target.y + sin(a) * len * 0.8))
                ctx.stroke(ray, with: .linearGradient(Gradient(colors: [Color(hex: 0xDFF6FF).opacity(0.7 * strength), .clear]),
                                                      startPoint: target,
                                                      endPoint: CGPoint(x: target.x + cos(a) * len, y: target.y + sin(a) * len * 0.8)),
                           lineWidth: 2)
            }
        }
        guard t >= BirthIslandTimeline.impact else { return }
        let since = t - BirthIslandTimeline.impact
        // A ring of light across the island.
        if since < 0.9 {
            let ring = layout.topRadii.width * (0.3 + 1.6 * since)
            let rect = CGRect(x: foot.x - ring, y: foot.y - ring * 0.25, width: ring * 2, height: ring * 0.5)
            ctx.stroke(Path(ellipseIn: rect), with: .color(Color(hex: 0x9EE7FF).opacity(0.9 * (1 - since / 0.9))), lineWidth: 3)
        }
        // The shards fly off and fade.
        if since < 0.9, !reduced {
            for i in 0..<9 {
                let a = Double(i) / 9 * 2 * .pi + rand(i, 40)
                let d = (20 + 50 * rand(i, 41)) * since / 0.9
                let p = CGPoint(x: target.x + cos(a) * d, y: target.y + sin(a) * d * 0.7 + 30 * since * since)
                let s = 3 + 4 * rand(i, 42)
                var shard = Path()
                shard.move(to: CGPoint(x: 0, y: -s))
                shard.addLine(to: CGPoint(x: s, y: s))
                shard.addLine(to: CGPoint(x: -s, y: s))
                shard.closeSubpath()
                var piece = ctx
                piece.translateBy(x: p.x, y: p.y)
                piece.rotate(by: .radians(a + since * 8))
                piece.fill(shard, with: .color(Color(hex: 0xB8C8FF).opacity(1 - since / 0.9)))
            }
        }
        // Light rains down where Deoxys is coming.
        if t < BirthIslandTimeline.landing + 0.3 {
            let fade = min(1, (BirthIslandTimeline.landing + 0.3 - t) / 0.5)
            var glow = ctx
            glow.addFilter(.blur(radius: 6))
            let beam = CGRect(x: foot.x - 16, y: 0, width: 32, height: foot.y)
            glow.fill(Path(beam), with: .linearGradient(Gradient(colors: [.clear, Color(hex: 0xFFB45A).opacity(0.4 * fade), .clear]),
                                                        startPoint: CGPoint(x: beam.minX, y: 0), endPoint: CGPoint(x: beam.maxX, y: 0)))
        }
    }
}
