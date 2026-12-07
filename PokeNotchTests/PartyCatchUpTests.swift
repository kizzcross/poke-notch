//
//  PartyCatchUpTests.swift
//  PokeNotchTests
//
//  The party levels together like the games: Black & White's scaled battle EXP and
//  a half share of work EXP (the Exp. Share), more for a Pokémon behind, without a
//  Pokémon 25 levels behind gaining 30 levels in a day.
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

    // MARK: Black & White's scaling

    @Test func scalingIsBlackAndWhites() {
        #expect(PartyCatchUp.levelScale(foeLevel: 50, level: 50) == 1)
        // Below the foe: more. Above: less.
        #expect(abs(PartyCatchUp.levelScale(foeLevel: 60, level: 42) - 1.45) < 0.01)
        #expect(abs(PartyCatchUp.levelScale(foeLevel: 50, level: 1) - 4.37) < 0.01)
        #expect(abs(PartyCatchUp.levelScale(foeLevel: 60, level: 70) - 0.83) < 0.01)
    }

    @Test func battleEXPFollowsTheFoesLevel() {
        #expect(PartyCatchUp.battleEXP(base: 360, foeLevel: 60, level: 60) == 360)
        #expect(PartyCatchUp.battleEXP(base: 360, foeLevel: 60, level: 42) > 500)
        #expect(PartyCatchUp.battleEXP(base: 360, foeLevel: 60, level: 76) < 300)
        // Far above a weak foe it's little, but never nothing.
        #expect(PartyCatchUp.battleEXP(base: 10, foeLevel: 5, level: 100) == 1)
        #expect(PartyCatchUp.battleEXP(base: 0, foeLevel: 60, level: 1) == 0)
        #expect(PartyCatchUp.battleEXP(base: 200, foeLevel: nil, level: 1) == 200)
    }

    // MARK: Work EXP

    @Test func thePartyGetsHalfLikeTheExpShare() {
        #expect(XPService.sharedFraction == 0.5)
    }

    @Test func workShareGrowsBelowThePartyButNeverPassesThePartner() {
        #expect(PartyCatchUp.workFactor(reference: 30, level: 30) == 1)
        #expect(PartyCatchUp.workFactor(reference: 30, level: 40) == 1)
        #expect(PartyCatchUp.workFactor(reference: 30, level: 20) > 1)
        #expect(PartyCatchUp.workFactor(reference: 50, level: 1) == PartyCatchUp.workCap)
        #expect(PartyCatchUp.workFactor(reference: nil, level: 1) == 1)
        #expect(XPService.sharedFraction * PartyCatchUp.workCap <= 1)
    }

    // MARK: How it plays

    /// The day that broke it: Kyurem at Lv 42, partner Scizor at Lv 66 earning
    /// 10,000 work EXP, and an Elite Four run (four members at Lv 60, a Champion at
    /// Lv 64). It went to Lv 70; now it gains about a dozen levels.
    @Test func aPokemonBehindGainsLevelsNotTheWholeGap() {
        var level = 42, current = 0
        func gain(_ exp: Int) {
            let r = levels.apply(xp: exp, level: level, currentXP: current)
            level = r.level; current = r.currentXP
        }
        // The day's work, in 20 grants, with the partner climbing from 66 to 76.
        for step in 0..<20 {
            let partner = 66 + step / 2
            gain(Int((500 * XPService.sharedFraction * PartyCatchUp.workFactor(reference: partner, level: level)).rounded()))
        }
        for _ in 0..<4 { gain(PartyCatchUp.battleEXP(base: LeagueRules.memberXP(level: 60), foeLevel: 60, level: level)) }
        gain(PartyCatchUp.battleEXP(base: LeagueRules.championXP(level: 64), foeLevel: 64, level: level))
        #expect(level >= 50)
        #expect(level <= 60)
    }

    @Test func aLevelOneLevelsUpProperlyInAGym() {
        // A Lv 50 gym rematch pays 200: alone that's Lv 1 → Lv 4.
        #expect(levels.apply(xp: 200, level: 1, currentXP: 0).level <= 5)
        var level = 1, current = 0
        for _ in 0..<3 {
            let r = levels.apply(xp: PartyCatchUp.battleEXP(base: 200, foeLevel: 50, level: level),
                                 level: level, currentXP: current)
            level = r.level; current = r.currentXP
        }
        // Three battles: well up (about Lv 15), far from the party.
        #expect(level >= 12)
        #expect(level <= 30)
    }

    // MARK: The results screen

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
