//
//  NotchCardTests.swift
//  PokeNotchTests
//
//  The open notch's drawing and its mouse area use the same card: a battle with a
//  meeting on the calendar has to be as big to the mouse as it looks.
//

import CoreGraphics
import Testing
@testable import PokeNotch

@MainActor
struct NotchCardTests {
    private func showing(fighting: Bool = false, challenge: Bool = false, evolution: Bool = false, hatch: Bool = false,
                         encounter: Bool = false, eventDetail: Bool = false, music: Bool = false) -> NotchCard {
        NotchCard.showing(fighting: fighting, challenge: challenge, evolution: evolution, hatch: hatch,
                          encounter: encounter, eventDetail: eventDetail, music: music)
    }

    @Test func theGameComesBeforeAMeeting() {
        #expect(showing(challenge: true, eventDetail: true) == .challenge)
        #expect(showing(fighting: true, challenge: true, eventDetail: true, music: true) == .challenge)
        #expect(showing(encounter: true, eventDetail: true) == .encounter)
        #expect(showing(evolution: true, eventDetail: true) == .evolution)
        #expect(showing(hatch: true, eventDetail: true) == .hatch)
    }

    @Test func aFightStartedKeepsTheNotch() {
        #expect(showing(fighting: true, challenge: true, evolution: true, hatch: true, encounter: true) == .challenge)
        // Only waiting: evolutions and eggs go first.
        #expect(showing(challenge: true, evolution: true) == .evolution)
        #expect(showing(challenge: true, hatch: true) == .hatch)
    }

    @Test func withoutTheGame() {
        #expect(showing(eventDetail: true, music: true) == .eventDetail)
        #expect(showing(music: true) == .music)
        #expect(showing() == .home)
    }

    /// The bug: with music on, the open notch was always the Radio, so you could
    /// never get back to the main menu while a song played.
    @Test func musicNeverPinsTheNotch() {
        let radio = NowPlayingService()
        radio.applyInfo(["title": "SPIN", "artist": "Kroi", "duration": 200.0, "elapsed": 10.0, "rate": 1.0])
        #expect(showing(music: radio.showsRadio) == .music, "music on: the notch opens on the Radio")

        radio.closeRadio()
        #expect(radio.track != nil, "the music keeps playing")
        #expect(showing(music: radio.showsRadio) == .home, "Back goes to the main menu")
        radio.applyInfo(["title": "Next", "artist": "Kroi", "duration": 180.0, "elapsed": 0.0, "rate": 1.0])
        #expect(showing(music: radio.showsRadio) == .home, "and it stays there through the next song")

        radio.openRadio()
        #expect(showing(music: radio.showsRadio) == .music, "Radio in the menu opens it again")

        // Leaving it, then the music stops: the next song opens the Radio again.
        radio.closeRadio()
        radio.loadPreviewTrack(nil)
        #expect(!radio.showsRadio && !radio.radioClosed)
        radio.applyInfo(["title": "SPIN", "artist": "Kroi", "duration": 200.0, "elapsed": 0.0, "rate": 1.0])
        #expect(radio.showsRadio)
    }

    @Test func onlyGameMomentsKeepMeetingsAway() {
        #expect(NotchCard.allCases.filter(\.isGameMoment)
                == [.challenge, .evolution, .hatch, .legendChoice, .mythical, .sos, .worlds, .encounter])
    }

    @Test func theBattleIsBiggerThanTheMeeting() {
        // The bug: the mouse area of a battle was the meeting's.
        let battle = NotchCard.challenge.size(expandedWidth: 400, expandedHeight: 140)
        let meeting = NotchCard.eventDetail.size(expandedWidth: 400, expandedHeight: 140)
        #expect(battle.width > meeting.width && battle.height > meeting.height)
        // The home is as tall as it's drawn, whatever the settings say.
        #expect(NotchCard.home.size(expandedWidth: 400, expandedHeight: 500).height == 500)
    }

    @Test func theWindowHoldsEveryCard() {
        for (w, h) in [(400, 140), (700, 420)] as [(CGFloat, CGFloat)] {
            let room = NotchCard.largest(expandedWidth: w, expandedHeight: h)
            for card in NotchCard.allCases {
                let s = card.size(expandedWidth: w, expandedHeight: h)
                #expect(s.width <= room.width && s.height <= room.height)
            }
        }
    }
}
