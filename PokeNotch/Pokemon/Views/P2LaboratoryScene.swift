//
//  P2LaboratoryScene.swift
//  PokeNotch
//
//  The P2 Laboratory (MythicalEvents.p2Laboratory), the lab out at sea where Team
//  Plasma brought Genesect back, at night: steel walls, portholes onto the dark sea,
//  pipes, green monitors, and a glass capsule in the middle holding a fossil, with
//  Genesect's four Drives on its base. Switches flash on the walls; touch one and it
//  sends power down its cable into the capsule. After the last one the alarms spin,
//  lightning crawls over the capsule, the glass cracks and bursts, and Genesect rises
//  out of the steam.
//

import SwiftUI

/// The awakening's moments, in seconds from the last touch.
enum P2LaboratoryTimeline {
    /// The glass starts cracking…
    static let crackStart = 0.4
    /// …while the power surges, lightning crawls over the capsule…
    static let surgeEnd = 1.0
    /// …and the glass bursts…
    static let shatter = 1.3
    /// …and Genesect rises out of the steam.
    static let riseStart = 1.3
    static let riseEnd = 2.2
    static let end = 3.2
}

/// Where things stand in the lab, for a scene of `size`.
struct P2LaboratoryLayout {
    let size: CGSize

    private var w: CGFloat { size.width }
    private var h: CGFloat { size.height }

    /// Where the floor begins.
    var floor: CGFloat { h * 0.78 }
    /// The capsule: its middle, width and height (its base stands on the floor).
    var capsule: CGPoint { CGPoint(x: w * 0.5, y: h * 0.5) }
    var capsuleWidth: CGFloat { h * 0.32 }
    var capsuleHeight: CGFloat { h * 0.5 }
    /// The capsule's base, with the Drives on it.
    var base: CGRect {
        CGRect(x: capsule.x - capsuleWidth * 0.75, y: capsule.y + capsuleHeight / 2, width: capsuleWidth * 1.5, height: h * 0.14)
    }

    /// A switch on the wall at a spot.
    func switchPoint(_ s: RitualSpot) -> CGPoint {
        CGPoint(x: w * (0.06 + 0.88 * CGFloat(s.x)), y: h * (0.16 + 0.56 * CGFloat(s.y)))
    }

    var switchSize: CGFloat { max(18, h * 0.2) }
    /// Where Genesect's feet land once it's out: on the floor in front of the capsule.
    var genesect: CGPoint { CGPoint(x: w * 0.5, y: h * 0.97) }

    /// Genesect's feet as it jumps out of the capsule at `t`.
    func jump(_ t: Double) -> CGPoint {
        let from = CGPoint(x: capsule.x, y: base.minY)
        let p = SceneNoise.progress(t, P2LaboratoryTimeline.riseStart, P2LaboratoryTimeline.riseEnd)
        if p <= 0 { return from }
        if p >= 1 { return genesect }
        let u = 1 - pow(1 - CGFloat(p), 2)
        return CGPoint(x: from.x, y: from.y + (genesect.y - from.y) * u - CGFloat(sin(p * .pi)) * h * 0.32)
    }
}

struct P2LaboratoryScene: View {
    let scene: RitualScene

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = P2LaboratoryLayout(size: size)
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.walls()
                    draw.portholes()
                    draw.monitors()
                    draw.pipes()
                    draw.floor()
                    draw.cables()
                    draw.capsule()
                    draw.flippedSwitches()
                }
                lever(layout, now: now)
                genesect(layout, now: now, t: t)
                Canvas { ctx, _ in
                    let draw = painter(ctx, layout, now: now, t: t)
                    draw.lightning()
                    draw.burst()
                    draw.steam()
                    draw.alarms()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func painter(_ ctx: GraphicsContext, _ layout: P2LaboratoryLayout, now: Double, t: Double) -> P2LaboratoryPainter {
        let count = scene.phase.isPuzzle ? scene.phase.touches(scene.ritual) : (t >= 0 ? scene.ritual.touches : 0)
        return P2LaboratoryPainter(ctx: ctx, layout: layout, now: now, t: t,
                                   flipped: scene.ritual.spots.prefix(count).map { layout.switchPoint($0) },
                                   progress: scene.progress, reduced: scene.reduced)
    }

    /// The switch flashing on the wall.
    @ViewBuilder private func lever(_ layout: P2LaboratoryLayout, now: Double) -> some View {
        if scene.showsTouch {
            let size = layout.switchSize
            RitualTouch(scene: scene, at: layout.switchPoint(scene.spot), size: CGSize(width: size * 1.3, height: size * 1.4),
                        name: "Flashing switch") {
                LabSwitch(now: now)
            }
        }
    }

    /// Genesect rising out of the broken capsule.
    @ViewBuilder private func genesect(_ layout: P2LaboratoryLayout, now: Double, t: Double) -> some View {
        if t >= P2LaboratoryTimeline.riseStart || scene.phase == .appeared {
            let size = layout.size.height * 0.76
            let p = SceneNoise.progress(t, P2LaboratoryTimeline.riseStart, P2LaboratoryTimeline.riseEnd)
            let eased = 1 - pow(1 - p, 3)
            let feet = layout.jump(t)
            let landed = SceneNoise.progress(t, P2LaboratoryTimeline.riseEnd - 0.1, P2LaboratoryTimeline.riseEnd + 0.2)
            ZStack(alignment: .topLeading) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xF07AFF).opacity(0.45), Color(hex: 0xC04AE8).opacity(0.15), .clear],
                                         center: .center, startRadius: 2, endRadius: size * 0.5))
                    .frame(width: size * 1.1, height: size * 1.1)
                    .position(x: feet.x, y: feet.y - size * 0.42 * (0.5 + 0.5 * eased))
                StandingSprite(path: scene.spritePath, size: size, feet: feet, shadowWidth: 0.62,
                               shadow: 0.5 * landed, scale: 0.5 + 0.5 * eased)
            }
            .opacity(SceneNoise.progress(t, P2LaboratoryTimeline.riseStart, P2LaboratoryTimeline.riseStart + 0.3))
            .allowsHitTesting(false)
        }
    }
}

/// A switch box on the wall: a lever waiting to be thrown and a light flashing.
private struct LabSwitch: View {
    let now: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let s = min(size.width, size.height) * 0.36
            let blink = sin(now * 6) > 0
            // A ring pulsing around it.
            let u = (now * 0.9).truncatingRemainder(dividingBy: 1)
            let rr = s * (1.1 + 0.5 * CGFloat(u))
            ctx.stroke(Path(roundedRect: CGRect(x: c.x - rr, y: c.y - rr * 1.15, width: rr * 2, height: rr * 2.3), cornerRadius: rr * 0.3),
                       with: .color(Color(hex: 0xFFD84A).opacity(0.7 * (1 - u))), lineWidth: 1.5)
            let box = CGRect(x: c.x - s * 0.8, y: c.y - s, width: s * 1.6, height: s * 2)
            ctx.fill(Path(roundedRect: box, cornerRadius: 3), with: .linearGradient(Gradient(colors: [Color(hex: 0x9AA6B4), Color(hex: 0x5A6674)]),
                                                                                    startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 3), with: .color(Color(hex: 0x1A2028)), lineWidth: 1)
            // Hazard stripes along the bottom.
            var stripes = Path()
            for k in 0..<4 {
                let x = box.minX + box.width * CGFloat(k) / 4
                stripes.move(to: CGPoint(x: x, y: box.maxY - 1))
                stripes.addLine(to: CGPoint(x: x + box.width / 8, y: box.maxY - s * 0.3))
                stripes.addLine(to: CGPoint(x: x + box.width / 4, y: box.maxY - s * 0.3))
                stripes.addLine(to: CGPoint(x: x + box.width / 8, y: box.maxY - 1))
                stripes.closeSubpath()
            }
            ctx.fill(Path(CGRect(x: box.minX + 1, y: box.maxY - s * 0.3, width: box.width - 2, height: s * 0.3 - 1)), with: .color(Color(hex: 0xF2C14E)))
            ctx.fill(stripes, with: .color(Color(hex: 0x1A2028)))
            // The lever, up.
            var lever = Path()
            lever.move(to: CGPoint(x: c.x, y: c.y + s * 0.2))
            lever.addLine(to: CGPoint(x: c.x + s * 0.3, y: c.y - s * 0.45))
            ctx.stroke(lever, with: .color(Color(hex: 0x2A3038)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + s * 0.3 - s * 0.2, y: c.y - s * 0.45 - s * 0.2, width: s * 0.4, height: s * 0.4)),
                     with: .color(Color(hex: 0xE84A4A)))
            // The light.
            let light = CGPoint(x: c.x - s * 0.4, y: c.y - s * 0.6)
            if blink {
                ctx.fill(Path(ellipseIn: CGRect(x: light.x - s * 0.5, y: light.y - s * 0.5, width: s, height: s)),
                         with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE04A).opacity(0.8), .clear]), center: light, startRadius: 0, endRadius: s * 0.5))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: light.x - s * 0.16, y: light.y - s * 0.16, width: s * 0.32, height: s * 0.32)),
                     with: .color(Color(hex: blink ? 0xFFF2A0 : 0x8A6A20)))
        }
    }
}

/// Draws the lab, the capsule, the power and the breakout.
private struct P2LaboratoryPainter {
    let ctx: GraphicsContext
    let layout: P2LaboratoryLayout
    let now: Double
    /// Seconds since the awakening (negative before).
    let t: Double
    /// The switches thrown so far.
    let flipped: [CGPoint]
    /// 0…1: how much power the capsule has.
    let progress: Double
    let reduced: Bool

    private typealias T = P2LaboratoryTimeline
    private var w: CGFloat { layout.size.width }
    private var h: CGFloat { layout.size.height }
    private func rand(_ i: Int, _ salt: Int = 0) -> Double { SceneNoise.rand(i, salt) }
    private var broken: Bool { t >= T.shatter }
    /// 0…1: the power surge before the glass bursts.
    private var surge: Double { t >= 0 ? SceneNoise.progress(t, 0, T.surgeEnd) : 0 }
    private let ink = Color(hex: 0x0C1218)

    func walls() {
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: layout.floor)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x1A2430), Color(hex: 0x2C3A4A)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.floor)))
        // Steel panels with rivets.
        var seams = Path(), rivets = Path()
        let cols = 10
        for k in 0...cols {
            let x = w * CGFloat(k) / CGFloat(cols)
            seams.move(to: CGPoint(x: x, y: 0))
            seams.addLine(to: CGPoint(x: x, y: layout.floor))
            for row in 0..<3 {
                let y = layout.floor * (0.12 + 0.36 * CGFloat(row))
                rivets.addEllipse(in: CGRect(x: x + 3, y: y, width: 2, height: 2))
                rivets.addEllipse(in: CGRect(x: x - 5, y: y, width: 2, height: 2))
            }
        }
        seams.move(to: CGPoint(x: 0, y: layout.floor * 0.5))
        seams.addLine(to: CGPoint(x: w, y: layout.floor * 0.5))
        ctx.stroke(seams, with: .color(Color(hex: 0x0E141C)), lineWidth: 1.2)
        ctx.fill(rivets, with: .color(Color(hex: 0x5A6A7A)))
        // A Team Plasma emblem on the back wall, half worn off.
        let e = CGPoint(x: w * 0.5, y: h * 0.16), r = h * 0.08
        var shield = Path()
        shield.move(to: CGPoint(x: e.x - r, y: e.y - r * 0.8))
        shield.addLine(to: CGPoint(x: e.x + r, y: e.y - r * 0.8))
        shield.addLine(to: CGPoint(x: e.x + r, y: e.y + r * 0.1))
        shield.addQuadCurve(to: CGPoint(x: e.x, y: e.y + r), control: CGPoint(x: e.x + r, y: e.y + r * 0.7))
        shield.addQuadCurve(to: CGPoint(x: e.x - r, y: e.y + r * 0.1), control: CGPoint(x: e.x - r, y: e.y + r * 0.7))
        shield.closeSubpath()
        ctx.stroke(shield, with: .color(Color(hex: 0x6A7A8A).opacity(0.35)), lineWidth: 1.5)
        var p = Path()
        p.move(to: CGPoint(x: e.x - r * 0.3, y: e.y + r * 0.5))
        p.addLine(to: CGPoint(x: e.x - r * 0.3, y: e.y - r * 0.5))
        p.addQuadCurve(to: CGPoint(x: e.x - r * 0.3, y: e.y), control: CGPoint(x: e.x + r * 0.5, y: e.y - r * 0.3))
        ctx.stroke(p, with: .color(Color(hex: 0x6A7A8A).opacity(0.35)), lineWidth: 1.5)
    }

    /// Round windows onto the night sea.
    func portholes() {
        for x in [w * 0.06, w * 0.94] {
            let c = CGPoint(x: x, y: h * 0.14), r = h * 0.075
            let glass = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.fill(glass, with: .linearGradient(Gradient(colors: [Color(hex: 0x0A1830), Color(hex: 0x1A3A5A)]),
                                                  startPoint: CGPoint(x: c.x, y: c.y - r), endPoint: CGPoint(x: c.x, y: c.y + r)))
            var waves = Path()
            for k in 0..<3 {
                let y = c.y + r * (0.2 + 0.25 * CGFloat(k))
                waves.move(to: CGPoint(x: c.x - r, y: y))
                waves.addQuadCurve(to: CGPoint(x: c.x + r, y: y), control: CGPoint(x: c.x + CGFloat(sin(now + Double(k))) * r, y: y - 2))
            }
            var clipped = ctx
            clipped.clip(to: glass)
            clipped.stroke(waves, with: .color(Color(hex: 0x6A9AC8).opacity(0.5)), lineWidth: 0.8)
            clipped.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.6, width: r * 0.35, height: r * 0.35)), with: .color(Color(hex: 0xF2F2D8)))
            ctx.stroke(glass, with: .color(Color(hex: 0x8A9AAA)), lineWidth: 2.5)
            ctx.stroke(glass, with: .color(ink), lineWidth: 0.8)
        }
    }

    /// Monitors on the back wall: green readouts that turn red in the surge.
    func monitors() {
        let alarm = t >= 0 && t < T.riseEnd + 0.4
        for (i, x) in [w * 0.22, w * 0.36, w * 0.64, w * 0.78].enumerated() {
            let screen = CGRect(x: x - h * 0.13, y: h * 0.28, width: h * 0.26, height: h * 0.17)
            ctx.fill(Path(roundedRect: screen.insetBy(dx: -3, dy: -3), cornerRadius: 3), with: .color(Color(hex: 0x3A4654)))
            let on = alarm ? Color(hex: 0xFF4A4A) : Color(hex: 0x4AF27A)
            ctx.fill(Path(screen), with: .color(Color(hex: alarm ? 0x2A0A0E : 0x061A10)))
            if alarm && !reduced && sin(now * 10) > 0 {
                ctx.fill(Path(screen), with: .color(on.opacity(0.25)))
            }
            if i % 2 == 0 {
                // A waveform.
                var wave = Path()
                for s in 0...20 {
                    let u = CGFloat(s) / 20
                    let y = screen.midY + CGFloat(sin(Double(u) * 12 + now * 4 + Double(i))) * screen.height * 0.25 * CGFloat(0.4 + progress)
                    if s == 0 { wave.move(to: CGPoint(x: screen.minX + 2, y: y)) } else { wave.addLine(to: CGPoint(x: screen.minX + 2 + (screen.width - 4) * u, y: y)) }
                }
                ctx.stroke(wave, with: .color(on), lineWidth: 1)
            } else {
                // Lines of text scrolling.
                var lines = Path()
                let scroll = Int(now * 3)
                for row in 0..<4 {
                    let len = screen.width * CGFloat(0.3 + 0.6 * rand(row + scroll, i))
                    let y = screen.minY + screen.height * (0.2 + 0.2 * CGFloat(row))
                    lines.addRect(CGRect(x: screen.minX + 3, y: y, width: len - 6, height: 1.5))
                }
                ctx.fill(lines, with: .color(on.opacity(0.85)))
            }
            // A meter under it, filling with power.
            let meter = CGRect(x: screen.minX, y: screen.maxY + 5, width: screen.width, height: 3)
            ctx.fill(Path(meter), with: .color(Color(hex: 0x0A1016)))
            ctx.fill(Path(CGRect(x: meter.minX, y: meter.minY, width: meter.width * CGFloat(min(1, progress + surge)), height: meter.height)),
                     with: .color(Color(hex: 0xF2C14E)))
        }
    }

    /// Pipes along the ceiling, with a little steam leaking.
    func pipes() {
        for (y, thick) in [(h * 0.03, h * 0.035), (h * 0.075, h * 0.025)] as [(CGFloat, CGFloat)] {
            let rect = CGRect(x: 0, y: y, width: w, height: thick)
            ctx.fill(Path(rect), with: .linearGradient(Gradient(colors: [Color(hex: 0x8A96A4), Color(hex: 0x3A4450)]),
                                                       startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
            var joints = Path()
            for k in 0..<8 { joints.addRect(CGRect(x: w * CGFloat(k) / 8 + w * 0.05, y: y - 1, width: 4, height: thick + 2)) }
            ctx.fill(joints, with: .color(Color(hex: 0x5A6674)))
        }
        // A cable from the ceiling down to the capsule's top.
        var cable = Path()
        let top = CGPoint(x: layout.capsule.x, y: layout.capsule.y - layout.capsuleHeight / 2)
        cable.move(to: CGPoint(x: top.x - 4, y: h * 0.1))
        cable.addLine(to: CGPoint(x: top.x - 4, y: top.y))
        cable.move(to: CGPoint(x: top.x + 4, y: h * 0.1))
        cable.addLine(to: CGPoint(x: top.x + 4, y: top.y))
        ctx.stroke(cable, with: .color(Color(hex: 0x1A2028)), lineWidth: 3)
        // Steam puffing from a valve.
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        for i in 0..<4 {
            let u = reduced ? 0.5 : (now * 0.5 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
            let p = CGPoint(x: w * 0.3 + CGFloat(u) * w * 0.03, y: h * 0.11 + CGFloat(u) * h * 0.08)
            let r = h * 0.02 * CGFloat(1 + 2 * u)
            soft.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.25 * (1 - u))))
        }
    }

    /// The metal grating floor.
    func floor() {
        let top = layout.floor
        ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top + 2)),
                 with: .linearGradient(Gradient(colors: [Color(hex: 0x3A4654), Color(hex: 0x1A222C)]),
                                       startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        var grid = Path()
        for k in -12...12 {
            let x = w * 0.5 + CGFloat(k) * w * 0.05
            grid.move(to: CGPoint(x: x, y: top))
            grid.addLine(to: CGPoint(x: w * 0.5 + (x - w * 0.5) * 2.2, y: h))
        }
        for k in 1...3 {
            let y = top + (h - top) * pow(CGFloat(k) / 4, 1.3)
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: w, y: y))
        }
        ctx.stroke(grid, with: .color(Color(hex: 0x0E141C)), lineWidth: 1)
        ctx.fill(Path(CGRect(x: 0, y: top - 1, width: w, height: 2)), with: .color(Color(hex: 0x5A6A7A)))
        // The capsule's light pooling on the floor.
        let c = CGPoint(x: layout.capsule.x, y: top + (h - top) * 0.4)
        let glow = 0.2 + 0.4 * progress + 0.4 * surge
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - w * 0.2, y: c.y - h * 0.06, width: w * 0.4, height: h * 0.12)),
                 with: .radialGradient(Gradient(colors: [Color(hex: 0x4AF2C8).opacity(0.35 * glow), .clear]), center: c, startRadius: 0, endRadius: w * 0.2))
    }

    /// Cables from the thrown switches to the capsule, with power running down them.
    func cables() {
        guard !flipped.isEmpty, !broken || t < T.shatter + 0.5 else { return }
        let target = CGPoint(x: layout.base.midX, y: layout.base.midY)
        var lines = Path(), sparks = Path()
        for (i, from) in flipped.enumerated() {
            let start = CGPoint(x: from.x, y: from.y + layout.switchSize * 0.35)
            let control = CGPoint(x: from.x, y: layout.floor + h * 0.02)
            var cable = Path()
            cable.move(to: start)
            cable.addQuadCurve(to: target, control: control)
            lines.addPath(cable)
            // A pulse running along it.
            for k in 0..<2 {
                let u = reduced ? 0.5 : (now * (0.8 + surge * 2) + Double(i) * 0.3 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                let a = CGFloat(1 - u), b = CGFloat(u)
                let p = CGPoint(x: a * a * start.x + 2 * a * b * control.x + b * b * target.x,
                                y: a * a * start.y + 2 * a * b * control.y + b * b * target.y)
                sparks.addEllipse(in: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5))
            }
        }
        ctx.stroke(lines, with: .color(Color(hex: 0x0A0E14)), lineWidth: 2.5)
        ctx.stroke(lines, with: .color(Color(hex: 0xF2C14E).opacity(0.35)), lineWidth: 1)
        var soft = ctx
        soft.addFilter(.blur(radius: 2))
        soft.fill(sparks, with: .color(Color(hex: 0xFFE89A)))
        ctx.fill(sparks, with: .color(.white.opacity(0.9)))
    }

    /// The thrown switches: lever down, light green.
    func flippedSwitches() {
        let s = layout.switchSize * 0.36
        for c in flipped {
            let box = CGRect(x: c.x - s * 0.8, y: c.y - s, width: s * 1.6, height: s * 2)
            ctx.fill(Path(roundedRect: box, cornerRadius: 3), with: .color(Color(hex: 0x6A7684)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 3), with: .color(ink), lineWidth: 1)
            var lever = Path()
            lever.move(to: CGPoint(x: c.x, y: c.y - s * 0.2))
            lever.addLine(to: CGPoint(x: c.x + s * 0.3, y: c.y + s * 0.5))
            ctx.stroke(lever, with: .color(Color(hex: 0x2A3038)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x + s * 0.1, y: c.y + s * 0.3, width: s * 0.4, height: s * 0.4)), with: .color(Color(hex: 0xE84A4A)))
            let light = CGPoint(x: c.x - s * 0.4, y: c.y - s * 0.6)
            ctx.fill(Path(ellipseIn: CGRect(x: light.x - s * 0.4, y: light.y - s * 0.4, width: s * 0.8, height: s * 0.8)),
                     with: .radialGradient(Gradient(colors: [Color(hex: 0x6AF28A).opacity(0.7), .clear]), center: light, startRadius: 0, endRadius: s * 0.4))
            ctx.fill(Path(ellipseIn: CGRect(x: light.x - s * 0.16, y: light.y - s * 0.16, width: s * 0.32, height: s * 0.32)),
                     with: .color(Color(hex: 0xC8FFD0)))
        }
    }

    /// The capsule: a base with Genesect's four Drives, a glass tube of glowing
    /// liquid with the fossil in it, and a cap. It cracks in the surge and bursts.
    func capsule() {
        let c = layout.capsule, cw = layout.capsuleWidth, ch = layout.capsuleHeight, base = layout.base
        // The base.
        ctx.fill(Path(roundedRect: base, cornerRadius: 4), with: .linearGradient(Gradient(colors: [Color(hex: 0x9AA6B4), Color(hex: 0x4A5664)]),
                                                                                 startPoint: CGPoint(x: 0, y: base.minY), endPoint: CGPoint(x: 0, y: base.maxY)))
        ctx.stroke(Path(roundedRect: base, cornerRadius: 4), with: .color(ink), lineWidth: 1)
        // The four Drives light up with the power: Douse, Shock, Burn and Chill.
        let drives: [UInt] = [0x4A9AF2, 0xF2D84A, 0xF25A4A, 0xD8F2FF]
        let lit = Int((min(1, progress + surge)) * 4 + 0.001)
        for (k, color) in drives.enumerated() {
            let x = base.minX + base.width * (CGFloat(k) + 0.5) / 4
            let r = base.height * 0.22
            let p = CGPoint(x: x, y: base.midY)
            if k < lit {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 2.2, y: p.y - r * 2.2, width: r * 4.4, height: r * 4.4)),
                         with: .radialGradient(Gradient(colors: [Color(hex: color).opacity(0.7), .clear]), center: p, startRadius: 0, endRadius: r * 2.2))
            }
            ctx.fill(Path(roundedRect: CGRect(x: p.x - r, y: p.y - r * 0.7, width: r * 2, height: r * 1.4), cornerRadius: 2),
                     with: .color(k < lit ? Color(hex: color) : Color(hex: 0x2A3038)))
            ctx.stroke(Path(roundedRect: CGRect(x: p.x - r, y: p.y - r * 0.7, width: r * 2, height: r * 1.4), cornerRadius: 2),
                       with: .color(ink), lineWidth: 0.8)
        }
        let tube = CGRect(x: c.x - cw / 2, y: c.y - ch / 2, width: cw, height: ch)
        let glow = 0.25 + 0.45 * progress + 0.4 * surge
        if !broken {
            // The liquid, glowing more with the power.
            ctx.fill(Path(tube), with: .linearGradient(Gradient(colors: [Color(hex: 0x1A8A7A).opacity(0.75), Color(hex: 0x4AF2C8).opacity(0.5 + 0.3 * glow)]),
                                                       startPoint: CGPoint(x: 0, y: tube.minY), endPoint: CGPoint(x: 0, y: tube.maxY)))
            // The fossil: a dark rock with an old bug's shape pressed into it.
            let f = CGPoint(x: c.x, y: c.y + ch * 0.12), fr = cw * 0.32
            let shake = reduced ? 0 : CGFloat(sin(now * 30)) * CGFloat(surge) * 1.5
            var rock = Path()
            rock.move(to: CGPoint(x: f.x - fr + shake, y: f.y))
            rock.addLine(to: CGPoint(x: f.x - fr * 0.6 + shake, y: f.y - fr * 0.8))
            rock.addLine(to: CGPoint(x: f.x + fr * 0.5 + shake, y: f.y - fr * 0.9))
            rock.addLine(to: CGPoint(x: f.x + fr + shake, y: f.y - fr * 0.1))
            rock.addLine(to: CGPoint(x: f.x + fr * 0.6 + shake, y: f.y + fr * 0.8))
            rock.addLine(to: CGPoint(x: f.x - fr * 0.5 + shake, y: f.y + fr * 0.7))
            rock.closeSubpath()
            ctx.fill(rock, with: .color(Color(hex: 0x5A4A3A)))
            ctx.stroke(rock, with: .color(ink), lineWidth: 0.8)
            var imprint = Path()
            imprint.addEllipse(in: CGRect(x: f.x - fr * 0.25 + shake, y: f.y - fr * 0.55, width: fr * 0.5, height: fr * 1.1))
            for k in -1...1 {
                let y = f.y + CGFloat(k) * fr * 0.3
                imprint.move(to: CGPoint(x: f.x - fr * 0.25 + shake, y: y))
                imprint.addLine(to: CGPoint(x: f.x - fr * 0.6 + shake, y: y + fr * 0.15))
                imprint.move(to: CGPoint(x: f.x + fr * 0.25 + shake, y: y))
                imprint.addLine(to: CGPoint(x: f.x + fr * 0.6 + shake, y: y + fr * 0.15))
            }
            ctx.stroke(imprint, with: .color(Color(hex: 0xC8A880).opacity(0.75)), lineWidth: 1)
            // Bubbles rising in the liquid.
            var bubbles = Path()
            for i in 0..<8 {
                let u = reduced ? rand(i, 30) : (now * (0.3 + 0.3 * rand(i, 31) + surge) + rand(i, 30)).truncatingRemainder(dividingBy: 1)
                let x = tube.minX + tube.width * CGFloat(0.15 + 0.7 * rand(i, 32))
                let y = tube.maxY - tube.height * CGFloat(u)
                bubbles.addEllipse(in: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3))
            }
            ctx.stroke(bubbles, with: .color(.white.opacity(0.6)), lineWidth: 0.8)
            // The glass and its shine.
            ctx.stroke(Path(tube), with: .color(Color(hex: 0xBFF2E8).opacity(0.8)), lineWidth: 1.5)
            ctx.fill(Path(CGRect(x: tube.minX + cw * 0.12, y: tube.minY + 3, width: cw * 0.08, height: ch - 6)), with: .color(.white.opacity(0.3)))
            // Cracks spreading over it.
            let crack = t >= 0 ? SceneNoise.progress(t, T.crackStart, T.shatter) : 0
            if crack > 0 {
                var lines = Path()
                for k in 0..<4 {
                    let start = CGPoint(x: tube.minX + tube.width * CGFloat(0.2 + 0.6 * rand(k, 33)), y: tube.minY + tube.height * CGFloat(0.2 + 0.6 * rand(k, 34)))
                    lines.move(to: start)
                    var p = start
                    for s in 0..<4 {
                        p = CGPoint(x: p.x + CGFloat(rand(k * 9 + s, 35) - 0.5) * cw * 0.5, y: p.y + CGFloat(rand(k * 9 + s, 36) - 0.5) * ch * 0.3)
                        lines.addLine(to: p)
                    }
                }
                ctx.stroke(lines.trimmedPath(from: 0, to: CGFloat(crack)), with: .color(.white.opacity(0.9)), lineWidth: 1)
            }
        } else {
            // Only jagged stumps of glass are left on the base.
            var stump = Path()
            stump.move(to: CGPoint(x: tube.minX, y: tube.maxY))
            for k in 0...6 {
                let x = tube.minX + tube.width * CGFloat(k) / 6
                stump.addLine(to: CGPoint(x: x, y: tube.maxY - ch * (k % 2 == 0 ? 0.18 : 0.06)))
            }
            stump.addLine(to: CGPoint(x: tube.maxX, y: tube.maxY))
            ctx.fill(stump, with: .color(Color(hex: 0x4AF2C8).opacity(0.25)))
            ctx.stroke(stump, with: .color(Color(hex: 0xBFF2E8).opacity(0.8)), lineWidth: 1.2)
        }
        // The cap.
        let cap = CGRect(x: c.x - cw * 0.65, y: tube.minY - h * 0.06, width: cw * 1.3, height: h * 0.06)
        if !broken || t < T.shatter + 0.01 {
            ctx.fill(Path(roundedRect: cap, cornerRadius: 3), with: .linearGradient(Gradient(colors: [Color(hex: 0x9AA6B4), Color(hex: 0x4A5664)]),
                                                                                    startPoint: CGPoint(x: 0, y: cap.minY), endPoint: CGPoint(x: 0, y: cap.maxY)))
            ctx.stroke(Path(roundedRect: cap, cornerRadius: 3), with: .color(ink), lineWidth: 1)
        }
    }

    /// Lightning crawling over the capsule in the surge.
    func lightning() {
        guard t >= 0, t < T.shatter + 0.2 else { return }
        let c = layout.capsule, cw = layout.capsuleWidth, ch = layout.capsuleHeight
        let strength = SceneNoise.progress(t, 0, T.surgeEnd)
        let flicker = Int(now * 14)
        var bolts = Path()
        for k in 0..<Int(2 + 4 * strength) {
            let seed = flicker * 7 + k
            let side: CGFloat = rand(seed, 40) > 0.5 ? 1 : -1
            var p = CGPoint(x: c.x + side * cw * 0.5, y: c.y - ch * 0.5 + ch * CGFloat(rand(seed, 41)))
            bolts.move(to: p)
            for s in 0..<5 {
                p = CGPoint(x: p.x + side * cw * CGFloat(0.1 + 0.15 * rand(seed * 5 + s, 42)),
                            y: p.y + CGFloat(rand(seed * 5 + s, 43) - 0.5) * ch * 0.25)
                bolts.addLine(to: p)
            }
        }
        var soft = ctx
        soft.addFilter(.blur(radius: 3))
        soft.stroke(bolts, with: .color(Color(hex: 0xC04AE8).opacity(0.9)), lineWidth: 4)
        ctx.stroke(bolts, with: .color(Color(hex: 0xF4E2FF)), lineWidth: 1.2)
    }

    /// The glass bursting: a flash, shards and splashes flying out.
    func burst() {
        guard broken, t < T.shatter + 1.2 else { return }
        let c = layout.capsule, ch = layout.capsuleHeight
        if t < T.shatter + 0.3 {
            let f = SceneNoise.progress(t, T.shatter, T.shatter + 0.3)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xF4E2FF).opacity(0.7 * (1 - f))))
        }
        let p = SceneNoise.progress(t, T.shatter, T.shatter + 1.2)
        for i in 0..<16 {
            let a = Double(i) / 16 * 2 * .pi + rand(i, 50)
            let d = h * (0.25 + 0.35 * CGFloat(rand(i, 51))) * CGFloat(1 - pow(1 - p, 2))
            let at = CGPoint(x: c.x + CGFloat(cos(a)) * d * 1.8, y: c.y + CGFloat(sin(a)) * d * 0.8 + h * 0.4 * CGFloat(p * p))
            var shard = ctx
            shard.translateBy(x: at.x, y: at.y)
            shard.rotate(by: .radians(a + p * 6))
            var piece = Path()
            let s = h * (0.02 + 0.025 * CGFloat(rand(i, 52)))
            piece.move(to: CGPoint(x: -s, y: -s * 0.3))
            piece.addLine(to: CGPoint(x: s, y: -s * 0.6))
            piece.addLine(to: CGPoint(x: s * 0.2, y: s))
            piece.closeSubpath()
            shard.fill(piece, with: .color(Color(hex: 0xBFF2E8).opacity(0.85 * (1 - p))))
            shard.stroke(piece, with: .color(.white.opacity(1 - p)), lineWidth: 0.6)
        }
        var drops = Path()
        for i in 0..<20 {
            let a = -Double.pi * (0.05 + 0.9 * rand(i, 53))
            let d = ch * (0.4 + 0.6 * CGFloat(rand(i, 54))) * CGFloat(p)
            let at = CGPoint(x: c.x + CGFloat(cos(a)) * d * 1.5, y: c.y + ch * 0.3 + CGFloat(sin(a)) * d + h * 0.6 * CGFloat(p * p))
            drops.addEllipse(in: CGRect(x: at.x - 1.8, y: at.y - 1.8, width: 3.6, height: 3.6))
        }
        ctx.fill(drops, with: .color(Color(hex: 0x4AF2C8).opacity(0.9 * (1 - p))))
    }

    /// Steam rolling over the floor after the burst.
    func steam() {
        guard broken else { return }
        let fade = 1 - 0.6 * SceneNoise.progress(t, T.riseEnd, T.end + 1)
        var soft = ctx
        soft.addFilter(.blur(radius: 8))
        var clouds = Path()
        for i in 0..<7 {
            let spread = CGFloat(SceneNoise.progress(t, T.shatter, T.shatter + 1.5))
            let x = layout.capsule.x + CGFloat(Double(i) - 3) * w * 0.07 * (0.4 + spread) + CGFloat(sin(now * 0.6 + Double(i))) * 4
            let y = layout.floor - h * 0.02 - CGFloat(rand(i, 60)) * h * 0.08
            let r = h * (0.08 + 0.05 * CGFloat(rand(i, 61)))
            clouds.addEllipse(in: CGRect(x: x - r * 1.5, y: y - r, width: r * 3, height: r * 2))
        }
        soft.fill(clouds, with: .color(Color(hex: 0xD8E2EC).opacity(0.4 * fade)))
    }

    /// Alarm beacons spinning in the corners from the surge until Genesect is out.
    func alarms() {
        guard t >= 0, t < T.riseEnd + 0.6 else { return }
        let on = 1 - SceneNoise.progress(t, T.riseEnd, T.riseEnd + 0.6)
        if !reduced, sin(now * 8) > 0.3 {
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(Color(hex: 0xFF2A2A).opacity(0.08 * on)))
        }
        for x in [w * 0.17, w * 0.83] {
            let c = CGPoint(x: x, y: h * 0.13)
            let a = now * 6
            var beam = Path()
            beam.move(to: c)
            beam.addLine(to: CGPoint(x: c.x + CGFloat(cos(a - 0.25)) * w * 0.25, y: c.y + CGFloat(sin(a - 0.25)) * w * 0.25 * 0.4))
            beam.addLine(to: CGPoint(x: c.x + CGFloat(cos(a + 0.25)) * w * 0.25, y: c.y + CGFloat(sin(a + 0.25)) * w * 0.25 * 0.4))
            beam.closeSubpath()
            ctx.fill(beam, with: .radialGradient(Gradient(colors: [Color(hex: 0xFF4A4A).opacity(0.45 * on), .clear]),
                                                 center: c, startRadius: 0, endRadius: w * 0.25))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4, y: c.y - 3, width: 8, height: 6)), with: .color(Color(hex: 0xFF6A6A).opacity(on)))
        }
    }
}
