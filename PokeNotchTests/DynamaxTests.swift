//
//  DynamaxTests.swift
//  PokeNotchTests
//
//  The World Coronation rule (one special mechanic per battle, your partner uses
//  it, everything against Leon), Dynamax and its Max Moves, Gigantamax, Z-Moves,
//  and the weather and terrain Max Moves leave behind.
//

import Foundation
import Testing
@testable import PokeNotch

struct DynamaxTests {
    private let tank = BattleStats(maxHP: 999, attack: 100, defense: 100, spAttack: 100, spDefense: 100, speed: 100)

    private func mon(_ id: String, _ types: [String], moves: [String], speed: Int = 100, hp: Int = 999,
                     mega: MegaTransform? = nil, pokemonID: Int? = nil) -> Combatant {
        var s = tank
        s.speed = speed
        s.maxHP = hp
        return Combatant(id: id, name: id, types: types, level: 50, stats: s, spritePath: "/tmp/\(id).png",
                         moves: moves.map { MoveCatalog.move($0)! }, mega: mega, pokemonID: pokemonID)
    }

    private func used(_ events: [BattleEvent], by side: BattleSide) -> [BattleMove] {
        events.compactMap { if case let .useMove(s, _, move) = $0, s == side { move } else { nil } }
    }

    private func dynamaxed(_ events: [BattleEvent]) -> [(side: BattleSide, index: Int, gigantamax: Bool)] {
        events.compactMap { if case let .dynamax(s, i, g) = $0 { (s, i, g) } else { nil } }
    }

    private func run(_ engine: inout BattleEngine, steps: Int) -> [BattleEvent] {
        var all: [BattleEvent] = []
        for _ in 0..<steps where !engine.isOver { all += engine.step() }
        return all
    }

    private let gmaxCharizard = GigantamaxForm(move: "gmax-wildfire", type: "fire", power: nil, pokemonID: 10196,
                                               spritePath: "/tmp/gmax-charizard.png")

    // MARK: Numbers

    @Test func maxMovePowerFollowsSwordAndShield() {
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("flamethrower")!, gigantamax: nil)
                == BattleMove(id: "max-flare", type: "fire", power: 130, physical: false))
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("close-combat")!, gigantamax: nil)?.power == 95)
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("tackle")!, gigantamax: nil)?.id == "max-strike")
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("tackle")!, gigantamax: nil)?.power == 90)
        // Double Kick counts both hits (60): Max Knuckle 80.
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("double-kick")!, gigantamax: nil)?.power == 80)
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("swords-dance")!, gigantamax: nil) == nil)
        // A Gigantamax Pokémon's own type becomes its G-Max Move.
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("flamethrower")!, gigantamax: gmaxCharizard)?.id == "gmax-wildfire")
        #expect(DynamaxRules.maxMove(for: MoveCatalog.move("air-slash")!, gigantamax: gmaxCharizard)?.id == "max-airstream")
        #expect(BattleMove(id: "gmax-wildfire", type: "fire", power: 130, physical: false).displayName == "G-Max Wildfire")
        #expect(MoveRules.data(for: "max-flare").accuracy == nil)
        #expect(MoveRules.data(for: "max-flare").maxEffect == .weather(.sun))
    }

    @Test func zMovePowerFollowsSunAndMoon() {
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("flamethrower")!)
                == BattleMove(id: "inferno-overdrive", type: "fire", power: 175, physical: false))
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("tackle")!)?.power == 100)
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("close-combat")!)?.power == 190)
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("hyper-beam")!)?.power == 200)
        #expect(ZMoveRules.zMove(for: MoveCatalog.move("close-combat")!)?.displayName == "All-Out Pummeling")
        #expect(MoveRules.data(for: "inferno-overdrive").accuracy == nil)
    }

    @Test func everyGigantamaxFormIsKnown() {
        #expect(DynamaxRules.gigantamax.count == 34)
        #expect(Set(DynamaxRules.gigantamax.values.map(\.formID)).count == 34)
        #expect(DynamaxRules.gigantamax[6]?.formID == 10196)
        #expect(DynamaxRules.spriteURL(formID: 10196, shiny: true).hasSuffix("/shiny/10196.png"))
    }

    // MARK: The rule

    @Test func yourPartnerDynamaxesTheFirstTimeItsOut() {
        var engine = BattleEngine(player: [mon("lead", ["normal"], moves: ["tackle"], speed: 10, hp: 1),
                                           mon("partner", ["fire"], moves: ["flamethrower"])],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"], speed: 200)],
                                  seed: 1, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "partner")
        let events = run(&engine, steps: 6)
        #expect(dynamaxed(events).map(\.index) == [1])
        #expect(engine.active(.player).id == "partner")
        #expect(engine.active(.player).stats.maxHP == 1998)
    }

    @Test func oneMechanicPerBattle() {
        let mega = MegaTransform(name: "Mega Charizard X", types: ["fire", "dragon"], stats: tank, spritePath: nil)
        var engine = BattleEngine(player: [mon("partner", ["fire"], moves: ["flamethrower"], speed: 200, mega: mega)],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"])],
                                  seed: 2, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "partner")
        let events = engine.step()
        // It holds a Mega Stone, but Dynamax is the pick.
        #expect(!events.contains { if case .megaEvolve = $0 { true } else { false } })
        #expect(dynamaxed(events).count == 1)
    }

    @Test func againstLeonEverythingGoes() {
        let mega = MegaTransform(name: "Mega Charizard X", types: ["fire", "dragon"], stats: tank, spritePath: nil)
        var engine = BattleEngine(player: [mon("partner", ["fire"], moves: ["flamethrower"], speed: 200, mega: mega)],
                                  opponent: [mon("charizard", ["fire", "flying"], moves: ["air-slash"]).withGigantamax(gmaxCharizard)],
                                  seed: 3, mechanics: [.player: Set(BattleMechanic.allCases), .opponent: Set(BattleMechanic.allCases)],
                                  partnerID: "partner")
        let opening = engine.step()
        #expect(opening.contains { if case .megaEvolve(.player, _, _, _) = $0 { true } else { false } })
        // Leon's ace (its last Pokémon) Gigantamaxes.
        #expect(dynamaxed(opening).map(\.side) == [.opponent])
        #expect(dynamaxed(opening).first?.gigantamax == true)
        #expect(engine.active(.opponent).spritePath == "/tmp/gmax-charizard.png")
        // The Z-Power comes right before its move (whoever moves first).
        let turn = engine.step() + engine.step()
        #expect(turn.contains(.zPower(side: .player, index: 0)))
    }

    @Test func aTrainerDynamaxesItsAce() {
        var engine = BattleEngine(player: [mon("you", ["normal"], moves: ["tackle"], speed: 200)],
                                  opponent: [mon("lead", ["normal"], moves: ["tackle"], hp: 1),
                                             mon("ace", ["water"], moves: ["surf"])],
                                  seed: 4, mechanics: [.player: [.mega], .opponent: [.dynamax]], partnerID: "you")
        let events = run(&engine, steps: 6)
        #expect(dynamaxed(events).map(\.side) == [.opponent])
        #expect(dynamaxed(events).map(\.index) == [1])
    }

    @Test func noMechanicWithoutThePartner() {
        var engine = BattleEngine(player: [mon("you", ["normal"], moves: ["tackle"])],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"])],
                                  seed: 5, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "someone-at-home")
        #expect(dynamaxed(run(&engine, steps: 8)).isEmpty)
    }

    @Test func zacianCantDynamax() {
        #expect(!mon("zacian", ["fairy"], moves: ["tackle"], pokemonID: 888).canDynamax)
        #expect(mon("lucario", ["fighting"], moves: ["tackle"], pokemonID: 448).canDynamax)
    }

    @Test func galarsTrainersDynamaxEveryoneElseMegaEvolves() {
        #expect(DynamaxRules.opponentMechanics(region: .galar) == [.dynamax])
        #expect(DynamaxRules.opponentMechanics(region: .kalos) == [.mega])
        #expect(DynamaxRules.opponentMechanics(region: nil) == [.mega])
    }

    // MARK: Dynamax

    @Test func dynamaxDoublesHPAndShrinksBackRoundingUp() {
        var c = mon("c", ["normal"], moves: ["tackle"])
        c.dynamax()
        #expect(c.isDynamaxed)
        #expect(c.stats.maxHP == 1998)
        #expect(c.hp == 1998)
        #expect(c.normalMaxHP == 999)
        c.hp = 1001
        c.endDynamax()
        #expect(c.stats.maxHP == 999)
        #expect(c.hp == 501)
    }

    @Test func threeTurnsOfMaxMovesThatNeverMiss() {
        var engine = BattleEngine(player: [mon("partner", ["fighting"], moves: ["focus-blast"], speed: 200)],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"])],
                                  seed: 6, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "partner")
        var events: [BattleEvent] = []
        while !events.contains(where: { if case .dynamaxEnded = $0 { true } else { false } }), events.count < 200 {
            events += engine.step()
        }
        let moves = used(events, by: .player)
        #expect(moves.count == 3)
        #expect(moves.allSatisfy { $0.id == "max-knuckle" })
        #expect(!events.contains(.miss(side: .player, index: 0)))
        #expect(engine.active(.player).stats.maxHP == 999)
        // Then it's back to Focus Blast.
        #expect(used(run(&engine, steps: 2), by: .player).first?.id == "focus-blast")
    }

    @Test func aDynamaxedPokemonDoesntFlinch() {
        var engine = BattleEngine(player: [mon("you", ["normal"], moves: ["fake-out"], speed: 50)],
                                  opponent: [mon("ace", ["normal"], moves: ["tackle"])],
                                  seed: 7, mechanics: [.player: [], .opponent: [.dynamax]])
        let events = run(&engine, steps: 3)
        #expect(used(events, by: .player).first?.id == "fake-out")
        #expect(!events.contains(.cantMove(side: .opponent, index: 0, reason: .flinch)))
        #expect(used(events, by: .opponent).first?.id == "max-strike")
    }

    @Test func gigantamaxWildfireBurnsForFourTurns() {
        var engine = BattleEngine(player: [mon("partner", ["fire", "flying"], moves: ["flamethrower"], speed: 200)
                                               .withGigantamax(gmaxCharizard)],
                                  opponent: [mon("foe", ["grass"], moves: ["tackle"], hp: 3000)],
                                  seed: 8, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "partner")
        let events = run(&engine, steps: 14)
        #expect(dynamaxed(events).first?.gigantamax == true)
        #expect(used(events, by: .player).first?.id == "gmax-wildfire")
        let burns = events.filter { if case .residualDamage(.opponent, _, _, _) = $0 { true } else { false } }
        #expect(burns.count == 4)
        #expect(events.contains { if case .residualEnded(.opponent, _) = $0 { true } else { false } })
    }

    // MARK: Field

    @Test func maxFlareBringsHarshSunlight() {
        var engine = BattleEngine(player: [mon("partner", ["fire"], moves: ["flamethrower"], speed: 200)],
                                  opponent: [mon("foe", ["water"], moves: ["surf"])],
                                  seed: 9, mechanics: [.player: [.dynamax], .opponent: []], partnerID: "partner")
        let events = run(&engine, steps: 2)
        #expect(events.contains(.weather(.sun)))
        #expect(engine.field.weather == .sun)
        let fire = MoveCatalog.move("flamethrower")!, water = MoveCatalog.move("surf")!
        let a = engine.active(.player), d = engine.active(.opponent)
        #expect(engine.fieldModifier(fire, attacker: a, defender: d, defenderSide: .opponent, critical: false) == 1.5)
        #expect(engine.fieldModifier(water, attacker: d, defender: a, defenderSide: .player, critical: false) == 0.5)
    }

    @Test func zMoveOnceWithTheFullForceMove() {
        var engine = BattleEngine(player: [mon("partner", ["fire"], moves: ["flamethrower"], speed: 200)],
                                  opponent: [mon("foe", ["normal"], moves: ["tackle"], hp: 3000)],
                                  seed: 10, mechanics: [.player: [.zMove], .opponent: []], partnerID: "partner")
        let events = run(&engine, steps: 8)
        #expect(events.filter { $0 == .zPower(side: .player, index: 0) }.count == 1)
        let moves = used(events, by: .player).map(\.id)
        #expect(moves.first == "inferno-overdrive")
        #expect(moves.dropFirst().allSatisfy { $0 == "flamethrower" })
    }
}

// MARK: - The rule in your battles

@MainActor
struct BattleRuleTests {
    @Test func yoursAgainstTheirsAndEverythingAgainstLeon() {
        #expect(DynamaxRules.mechanics(yours: .zMove, trainerRegion: .kanto, leon: false) == [.player: [.zMove], .opponent: [.mega]])
        #expect(DynamaxRules.mechanics(yours: .mega, trainerRegion: .galar, leon: false) == [.player: [.mega], .opponent: [.dynamax]])
        let all = Set(BattleMechanic.allCases)
        #expect(DynamaxRules.mechanics(yours: .mega, trainerRegion: .galar, leon: true) == [.player: all, .opponent: all])
    }

    @Test func aLeagueNPCsRegion() {
        #expect(DynamaxRules.region(ofNPC: "galar-gym-raihan") == .galar)
        #expect(DynamaxRules.region(ofNPC: DynamaxRules.leon) == .galar)
        #expect(DynamaxRules.region(ofNPC: "kalos-champion-diantha") == .kalos)
        #expect(DynamaxRules.region(ofNPC: nil) == nil)
    }

    @Test func thePartyButtonGoesRound() {
        #expect(BattleMechanic.mega.next == .dynamax)
        #expect(BattleMechanic.dynamax.next == .zMove)
        #expect(BattleMechanic.zMove.next == .mega)
        #expect(BattleMechanic.allCases.allSatisfy { $0.partyLine.contains("Leon") })
    }

    @Test func yourPickIsSavedAndOldSavesMegaEvolve() throws {
        let old = try JSONDecoder().decode(GameExtrasState.self, from: Data("{}".utf8))
        #expect(old.battleMechanic == .mega)
        var state = GameExtrasState()
        state.battleMechanic = .dynamax
        let again = try JSONDecoder().decode(GameExtrasState.self, from: try JSONEncoder().encode(state))
        #expect(again.battleMechanic == .dynamax)
        // It's a preference, not progress: a new game keeps it.
        #expect(state.newGame().battleMechanic == .dynamax)
    }

    @Test func aTrainerBattleFollowsTheRule() async throws {
        let (store, _) = try makeStore()
        store.setBattleMechanic(.zMove)
        #expect(store.battleMechanic == .zMove)
        let stats = BattleStats(maxHP: 100, attack: 50, defense: 50, spAttack: 50, spDefense: 50, speed: 50)
        let you = Combatant(id: "you", name: "You", types: ["normal"], level: 20, stats: stats, spritePath: nil,
                            moves: [MoveCatalog.move("tackle")!])
        let gym = Gym(region: .galar, leader: "Milo", type: "grass", badge: "", aceLevel: 0, roster: [1], title: "Gym Leader")
        let session = try #require(await store.trainerSession(gym: gym, player: [you], opponent: [you], trainerRegion: .galar))
        #expect(session.engine.mechanics == [.player: [.zMove], .opponent: [.dynamax]])
        #expect(session.engine.partnerID == store.battlePartnerID)
    }
}

// MARK: - League trainers' own special moves, and promotion battles

struct LeagueSignatureTests {
    @Test func eachTrainerBringsTheirOwn() {
        // Galar: Dynamax.
        #expect(DynamaxRules.signature(region: .galar, type: "fire", team: [681, 887, 612, 537, 866, 6]).mechanic == .dynamax)
        // A Pokémon of their type that can Mega Evolve does (the last one).
        #expect(DynamaxRules.signature(region: .kanto, type: "psychic", team: [64, 122, 65]) == (.mega, 2))
        #expect(DynamaxRules.signature(region: .kalos, type: "fairy", team: [701, 697, 699, 711, 706, 282]) == (.mega, 5))
        #expect(DynamaxRules.signature(region: .hoenn, type: "dragon", team: [372, 334, 230, 330, 373]) == (.mega, 4))
        #expect(DynamaxRules.signature(region: .kanto, type: "normal", team: [18, 65, 112, 59, 103, 9]) == (.mega, 0))
        // Not one of another type: Lance's Gyarados and Aerodactyl stay as they are;
        // his Dragonite Mega Evolves (Legends: Z-A).
        #expect(DynamaxRules.signature(region: .kanto, type: "dragon", team: [130, 148, 142, 149]) == (.mega, 3))
        #expect(DynamaxRules.signature(region: .kanto, type: "water", team: [120, 121]) == (.mega, 1))
        #expect(DynamaxRules.signature(region: .kanto, type: "rock", team: [74, 95]) == (.zMove, nil))
    }

    @Test func aTrainersMegaStoneKeepsTheRest() {
        let stats = BattleStats(maxHP: 100, attack: 50, defense: 50, spAttack: 50, spDefense: 50, speed: 50)
        let mega = MegaTransform(name: "Mega Alakazam", types: ["psychic"], stats: stats, spritePath: nil)
        let plain = Combatant(id: "a", name: "Alakazam", types: ["psychic"], level: 40, stats: stats, spritePath: "/a.png",
                              moves: [MoveCatalog.move("psychic")!], pokemonID: 65)
        let ready = plain.withMega(mega)
        #expect(ready.mega == mega)
        #expect(ready.id == "a" && ready.pokemonID == 65 && ready.moves == plain.moves && ready.stats == stats)
    }

    @Test func aPromotionBattleIsEven() throws {
        let npc = try #require(LeagueHierarchy.npcs(.kalos).first { $0.rank == .champion })
        #expect(npc.roster.count == 6)
        let foe = LeagueChallengers.promotionFoe(npc, teamLevel: 47, teamSize: 3, teamBoost: 1.1)
        // Your level, as many as you, their ace still last.
        #expect(foe.team.map(\.level) == [47, 47, 47])
        #expect(foe.team.map(\.species) == [npc.roster[0], npc.roster[1], npc.roster[5]])
        // As strong as your party, with a defender's small edge.
        #expect(abs(foe.training - (0.1 + LeagueBalance.promotionEdge(.champion))) < 0.0001)
        #expect(foe.npcID == npc.id)
        let full = LeagueChallengers.promotionFoe(npc, teamLevel: 200, teamSize: 6, teamBoost: 0.9)
        #expect(full.team.count == 6 && full.level == 100)
        #expect(full.training == LeagueBalance.promotionEdge(.champion))
    }
}
