//
//  PartyCatchUpTests.swift
//  PokeNotchTests
//
//  The party levels together: a Pokémon far below the party catches up instead of
//  staying stuck at the bottom.
//

import Foundation
import Testing
@testable import PokeNotch

struct PartyCatchUpTests {
    private let levels = LevelService()

    // MARK: The party's level

    @Test func referenceIsTheOthersAverageOrThePartnerIfHigher() {
        #expect(PartyCatchUp.referenceLevel(others: [50, 50, 40]) == 47)
        // Five Lv 1s with a Lv 50 partner still catch up with the partner.
        #expect(PartyCatchUp.referenceLevel(others: [50, 1, 1, 1, 1], partnerLevel: 50) == 50)
        #expect(PartyCatchUp.referenceLevel(others: [], partnerLevel: nil) == nil)
        #expect(PartyCatchUp.referenceLevel(others: [], partnerLevel: 12) == 12)
    }

    // MARK: Work EXP

    @Test func thePartyGetsHalfThePartnersEXPNotAFraction() {
        // Was 15%: the partner left everyone behind.
        #expect(TeamBonusCalculator.baseSharedFraction >= 0.5)
        #expect(TeamBonusCalculator.maxSharedFraction <= 1.0)
        let team = TeamBonusCalculator.compute(team: [TeamMemberSnapshot(level: 30, types: ["fire"]),
                                                      TeamMemberSnapshot(level: 30, types: ["rock"])])
        #expect(team.sharedXPFraction >= 0.5)
    }

    @Test func workShareGrowsForMembersBelowTheParty() {
        #expect(PartyCatchUp.workFactor(reference: 30, level: 30) == 1)
        #expect(PartyCatchUp.workFactor(reference: 30, level: 40) == 1)
        #expect(PartyCatchUp.workFactor(reference: 30, level: 20) > 1)
        // A Lv 1 in a Lv 50 party: about ×3, and never more.
        #expect(PartyCatchUp.workFactor(reference: 50, level: 1) > 2.9)
        #expect(PartyCatchUp.workFactor(reference: 100, level: 1) == 1 + PartyCatchUp.workCap)
        #expect(PartyCatchUp.workFactor(reference: nil, level: 1) == 1)
    }

    // MARK: Battle EXP

    @Test func aLevelOneInALevelFiftyPartyJumpsAfterOneGym() {
        // A Lv 50 gym rematch pays 200 each: alone that's Lv 1 → Lv 4.
        let plain = levels.apply(xp: 200, level: 1, currentXP: 0)
        #expect(plain.level <= 5)
        let exp = PartyCatchUp.battleEXP(base: 200, reference: 50, level: 1, currentXP: 0, won: true)
        let boosted = levels.apply(xp: exp, level: 1, currentXP: 0)
        #expect(boosted.level >= 20)
        #expect(boosted.level < 50)
    }

    @Test func aFewWinsBringItCloseToTheParty() {
        var level = 1, current = 0
        for _ in 0..<5 {
            let exp = PartyCatchUp.battleEXP(base: 200, reference: 50, level: level, currentXP: current, won: true)
            let r = levels.apply(xp: exp, level: level, currentXP: current)
            level = r.level; current = r.currentXP
        }
        #expect(level >= 40)
        #expect(level <= 50)
    }

    @Test func theBoostNeverPassesThePartyOnItsOwn() {
        for start in [1, 10, 30, 48] {
            let exp = PartyCatchUp.battleEXP(base: 10, reference: 50, level: start, currentXP: 0, won: true)
            #expect(levels.apply(xp: exp, level: start, currentXP: 0).level <= 50)
        }
    }

    @Test func atOrAboveThePartyItsJustTheBattlesEXP() {
        #expect(PartyCatchUp.battleEXP(base: 200, reference: 50, level: 50, currentXP: 0, won: true) == 200)
        #expect(PartyCatchUp.battleEXP(base: 200, reference: 50, level: 70, currentXP: 0, won: true) == 200)
        #expect(PartyCatchUp.battleEXP(base: 200, reference: nil, level: 1, currentXP: 0, won: true) == 200)
    }

    @Test func aLossStillHelpsButLess() {
        let won = PartyCatchUp.battleEXP(base: 100, reference: 50, level: 5, currentXP: 0, won: true)
        let lost = PartyCatchUp.battleEXP(base: 100, reference: 50, level: 5, currentXP: 0, won: false)
        #expect(lost > 100)
        #expect(lost < won)
    }

    @Test func boostLinesSpeakLikeTheGames() {
        #expect(PartyCatchUp.boostLines([], won: true).isEmpty)
        #expect(PartyCatchUp.boostLines([(name: "Pichu", exp: 5080)], won: true)
                == ["Pichu gained a boosted 5080 Exp. Points!"])
        let many = PartyCatchUp.boostLines([(name: "Pichu", exp: 5080), (name: "Riolu", exp: 900),
                                            (name: "Eevee", exp: 700)], won: true)
        #expect(many.count == 2)
        #expect(many[1].hasPrefix("2 more"))
    }

    @Test func boostLinesGoRightAfterTheEXPPage() {
        let pages = ["You won!", "Your team gained 200 Exp. Points each!", "You received 2 Candy!"]
        #expect(pages.insertingAfterEXP(["Pichu gained a boosted 900 Exp. Points!"])
                == ["You won!", "Your team gained 200 Exp. Points each!",
                    "Pichu gained a boosted 900 Exp. Points!", "You received 2 Candy!"])
        #expect(pages.insertingAfterEXP([]) == pages)
    }
}
