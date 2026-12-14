//
//  RotationTests.swift
//  PokeNotchTests
//
//  Weekly rotations: no bans, only stronger or weaker Pokémon.
//

import Foundation
import Testing
@testable import PokeNotch

struct RotationTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func member(_ name: String, _ species: Int, _ types: [String]) -> RotationMember {
        RotationMember(id: name, name: name, speciesID: species, types: types)
    }

    private func rotation(_ id: String, featured: [String] = ["ice", "flying"]) -> Rotation {
        let set = RotationCalendar.ruleSets.first { $0.id == id }!
        return Rotation(number: 0, start: Date(), end: Date(), ruleSet: set, featured: featured)
    }

    // MARK: Calendar

    @Test func everyRotationLastsAWeekFromAMonday() {
        let r = RotationCalendar.current(at: date(2026, 12, 14), calendar: calendar)
        #expect(calendar.component(.weekday, from: r.start) == 2)   // Monday
        #expect(calendar.dateComponents([.day], from: r.start, to: r.end).day == 7)
        // The whole week is the same rotation; the Monday after is the next one.
        #expect(RotationCalendar.number(at: date(2026, 12, 20, 23), calendar: calendar) == r.number)
        #expect(RotationCalendar.number(at: date(2026, 12, 21, 0), calendar: calendar) == r.number + 1)
        #expect(RotationCalendar.daysLeft(r, at: date(2026, 12, 20), calendar: calendar) == 1)
        #expect(RotationCalendar.daysLeft(r, at: r.start, calendar: calendar) == 7)
    }

    /// Going from two weeks to one didn't reshuffle anything: the Legends Cup keeps
    /// its Monday and the cup announced after it just comes a week sooner.
    @Test func theWeekAfterTheLegendsCupIsTheOneAnnounced() {
        let legends = RotationCalendar.current(at: date(2026, 12, 13, 23), calendar: calendar)
        #expect(legends.number == 24 && legends.ruleSet.id == "legends")
        #expect(legends.start == date(2026, 12, 7, 0))
        let next = RotationCalendar.current(at: date(2026, 12, 14, 0), calendar: calendar)
        #expect(next.number == 25 && next.ruleSet.id == "grassroots" && Set(next.featured) == ["water", "rock"])
    }

    @Test func rotationsChangeRulesAndFeaturedTypes() {
        let a = RotationCalendar.rotation(number: 24, calendar: calendar)
        let b = RotationCalendar.rotation(number: 25, calendar: calendar)
        #expect(a.ruleSet != b.ruleSet)
        #expect(a.featured != b.featured)
        // Every type is featured once in nine rotations.
        #expect(Set(RotationCalendar.featuredPairs.flatMap { $0 }).count == 18)
    }

    @Test func theRotationRunningWhenTheDrawBeganStaysAsItWas() {
        let r = RotationCalendar.rotation(number: RotationCalendar.lastFixed, calendar: calendar)
        #expect(r.ruleSet.id == "legends")
        #expect(r.featured == ["ice", "flying"])
    }

    @Test func theDrawIsTheSameEveryTime() {
        for n in [25, 26, 60, 200] {
            let a = RotationCalendar.draw(n), b = RotationCalendar.draw(n)
            #expect(a.cup == b.cup && a.featured == b.featured)
        }
    }

    @Test func nothingComesStraightBack() {
        var last = RotationCalendar.draw(RotationCalendar.lastFixed)
        for n in (RotationCalendar.lastFixed + 1)...400 {
            let d = RotationCalendar.draw(n)
            #expect(d.cup != last.cup, "rotation \(n) repeats its cup")
            #expect(d.featured.count == 2 && d.featured[0] != d.featured[1])
            #expect(Set(d.featured).isDisjoint(with: last.featured), "rotation \(n) repeats a featured type")
            last = d
        }
    }

    @Test func theDrawIsRandomButEveryCupAndTypeComesRound() {
        var cupSeen: [Int: Int] = [:], typeSeen: [String: Int] = [:]
        var maxCupGap = 0, maxTypeGap = 0, oldOrder = 0
        for n in (RotationCalendar.lastFixed + 1)...400 {
            let d = RotationCalendar.draw(n)
            if let seen = cupSeen[d.cup] { maxCupGap = max(maxCupGap, n - seen) }
            cupSeen[d.cup] = n
            for type in d.featured {
                if let seen = typeSeen[type] { maxTypeGap = max(maxTypeGap, n - seen) }
                typeSeen[type] = n
            }
            if d.cup == n % RotationCalendar.ruleSets.count { oldOrder += 1 }
        }
        #expect(cupSeen.count == RotationCalendar.ruleSets.count)
        #expect(typeSeen.count == 18)
        // No cup or type waits forever for its turn (about eight months at most)…
        #expect(maxCupGap <= 30)
        #expect(maxTypeGap <= 35)
        // …and the cups no longer come in the old fixed order.
        #expect(oldOrder < 100)
    }

    @Test func everyRuleSetCountsLegendariesMythicalsAndStarters() {
        for set in RotationCalendar.ruleSets {
            for group in RotationGroup.allCases {
                let counted = set.clauses.contains {
                    switch $0 {
                    case let .limit(g, _, _), let .boost(g, _): return g == group
                    default: return false
                    }
                }
                #expect(counted, "\(set.name) says nothing about \(group.plural)")
            }
        }
    }

    // MARK: Who is what

    @Test func mythicalsAreNotLegendaries() {
        #expect(RotationRules.isMythical(151))      // Mew
        #expect(!RotationRules.isLegendary(151))
        #expect(RotationRules.isLegendary(150))     // Mewtwo
        #expect(!RotationRules.isMythical(150))
        #expect(!RotationRules.isLegendary(25) && !RotationRules.isMythical(25))
    }

    @Test func startersIncludeTheirEvolutions() {
        #expect(RotationRules.isStarter(4))         // Charmander
        #expect(RotationRules.isStarter(6))         // Charizard
        #expect(RotationRules.isStarter(908))       // Meowscarada
        #expect(!RotationRules.isStarter(25))       // Pikachu is a partner, not a starter
        #expect(!RotationRules.isStarter(149))
    }

    // MARK: Verdicts

    @Test func noBansOnlyWeakerPokemonPastTheLimit() {
        let party = [member("Mewtwo", 150, ["psychic"]), member("Lugia", 249, ["psychic", "flying"]),
                     member("Mew", 151, ["psychic"]), member("Snorlax", 143, ["normal"])]
        let v = RotationRules.judge(party, under: rotation("classic", featured: ["fire", "water"]))
        // Everyone is still in the party; the second legendary is weaker.
        #expect(v.modifiers.count == 4)
        #expect(v.modifier("Mewtwo") == 0)
        #expect(v.modifier("Lugia") < 0)
        // Mew is a mythical: its own limit (one), so it's at full power.
        #expect(v.modifier("Mew") == 0)
        #expect(v.modifier("Snorlax") == 0)
    }

    @Test func partyOrderDecidesWhoFightsAtFullPower() {
        let party = [member("Lugia", 249, ["psychic", "flying"]), member("Mewtwo", 150, ["psychic"])]
        let v = RotationRules.judge(party, under: rotation("classic", featured: ["fire", "water"]))
        #expect(v.modifier("Lugia") == 0)
        #expect(v.modifier("Mewtwo") < 0)
    }

    @Test func inGrassrootsALegendaryPartyIsWorseThanOneWithout() {
        let r = rotation("grassroots", featured: ["fire", "water"])
        let legends = RotationRules.judge([member("Mewtwo", 150, ["psychic"]), member("Celebi", 251, ["psychic", "grass"]),
                                           member("Snorlax", 143, ["normal"])], under: r)
        let plain = RotationRules.judge([member("Alakazam", 65, ["psychic"]), member("Espeon", 196, ["psychic"]),
                                         member("Snorlax", 143, ["normal"])], under: r)
        #expect(legends.modifier("Mewtwo") <= -0.2)
        #expect(legends.modifier("Celebi") <= -0.2)
        #expect(legends.modifier("Snorlax") == 0)   // no bonus while legends are in
        #expect(plain.average > 0.09)
        #expect(plain.average > legends.average)
    }

    @Test func legendsCupFavorsLegendaries() {
        let v = RotationRules.judge([member("Mewtwo", 150, ["psychic"]), member("Lugia", 249, ["psychic", "flying"])],
                                    under: rotation("legends", featured: ["fire", "water"]))
        #expect(v.modifier("Mewtwo") > 0)
        #expect(v.modifier("Lugia") > 0)
    }

    /// Legendaries are stronger to begin with: the cup only gives them a nudge, and a
    /// featured type never piles on top of it.
    @Test func legendsCupDoesNotMakeLegendariesUnbeatable() {
        let party = [member("Lugia", 249, ["psychic", "flying"]), member("Mewtwo", 150, ["psychic"]),
                     member("Noivern", 715, ["flying", "dragon"])]
        let v = RotationRules.judge(party, under: rotation("legends", featured: ["ice", "flying"]))
        #expect(v.modifier("Lugia") == RotationBalance.legends && v.modifier("Mewtwo") == RotationBalance.legends)
        #expect(v.modifier("Noivern") == RotationBalance.featured)
        let alone = RotationRules.judge([party[0]], under: rotation("legends", featured: ["ice", "flying"]))
        #expect(alone.effects.last?.status == .missed)
        #expect(RotationRules.rule(alone.effects.last!.clause).contains("except legendaries"))
        // Only that cup leaves them out.
        let open = RotationRules.judge(party, under: rotation("open", featured: ["ice", "flying"]))
        #expect(open.modifier("Lugia") == RotationBalance.featured)
    }

    @Test func starterCountMatters() {
        let party = [member("Charizard", 6, ["fire", "flying"]), member("Blastoise", 9, ["water"]),
                     member("Venusaur", 3, ["grass", "poison"])]
        let classic = RotationRules.judge(party, under: rotation("classic", featured: ["dragon", "fairy"]))
        #expect(classic.modifier("Charizard") == 0)
        #expect(classic.modifier("Blastoise") == 0)
        #expect(classic.modifier("Venusaur") < 0)    // the third starter
        let cup = RotationRules.judge(party, under: rotation("starter", featured: ["dragon", "fairy"]))
        #expect(party.allSatisfy { cup.modifier($0.id) > 0 })
    }

    @Test func featuredTypesAndCompositionBonuses() {
        let party = [member("Lapras", 131, ["water", "ice"]), member("Vaporeon", 134, ["water"]),
                     member("Gyarados", 130, ["water", "flying"]), member("Pikachu", 25, ["electric"])]
        let union = RotationRules.judge(party, under: rotation("union", featured: ["ice", "flying"]))
        #expect(union.modifier("Vaporeon") > 0)                                 // water ×3
        #expect(union.modifier("Lapras") > union.modifier("Vaporeon"))          // + featured Ice
        #expect(union.modifier("Pikachu") == 0)
        let rainbow = RotationRules.judge(party, under: rotation("rainbow", featured: ["fire", "water"]))
        // water, ice, flying, electric = 4 types: not enough for Variety.
        #expect(rainbow.effects.contains { $0.status == .missed })
    }

    @Test func changesAreCapped() {
        // Starter Cup + featured Fire & Water + nothing else: Charizard +12% +10%.
        let v = RotationRules.judge([member("Charizard", 6, ["fire", "flying"])], under: rotation("starter", featured: ["fire", "flying"]))
        #expect(v.modifier("Charizard") <= RotationBalance.maxBonus)
        #expect(v.modifier("Charizard") > 0.2)
    }

    @Test func risingStarsAreThoseThatCanStillEvolve() {
        let v = RotationRules.judge([member("Charmeleon", 5, ["fire"]), member("Charizard", 6, ["fire", "flying"])],
                                    under: rotation("rising", featured: ["dragon", "fairy"]))
        #expect(v.modifier("Charmeleon") > 0)
        #expect(v.modifier("Charizard") == 0)
    }

    // MARK: In battle

    @Test func theChangeScalesEveryStatAndTheMegaForm() {
        let stats = BattleStats(maxHP: 100, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)
        let c = Combatant(id: "a", name: "A", types: ["fire"], level: 50, stats: stats, spritePath: nil,
                          mega: MegaTransform(name: "Mega A", types: ["fire"], stats: stats, spritePath: nil))
        let up = RotationRules.boosted(c, modifier: 0.10)
        #expect(up.stats.attack == 110 && up.stats.maxHP == 110 && up.hp == 110)
        #expect(up.mega?.stats.speed == 110)
        let down = RotationRules.boosted(c, modifier: -0.15)
        #expect(down.stats.defense == 85)
        #expect(RotationRules.boosted(c, modifier: 0) == c)
    }

    @Test func theSummaryListsWhyAPokemonChanges() {
        let party = [member("Mewtwo", 150, ["psychic"]), member("Lugia", 249, ["psychic", "flying"]),
                     member("Pikachu", 25, ["electric"])]
        let v = RotationRules.judge(party, under: rotation("legends", featured: ["ice", "flying"]))
        #expect(v.reasons(for: "Mewtwo").map { RotationRules.reason($0.clause) } == ["Legendaries"])
        #expect(v.reasons(for: "Lugia").map { RotationRules.reason($0.clause) } == ["Legendaries"])
        let open = RotationRules.judge(party, under: rotation("starter", featured: ["electric", "flying"]))
        #expect(open.reasons(for: "Lugia").map { RotationRules.reason($0.clause) } == ["Over the legendary limit", "Featured Electric & Flying"])
        #expect(v.reasons(for: "Pikachu").isEmpty)
        // Two Pokémon with the same name are still told apart.
        let twins = RotationRules.judge([member("A", 150, ["psychic"]), RotationMember(id: "B", name: "A", speciesID: 249, types: ["psychic"])],
                                        under: rotation("classic", featured: ["fire", "water"]))
        #expect(twins.reasons(for: "A").isEmpty)
        #expect(twins.reasons(for: "B").map { RotationRules.reason($0.clause) } == ["Over the legendary limit"])
    }

    @Test func wordsReadWell() {
        #expect(RotationRules.signed(0.1) == "+10%")
        #expect(RotationRules.signed(-0.15) == "−15%")
        #expect(RotationRules.listed(["A", "B", "C"]) == "A, B and C")
        #expect(RotationRules.title(.limit(.legendary, fullPower: 1, penalty: 0.15)) == "Legendaries: 1")
        #expect(RotationRules.title(.limit(.starter, fullPower: RotationBalance.noLimit, penalty: 0.1)) == "Starters: any")
        #expect(RotationRules.rule(.limit(.mythical, fullPower: 0, penalty: 0.15)).contains("−15%"))
    }
}
