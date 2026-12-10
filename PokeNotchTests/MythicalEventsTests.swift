//
//  MythicalEventsTests.swift
//  PokeNotchTests
//
//  Mythical Pokémon only in their events: Birth Island's days, the Aurora Ticket,
//  one visit a day, the triangle's ritual, and Deoxys for the Ultra Balls.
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

    @Test func birthIslandComesWithTheMeteorShowers() {
        #expect(MythicalEvents.datesLine(island) == "August 11 to 14 and December 12 to 15")
        for (m, d) in [(8, 11), (8, 14), (12, 12), (12, 15)] {
            #expect(MythicalEvents.isOn(island, at: day(m, d)), "\(m)/\(d)")
        }
        for (m, d) in [(8, 10), (8, 15), (12, 11), (12, 16), (2, 27)] {
            #expect(!MythicalEvents.isOn(island, at: day(m, d)), "\(m)/\(d)")
        }
        // It's the calendar's own meteor showers.
        let keys = Set(SeasonalEvents.festivals.map(\.key))
        #expect(Set(island.seasons).isSubset(of: keys))
        #expect(island.speciesID == 386 && PokemonPool.mythicalIDs.contains(island.speciesID))
    }

    @Test func theTicketComesOnceYouHaveEightBadges() throws {
        let state = MythicalState()
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: [], unlocked: false).isEmpty)
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: [], unlocked: true) == [island])
        #expect(MythicalEvents.ticketsDue(at: day(12, 12), state: state, have: ["aurora-ticket"], unlocked: true).isEmpty)
        #expect(MythicalEvents.ticketsDue(at: day(12, 20), state: state, have: [], unlocked: true).isEmpty)
        var caught = state
        caught.caught = [island.id]
        #expect(MythicalEvents.ticketsDue(at: day(8, 12), state: caught, have: [], unlocked: true).isEmpty)
        // Never from progress alone: it's a gift.
        let ticket = try #require(KeyItems.item("aurora-ticket"))
        #expect(ticket.source == .event(island.id))
        var progress = BagProgress()
        progress.badges = Set(GymCatalog.all.map(\.id))
        progress.caught = [386]
        #expect(!progress.newItems(have: []).contains(ticket))
        #expect(ticket.spriteSlug == nil)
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
                == "Deoxys went back to space. It may come back on August 11, with the meteor showers.")
        #expect(MythicalEvents.nextDay(island, after: day(8, 14)) == Calendar.current.startOfDay(for: day(12, 12)))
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

struct BirthIslandRitualTests {
    @Test func touchTheTriangleUntilItShines() {
        var phase = BirthIslandPhase.arrive(0)
        #expect(phase.advanced() == .arrive(1))
        phase = .arrive(BirthIsland.intro.count - 1)
        #expect(phase.advanced() == .puzzle(0))
        phase = .puzzle(0)
        #expect(phase.advanced() == phase)
        #expect(phase.text == "Touch the triangle.")
        var spots: [Int] = []
        for _ in 0..<BirthIsland.touches {
            spots.append(phase.spot)
            phase = phase.touched()
        }
        #expect(phase == .awaken)
        #expect(spots == Array(0..<BirthIsland.touches))
        #expect(phase.advanced() == .awaken)
        #expect(BirthIslandPhase.appeared.advanced() == nil)
        #expect(BirthIslandPhase.appeared.text.contains("Deoxys"))
        // It comes back to the middle before it shines, and every spot is on the island.
        #expect(BirthIsland.spots.first! == BirthIsland.spots.last!)
        for spot in BirthIsland.spots { #expect((0...1).contains(spot.x) && (0...1).contains(spot.y)) }
    }

    @Test func theAwakeningIsInOrder() {
        #expect(BirthIslandTimeline.meteorStart < BirthIslandTimeline.impact)
        #expect(BirthIslandTimeline.impact < BirthIslandTimeline.descentStart)
        #expect(BirthIslandTimeline.descentStart < BirthIslandTimeline.landing)
        #expect(BirthIslandTimeline.landing < BirthIslandTimeline.end)
        #expect(BirthIslandTimeline.flash(BirthIslandTimeline.impact) == 0.85)
        #expect(BirthIslandTimeline.flash(BirthIslandTimeline.impact - 0.1) == 0)
        #expect(BirthIslandTimeline.descent(BirthIslandTimeline.descentStart) == 1)
        #expect(BirthIslandTimeline.descent(BirthIslandTimeline.landing) == 0)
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
        #expect(store.pendingMythicalEvent(now: now) == MythicalEvents.birthIsland)
        #expect(store.ticketNote(KeyItems.item("aurora-ticket")!, now: now)?.note.contains("waiting") == true)

        await store.meetMythical(MythicalEvents.birthIsland, now: now)
        #expect(store.pendingMythicalEvent(now: now) == nil)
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
    }
}
