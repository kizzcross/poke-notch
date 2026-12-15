//
//  MegaEvolutionFXTests.swift
//  PokeNotchTests
//
//  The Mega Evolution sequence: its timing, and the battle screen keeping the old
//  form until the burst (then showing the Mega form's sprite).
//

import Foundation
import Testing
@testable import PokeNotch

@MainActor
struct MegaEvolutionFXTests {
    typealias T = MegaTimeline

    @Test func thePokemonTurnsWhiteInsideTheShellAndComesOutInItsColors() {
        #expect(T.whiteness(0) < 0.2)
        #expect(T.whiteness(T.reactEnd - 0.01) < 0.25)
        #expect(T.whiteness(T.chargeEnd) == 1)
        #expect(T.whiteness(T.reveal - 0.01) == 1)
        #expect(T.whiteness(T.reveal + 0.3) < 1)
        #expect(T.whiteness(T.end) == 0)
    }

    @Test func itShrinksInTheShellAndPopsOut() {
        #expect(T.scale(0) == 1)
        #expect(T.scale(T.reveal - 0.01) < 0.9)
        #expect(T.scale(T.reveal) > 1.2)
        #expect(abs(T.scale(T.end) - 1) < 0.01)
    }

    @Test func theFlashAndTheShakeOnlyComeWithTheBurst() {
        for t in stride(from: 0.0, to: T.reveal, by: 0.1) {
            #expect(T.flash(t) == 0)
            #expect(T.shake(t) == 0)
        }
        #expect(T.flash(T.reveal) > 0.9)
        #expect(T.flash(T.reveal + 0.6) == 0)
        #expect(T.shake(T.reveal + 0.5) == 0)
    }

    @Test func theArenaDarkensAndLightsUpAgain() {
        #expect(T.dim(0) == 0)
        #expect(T.dim(T.reveal - 0.01) > 0.45)
        #expect(T.dim(T.end) == 0)
    }

    @Test func theShellOnlyShiversBeforeTheBurst() {
        #expect(T.tremble(1) == 0)
        #expect((2.05..<T.reveal).contains(2.3) && T.tremble(2.3) != 0)
        #expect(T.tremble(T.reveal) == 0)
    }

    @Test func reduceMotionPlaysItTwiceAsFast() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let later = start.addingTimeInterval(1)
        #expect(MegaScene(start: start).time(at: later) == 1)
        #expect(MegaScene(start: start, reduced: true).time(at: later) == 2)
        #expect(MegaScene(start: start).time(at: start.addingTimeInterval(-1)) == 0)
        #expect(T.revealDelay(reduced: true) == T.reveal / 2)
    }

    @Test func megaEvolvingRemembersTheOldLook() {
        var lucario = Self.lucario()
        #expect(lucario.preMega == nil)
        lucario.megaEvolve()
        #expect(lucario.preMega == Combatant.PreMegaLook(name: "Lucario", spritePath: Self.lucarioSprite))
        #expect(lucario.spritePath == Self.megaSprite)
    }

    /// The bug: "it said it Mega Evolved but the sprite didn't change". The screen
    /// keeps Lucario until the burst, then shows Mega Lucario.
    @Test func theScreenShowsTheMegaFormFromTheBurstOn() async throws {
        let session = Self.session()
        session.start()
        var waited = 0
        while session.megaScene == nil, waited < 600 { try await Task.sleep(for: .milliseconds(20)); waited += 1 }
        let scene = try #require(session.megaScene)
        #expect(session.megaSide == .player)
        let mon = try #require(session.active(.player))
        // The engine has already Mega Evolved it; the screen hasn't.
        #expect(mon.spritePath == Self.megaSprite)
        #expect(session.shownSpritePath(mon) == Self.lucarioSprite)
        #expect(session.shownName(mon) == "Lucario")

        while session.megaUnrevealed.contains(mon.id), waited < 900 { try await Task.sleep(for: .milliseconds(20)); waited += 1 }
        #expect(Date().timeIntervalSince(scene.start) >= T.revealDelay(reduced: scene.reduced) - 0.05)
        #expect(session.shownSpritePath(mon) == Self.megaSprite)
        #expect(session.shownName(mon) == "Mega Lucario")
        session.cancel()
    }

    @Test func skippingNeverLeavesTheOldLookBehind() async throws {
        let session = Self.session()
        var result: Bool?
        session.onFinish = { won in result = won; return GymBattleOutcome(pages: [], badgePage: nil) }
        session.skip()
        session.start()
        for _ in 0..<200 where result == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(result != nil)
        #expect(session.megaUnrevealed.isEmpty)
        #expect(session.megaScene == nil)
    }

    // MARK: Fixtures

    static let lucarioSprite = "/tmp/pokenotch-tests/normal/448.png"
    static let megaSprite = "/tmp/pokenotch-tests/normal/10059.png"

    static func lucario() -> Combatant {
        let stats = BattleStats.compute(base: .fallback, level: 50)
        let mega = MegaTransform(name: "Mega Lucario", types: ["fighting", "steel"],
                                 stats: BattleStats.compute(base: .fallback, level: 50), spritePath: megaSprite)
        return Combatant(id: "lucario", name: "Lucario", types: ["fighting", "steel"], level: 50, stats: stats,
                         spritePath: lucarioSprite, moves: [MoveCatalog.move("aura-sphere")!], mega: mega)
    }

    static func session() -> BattleSession {
        let foe = Combatant(id: "foe", name: "Foe", types: ["normal"], level: 5,
                            stats: BattleStats.compute(base: .fallback, level: 5), spritePath: nil,
                            moves: [MoveCatalog.move("strength")!])
        let arena = Gym(region: .kanto, leader: "Ren", type: "dark", badge: "", aceLevel: 0, roster: [1], title: "Rival",
                        fixedLevel: 20, plainArena: true)
        return BattleSession(gym: arena, player: [lucario()], opponent: [foe], seed: 1)
    }
}
