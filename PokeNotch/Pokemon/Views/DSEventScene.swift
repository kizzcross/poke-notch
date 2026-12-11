//
//  DSEventScene.swift
//  PokeNotch
//
//  A Mythical's place drawn the way the DS games draw an encounter, with the same
//  pieces as the app's battles: the place's battle background (Showdown's pixel art,
//  see GymBackdropArt), the patch of ground the Mythical will stand on, and the
//  things to touch as little pixel pictures (DSEventArt). After the last touch the
//  place does its thing (a meteor falls, a comet crosses the sky, the egg hatches),
//  the screen flashes white twice as a wild encounter does, and the Mythical comes
//  in as in Diamond and Pearl: a dark shape on its ground first, then its colors.
//

import SwiftUI

/// What you touch at a place.
enum DSProp: Equatable {
    case triangle, shadow, grass, star, bud, grunt, note, orb, bubble, hoofprints, ring, lever

    /// It stands on the ground (else it floats in the air).
    var onGround: Bool {
        switch self {
        case .triangle, .shadow, .grass, .bud, .grunt, .hoofprints: true
        case .star, .note, .orb, .bubble, .ring, .lever: false
        }
    }
}

/// What stands where the Mythical will come out, until it does.
enum DSSetPiece: Equatable {
    case none, crystal, shrine, egg, capsule
}

/// What the place does after the last touch.
enum DSPrelude: Equatable {
    case meteor, shadow, grassBurst, comet, bloom, flameV, staircase, gsBall, hatch, slash, ring, surge
}

/// How a place looks.
struct DSEventLook {
    /// The place's battle background (a Showdown path, see GymBackdropArt).
    let art: String
    /// How far down the picture the scene looks (0 = its top, 1 = its bottom).
    var focus: CGFloat = 0.4
    /// Night: the picture turns dark blue.
    var night = false
    var brightness: Double = 0
    let prop: DSProp
    var setPiece: DSSetPiece = .none
    let prelude: DSPrelude
    /// It hovers over its ground (else it stands on it).
    var floats = false
    /// Twinkling stars in the top of the sky.
    var stars = false
    var rain = false
    var lighthouse = false
    /// The colour of the place's light.
    var light: UInt = 0xFFFFFF

    static func of(_ event: MythicalEvent) -> DSEventLook {
        switch event.id {
        case MythicalEvents.newmoonIsland.id:
            DSEventLook(art: "fx/bg-forest.png", focus: 0.3, night: true, prop: .shadow, prelude: .shadow,
                        floats: true, light: 0x9C7BE8)
        case MythicalEvents.farawayIsland.id:
            DSEventLook(art: "fx/bg-meadow.png", focus: 0.45, prop: .grass, prelude: .grassBurst, floats: true,
                        light: 0xF59AC4)
        case MythicalEvents.wishHill.id:
            DSEventLook(art: "sprites/gen6bgs/bg-darkmeadow.jpg", focus: 0.2, prop: .star, setPiece: .crystal,
                        prelude: .comet, floats: true, stars: true, light: 0xFFE45A)
        case MythicalEvents.flowerParadise.id:
            DSEventLook(art: "fx/bg-forest.png", focus: 0.45, prop: .bud, prelude: .bloom, light: 0xF27AAA)
        case MythicalEvents.libertyGarden.id:
            DSEventLook(art: "fx/bg-beach.png", focus: 0.3, prop: .grunt, prelude: .flameV, floats: true,
                        lighthouse: true, light: 0xFF8A3D)
        case MythicalEvents.spearPillar.id:
            DSEventLook(art: "sprites/gen6bgs/bg-skypillar.jpg", focus: 0.25, night: true, brightness: 0.1, prop: .note,
                        prelude: .staircase, stars: true, light: 0xBDEFFF)
        case MythicalEvents.ilexForest.id:
            DSEventLook(art: "sprites/gen6bgs/bg-forest.jpg", focus: 0.4, prop: .orb, setPiece: .shrine,
                        prelude: .gsBall, floats: true, light: 0x9CF06A)
        case MythicalEvents.samiya.id:
            DSEventLook(art: "fx/bg-deepsea.png", focus: 0.4, prop: .bubble, setPiece: .egg, prelude: .hatch,
                        floats: true, light: 0x7FD8FF)
        case MythicalEvents.pledgeGrove.id:
            DSEventLook(art: "fx/bg-river.png", focus: 0.4, brightness: -0.08, prop: .hoofprints, prelude: .slash,
                        rain: true, light: 0xA8F0FF)
        case MythicalEvents.daharaCity.id:
            DSEventLook(art: "fx/bg-desert.png", focus: 0.35, prop: .ring, prelude: .ring, floats: true,
                        light: 0xFFE27A)
        case MythicalEvents.p2Laboratory.id:
            DSEventLook(art: "fx/bg-city.png", focus: 0.3, brightness: -0.12, prop: .lever, setPiece: .capsule,
                        prelude: .surge, light: 0x8CE0FF)
        default:
            DSEventLook(art: "fx/bg-mountain.png", focus: 0.3, night: true, prop: .triangle, prelude: .meteor,
                        stars: true, light: 0xB8D4FF)
        }
    }
}

/// The awakening's moments, as fractions of the ritual's awakening.
enum DSEventTimeline {
    /// The place does its thing…
    static let preludeEnd = 0.4
    /// …the screen flashes white twice…
    static let flashEnd = 0.54
    /// …the Mythical is there, a dark shape, from the first flash…
    static let appear = 0.45
    /// …and its colors come in.
    static let colorStart = 0.62
    static let colorEnd = 0.86
    /// It cries at the end.
    static let cryStart = 0.88

    /// How white the screen is at `u` (0…1 of the awakening): two flashes.
    static func flash(_ u: Double) -> Double {
        guard u >= preludeEnd, u < flashEnd else { return 0 }
        let k = (u - preludeEnd) / (flashEnd - preludeEnd)
        return sin((k < 0.5 ? k : k - 0.5) * 2 * .pi) * 0.92
    }
}

/// Where things stand in a scene of `size`.
struct DSEventLayout {
    let size: CGSize
    let look: DSEventLook

    /// The size of a pixel of the pixel art, close to the backgrounds' and sprites'.
    var px: CGFloat { max(1, (size.height / 108 * 2).rounded() / 2) }
    /// The things to touch and what stands in the middle are drawn a little chunkier,
    /// as the games' field objects are, so they stand out from the place.
    var propPx: CGFloat { (px * 1.5 * 2).rounded() / 2 }
    /// The Mythical's feet (and the middle of its ground).
    var feet: CGPoint { CGPoint(x: size.width * 0.5, y: size.height * 0.9) }
    var mythicalSize: CGFloat { size.height * 0.84 }
    /// How high a floating Mythical hovers over its ground.
    var hover: CGFloat { look.floats ? size.height * 0.08 : 0 }

    /// The thing to touch at `spot`: its feet on the ground, or its middle in the air.
    func point(_ spot: RitualSpot) -> CGPoint {
        let x = size.width * (0.08 + 0.84 * spot.x)
        return look.prop.onGround
            ? CGPoint(x: x, y: size.height * (0.56 + 0.36 * spot.y))
            : CGPoint(x: x, y: size.height * (0.14 + 0.46 * spot.y))
    }

    /// Where the lighthouse stands (Liberty Garden), out on the point behind the beach.
    var lighthouse: CGPoint { CGPoint(x: size.width * 0.68, y: size.height * 0.5) }
}

struct DSEventScene: View {
    let scene: RitualScene
    let look: DSEventLook

    @State private var gruntSprite = TrainerArt.cachedPath(DSArt.gruntSprite)

    var body: some View {
        RitualClock(scene: scene) { size, now, t in
            let layout = DSEventLayout(size: size, look: look)
            let u = scene.phase == .appeared ? 1 : max(0, t) / scene.ritual.awakening
            let awakening = t >= 0
            ZStack(alignment: .topLeading) {
                DSBackdrop(art: look.art, focus: look.focus)
                    .colorMultiply(look.night ? Color(hex: 0x6E7ACC) : .white)
                    .saturation(look.night ? 0.8 : 1)
                    .brightness(look.brightness)
                Canvas { ctx, size in
                    DSEventPainter(ctx: ctx, size: size, layout: layout, look: look, scene: scene, now: now,
                                   u: u, awakening: awakening).back()
                }
                .allowsHitTesting(false)
                ground(layout, u: u)
                touchable(layout, now: now)
                if awakening, look.prelude == .shadow, u < DSEventTimeline.appear {
                    glidingShadow(layout, u: u)
                }
                mythical(layout, u: u, now: now)
                Canvas { ctx, size in
                    DSEventPainter(ctx: ctx, size: size, layout: layout, look: look, scene: scene, now: now,
                                   u: u, awakening: awakening).front()
                }
                .allowsHitTesting(false)
            }
        }
        .task {
            guard look.prop == .grunt, gruntSprite == nil else { return }
            gruntSprite = await TrainerArt.ensure(DSArt.gruntSprite)
        }
    }

    /// The Mythical's patch of ground, there from its first flash.
    @ViewBuilder private func ground(_ layout: DSEventLayout, u: Double) -> some View {
        let shown = SceneNoise.progress(u, DSEventTimeline.appear - 0.04, DSEventTimeline.appear)
        if shown > 0 {
            GroundBase(width: layout.mythicalSize * 1.1)
                .opacity(shown)
                .position(layout.feet)
        }
    }

    /// The thing to touch, at its spot.
    @ViewBuilder private func touchable(_ layout: DSEventLayout, now: Double) -> some View {
        if scene.showsTouch {
            let p = layout.point(scene.spot)
            let box = propBox(layout)
            RitualTouch(scene: scene, at: look.prop.onGround ? CGPoint(x: p.x, y: p.y - box.height / 2) : p,
                        size: box, name: scene.ritual.first) {
                prop(layout, now: now)
            }
        }
    }

    /// The touch area of the thing to touch.
    private func propBox(_ layout: DSEventLayout) -> CGSize {
        let px = layout.propPx
        switch look.prop {
        case .shadow: return CGSize(width: layout.size.height * 0.42, height: layout.size.height * 0.5)
        case .grunt: return CGSize(width: max(44, DSArt.bush.size(px).width), height: layout.size.height * 0.5)
        default:
            let s = DSEventPainter.art(look.prop).size(px)
            return CGSize(width: max(36, s.width + px * 6), height: max(36, s.height + px * 6))
        }
    }

    @ViewBuilder private func prop(_ layout: DSEventLayout, now: Double) -> some View {
        let px = layout.propPx
        switch look.prop {
        case .shadow:
            // Its own shape between the trees, a dark aura flickering around it.
            let shape = layout.size.height * 0.46
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0x9C7BE8).opacity(0.5 + 0.15 * sin(now * 2.6)), .clear],
                                         center: .center, startRadius: 0, endRadius: shape * 0.5))
                    .frame(width: shape, height: shape * 0.9)
                    .offset(y: -shape * 0.1)
                SpriteImage(path: scene.spritePath, size: shape, silhouette: true, grounded: true)
                    .brightness(-0.3)
                    .opacity(0.8 + 0.15 * sin(now * 2.6))
            }
            .offset(y: -px * 3 + CGFloat(sin(now * 1.8)) * px)
            .frame(maxHeight: .infinity, alignment: .bottom)
        case .grunt:
            // A grunt peeking over a bush.
            let bush = DSArt.bush.size(px)
            ZStack(alignment: .bottom) {
                SpriteImage(path: gruntSprite, size: layout.size.height * 0.5, grounded: true)
                    .offset(y: -bush.height * 0.35 - CGFloat(max(0, sin(now * 1.6))) * px * 5)
                DSPixelView(art: DSArt.bush, pixel: px)
                    .frame(width: bush.width, height: bush.height)
            }
            .frame(maxHeight: .infinity, alignment: .bottom)
        default:
            let art = DSEventPainter.art(look.prop)
            let s = art.size(px)
            let air = !look.prop.onGround
            let shake: CGFloat = look.prop == .grass ? (sin(now * 24) > 0 ? px : -px) : 0
            let bob: CGFloat = air ? CGFloat(sin(now * 2.2)) * px * 2 : 0
            let reach = max(s.width, s.height)
            ZStack {
                if look.prop != .grass {
                    Circle()
                        .fill(RadialGradient(colors: [Color(hex: look.light).opacity(0.55 + 0.2 * sin(now * 3)), .clear],
                                             center: .center, startRadius: 0, endRadius: reach * 0.9))
                        .frame(width: reach * 1.8, height: reach * 1.8)
                }
                DSPixelView(art: art, pixel: px)
                    .frame(width: s.width, height: s.height)
                    .offset(x: shake, y: bob)
            }
            .frame(maxHeight: .infinity, alignment: air ? .center : .bottom)
        }
    }

    /// Darkrai's shadow gliding to the middle of the clearing and growing.
    private func glidingShadow(_ layout: DSEventLayout, u: Double) -> some View {
        let k = min(1, u / DSEventTimeline.preludeEnd)
        let e = 1 - pow(1 - k, 2)
        let from = layout.point(scene.last)
        let size = layout.size.height * (0.46 + (0.84 - 0.46) * e)
        let feet = CGPoint(x: from.x + (layout.feet.x - from.x) * e,
                           y: from.y + (layout.feet.y - layout.hover - from.y) * e)
        return SpriteImage(path: scene.spritePath, size: size, silhouette: true, grounded: true)
            .opacity(0.7 + 0.3 * e)
            .frame(width: size, height: size)
            .position(x: feet.x, y: feet.y - size / 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The Mythical on its ground: a dark shape after the first flash, then its colors.
    @ViewBuilder private func mythical(_ layout: DSEventLayout, u: Double, now: Double) -> some View {
        if u >= DSEventTimeline.appear {
            let color = SceneNoise.progress(u, DSEventTimeline.colorStart, DSEventTimeline.colorEnd)
            let cry = SceneNoise.progress(u, DSEventTimeline.cryStart, 1)
            let pulse = 1 + 0.05 * sin(cry * .pi * 2)
            let bob = look.floats && u >= 1 ? CGFloat(sin(now * 2.2)) * layout.px * 2 : 0
            let size = layout.mythicalSize
            ZStack {
                SpriteImage(path: scene.spritePath, size: size, silhouette: true, grounded: true)
                    .opacity(1 - color)
                SpriteImage(path: scene.spritePath, size: size, grounded: true)
                    .opacity(color)
            }
            .frame(width: size, height: size)
            .scaleEffect(x: 1, y: pulse, anchor: .bottom)
            .position(x: layout.feet.x, y: layout.feet.y - layout.hover - size / 2 + bob + layout.px)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// The place's picture, filling the scene: its full width, the band at `focus` showing.
/// Pixel art keeps its hard edges. Until it's downloaded, or offline, a plain night
/// gradient stands in.
struct DSBackdrop: View {
    let art: String
    var focus: CGFloat = 0.4

    @State private var loaded: String?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: 0x2A3358), Color(hex: 0x141828)], startPoint: .top, endPoint: .bottom)
                if let path = loaded ?? GymBackdropArt.cachedPath(art), let image = GymBackdropImages.image(at: path) {
                    let height = max(geo.size.height, geo.size.width * image.size.height / max(1, image.size.width))
                    let width = max(geo.size.width, height * image.size.width / max(1, image.size.height))
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(art.hasSuffix(".png") ? .none : .medium)
                        .frame(width: width, height: height)
                        .offset(x: (geo.size.width - width) / 2, y: -(height - geo.size.height) * focus)
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .task(id: art) {
            guard GymBackdropArt.cachedPath(art) == nil else { return }
            loaded = await GymBackdropArt.ensure(art)
        }
    }
}

/// Draws a scene's pixel art and effects: `back()` under the things to touch and the
/// Mythical, `front()` over them.
struct DSEventPainter {
    let ctx: GraphicsContext
    let size: CGSize
    let layout: DSEventLayout
    let look: DSEventLook
    let scene: RitualScene
    let now: Double
    /// 0…1 through the awakening (1 once it stands there).
    let u: Double
    let awakening: Bool

    private var px: CGFloat { layout.px }
    /// The pixel of the things to touch and of what stands in the middle.
    private var big: CGFloat { layout.propPx }
    /// 0…1 through the place's doing.
    private var k: Double { awakening ? min(1, u / DSEventTimeline.preludeEnd) : 0 }
    private var inPrelude: Bool { awakening && u < DSEventTimeline.appear }
    private var touched: Int { scene.phase.touches(scene.ritual) }

    static func art(_ prop: DSProp) -> DSPixels {
        switch prop {
        case .triangle: DSArt.triangle
        case .grass: DSArt.grassTail
        case .star: DSArt.star
        case .bud: DSArt.bud
        case .note: DSArt.note
        case .orb: DSArt.orb
        case .bubble: DSArt.bubble
        case .hoofprints: DSArt.hoofprints
        case .ring: DSArt.ring
        case .lever: DSArt.lever(on: false)
        case .shadow, .grunt: DSArt.bush
        }
    }

    func back() {
        if look.stars { DSPixelFX.stars(ctx, size: size, now: now, band: 0.3, px: px) }
        if look.lighthouse { lighthouse() }
        if look.prelude == .staircase { staircase() }
        marks()
        if look.prelude == .bloom, awakening {
            // The whole field bursts into bloom, and stays in flower.
            for i in 0..<26 where SceneNoise.rand(i, 31) < k * 1.3 {
                let p = CGPoint(x: size.width * (0.04 + 0.92 * SceneNoise.rand(i, 32)),
                                y: size.height * (0.58 + 0.38 * SceneNoise.rand(i, 33)))
                DSArt.bloom.draw(ctx, feet: p, pixel: big)
            }
        }
        setPiece()
        if look.prelude == .ring, awakening {
            DSPixelFX.bigRing(ctx, at: ringCenter, radius: size.height * 0.4, k: k, px: px)
        }
        if look.prelude == .shadow {
            // The fog thickens with every touch, and the clearing goes dark as it comes.
            let fog = awakening ? 1 : scene.progress
            let band = CGRect(x: 0, y: size.height * 0.45, width: size.width, height: size.height * 0.55)
            ctx.fill(Path(band), with: .linearGradient(
                Gradient(colors: [.clear, Color(hex: 0xA8B4D8).opacity(0.18 + 0.3 * fog)]),
                startPoint: CGPoint(x: 0, y: band.minY), endPoint: CGPoint(x: 0, y: band.maxY)))
            if awakening {
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.35 * min(1, k * 1.5))))
            }
        }
        if inPrelude { preludeBack() }
    }

    func front() {
        if inPrelude { preludeFront() }
        if look.prelude == .bloom, awakening {
            DSPixelFX.petals(ctx, size: size, now: now, amount: min(1, k * 1.4), px: px)
        }
        if look.prelude == .flameV, awakening, u < DSEventTimeline.colorEnd {
            DSPixelFX.flameV(ctx, size: size, k: k, now: now, px: px)
        }
        if look.rain { DSPixelFX.rain(ctx, size: size, now: now, px: px) }
        let flash = DSEventTimeline.flash(u)
        if awakening, flash > 0 {
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(flash)))
        }
    }

    // MARK: Pieces

    private var ringCenter: CGPoint {
        CGPoint(x: layout.feet.x, y: layout.feet.y - layout.hover - layout.mythicalSize * 0.42)
    }

    /// What the touches left behind: blooms, thrown switches, fading prints, stars.
    private func marks() {
        let spots = scene.ritual.spots.prefix(touched)
        for (i, spot) in spots.enumerated() {
            let p = layout.point(spot)
            switch look.prop {
            case .bud:
                DSArt.bloom.draw(ctx, feet: p, pixel: big)
            case .lever:
                let art = DSArt.lever(on: true)
                let s = art.size(big)
                art.draw(ctx, at: CGPoint(x: p.x - s.width / 2, y: p.y - s.height / 2), pixel: big)
            case .hoofprints:
                DSArt.hoofprints.draw(ctx, feet: p, pixel: big, opacity: 0.35)
            case .star:
                let s = DSArt.star.size(px)
                let twinkle = 0.55 + 0.3 * sin(now * 2 + Double(i))
                DSPixelFX.glow(ctx, p, radius: s.width, 0xFFE45A, 0.3 * twinkle)
                DSArt.star.draw(ctx, at: CGPoint(x: p.x - s.width / 2, y: p.y - s.height / 2), pixel: px,
                                opacity: twinkle)
            default:
                break
            }
        }
    }

    /// The crystal, the shrine, the egg or the capsule, until the Mythical comes out.
    private func setPiece() {
        guard look.setPiece != .none, u < DSEventTimeline.appear else { return }
        let progress = awakening ? 1 : scene.progress
        let feet = layout.feet
        let shake: CGFloat = inPrelude && k > 0.3 ? (sin(now * 40) > 0 ? px : -px) : 0
        switch look.setPiece {
        case .none:
            break
        case .crystal:
            let s = DSArt.crystal.size(px)
            let lift = layout.size.height * 0.1 + CGFloat(sin(now * 1.6)) * px * 2
            DSPixelFX.glow(ctx, CGPoint(x: feet.x, y: feet.y - lift - s.height * 0.5), radius: s.height * (1 + CGFloat(k)),
                           0xFFE45A, 0.25 + 0.45 * progress)
            DSArt.crystal.draw(ctx, feet: CGPoint(x: feet.x + shake, y: feet.y - lift), pixel: px)
        case .shrine:
            DSPixelFX.glow(ctx, CGPoint(x: feet.x, y: feet.y - big * 14), radius: big * (24 + 20 * CGFloat(k)),
                           0x9CF06A, 0.15 + 0.45 * progress)
            DSArt.shrine.draw(ctx, feet: CGPoint(x: feet.x, y: feet.y - big * 3), pixel: big)
            DSArt.gsBall.draw(ctx, feet: CGPoint(x: feet.x + shake, y: feet.y + px), pixel: big)
        case .egg:
            let s = DSArt.egg.size(big)
            DSPixelFX.glow(ctx, CGPoint(x: feet.x, y: feet.y - s.height * 0.5), radius: s.height * (1.1 + CGFloat(k)),
                           0x7FD8FF, 0.25 + 0.45 * progress)
            DSArt.egg.draw(ctx, feet: CGPoint(x: feet.x + shake, y: feet.y - layout.size.height * 0.08), pixel: big)
        case .capsule:
            let art = DSArt.capsule
            let s = art.size(px)
            let origin = CGPoint(x: feet.x - s.width / 2 + shake, y: feet.y - s.height)
            DSPixelFX.glow(ctx, CGPoint(x: feet.x, y: origin.y + s.height * 0.45), radius: s.height * 0.6,
                           0x8CE0FF, 0.15 + 0.35 * progress)
            art.draw(ctx, at: origin, pixel: px)
            // The four Drives on its base light up with the switches.
            let drives: [UInt] = [0x4AA8FF, 0xFFD84A, 0xFF6A3A, 0xBFF0FF]
            let lit = Int((progress * 4).rounded(.down))
            for (i, hex) in drives.enumerated() {
                let p = CGPoint(x: origin.x + px * CGFloat(5 + i * 5), y: origin.y + px * 45)
                let rect = CGRect(x: (p.x / px).rounded() * px, y: (p.y / px).rounded() * px,
                                  width: px * 3, height: px * 2)
                ctx.fill(Path(rect), with: .color(Color(hex: i < lit ? hex : 0x2A2E3A)))
            }
        }
    }

    /// The lighthouse far off, its lamp warming up with the touches.
    private func lighthouse() {
        let feet = layout.lighthouse
        let s = DSArt.lighthouse.size(px)
        let lamp = CGPoint(x: feet.x, y: feet.y - s.height + px * 8)
        let heat = awakening ? 1 : scene.progress
        DSPixelFX.glow(ctx, lamp, radius: px * (10 + 14 * CGFloat(heat)), 0xFFD27A, 0.35 + 0.5 * heat)
        DSArt.lighthouse.draw(ctx, feet: feet, pixel: px)
    }

    /// Spear Pillar's staircase: a step for every note, all of them once it awakens.
    private func staircase() {
        let total = scene.ritual.touches + 3
        let count = awakening ? Double(scene.ritual.touches) + 3 * min(1, k * 1.4) : Double(touched)
        DSPixelFX.staircase(ctx, foot: layout.feet, size: size, count: count, total: total, now: now, px: px)
    }

    // MARK: The place's doing

    private var last: CGPoint { layout.point(scene.last) }

    private func preludeBack() {
        switch look.prelude {
        case .meteor:
            if k < 0.72 {
                let s = DSArt.triangle.size(big)
                DSPixelFX.glow(ctx, CGPoint(x: last.x, y: last.y - s.height / 2),
                               radius: s.height * (1 + CGFloat(k) * 2), 0xB8D4FF, 0.3 + 0.6 * k)
                DSArt.triangle.draw(ctx, feet: last, pixel: big)
            }
        case .grassBurst:
            if k < 0.62 {
                let shake: CGFloat = sin(now * 50) > 0 ? px * 2 : -px * 2
                DSArt.grassTail.draw(ctx, feet: CGPoint(x: last.x + shake, y: last.y), pixel: big)
            }
        case .staircase:
            DSPixelFX.beam(ctx, x: layout.feet.x, bottom: layout.feet.y, k: SceneNoise.progress(k, 0.55, 1.15),
                           hex: 0xBDEFFF, px: px)
        default:
            break
        }
    }

    private func preludeFront() {
        let mid = CGPoint(x: layout.feet.x, y: layout.feet.y - layout.mythicalSize * 0.3)
        switch look.prelude {
        case .meteor:
            let top = CGPoint(x: last.x, y: last.y - DSArt.triangle.size(big).height * 0.5)
            DSPixelFX.meteor(ctx, to: top, k: min(1, k / 0.7), px: px)
            DSPixelFX.shards(ctx, at: top, k: SceneNoise.progress(k, 0.7, 1), colors: [0xFFFFFF, 0xB8D4FF, 0x6378D8],
                             reach: size.height * 0.4, px: px)
        case .grassBurst:
            DSPixelFX.leaves(ctx, at: CGPoint(x: last.x, y: last.y - px * 8), k: SceneNoise.progress(k, 0.6, 1),
                             colors: [0x9AE27E, 0x48A84E, 0xF08CB8], reach: size.height * 0.45, px: px)
        case .comet:
            DSPixelFX.comet(ctx, size: size, k: min(1, k / 0.8), px: px)
            DSPixelFX.shards(ctx, at: mid, k: SceneNoise.progress(k, 0.8, 1.2), colors: [0xFFFFFF, 0xFFE45A, 0xF0B21E],
                             reach: size.height * 0.4, px: px)
        case .gsBall:
            DSPixelFX.swirl(ctx, at: CGPoint(x: layout.feet.x, y: layout.feet.y - px * 8), reach: size.height * 0.7,
                            k: min(1, k / 0.8), now: now, colors: [0x9CF06A, 0x4FB84A, 0xDFFFB0], px: px)
            DSPixelFX.shards(ctx, at: CGPoint(x: layout.feet.x, y: layout.feet.y - px * 6),
                             k: SceneNoise.progress(k, 0.75, 1.1), colors: [0xFFFFFF, 0x9CF06A, 0xF0BE30],
                             reach: size.height * 0.4, px: px)
        case .hatch:
            DSPixelFX.shards(ctx, at: mid, k: SceneNoise.progress(k, 0.7, 1.1), colors: [0xFFFFFF, 0x9CE6FF, 0xE04848],
                             reach: size.height * 0.45, px: px)
        case .slash:
            DSPixelFX.slash(ctx, size: size, k: min(1, k / 0.8), px: px)
            DSPixelFX.shards(ctx, at: CGPoint(x: layout.feet.x, y: layout.feet.y - px * 4),
                             k: SceneNoise.progress(k, 0.7, 1.1), colors: [0xFFFFFF, 0xA8F0FF, 0x56C2EE],
                             reach: size.height * 0.35, px: px)
        case .surge:
            DSPixelFX.lightning(ctx, at: CGPoint(x: layout.feet.x, y: layout.feet.y - size.height * 0.2),
                                reach: size.height * 0.3, now: now, amount: min(1, k * 1.5), px: px)
            DSPixelFX.shards(ctx, at: mid, k: SceneNoise.progress(k, 0.8, 1.2), colors: [0xE6FFFA, 0x5FD6BE, 0xFFF07A],
                             reach: size.height * 0.45, px: px)
        case .ring:
            DSPixelFX.shards(ctx, at: ringCenter, k: SceneNoise.progress(k, 0.85, 1.2),
                             colors: [0xFFF0A2, 0xF6C232, 0xFFFFFF], reach: size.height * 0.4, px: px)
        case .shadow, .bloom, .flameV, .staircase:
            break
        }
    }
}
