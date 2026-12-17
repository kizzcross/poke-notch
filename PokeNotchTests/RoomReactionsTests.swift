//
//  RoomReactionsTests.swift
//  PokeNotchTests
//
//  Clicking someone in your League room: who answers how, and every line fits the
//  text box under the room.
//

import AppKit
import SwiftUI
import Testing
@testable import PokeNotch

@MainActor
struct RoomReactionsTests {
    static let types = ["normal", "fire", "water", "electric", "grass", "ice", "fighting", "poison", "ground",
                        "flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy"]

    private func context(_ types: [String] = ["water"], affection: Int = 150, streak: Int = 1,
                         resting: Bool = false, night: Bool = false, shiny: Bool = false,
                         name: String = "Kingdra") -> RoomPokeContext {
        RoomPokeContext(name: name, types: types, affection: affection, resting: resting, night: night, shiny: shiny,
                        streak: streak)
    }

    @Test func aSleepingPartnerDozesOn() {
        let r = RoomReactions.react(context(streak: 6, resting: true), rolls: (0.5, 0.1, 0.5))
        #expect(r.emote == .sleep)
        #expect(r.motion == .doze)
        #expect(r.puff == nil)
    }

    @Test func clickingAgainAndAgainSpinsThenAnnoys() {
        let spin = RoomReactions.react(context(affection: 255, streak: 3), rolls: (0.5, 0.1, 0.5))
        #expect(spin.emote == .music && spin.motion == .spin)
        let confused = RoomReactions.react(context(affection: 20, streak: 4), rolls: (0.5, 0.1, 0.5))
        #expect(confused.emote == .sweat && confused.motion == .shake)
        let annoyed = RoomReactions.react(context(affection: 255, streak: 5), rolls: (0.5, 0.1, 0.5))
        #expect(annoyed.emote == .angry && annoyed.motion == .shake)
    }

    @Test(arguments: types)
    func everyTypeShowsOff(_ type: String) {
        let r = RoomReactions.react(context([type], name: "Mew"), rolls: (0.5, 0.1, 0.5))
        #expect(r.puff == RoomPuff.of(type: type))
        #expect(r.line == RoomReactions.typeLine(type, name: "Mew"))
        #expect(r.motion == RoomReactions.motion(showingOff: type))
    }

    @Test func typesAllHaveTheirOwnShowAndLine() {
        #expect(Set(Self.types.map { RoomReactions.typeLine($0, name: "Mew") }).count == Self.types.count)
        // Only normal uses the fallback.
        #expect(Self.types.filter { RoomPuff.of(type: $0) == RoomPuff.of(type: "?") } == ["normal"])
    }

    @Test func dualTypesShowEitherType() {
        let first = RoomReactions.react(context(["water", "dragon"]), rolls: (0.5, 0.1, 0.1))
        let second = RoomReactions.react(context(["water", "dragon"]), rolls: (0.5, 0.1, 0.9))
        #expect(first.puff == .of(type: "water"))
        #expect(second.puff == .of(type: "dragon"))
    }

    @Test func friendshipWarmsTheAnswer() {
        let close = RoomReactions.react(context(affection: 255), rolls: (0.3, 0.9, 0))
        #expect(RoomReactions.bondLines(255, name: "Kingdra").contains(close.line))
        #expect([.heart, .joy].contains(close.emote))
        #expect(close.motion == .bounce)
        // A Pokémon that doesn't trust you yet never shows off.
        let wary = RoomReactions.react(context(affection: 10), rolls: (0.3, 0.1, 0))
        #expect(wary.puff == nil)
        #expect(RoomReactions.bondLines(10, name: "Kingdra").contains(wary.line))
        #expect(wary.motion == .hop)
    }

    @Test func atNightMostGetSleepyButNightOwlsPerkUp() {
        let sleepy = RoomReactions.react(context(["water"], night: true), rolls: (0.5, 0.1, 0.5))
        #expect(sleepy.emote == .ellipsis && sleepy.motion == .doze)
        let owl = RoomReactions.react(context(["ghost"], night: true), rolls: (0.5, 0.1, 0.5))
        #expect(owl.emote == .music && owl.motion == .bounce && owl.puff == .of(type: "ghost"))
        // Not every time.
        let awake = RoomReactions.react(context(["water"], night: true), rolls: (0.5, 0.5, 0.5))
        #expect(awake.motion != .doze)
    }

    @Test func aShinySparkles() {
        let r = RoomReactions.react(context(shiny: true), rolls: (0.5, 0.05, 0.5))
        #expect(r.puff == .shiny)
    }

    @Test func aRollCallTurnsEveryoneButASleepingPartner() {
        let up = RoomReactions.rollCall(context(affection: 255), emoteRoll: 0.2)
        #expect(up.motion == .hop && up.emote == .heart)
        #expect(RoomReactions.rollCall(context(resting: true), emoteRoll: 0.2).motion == .doze)
        #expect(RoomReactions.rollCallLine(names: ["Kingdra"]) == "Kingdra turned to look at you.")
        #expect(RoomReactions.rollCallLine(names: ["Kingdra", "Mew"]) == "Everyone turned to look at you.")
    }

    @Test(arguments: RoomMotion.allCases)
    func motionsStartAndEndAtRest(_ motion: RoomMotion) {
        #expect(motion.pose(0) == .rest)
        #expect(motion.pose(motion.duration) == .rest)
        #expect(motion.pose(-1) == .rest)
        // And visibly does something in between.
        #expect((1..<20).contains { motion.pose(motion.duration * Double($0) / 20) != .rest }, "\(motion)")
    }

    /// Every line, with a long name, on one line of the room's text box (512 pt
    /// wide on the narrowest notch, 12 pt of padding each side), at full size.
    @Test func everyLineFitsTheTextBox() {
        let name = "Crabominable"
        var lines: Set<String> = []
        for affection in [0, 60, 120, 210, 255] {
            lines.formUnion(RoomReactions.bondLines(affection, name: name))
        }
        for type in Self.types { lines.insert(RoomReactions.typeLine(type, name: name)) }
        for roll in [0.0, 0.99] {
            for c in [context(resting: true, name: name), context(streak: 5, name: name), context(affection: 255, streak: 3, name: name),
                      context(affection: 10, streak: 3, name: name), context(["water"], night: true, name: name),
                      context(["dark"], night: true, name: name), context(shiny: true, name: name)] {
                lines.insert(RoomReactions.react(c, rolls: (0.5, 0.05, roll)).line)
            }
        }
        lines.insert(RoomReactions.rollCallLine(names: [name]))
        lines.insert(RoomReactions.rollCallLine(names: [name, name]))
        let space = LeagueHomeLayout.content - 24
        for line in lines {
            let w = NSHostingView(rootView: Text(line).font(.poke(12.5))).fittingSize.width
            #expect(w <= space, "\(w) pt: \(line)")
        }
        #expect(lines.count > 40)
    }
}
