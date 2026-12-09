//
//  MoveFXLegends.swift
//  PokeNotch
//
//  The pieces only the great legendaries' moves use: Dialga's clock, Rayquaza's
//  comet, Zacian's giant sword, Victini's burning V… Same rules as the rest of
//  MoveFXView: plain Canvas paths, light added with plusLighter, no blur.
//

import SwiftUI

extension MoveFXDraw.Painter {
    // MARK: Electricity

    /// A jagged arc of electricity hugging a circle of radius `r` round `c`.
    private func crackle(_ c: CGPoint, _ r: CGFloat, count: Int, color: Color, alpha: Double, salt: Int) {
        // New shapes 18 times a second, like the games' flicker.
        let frame = Int(t * 18)
        for i in 0..<count {
            let seed = frame * 13 + i * 7 + salt
            guard noise(seed, 40) > 0.2 else { continue }
            let a0 = noise(seed, 41) * 2 * .pi, span = 0.7 + noise(seed, 42) * 1.3
            let radius = r * CGFloat(0.85 + 0.3 * noise(seed, 43))
            var path = Path()
            for k in 0...6 {
                let a = a0 + span * Double(k) / 6
                let jitter = CGFloat(noise(seed + k, 44) - 0.5) * r * 0.35
                let point = CGPoint(x: c.x + CGFloat(cos(a)) * (radius + jitter), y: c.y + CGFloat(sin(a)) * (radius + jitter) * 1.1)
                if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            light.stroke(path, with: .color(color.opacity(0.65 * alpha)), style: StrokeStyle(lineWidth: 4, lineJoin: .miter))
            light.stroke(path, with: .color(Color.white.opacity(alpha)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .miter))
        }
    }

    func arcs(_ anchor: FXAnchor, _ w: FXWindow, _ count: Int) {
        guard let p = w.progress(t) else { return }
        let fade = envelope(p, 0.1, 0.2)
        let c = s.point(anchor), sc = s.scale(anchor)
        glow(c, sc * 0.8, main, 0.3 * fade)
        crackle(c, sc * 0.5, count: reduced ? max(1, count / 2) : count, color: main, alpha: fade, salt: anchor == .user ? 0 : 500)
    }

    /// Bolt Strike: one giant forked bolt slamming down onto the target.
    func thunderclap(_ at: Double, _ size: Double) {
        let d = t - at
        guard d >= -0.06, d < 0.5 else { return }
        let alpha = d < 0.08 ? 1 : 1 - (d - 0.08) / 0.42
        let c = s.target, sc = s.targetSize * CGFloat(size)
        let seed = Int(t * 20)
        let top = CGPoint(x: c.x + CGFloat(noise(seed, 50) - 0.5) * sc * 0.4, y: -10)
        var points: [CGPoint] = []
        for k in 0...9 {
            let along = lerp(top, c, Double(k) / 9)
            let jag = k == 0 || k == 9 ? 0 : CGFloat(noise(seed + k, 51) - 0.5) * sc * 0.55
            points.append(CGPoint(x: along.x + jag, y: along.y))
        }
        var trunk = Path()
        trunk.addLines(points)
        var branches = Path()
        for k in [3, 5, 7] {
            var point = points[k]
            branches.move(to: point)
            for j in 1...3 {
                point = CGPoint(x: point.x + CGFloat(noise(seed + k * 5 + j, 52) - 0.5) * sc * 0.7, y: point.y + sc * 0.2)
                branches.addLine(to: point)
            }
        }
        let width = CGFloat(size)
        light.stroke(trunk, with: .color(deep.opacity(0.5 * alpha)), style: StrokeStyle(lineWidth: 20 * width, lineJoin: .round))
        light.stroke(trunk, with: .color(main.opacity(alpha)), style: StrokeStyle(lineWidth: 8 * width, lineJoin: .miter))
        light.stroke(trunk, with: .color(Color.white.opacity(alpha)), style: StrokeStyle(lineWidth: 3, lineJoin: .miter))
        light.stroke(branches, with: .color(main.opacity(0.85 * alpha)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .miter))
        glow(c, sc * 0.9, main, 0.6 * alpha)
    }

    // MARK: Fire

    /// Blue Flare: a ring of fire on the ground, flames spiralling in round the target.
    func firestorm(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let fade = envelope(p, 0.1, 0.25)
        let c = s.target, sc = s.targetSize, feet = s.targetFeet
        let gr = sc * CGFloat(0.55 + 0.55 * FXCurve.easeOut(p / 0.4))
        light.stroke(Path(ellipseIn: CGRect(x: c.x - gr, y: feet - gr * 0.22, width: 2 * gr, height: gr * 0.44)),
                     with: .color(main.opacity(0.85 * fade)), lineWidth: 3)
        let ring = reduced ? 8 : 16
        for i in 0..<ring {
            let a = Double(i) / Double(ring) * 2 * .pi + t * 5
            let point = CGPoint(x: c.x + CGFloat(cos(a)) * gr, y: feet + CGFloat(sin(a)) * gr * 0.22)
            shape(.flame, at: point, angle: -.pi / 2, r: sc * 0.1 * CGFloat(0.7 + 0.6 * noise(i, 53)), color: color(i), alpha: fade)
        }
        let n = reduced ? 6 : 12
        for i in 0..<n {
            let q = (p * 1.6 + Double(i) / Double(n)).truncatingRemainder(dividingBy: 1)
            let a = Double(i) / Double(n) * 2 * .pi + q * 4.5
            let r = sc * CGFloat(1.3 * (1 - q))
            let point = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r * 0.6 - sc * 0.25 * CGFloat(q))
            shape(.flame, at: point, angle: -.pi / 2, r: sc * 0.13, color: color(i), alpha: fade * (0.4 + 0.6 * q))
        }
        glow(c, sc * 0.95, main, 0.55 * fade * p)
    }

    /// V-create: a burning V drawn on the target, flames licking up off it.
    func vflame(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let c = s.target, sc = s.targetSize
        let drawn = FXCurve.easeOut(p / 0.25), fade = p > 0.65 ? 1 - (p - 0.65) / 0.35 : 1
        let left = CGPoint(x: c.x - sc * 0.8, y: c.y - sc * 0.9), right = CGPoint(x: c.x + sc * 0.8, y: c.y - sc * 0.9)
        let bottom = CGPoint(x: c.x, y: c.y + sc * 0.55)
        var v = Path()
        v.move(to: lerp(bottom, left, drawn))
        v.addLine(to: bottom)
        v.addLine(to: lerp(bottom, right, drawn))
        let flicker = CGFloat(1 + 0.12 * sin(t * 40))
        let style = { (width: CGFloat) in StrokeStyle(lineWidth: width * flicker, lineCap: .round, lineJoin: .miter) }
        ctx.stroke(v, with: .color(edge.opacity(0.9 * fade)), style: style(17))
        light.stroke(v, with: .color(deep.opacity(fade)), style: style(12))
        light.stroke(v, with: .color(main.opacity(fade)), style: style(7))
        light.stroke(v, with: .color(Color.white.opacity(fade)), style: style(2.5))
        for i in 0..<(reduced ? 6 : 14) {
            let base = lerp(bottom, i % 2 == 0 ? left : right, noise(i, 60) * drawn)
            let cycle = (t * 2.5 + noise(i, 61)).truncatingRemainder(dividingBy: 1)
            shape(.flame, at: CGPoint(x: base.x, y: base.y - CGFloat(cycle) * sc * 0.45), angle: -.pi / 2,
                  r: sc * 0.09 * CGFloat(1 - cycle * 0.5), color: color(i), alpha: fade * (1 - cycle))
        }
    }

    // MARK: Time and space

    /// Roar of Time: a clock face over the whole battle, its hands racing backwards.
    func clock(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let fade = envelope(p, 0.2, 0.3)
        let c = lerp(home.user, home.target, 0.5), r = home.distance * 0.62
        let squash: CGFloat = 0.62 // seen at a slant, lying over the field
        func onFace(_ a: Double, _ k: CGFloat) -> CGPoint {
            CGPoint(x: c.x + CGFloat(cos(a)) * r * k, y: c.y + CGFloat(sin(a)) * r * k * squash)
        }
        let face = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * squash, width: 2 * r, height: 2 * r * squash))
        ctx.fill(face, with: .radialGradient(Gradient(colors: [deep.opacity(0.05 * fade), deep.opacity(0.4 * fade)]),
                                             center: c, startRadius: 0, endRadius: r))
        light.stroke(face, with: .color(main.opacity(0.9 * fade)), lineWidth: 2.5)
        let inner = Path(ellipseIn: CGRect(x: c.x - r * 0.88, y: c.y - r * 0.88 * squash, width: 1.76 * r, height: 1.76 * r * squash))
        light.stroke(inner, with: .color(core.opacity(0.5 * fade)), lineWidth: 1)
        // The twelve marks, the big ones every three hours.
        var ticks = Path()
        for k in 0..<12 {
            let a = Double(k) / 12 * 2 * .pi
            ticks.move(to: onFace(a, k % 3 == 0 ? 0.74 : 0.8))
            ticks.addLine(to: onFace(a, 0.88))
        }
        light.stroke(ticks, with: .color(Color.white.opacity(0.85 * fade)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        // The hands turn back faster and faster.
        let spin = t * t * 4
        var hands = Path()
        hands.move(to: c)
        hands.addLine(to: onFace(-.pi / 2 - spin, 0.45))
        hands.move(to: c)
        hands.addLine(to: onFace(-.pi / 2 - spin * 8, 0.72))
        light.stroke(hands, with: .color(main.opacity(fade)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        light.stroke(hands, with: .color(Color.white.opacity(fade)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        glow(c, r * 0.18, core, 0.8 * fade)
        guard !reduced else { return }
        // Seconds flying off the rim.
        for i in 0..<10 {
            let cycle = (t * 1.2 + noise(i, 80)).truncatingRemainder(dividingBy: 1)
            let a = noise(i, 81) * 2 * .pi - t
            shape(.pixel, at: onFace(a, 0.9 + 0.35 * CGFloat(cycle)), angle: 0, r: 2.5, color: color(i), alpha: fade * (1 - cycle))
        }
    }

    /// Shadow Force: a swirling void opens on the target and drags at it.
    func portal(_ anchor: FXAnchor, _ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let c = s.point(anchor), sc = s.scale(anchor)
        let open = CGFloat(sin(FXCurve.clamp01(p) * .pi))
        let rx = sc * 0.95 * open, ry = sc * 0.6 * open
        guard rx > 1 else { return }
        let hole = Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: 2 * rx, height: 2 * ry))
        ctx.fill(hole, with: .radialGradient(Gradient(colors: [Color.black.opacity(0.8), edge.opacity(0.75), deep.opacity(0.35)]),
                                             center: c, startRadius: 0, endRadius: rx))
        // Shadow arms spiralling into it.
        for i in 0..<(reduced ? 4 : 8) {
            var arm = Path()
            for k in 0...10 {
                let u = Double(k) / 10
                let a = Double(i) / 8 * 2 * .pi + t * 4 + u * 2.4
                let k2 = CGFloat(1.35 - u * 1.2)
                let point = CGPoint(x: c.x + CGFloat(cos(a)) * rx * k2, y: c.y + CGFloat(sin(a)) * ry * k2)
                if k == 0 { arm.move(to: point) } else { arm.addLine(to: point) }
            }
            ctx.stroke(arm, with: .color(edge.opacity(0.85 * Double(open))), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            light.stroke(arm, with: .color(main.opacity(0.5 * Double(open))), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
        light.stroke(hole, with: .color(main.opacity(0.9 * Double(open))), lineWidth: 2.5)
    }

    // MARK: Sky

    /// Dragon Ascent: the user dives out of the sky like a comet, ribbons round its tail.
    func meteor(_ w: FXWindow, _ size: Double) {
        guard let p = w.progress(t) else { return }
        let goal = home.target
        let start = CGPoint(x: home.user.x + (goal.x - home.user.x) * 0.25, y: -home.targetSize * 0.35)
        let head = lerp(start, goal, 0.3 * p + 0.7 * p * p)
        let dx = goal.x - start.x, dy = goal.y - start.y, length = max(1, hypot(dx, dy))
        let ux = dx / length, uy = dy / length
        let r = home.targetSize * 0.34 * CGFloat(size)
        let tailLength = length * 0.65 * CGFloat(min(1, 0.25 + p * 2))
        let tail = CGPoint(x: head.x - ux * tailLength, y: head.y - uy * tailLength)
        var body = Path()
        body.move(to: tail)
        body.addLine(to: CGPoint(x: head.x - uy * r, y: head.y + ux * r))
        body.addQuadCurve(to: CGPoint(x: head.x + uy * r, y: head.y - ux * r),
                          control: CGPoint(x: head.x + ux * r * 1.8, y: head.y + uy * r * 1.8))
        body.closeSubpath()
        ctx.fill(body, with: .linearGradient(Gradient(colors: [main.opacity(0), deep.opacity(0.9), main]), startPoint: tail, endPoint: head))
        light.fill(body, with: .linearGradient(Gradient(colors: [Color.white.opacity(0), Color.white.opacity(0.7)]),
                                               startPoint: tail, endPoint: head))
        // Two ribbons winding round the tail.
        for strand in 0..<2 {
            var ribbon = Path()
            for k in 0...16 {
                let u = Double(k) / 16
                let along = CGPoint(x: tail.x + (head.x - tail.x) * CGFloat(u), y: tail.y + (head.y - tail.y) * CGFloat(u))
                let wave = CGFloat(sin(u * 9 - t * 30 + Double(strand) * .pi)) * r * 0.9 * CGFloat(u)
                let point = CGPoint(x: along.x - uy * wave, y: along.y + ux * wave)
                if k == 0 { ribbon.move(to: point) } else { ribbon.addLine(to: point) }
            }
            ctx.stroke(ribbon, with: .color(color(3 + strand).opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        glow(head, r * 2.4, main, 0.85)
        light.fill(MegaFX.twinkle(head, arm: r * 1.3), with: .color(Color.white.opacity(0.9)))
        guard !reduced else { return }
        for i in 0..<10 {
            let back = CGFloat(noise(i, 82)) * tailLength
            let side = CGFloat(noise(i, 83) - 0.5) * r * 2.4
            let point = CGPoint(x: head.x - ux * back - uy * side, y: head.y - uy * back + ux * side)
            shape(.pixel, at: point, angle: 0, r: 2.5, color: color(i), alpha: 0.4 + 0.6 * noise(i, 84))
        }
    }

    // MARK: Ice

    /// Freezing wind blowing from the user to the target, carrying `kind`.
    func gust(_ w: FXWindow, _ kind: FXShape) {
        guard let p = w.progress(t) else { return }
        let fade = envelope(p, 0.15, 0.25)
        let a = home.muzzle, b = home.target, dir = home.direction
        for i in 0..<(reduced ? 10 : 22) {
            let q = (t * (1.1 + noise(i, 62) * 0.7) + noise(i, 63)).truncatingRemainder(dividingBy: 1)
            let along = lerp(a, b, q * 1.15 - 0.05)
            let width = home.userSize * 0.6 + (home.targetSize * 1.3 - home.userSize * 0.6) * CGFloat(q)
            let side = CGFloat(noise(i, 64) - 0.5) * width + CGFloat(sin(t * 6 + Double(i))) * 4
            let point = CGPoint(x: along.x - dir.dy * side, y: along.y + dir.dx * side)
            let heading = atan2(Double(dir.dy), Double(dir.dx))
            let spin = kind == .flake ? t * 3 * (i % 2 == 0 ? 1 : -1) : 0
            shape(kind, at: point, angle: kind == .flame ? heading + .pi : heading + spin,
                  r: home.targetSize * 0.065 * CGFloat(0.7 + 0.6 * noise(i, 65)), color: color(i), alpha: fade * sin(q * .pi))
        }
        for i in 0..<(reduced ? 3 : 7) {
            let q = (t * 1.8 + noise(i, 66)).truncatingRemainder(dividingBy: 1)
            let side = CGFloat(noise(i, 67) - 0.5) * home.userSize * 1.1
            let from = lerp(a, b, q * 0.85), to = lerp(a, b, min(1, q * 0.85 + 0.2))
            var line = Path()
            line.move(to: CGPoint(x: from.x - dir.dy * side, y: from.y + dir.dx * side))
            line.addLine(to: CGPoint(x: to.x - dir.dy * side, y: to.y + dir.dx * side))
            light.stroke(line, with: .color(core.opacity(0.7 * fade * sin(q * .pi))), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
    }

    /// Freeze Shock: a big ice crystal, crackling with electricity, flung at the target.
    func iceblock(_ w: FXWindow, _ size: Double) {
        guard let p = w.progress(t) else { return }
        // It forms at the user's front, then flies.
        let form = FXCurve.easeOutBack(p / 0.3)
        let c = lerp(home.muzzle, home.target, FXCurve.easeIn(FXCurve.clamp01((p - 0.3) / 0.7)))
        let r = home.targetSize * 0.32 * CGFloat(size) * CGFloat(max(0.05, form))
        var g = ctx
        g.translateBy(x: c.x, y: c.y)
        g.rotate(by: .radians(t * 2.5))
        var crystal = Path()
        for k in 0..<6 {
            let a = Double(k) / 6 * 2 * .pi
            let point = CGPoint(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r * 1.3)
            if k == 0 { crystal.move(to: point) } else { crystal.addLine(to: point) }
        }
        crystal.closeSubpath()
        g.fill(crystal, with: .linearGradient(Gradient(colors: [Color.white, main, deep]),
                                              startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
        var facets = Path()
        for k in 0..<6 {
            let a = Double(k) / 6 * 2 * .pi
            facets.move(to: .zero)
            facets.addLine(to: CGPoint(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r * 1.3))
        }
        g.stroke(facets, with: .color(Color.white.opacity(0.55)), lineWidth: 1)
        g.stroke(crystal, with: .color(Color.white), lineWidth: 1.5)
        glow(c, r * 1.9, main, 0.45)
        crackle(c, r * 1.25, count: reduced ? 2 : 4, color: edge, alpha: 1, salt: 900)
    }

    // MARK: Speed

    /// Electro Drift: a neon road zigzagging to the target, drawn as the user drives it.
    func drift(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let a = home.user, b = home.target, dir = home.direction
        let head = FXCurve.easeOut(p / 0.6), fade = p > 0.7 ? 1 - (p - 0.7) / 0.3 : 1
        var road = Path()
        for k in 0...36 {
            let u = Double(k) / 36 * head
            let along = lerp(a, b, u)
            // Sharp drifts left and right, tighter as it closes in.
            let zig = CGFloat((u * 3).truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : -1)
            let wave = zig * home.userSize * 0.35 * CGFloat(1 - u)
            let point = CGPoint(x: along.x - dir.dy * wave, y: along.y + dir.dx * wave)
            if k == 0 { road.move(to: point) } else { road.addLine(to: point) }
        }
        let style = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
        ctx.stroke(road, with: .color(edge.opacity(0.55 * fade)), style: style(11))
        light.stroke(road, with: .color(main.opacity(fade)), style: style(5))
        light.stroke(road, with: .color(Color.white.opacity(fade)), style: style(1.5))
        // Neon chevrons running along it.
        for k in 0..<4 {
            let u = ((t * 1.6 + Double(k) / 4).truncatingRemainder(dividingBy: 1)) * head
            let point = lerp(a, b, u)
            var chevron = Path()
            let n = CGPoint(x: -dir.dy, y: dir.dx), size = home.userSize * 0.16
            chevron.move(to: CGPoint(x: point.x - dir.dx * size + n.x * size, y: point.y - dir.dy * size + n.y * size))
            chevron.addLine(to: point)
            chevron.addLine(to: CGPoint(x: point.x - dir.dx * size - n.x * size, y: point.y - dir.dy * size - n.y * size))
            light.stroke(chevron, with: .color(core.opacity(fade)), style: style(2.5))
        }
    }

    // MARK: Blades and fists

    /// Behemoth Blade: a giant sword, swung from above at the foe as the user rushes in.
    func greatsword(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let toward = atan2(Double(s.target.y - s.user.y), Double(s.target.x - s.user.x))
        // Start from whichever side is up, so it always comes down on the foe.
        let side: Double = sin(toward - 1.25) < sin(toward + 1.25) ? -1 : 1
        let pivot = CGPoint(x: s.user.x + CGFloat(cos(toward)) * s.userSize * 0.3,
                            y: s.user.y + CGFloat(sin(toward)) * s.userSize * 0.3)
        let appear = FXCurve.easeOut(p / 0.3)
        let swing = FXCurve.easeIn(FXCurve.clamp01((p - 0.31) / 0.25))
        let fade = p > 0.7 ? 1 - (p - 0.7) / 0.3 : 1
        let alpha = appear * fade
        let from = toward + side * 1.25, to = toward - side * 0.9
        let angle = from + (to - from) * swing
        let length = home.distance * 0.74 * CGFloat(0.6 + 0.4 * appear), width = home.targetSize * 0.22
        // The swish trailing the blade's tip.
        if swing > 0 {
            let swept = angle - from
            let back = swept * max(0, 1 - 0.8 / max(0.001, abs(swept)))
            var cut = Path()
            for k in 0...10 {
                let a = from + back + (swept - back) * Double(k) / 10
                let point = CGPoint(x: pivot.x + CGFloat(cos(a)) * length * 0.8, y: pivot.y + CGFloat(sin(a)) * length * 0.8)
                if k == 0 { cut.move(to: point) } else { cut.addLine(to: point) }
            }
            let trail = fade * (swing < 1 ? 1 : max(0, 1 - (p - 0.56) / 0.12))
            light.stroke(cut, with: .color(main.opacity(0.7 * trail)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            light.stroke(cut, with: .color(Color.white.opacity(trail)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        var g = ctx
        g.opacity = alpha
        g.translateBy(x: pivot.x, y: pivot.y)
        g.rotate(by: .radians(angle - .pi / 2))
        // In this frame the blade runs down the y axis.
        var blade = Path()
        blade.move(to: CGPoint(x: -width / 2, y: width * 0.4))
        blade.addLine(to: CGPoint(x: width / 2, y: width * 0.4))
        blade.addLine(to: CGPoint(x: width / 2, y: length * 0.86))
        blade.addLine(to: CGPoint(x: 0, y: length))
        blade.addLine(to: CGPoint(x: -width / 2, y: length * 0.86))
        blade.closeSubpath()
        g.fill(blade, with: .linearGradient(Gradient(colors: [Color.white, main, deep]),
                                            startPoint: CGPoint(x: -width / 2, y: 0), endPoint: CGPoint(x: width / 2, y: length)))
        g.stroke(blade, with: .color(edge), lineWidth: 1.5)
        var fuller = Path()
        fuller.move(to: CGPoint(x: 0, y: width * 0.8))
        fuller.addLine(to: CGPoint(x: 0, y: length * 0.82))
        g.stroke(fuller, with: .color(Color.white.opacity(0.9)), lineWidth: 1.5)
        // Guard and hilt, gold and red.
        g.fill(Path(roundedRect: CGRect(x: -width * 1.6, y: 0, width: width * 3.2, height: width * 0.55), cornerRadius: 2),
               with: .color(Color(hex: 0xF2C94C)))
        g.fill(Path(CGRect(x: -width * 0.22, y: -width * 1.1, width: width * 0.44, height: width * 1.1)), with: .color(Color(hex: 0xB8323A)))
        g.fill(Path(ellipseIn: CGRect(x: -width * 0.35, y: -width * 1.45, width: width * 0.7, height: width * 0.7)),
               with: .color(Color(hex: 0xF2C94C)))
        // A glint running up the blade before the swing.
        if p > 0.12, p < 0.36 {
            let k = (p - 0.12) / 0.24
            let glint = CGPoint(x: 0, y: length * CGFloat(0.95 - 0.8 * k))
            var spark = ctx
            spark.blendMode = .plusLighter
            spark.translateBy(x: pivot.x, y: pivot.y)
            spark.rotate(by: .radians(angle - .pi / 2))
            spark.fill(MegaFX.twinkle(glint, arm: width * 1.6), with: .color(Color.white.opacity(sin(k * .pi))))
        }
    }

    /// Plasma Fists: punches landing all over the target, sparks flying off each.
    func jabs(_ w: FXWindow, _ count: Int) {
        guard let p = w.progress(t), count > 0 else { return }
        let c = home.target, sc = home.targetSize
        for i in 0..<count {
            let q = (p - Double(i) / Double(count) * 0.8) / 0.2
            guard q >= 0, q < 1 else { continue }
            let point = CGPoint(x: c.x + CGFloat(noise(i, 70) - 0.5) * sc * 0.85, y: c.y + CGFloat(noise(i, 71) - 0.5) * sc * 0.75)
            let r = sc * 0.36 * CGFloat(0.6 + 0.6 * FXCurve.easeOut(q))
            let alpha = 1 - q
            var star = Path()
            for k in 0..<16 {
                let a = Double(k) / 16 * 2 * .pi + Double(i)
                let radius = k % 2 == 0 ? r : r * 0.45
                let pt = CGPoint(x: point.x + CGFloat(cos(a)) * radius, y: point.y + CGFloat(sin(a)) * radius)
                if k == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
            }
            star.closeSubpath()
            light.fill(star, with: .color(core.opacity(alpha)))
            ctx.stroke(star, with: .color(edge.opacity(alpha)), lineWidth: 1.5)
            light.stroke(circle(point, r * 1.3), with: .color(main.opacity(alpha)), lineWidth: 2)
            crackle(point, r * 1.1, count: 2, color: main, alpha: alpha, salt: 1300 + i * 17)
        }
    }

    // MARK: Sleep

    /// A ball of darkness with its red rim and a slow swirl inside.
    private func voidBall(_ c: CGPoint, _ r: CGFloat, alpha: Double) {
        guard r > 0.5, alpha > 0 else { return }
        glow(c, r * 1.7, main, 0.35 * alpha)
        let ball = circle(c, r)
        ctx.fill(ball, with: .radialGradient(Gradient(colors: [edge.opacity(alpha), edge.opacity(alpha), deep.opacity(alpha)]),
                                             center: c, startRadius: 0, endRadius: r))
        for k in 0..<3 {
            var swirl = Path()
            let a0 = t * 2.5 + Double(k) * 2.1
            for j in 0...8 {
                let u = Double(j) / 8
                let a = a0 + u * 2.2, radius = r * CGFloat(0.2 + 0.65 * u)
                let point = CGPoint(x: c.x + CGFloat(cos(a)) * radius, y: c.y + CGFloat(sin(a)) * radius)
                if j == 0 { swirl.move(to: point) } else { swirl.addLine(to: point) }
            }
            light.stroke(swirl, with: .color(main.opacity(0.35 * alpha)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        }
        light.stroke(ball, with: .color(main.opacity(0.9 * alpha)), lineWidth: 2)
        light.stroke(circle(c, r * 0.94), with: .color(color(4).opacity(0.35 * alpha)), lineWidth: 1)
    }

    /// Dark Void: darkness gathers in front of the user into a ball, which is flung
    /// at the foe and swallows it whole, then breaks up into smoke.
    func darkvoid(_ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let start = home.muzzle, goal = home.target
        let small = home.targetSize * 0.3, big = home.targetSize * 0.85
        if p < 0.3 {
            // Shadows drawn in from all round.
            let k = p / 0.3
            for i in 0..<(reduced ? 4 : 9) {
                let cycle = (k * 1.5 + noise(i, 90)).truncatingRemainder(dividingBy: 1)
                let a = noise(i, 91) * 2 * .pi + t * 2
                let d = home.userSize * CGFloat(0.9 * (1 - cycle))
                let point = CGPoint(x: start.x + CGFloat(cos(a)) * d, y: start.y + CGFloat(sin(a)) * d * 0.8)
                let r = CGFloat(2.5 + 2 * cycle)
                ctx.fill(circle(point, r), with: .color(edge.opacity(0.85 * sin(cycle * .pi))))
                light.stroke(circle(point, r), with: .color(main.opacity(0.5 * sin(cycle * .pi))), lineWidth: 1)
            }
            voidBall(start, small * CGFloat(FXCurve.easeOutBack(k)), alpha: 1)
            return
        }
        if p < 0.55 {
            // Flung in an arc, smoke trailing behind.
            let k = (p - 0.3) / 0.25
            func along(_ u: Double) -> CGPoint {
                let point = lerp(start, goal, u)
                return CGPoint(x: point.x, y: point.y - CGFloat(sin(u * .pi)) * home.distance * 0.18)
            }
            let head = along(FXCurve.easeIn(k))
            for j in 1...(reduced ? 3 : 6) {
                let u = max(0, FXCurve.easeIn(k) - Double(j) * 0.06)
                let puff = along(u)
                let fade = 0.7 * (1 - Double(j) / 7)
                ctx.fill(circle(puff, small * CGFloat(0.8 - 0.09 * Double(j))), with: .color(deep.opacity(fade)))
            }
            voidBall(head, small * CGFloat(1 + 0.4 * k), alpha: 1)
            return
        }
        // Swallowing the target, then breaking up.
        let k = (p - 0.55) / 0.45
        let grow = FXCurve.easeOutBack(min(1, k / 0.25))
        let fade = k > 0.65 ? 1 - (k - 0.65) / 0.35 : 1
        let wobble = CGFloat(1 + 0.04 * sin(t * 14))
        voidBall(goal, big * CGFloat(grow) * wobble * CGFloat(0.85 + 0.15 * fade), alpha: fade)
        guard !reduced, k > 0.55 else { return }
        for i in 0..<10 {
            let rise = (k - 0.55) / 0.45
            let a = Double(i) / 10 * 2 * .pi + noise(i, 92)
            let d = big * CGFloat(0.6 + 0.6 * rise)
            let point = CGPoint(x: goal.x + CGFloat(cos(a)) * d, y: goal.y + CGFloat(sin(a)) * d * 0.7 - CGFloat(rise) * 10)
            ctx.fill(circle(point, CGFloat(3 + 3 * noise(i, 93))), with: .color(edge.opacity(0.7 * (1 - rise))))
        }
    }

    /// "Z z z": letters drifting up off a sleeping Pokémon, each bigger than the last.
    func snooze(_ anchor: FXAnchor, _ w: FXWindow) {
        guard let p = w.progress(t) else { return }
        let c = s.point(anchor), sc = s.scale(anchor)
        let base = CGPoint(x: c.x + sc * 0.4, y: c.y - sc * 0.3)
        for i in 0..<3 {
            let q = (p - Double(i) * 0.22) / 0.56
            guard q > 0, q < 1 else { continue }
            let size = CGFloat(4 + 3 * Double(i)) * CGFloat(0.6 + 0.4 * FXCurve.easeOut(q * 2))
            // Kept on screen for a Pokémon standing high up.
            let point = CGPoint(x: base.x + CGFloat(i) * sc * 0.18 + CGFloat(sin(q * 5 + Double(i))) * 3,
                                y: max(size + 3, base.y - CGFloat(q) * sc * 0.4 - CGFloat(i) * sc * 0.1))
            let alpha = min(1, q * 5) * (q > 0.7 ? (1 - q) / 0.3 : 1)
            var z = Path()
            z.move(to: CGPoint(x: point.x - size, y: point.y - size))
            z.addLine(to: CGPoint(x: point.x + size, y: point.y - size))
            z.addLine(to: CGPoint(x: point.x - size, y: point.y + size))
            z.addLine(to: CGPoint(x: point.x + size, y: point.y + size))
            let style = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
            ctx.stroke(z, with: .color(edge.opacity(0.9 * alpha)), style: style(max(3, size * 0.6)))
            ctx.stroke(z, with: .color(Color.white.opacity(alpha)), style: style(max(1.5, size * 0.28)))
        }
    }
}
