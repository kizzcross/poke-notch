//
//  MythicalEventsTests.swift
//  PokeNotchTests
//
//  Mythical Pokémon only in their events: each one's days and ticket, one visit a
//  day, its ritual, and the Mythical for the Ultra Balls.
//

import Foundation
import SwiftData
import Testing
@testable import PokeNotch

private func day(_ month: Int, _ day: Int, hour: Int = 15, year: Int = 2026) -> Date {
    Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

struct MythicalEventRulesTests {
    let island = MythicalEvents.birthIsland

    @Test func everyEventHasItsDaysTicketAndRitual() throws {
        let events = MythicalEvents.all
        #expect(events.count == 12)
        #expect(Set(events.map(\.id)).count == events.count)
        #expect(Set(events.map(\.speciesID)).count == events.count)
        #expect(Set(events.map(\.ticket)).count == events.count)
        let keys = Set(SeasonalEvents.festivals.map(\.key))
        for event in events {
            #expect(PokemonPool.mythicalIDs.contains(event.speciesID), "\(event.name)")
            #expect(!event.seasons.isEmpty && Set(event.seasons).isSubset(of: keys), "\(event.name)")
            let ticket = try #require(KeyItems.item(event.ticket), "\(event.name)")
            #expect(ticket.source == .event(event.id))
            #expect(ticket.hint == MythicalEvents.ticketHint(event))
            // Every event comes at least once a year.
            #expect(MythicalEvents.nextDay(event, after: day(1, 1)) != nil, "\(event.name)")
            let ritual = event.ritual
            #expect(!ritual.intro.isEmpty && (5...9).contains(ritual.touches), "\(event.name)")
            #expect((2...4).contains(ritual.awakening), "\(event.name)")
            for spot in ritual.spots { #expect((0...1).contains(spot.x) && (0...1).contains(spot.y), "\(event.name)") }
            // The lines fit the text box.
            let lines = ritual.intro + [ritual.first, ritual.moved, ritual.close, ritual.awaken, ritual.appeared]
            for line in lines { #expect(line.count <= 100, "\(event.name): \(line)") }
            #expect(ritual.appeared.contains(event.name))
        }
    }

    @Test func eachOneComesOnItsDays() {
        #expect(MythicalEvents.whenLine(island) == "the Meteor Shower (August 11 to 14) and the Winter Meteors (December 12 to 15)")
        for (m, d) in [(8, 11), (8, 14), (12, 12), (12, 15)] {
            #expect(MythicalEvents.isOn(island, at: day(m, d)), "\(m)/\(d)")
        }
        for (m, d) in [(8, 10), (8, 15), (12, 11), (12, 16), (2, 27)] {
            #expect(!MythicalEvents.isOn(island, at: day(m, d)), "\(m)/\(d)")
        }
        // Mew on the Partners' Birthday and the Pirate Days, Jirachi at the Star
        // Festival, Shaymin on Earth Days and at the Blossom Festival.
        let mew = MythicalEvents.farawayIsland, jirachi = MythicalEvents.wishHill, shaymin = MythicalEvents.flowerParadise
        #expect(MythicalEvents.isOn(mew, at: day(2, 27)) && MythicalEvents.isOn(mew, at: day(9, 19)))
        #expect(!MythicalEvents.isOn(mew, at: day(3, 1)) && !MythicalEvents.isOn(mew, at: day(9, 21)))
        #expect(MythicalEvents.isOn(jirachi, at: day(7, 7)) && !MythicalEvents.isOn(jirachi, at: day(7, 10)))
        #expect(MythicalEvents.isOn(shaymin, at: day(4, 22)) && MythicalEvents.isOn(shaymin, at: day(9, 25)))
        #expect(!MythicalEvents.isOn(shaymin, at: day(5, 1)))
        #expect(MythicalEvents.whenLine(jirachi) == "the Star Festival (July 5 to 9)")
        #expect(MythicalEvents.ticketHint(mew)
                == "A gift during the Partners' Birthday (February 26 to 28) and the Pirate Days (September 18 to 20), once you have eight badges.")
        // Victini at the New Year Fireworks (across the new year) and the Harvest
        // Festival, Arceus on the Sun and Moon Days, Celebi on Rainforest Days and
        // the Days of Memory.
        let victini = MythicalEvents.libertyGarden, arceus = MythicalEvents.spearPillar, celebi = MythicalEvents.ilexForest
        for (m, d) in [(12, 31), (1, 1), (1, 2), (11, 22), (11, 28)] {
            #expect(MythicalEvents.isOn(victini, at: day(m, d)), "\(m)/\(d)")
        }
        #expect(!MythicalEvents.isOn(victini, at: day(12, 30)) && !MythicalEvents.isOn(victini, at: day(1, 3)))
        #expect(MythicalEvents.whenLine(victini)
                == "the New Year Fireworks (December 31 to January 2) and the Harvest Festival (November 22 to 28)")
        #expect(MythicalEvents.isOn(arceus, at: day(3, 21)) && !MythicalEvents.isOn(arceus, at: day(3, 24)))
        #expect(MythicalEvents.isOn(celebi, at: day(9, 6)) && MythicalEvents.isOn(celebi, at: day(11, 3)))
        #expect(!MythicalEvents.isOn(celebi, at: day(11, 5)))
        // Manaphy on Ocean Days and in Beach Week.
        let manaphy = MythicalEvents.samiya
        #expect(MythicalEvents.isOn(manaphy, at: day(6, 7)) && MythicalEvents.isOn(manaphy, at: day(1, 12)))
        #expect(!MythicalEvents.isOn(manaphy, at: day(6, 10)) && !MythicalEvents.isOn(manaphy, at: day(1, 17)))
        #expect(MythicalEvents.whenLine(manaphy) == "the Ocean Days (June 5 to 9) and the Beach Week (January 10 to 16)")
        // Keldeo in Dojo Week and Thunder Week.
        let keldeo = MythicalEvents.pledgeGrove
        #expect(MythicalEvents.isOn(keldeo, at: day(5, 15)) && MythicalEvents.isOn(keldeo, at: day(3, 27)))
        #expect(!MythicalEvents.isOn(keldeo, at: day(5, 19)) && !MythicalEvents.isOn(keldeo, at: day(3, 23)))
        // Hoopa on April Fools and at the Psychic Fair.
        let hoopa = MythicalEvents.daharaCity
        #expect(MythicalEvents.isOn(hoopa, at: day(4, 1)) && MythicalEvents.isOn(hoopa, at: day(1, 25)))
        #expect(!MythicalEvents.isOn(hoopa, at: day(4, 2)) && !MythicalEvents.isOn(hoopa, at: day(1, 29)))
        // Genesect in Fossil Week and on Programmers' Day (the 256th day).
        let genesect = MythicalEvents.p2Laboratory
        #expect(MythicalEvents.isOn(genesect, at: day(8, 20)) && MythicalEvents.isOn(genesect, at: day(9, 13)))
        #expect(!MythicalEvents.isOn(genesect, at: day(8, 24)) && !MythicalEvents.isOn(genesect, at: day(9, 14)))
    }

    @Test func darkraiComesOnTheNewMoon() {
        let darkrai = MythicalEvents.newmoonIsland
        #expect(MythicalEvents.whenLine(darkrai) == "the New Moon")
        let start = day(1, 1, year: 2027)
        let days = (0..<365).map { Calendar.current.date(byAdding: .day, value: $0, to: start)! }
        let on = days.filter { MythicalEvents.isOn(darkrai, at: $0) }
        #expect((12...13).contains(on.count))
        #expect(on.allSatisfy { EventDates.isNewMoon(on: $0, calendar: .current) })
        // Never on a full moon.
        #expect(!on.contains { EventDates.isFullMoon(on: $0, calendar: .current) })
    }

    @Test func theTicketComesOnceYouHaveEightBadges() throws {
        let state = MythicalState()
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: [], unlocked: false).isEmpty)
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: [], unlocked: true) == [island])
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: ["aurora-ticket"], unlocked: true).isEmpty)
        #expect(MythicalEvents.ticketsDue(at: day(12, 20), state: state, have: [], unlocked: true).isEmpty)
        #expect(MythicalEvents.ticketsDue(at: day(7, 7), state: state, have: [], unlocked: true) == [MythicalEvents.wishHill])
        var caught = state
        caught.caught = [island.id]
        #expect(MythicalEvents.ticketsDue(at: day(8, 12), state: caught, have: [], unlocked: true).isEmpty)
        // Never from progress alone: it's a gift.
        var progress = BagProgress()
        progress.badges = Set(GymCatalog.all.map(\.id))
        progress.caught = Set(MythicalEvents.all.map(\.speciesID))
        for event in MythicalEvents.all {
            let ticket = try #require(KeyItems.item(event.ticket))
            #expect(!progress.newItems(have: []).contains(ticket), "\(ticket.name)")
        }
        #expect(KeyItems.item("aurora-ticket")?.spriteSlug == nil)
        #expect(KeyItems.item("member-card")?.spriteSlug == "member-card")
    }

    @Test func oneVisitADay() {
        var state = MythicalState()
        let have: Set<String> = ["aurora-ticket"]
        #expect(MythicalEvents.open(at: day(12, 12), state: state, have: [], unlocked: true) == nil)
        #expect(MythicalEvents.open(at: day(12, 12), state: state, have: have, unlocked: true) == island)
        #expect(MythicalEvents.open(at: day(12, 12), state: state, have: have, unlocked: false) == nil)
        state.visited[island.id] = EventDates.dayNumber(of: day(12, 12), calendar: .current)
        #expect(MythicalEvents.open(at: day(12, 12, hour: 22), state: state, have: have, unlocked: true) == nil)
        #expect(MythicalEvents.open(at: day(12, 13), state: state, have: have, unlocked: true) == island)
        // "Later" holds it for a while.
        state.laterUntil = day(12, 13).addingTimeInterval(MythicalEvents.laterSeconds)
        #expect(MythicalEvents.open(at: day(12, 13), state: state, have: have, unlocked: true) == nil)
        #expect(MythicalEvents.open(at: day(12, 13).addingTimeInterval(MythicalEvents.laterSeconds + 1), state: state,
                                    have: have, unlocked: true) == island)
        // Caught: the island is quiet.
        state.caught = [island.id]
        #expect(MythicalEvents.open(at: day(12, 14), state: state, have: have, unlocked: true) == nil)
    }

    @Test func whenItGetsAwaySaysWhenItComesBack() {
        #expect(MythicalEvents.goneLine(island, at: day(12, 12)) == "Deoxys went back to space. Come back to Birth Island tomorrow!")
        #expect(MythicalEvents.goneLine(island, at: day(12, 15))
                == "Deoxys went back to space. It may come back on August 11, with the Meteor Shower.")
        #expect(MythicalEvents.nextDay(island, after: day(8, 14)) == Calendar.current.startOfDay(for: day(12, 12)))
        #expect(MythicalEvents.goneLine(MythicalEvents.farawayIsland, at: day(2, 28))
                == "Mew ran off into the tall grass. It may come back on September 18, with the Pirate Days.")
        #expect(MythicalEvents.goneLine(MythicalEvents.wishHill, at: day(7, 9))
                == "Jirachi went back to sleep. It may come back on July 5, with the Star Festival.")
    }

    @Test func savesFromBeforeTheEventsStillOpen() throws {
        let old = try JSONDecoder().decode(GameExtrasState.self, from: Data("{\"candy\": 3}".utf8))
        #expect(old.mythical == MythicalState())
        var state = MythicalState()
        state.caught = ["birth-island"]
        state.visited = ["birth-island": 9000]
        let round = try JSONDecoder().decode(MythicalState.self, from: JSONEncoder().encode(state))
        #expect(round == state)
    }
}

struct MythicalRitualTests {
    @Test func everyRitualGoesInOrder() {
        for event in MythicalEvents.all {
            let ritual = event.ritual
            var phase = MythicalPhase.arrive(0)
            #expect(phase.text(ritual) == ritual.intro[0])
            phase = .arrive(ritual.intro.count - 1)
            #expect(phase.advanced(ritual) == .puzzle(0))
            phase = .puzzle(0)
            #expect(phase.advanced(ritual) == phase)
            #expect(phase.text(ritual) == ritual.first)
            var spots: [Int] = []
            for n in 0..<ritual.touches {
                spots.append(phase.spot(ritual))
                #expect(phase.touches(ritual) == n)
                phase = phase.touched(ritual)
            }
            #expect(phase == .awaken, "\(event.name)")
            #expect(spots == Array(0..<ritual.touches))
            #expect(phase.text(ritual) == ritual.awaken)
            #expect(phase.advanced(ritual) == .awaken)
            #expect(MythicalPhase.puzzle(ritual.touches - 1).text(ritual) == ritual.close)
            #expect(MythicalPhase.puzzle(1).text(ritual) == ritual.moved)
            #expect(MythicalPhase.appeared.advanced(ritual) == nil)
            #expect(MythicalPhase.appeared.spot(ritual) == ritual.touches - 1)
        }
        // The triangle comes back to the middle before it shines.
        let spots = MythicalEvents.birthIsland.ritual.spots
        #expect(spots.first! == spots.last!)
    }

    @Test func theAwakeningsAreInOrder() {
        #expect(BirthIslandTimeline.meteorStart < BirthIslandTimeline.impact)
        #expect(BirthIslandTimeline.impact < BirthIslandTimeline.descentStart)
        #expect(BirthIslandTimeline.descentStart < BirthIslandTimeline.landing)
        #expect(BirthIslandTimeline.landing < BirthIslandTimeline.end)
        #expect(BirthIslandTimeline.flash(BirthIslandTimeline.impact) == 0.85)
        #expect(BirthIslandTimeline.flash(BirthIslandTimeline.impact - 0.1) == 0)
        #expect(BirthIslandTimeline.descent(BirthIslandTimeline.descentStart) == 1)
        #expect(BirthIslandTimeline.descent(BirthIslandTimeline.landing) == 0)
        #expect(NewmoonTimeline.eyes < NewmoonTimeline.riseStart && NewmoonTimeline.riseStart < NewmoonTimeline.riseEnd)
        #expect(NewmoonTimeline.gloom(-1) == 0 && NewmoonTimeline.gloom(NewmoonTimeline.end) > 0)
        #expect(NewmoonTimeline.color(NewmoonTimeline.riseStart) == 0 && NewmoonTimeline.color(NewmoonTimeline.riseEnd) == 1)
        #expect(FarawayTimeline.bubbleStart < FarawayTimeline.bubbleTop && FarawayTimeline.bubbleTop < FarawayTimeline.pop)
        #expect(FarawayTimeline.rise(FarawayTimeline.bubbleTop) == 1)
        #expect(WishHillTimeline.beamStart < WishHillTimeline.open && WishHillTimeline.open < WishHillTimeline.riseEnd)
        #expect(FlowerParadiseTimeline.glowStart < FlowerParadiseTimeline.popStart
                && FlowerParadiseTimeline.popStart < FlowerParadiseTimeline.popEnd)
        // Each scene's timeline is as long as its ritual says.
        #expect(BirthIslandTimeline.end == MythicalEvents.birthIsland.ritual.awakening)
        #expect(NewmoonTimeline.end == MythicalEvents.newmoonIsland.ritual.awakening)
        #expect(FarawayTimeline.end == MythicalEvents.farawayIsland.ritual.awakening)
        #expect(WishHillTimeline.end == MythicalEvents.wishHill.ritual.awakening)
        #expect(FlowerParadiseTimeline.end == MythicalEvents.flowerParadise.ritual.awakening)
        #expect(LibertyGardenTimeline.end == MythicalEvents.libertyGarden.ritual.awakening)
        #expect(SpearPillarTimeline.end == MythicalEvents.spearPillar.ritual.awakening)
        #expect(IlexForestTimeline.end == MythicalEvents.ilexForest.ritual.awakening)
        #expect(SamiyaTimeline.end == MythicalEvents.samiya.ritual.awakening)
        #expect(PledgeGroveTimeline.end == MythicalEvents.pledgeGrove.ritual.awakening)
        #expect(DaharaCityTimeline.end == MythicalEvents.daharaCity.ritual.awakening)
        #expect(P2LaboratoryTimeline.end == MythicalEvents.p2Laboratory.ritual.awakening)
    }

    @Test func victiniWritesItsVBeforeItComesOut() {
        typealias T = LibertyGardenTimeline
        #expect(T.lampEnd < T.launchEnd && T.launchEnd < T.pointAt && T.pointAt < T.vEnd)
        #expect(T.vEnd <= T.victiniStart && T.victiniStart < T.victiniEnd && T.victiniEnd < T.end)
        #expect(T.bursts.allSatisfy { $0.at >= T.vEnd && $0.at < T.end })
        // The fireball leaves the lamp, reaches the V's point and ends at its other tip.
        let layout = LibertyGardenLayout(size: CGSize(width: 500, height: 160))
        #expect(layout.fireball(T.lampEnd) == layout.lamp)
        #expect(layout.fireball(T.pointAt) == layout.vPoint)
        #expect(layout.fireball(T.lampEnd - 0.01) == nil && layout.fireball(T.vEnd) == nil)
        #expect(layout.vPath(T.launchEnd - 0.01).isEmpty && !layout.vPath(T.end).isEmpty)
    }

    @Test func arceusAndCelebiComeAfterTheirRituals() {
        #expect(SpearPillarTimeline.climbEnd < SpearPillarTimeline.ringEnd)
        #expect(SpearPillarTimeline.ringStart < SpearPillarTimeline.descendStart
                && SpearPillarTimeline.descendStart < SpearPillarTimeline.descendEnd)
        #expect(IlexForestTimeline.gatherEnd < IlexForestTimeline.riseStart
                && IlexForestTimeline.riseStart < IlexForestTimeline.riseEnd)
        // A step of light for every note, and the steps climb toward the Hall of Origin.
        let layout = SpearPillarLayout(size: CGSize(width: 500, height: 160))
        let steps = MythicalEvents.spearPillar.ritual.touches + SpearPillarLayout.extraSteps
        let ys = (0..<steps).map { layout.step($0, of: steps).center.y }
        #expect(zip(ys, ys.dropFirst()).allSatisfy { $0 > $1 })
        #expect(ys.last! > layout.hall.y)
    }

    @Test func manaphyHatchesOnceTheSeaCrownShines() {
        typealias T = SamiyaTimeline
        #expect(0 < T.beamEnd && T.beamEnd < T.hatch && T.hatch < T.riseEnd && T.riseEnd < T.end)
        // A lamp for every bubble, left to right over the gate, under the crown.
        let layout = SamiyaLayout(size: CGSize(width: 500, height: 160))
        let n = MythicalEvents.samiya.ritual.touches
        let lamps = (0..<n).map { layout.lamp($0, of: n) }
        #expect(zip(lamps, lamps.dropFirst()).allSatisfy { $0.x < $1.x })
        #expect(lamps.allSatisfy { $0.y > layout.crown.y && $0.y < layout.egg.y })
        // Manaphy floats up from the egg.
        #expect(layout.manaphy.y < layout.egg.y)
    }

    @Test func keldeoLeapsAfterTheBladeOfLight() {
        typealias T = PledgeGroveTimeline
        #expect(T.eyesEnd < T.slash && T.slash < T.slashEnd && T.slash <= T.leapStart)
        #expect(T.leapStart < T.landing && T.landing < T.end && T.clearEnd < T.end)
        // The rain stops once the blade cuts it, and Keldeo lands on the water.
        #expect(T.rain(-1) == 1 && T.rain(T.slash) == 1 && T.rain(T.clearEnd) == 0)
        let layout = PledgeGroveLayout(size: CGSize(width: 500, height: 160))
        #expect(layout.leap(T.leapStart) == layout.leapFrom && layout.leap(T.landing) == layout.keldeo)
        #expect(layout.keldeo.y > layout.horizon)
        for spot in MythicalEvents.pledgeGrove.ritual.spots { #expect(layout.hoof(spot).y > layout.horizon) }
    }

    @Test func hoopaComesThroughTheRingsJoined() {
        typealias T = DaharaCityTimeline
        #expect(T.gatherEnd < T.hoopaStart && T.hoopaStart < T.hoopaEnd && T.hoopaEnd < T.end)
        #expect(T.gatherEnd < T.ringEnd && T.ringEnd <= T.hoopaEnd)
        // The rings fly from where you touched them into the big ring.
        let layout = DaharaCityLayout(size: CGSize(width: 500, height: 160))
        let spot = MythicalEvents.daharaCity.ritual.spots[0]
        #expect(layout.flying(spot, t: 0) == layout.ring(spot))
        #expect(layout.flying(spot, t: T.gatherEnd) == layout.portal)
        for spot in MythicalEvents.daharaCity.ritual.spots { #expect(layout.ring(spot).y < layout.skyline) }
    }

    @Test func genesectBreaksOutAfterThePowerSurge() {
        typealias T = P2LaboratoryTimeline
        #expect(T.crackStart < T.surgeEnd && T.surgeEnd < T.shatter && T.shatter == T.riseStart)
        #expect(T.riseStart < T.riseEnd && T.riseEnd < T.end)
        // The switches are on the walls, clear of the capsule in the middle.
        let layout = P2LaboratoryLayout(size: CGSize(width: 500, height: 160))
        for spot in MythicalEvents.p2Laboratory.ritual.spots {
            let p = layout.switchPoint(spot)
            #expect(abs(p.x - layout.capsule.x) > layout.capsuleWidth && p.y < layout.floor)
        }
        // It jumps out of the capsule and lands on the floor in front of it.
        #expect(layout.jump(T.riseStart).y == layout.base.minY && layout.jump(T.riseEnd) == layout.genesect)
        #expect(layout.genesect.y > layout.floor)
    }
}

@MainActor
struct MythicalEventStoreTests {
    @Test func birthIslandFromTicketToDeoxys() async throws {
        let (store, _) = try makeStore()
        let now = day(12, 12)
        store.mythicalTick(now: now)
        #expect(store.bag.items["aurora-ticket"] == nil)
        store.extras.update { $0.badges = Set(GymCatalog.all.prefix(8).map(\.id)) }
        store.mythicalTick(now: now)
        #expect(store.bag.items["aurora-ticket"] != nil)
        #expect(store.newsLine()?.title == "A gift arrived: the Aurora Ticket! Birth Island is waiting for you.")
        #expect(store.pendingMythicalEvent(now: now) == MythicalEvents.birthIsland)
        #expect(store.ticketNote(KeyItems.item("aurora-ticket")!, now: now)?.note.contains("waiting") == true)

        await store.meetMythical(MythicalEvents.birthIsland, now: now)
        #expect(store.pendingMythicalEvent(now: now) == nil)
        #expect(store.ticketNote(KeyItems.item("aurora-ticket")!, now: now)?.note
                == "You've been to Birth Island today. Come back tomorrow!")
        let deoxys = try #require(store.currentEncounter)
        #expect(deoxys.speciesID == 386 && store.isMythicalEncounter(deoxys))
        #expect(store.captureBallStyle() == .ultra)
        #expect(store.captureAttempts() == MythicalEvents.ultraBalls)
        #expect(store.captureProbability() > CaptureService.probability(captureRate: deoxys.captureRate))
        #expect(store.encounterNote(for: deoxys) == "Met on Birth Island")

        // It gets away: it comes back another day of the showers.
        store.encounterFled()
        #expect(store.newsLine()?.title.hasPrefix("Deoxys went back to space.") == true)
        #expect(store.pendingMythicalEvent(now: day(12, 13)) == MythicalEvents.birthIsland)

        // Caught the next day: the island is quiet.
        await store.meetMythical(MythicalEvents.birthIsland, now: day(12, 13))
        await store.addCurrentEncounterToBox()
        #expect(store.mythical.caught == [MythicalEvents.birthIsland.id])
        #expect(store.pendingMythicalEvent(now: day(12, 14)) == nil)
        #expect(store.extras.state.caughtSpecies.contains(386))
        #expect(store.ticketNote(KeyItems.item("aurora-ticket")!, now: day(12, 14))?.note
                == "Deoxys came with you. Birth Island is quiet now.")
    }

    @Test func flowerParadiseWithOaksLetter() async throws {
        let (store, _) = try makeStore()
        store.extras.update { $0.badges = Set(GymCatalog.all.prefix(8).map(\.id)) }
        let now = day(4, 21, year: 2027)
        store.mythicalTick(now: now)
        #expect(store.bag.items["oaks-letter"] != nil)
        #expect(store.newsLine()?.title == "A gift arrived: Oak's Letter! Flower Paradise is waiting for you.")
        #expect(store.pendingMythicalEvent(now: now) == MythicalEvents.flowerParadise)
        let letter = try #require(KeyItems.item("oaks-letter"))
        #expect(store.ticketNote(letter, now: day(5, 2, year: 2027))?.note
                == "Flower Paradise opens again on September 22, with the Blossom Festival.")
        await store.meetMythical(MythicalEvents.flowerParadise, now: now)
        let shaymin = try #require(store.currentEncounter)
        #expect(shaymin.speciesID == 492 && store.isMythicalEncounter(shaymin))
        #expect(store.encounterNote(for: shaymin) == "Met in Flower Paradise")
    }

    @Test func libertyGardenOnNewYearsEve() async throws {
        let (store, _) = try makeStore()
        store.extras.update { $0.badges = Set(GymCatalog.all.prefix(8).map(\.id)) }
        let now = day(12, 31)
        store.mythicalTick(now: now)
        #expect(store.bag.items["liberty-pass"] != nil)
        #expect(store.newsLine()?.title == "A gift arrived: the Liberty Pass! Liberty Garden is waiting for you.")
        #expect(store.pendingMythicalEvent(now: now) == MythicalEvents.libertyGarden)
        await store.meetMythical(MythicalEvents.libertyGarden, now: now)
        let victini = try #require(store.currentEncounter)
        #expect(victini.speciesID == 494 && store.isMythicalEncounter(victini))
        #expect(store.encounterNote(for: victini) == "Met in Liberty Garden")
        // It gets away: it comes back the next day, in the new year.
        store.encounterFled()
        #expect(store.newsLine()?.title.hasPrefix("Victini flew back into the lighthouse.") == true)
        #expect(store.pendingMythicalEvent(now: day(1, 1, year: 2027)) == MythicalEvents.libertyGarden)
    }

    @Test func samiyaWithTheManaphyEgg() async throws {
        let (store, _) = try makeStore()
        store.extras.update { $0.badges = Set(GymCatalog.all.prefix(8).map(\.id)) }
        let now = day(6, 5, year: 2027)
        store.mythicalTick(now: now)
        #expect(store.bag.items["manaphy-egg"] != nil)
        #expect(store.newsLine()?.title == "A gift arrived: the Manaphy Egg! Samiya is waiting for you.")
        #expect(store.pendingMythicalEvent(now: now) == MythicalEvents.samiya)
        await store.meetMythical(MythicalEvents.samiya, now: now)
        let manaphy = try #require(store.currentEncounter)
        #expect(manaphy.speciesID == 490 && store.isMythicalEncounter(manaphy))
        #expect(store.encounterNote(for: manaphy) == "Met in Samiya")
        store.encounterFled()
        #expect(store.newsLine()?.title.hasPrefix("Manaphy swam off into the deep sea.") == true)
    }
}
