//
//  GameStore+Mythical.swift
//  PokeNotch
//
//  The Mythical events in play (rules: MythicalEvents.swift). While one is on, its
//  ticket arrives in the Bag; opening the notch takes you to the island
//  (BirthIslandView), and its ritual ends in a wild battle thrown with Ultra Balls.
//  If it gets away it comes back the next day of the event.
//

import Combine
import Foundation
import os
import SwiftData

extension GameStore {
    /// Pending encounters met on a Mythical's island.
    static let mythicalTag = -4

    var mythical: MythicalState { extras.state.mythical }

    /// Eight badges, like the wild legendaries (WildProgress.legendariesUnlocked),
    /// read from the side-state only: the notch asks every time it draws.
    private var mythicalsUnlocked: Bool {
        WildProgress(teamLevel: 1, badges: extras.state.badges.count,
                     isChampion: !extras.state.champions.isEmpty).legendariesUnlocked
    }

    /// The island waiting for you right now (the notch shows it).
    func pendingMythicalEvent(now: Date = Date()) -> MythicalEvent? {
        MythicalEvents.open(at: now, state: mythical, have: bag.have, unlocked: mythicalsUnlocked)
    }

    /// Every minute (and at launch): the tickets of the events on arrive.
    func mythicalTick(now: Date = Date()) {
        let due = MythicalEvents.ticketsDue(at: now, state: mythical, have: bag.have, unlocked: mythicalsUnlocked)
        guard let event = due.first, let ticket = KeyItems.item(event.ticket) else { return }
        extras.update {
            for event in due {
                $0.bag.items[event.ticket] = now
                $0.bag.unseen.insert(event.ticket)
            }
        }
        announce("A gift arrived: the \(ticket.name)! \(event.place) is waiting for you.", icon: "ticket.fill",
                 for: 3600, now: now)
        objectWillChange.send()
        Log.pokemon.info("mythical event: \(event.id, privacy: .public) ticket given")
    }

    /// "Later": the island waits a while.
    func putOffMythicalEvent(now: Date = Date()) {
        extras.update { $0.mythical.laterUntil = now.addingTimeInterval(MythicalEvents.laterSeconds) }
        objectWillChange.send()
    }

    /// The ritual is done: the Mythical stands before you, for the Ultra Balls. That
    /// was the day's visit.
    func meetMythical(_ event: MythicalEvent, now: Date = Date()) async {
        let settings = xp.gameSettings()
        let odds = settings.shinyEnabled ? settings.shinyOdds : 0
        let shiny = odds > 0 && Int.random(in: 1...odds) == 1
        let resolved = try? await repository.resolve(idOrName: String(event.speciesID), shiny: shiny)
        let encounter = PendingEncounter(
            pokemonID: resolved?.pokemonID ?? event.speciesID,
            speciesID: resolved?.speciesID ?? event.speciesID,
            name: resolved?.name ?? event.name,
            isShiny: resolved?.isShiny ?? false,
            spriteLocalPath: resolved?.spriteLocalPath,
            evolutionChainID: resolved?.evolutionChainID,
            types: resolved?.types ?? [],
            milestoneXP: Self.mythicalTag,
            captureRate: resolved?.captureRate ?? CaptureService.defaultCaptureRate
        )
        context.insert(encounter)
        setEncounterLevel(encounter, WildLevels.level(in: WildLevels.band(.legendary, progress: wildProgress()),
                                                      roll: Double.random(in: 0..<1)))
        // That was the day's visit: the island closes as the battle opens.
        extras.update {
            $0.encounterNotes[encounter.uuid.uuidString] = "Met on \(event.place)"
            $0.mythical.visited[event.id] = EventDates.dayNumber(of: now, calendar: .current)
        }
        markSeen(event.speciesID)
        save()
        currentEncounter = encounter
        objectWillChange.send()
        Log.pokemon.info("mythical event: \(event.id, privacy: .public) met")
    }

    func isMythicalEncounter(_ encounter: PendingEncounter?) -> Bool {
        encounter?.milestoneXP == Self.mythicalTag
    }

    /// The event a Mythical encounter came from.
    private func mythicalEvent(of encounter: PendingEncounter) -> MythicalEvent? {
        MythicalEvents.all.first { $0.speciesID == encounter.speciesID }
    }

    /// Caught: its island is quiet from now on.
    func mythicalCaught(_ encounter: PendingEncounter) {
        guard isMythicalEncounter(encounter), let event = mythicalEvent(of: encounter) else { return }
        extras.update { $0.mythical.caught.insert(event.id) }
        Log.pokemon.info("mythical event: \(event.id, privacy: .public) caught")
    }

    /// It got away (or you ran): it comes back the next day of the event.
    func mythicalGone(_ encounter: PendingEncounter, now: Date = Date()) {
        guard isMythicalEncounter(encounter), let event = mythicalEvent(of: encounter) else { return }
        announce(MythicalEvents.goneLine(event, at: now), icon: "sparkles", now: now)
    }

    /// What the ticket's page says about its island.
    func ticketNote(_ item: KeyItem, now: Date = Date()) -> (label: String, note: String)? {
        guard case let .event(id) = item.source, let event = MythicalEvents.event(id) else { return nil }
        if mythical.caught.contains(event.id) {
            return (event.place, "\(event.name) came with you. The island is quiet now.")
        }
        guard MythicalEvents.isOn(event, at: now) else {
            return (event.place, "The ship only sails during \(event.seasonName): \(MythicalEvents.datesLine(event)).")
        }
        if mythical.visited[event.id] == EventDates.dayNumber(of: now, calendar: .current) {
            return (event.place, "You've been to \(event.place) today. Come back tomorrow while \(event.seasonName) last.")
        }
        return (event.place, "\(event.place) is waiting for you today. Open the notch to sail there.")
    }
}
