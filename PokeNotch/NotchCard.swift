//
//  NotchCard.swift
//  PokeNotch
//
//  What the open notch shows, and how big it is. The drawing (FloatingNotchView) and
//  the mouse area (WindowManager) both ask here. They used to keep a list each: with
//  a meeting and a battle at once, the notch drew the battle while the mouse area was
//  the (smaller) meeting card, so reaching for Fight closed the notch.
//

import CoreGraphics

enum NotchCard: String, CaseIterable {
    case challenge = "expanded-challenge"
    case evolution = "expanded-evolution"
    case hatch = "expanded-hatch"
    /// A new Champion choosing the region's legend (LegendChoiceView).
    case legendChoice = "expanded-legend-choice"
    /// A Mythical's place during its event (MythicalEventView).
    case mythical = "expanded-mythical"
    /// Someone asking you to save their town (DefenseSOSView).
    case sos = "expanded-sos"
    /// A big moment of the World Championship (WorldsMomentView).
    case worlds = "expanded-worlds"
    case encounter = "expanded-encounter"
    case eventDetail = "expanded-event-detail"
    case music = "expanded-music"
    case home = "expanded-bare"

    /// The first one that applies wins. A trainer battle keeps the notch until it
    /// ends, and everything in the game comes before meetings and music.
    /// `music` is the PokéGear Radio being open (`NowPlayingService.showsRadio`), not
    /// just music playing: once you go Back to the menu, music never pins the notch.
    static func showing(fighting: Bool, challenge: Bool, evolution: Bool, hatch: Bool, legendChoice: Bool = false,
                        mythical: Bool = false, sos: Bool = false, worlds: Bool = false, encounter: Bool, eventDetail: Bool,
                        music: Bool) -> NotchCard {
        if fighting { return .challenge }
        if evolution { return .evolution }
        if hatch { return .hatch }
        if legendChoice { return .legendChoice }
        if mythical { return .mythical }
        if sos { return .sos }
        if worlds { return .worlds }
        if challenge { return .challenge }
        if encounter { return .encounter }
        if eventDetail { return .eventDetail }
        return music ? .music : .home
    }

    /// A game moment waiting for you (not a meeting, music or the home).
    var isGameMoment: Bool {
        switch self {
        case .challenge, .evolution, .hatch, .legendChoice, .mythical, .sos, .worlds, .encounter: true
        case .eventDetail, .music, .home: false
        }
    }

    /// The card's size without the ears (the inverted top corners).
    func size(expandedWidth: CGFloat, expandedHeight: CGFloat) -> CGSize {
        let width = max(expandedWidth, CalendarNotchMetrics.expandedSize.width)
        switch self {
        case .challenge, .home, .legendChoice, .mythical, .sos, .worlds:
            return CGSize(width: width, height: max(expandedHeight, CalendarNotchMetrics.expandedSize.height,
                                                    FloatingNotchView.pokemonExpandedHeight))
        case .evolution, .hatch, .encounter:
            // A compact card right under the hardware notch, where the companion sits.
            return CGSize(width: width, height: FloatingNotchView.pokemonEventHeight)
        case .eventDetail:
            return CGSize(width: EventDetailMetrics.eventOnlySize.width + FloatingNotchView.featureCompanionWidth,
                          height: EventDetailMetrics.eventOnlySize.height)
        case .music:
            return CGSize(width: NowPlayingMetrics.expandedSize.width + FloatingNotchView.musicCompanionWidth
                            + FloatingNotchView.musicVolumeWidth,
                          height: NowPlayingMetrics.expandedSize.height + FloatingNotchView.musicDanceFloorHeight)
        }
    }

    /// Room for the biggest card.
    static func largest(expandedWidth: CGFloat, expandedHeight: CGFloat) -> CGSize {
        allCases.reduce(CGSize.zero) { biggest, card in
            let s = card.size(expandedWidth: expandedWidth, expandedHeight: expandedHeight)
            return CGSize(width: max(biggest.width, s.width), height: max(biggest.height, s.height))
        }
    }
}

extension GameStore {
    /// What the notch shows when open, given the meeting and the Radio (open or not).
    func notchCard(eventDetail: Bool, music: Bool) -> NotchCard {
        NotchCard.showing(fighting: challenge?.phase == .fighting,
                          challenge: challenge != nil,
                          // Like in the games, it waits for the battle to end.
                          evolution: pendingEvolution != nil && battle == nil,
                          hatch: pendingHatch != nil,
                          // After the League's last pages, like an evolution.
                          legendChoice: pendingLegendChoice != nil && battle == nil,
                          // While its event is on, until the day's visit.
                          mythical: pendingMythicalEvent() != nil && battle == nil,
                          // A town calling for help, and then celebrating.
                          sos: pendingSOS() != nil && battle == nil,
                          // The World Championship's opening, your battle, the final, the new Champion.
                          worlds: pendingWorldsMoment() != nil && battle == nil,
                          encounter: currentEncounter != nil,
                          eventDetail: eventDetail,
                          music: music)
    }

    /// Something in the game is waiting, so meetings don't open over it.
    var hasNotchMoment: Bool { notchCard(eventDetail: false, music: false).isGameMoment }
}

extension EventCountdownController {
    /// The meeting's card was asked for, and its meeting still exists.
    var showsDetail: Bool { isDetailPresented && trackedEvent != nil }
}
