import Foundation
import Testing
@testable import PokeNotch

/// First battles keep the trainer's team from their game; rematches and the League
/// Network bring their League team: six of their type, fully evolved, a Mega ace.
struct LeagueRostersTests {
    private func gym(_ region: GymRegion, _ leader: String) -> Gym {
        GymCatalog.gyms(in: region).first { $0.leader == leader }!
    }

    @Test func theFirstBattleOnlyHasWhatTheirGameHad() {
        let diantha = DynamaxRules.storySignature(region: .kalos, trainer: "Diantha", team: [701, 697, 699, 711, 706, 282])
        #expect(diantha.mechanic == .mega && diantha.megaIndex == 5)
        let cynthia = DynamaxRules.storySignature(region: .sinnoh, trainer: "Cynthia", team: [442, 407, 468, 448, 350, 445])
        #expect(cynthia.mechanic == nil && cynthia.megaIndex == nil)
        #expect(DynamaxRules.storySignature(region: .galar, trainer: "Raihan", team: [330, 844, 884]).mechanic == .dynamax)
        #expect(DynamaxRules.storySignature(region: .johto, trainer: "Falkner", team: [16, 17]).mechanic == nil)
    }

    @Test func pokemonEvolveToTheirLastForm() {
        #expect(LeagueRosters.finalForm(16, type: "flying") == 18)
        #expect(LeagueRosters.finalForm(123, type: "bug") == 212)
        #expect(LeagueRosters.finalForm(281, type: "psychic") == 282)
        #expect(LeagueRosters.finalForm(52, type: nil) == 53)   // never Galar's Perrserker
        #expect(LeagueRosters.finalForm(445, type: "dragon") == 445)
        #expect(LeagueRosters.finalForm(884, type: "dragon", maxID: 898) == 884)   // no Archaludon in Galar
        #expect(LeagueRosters.finalForm(95, type: "rock", maxID: 151) == 95)       // Kanto's Onix stays
    }

    @Test func falknerBringsMegaPidgeot() {
        let team = LeagueRosters.rematch(gym(.johto, "Falkner")).roster
        #expect(team.count == 6)
        #expect(team.last == 18)
        #expect(Set(team).count == 6)
        #expect(team.allSatisfy { LeagueRosters.types(of: $0)?.contains("flying") == true })
        #expect(DynamaxRules.signature(region: .johto, type: "flying", team: team) == (.mega, 5))
    }

    @Test func cynthiaKeepsHerTeamAndHerGarchompMegaEvolves() {
        let sinnoh = LeagueCatalog.league(for: .sinnoh)!
        let team = LeagueRosters.rematch(sinnoh.opponent(at: sinnoh.finalStage)).roster
        #expect(team == [442, 407, 468, 448, 350, 445])
        #expect(DynamaxRules.signature(region: .sinnoh, type: "dragon", team: team) == (.mega, 5))
    }

    @Test func aTrainerWithoutAMegaGetsOneOfTheirType() {
        let kanto = LeagueCatalog.league(for: .kanto)!
        let lorelei = LeagueRosters.rematch(kanto.opponent(at: 0))
        #expect(lorelei.leader == "Lorelei")
        let ace = lorelei.roster.last!
        #expect(MegaRules.canMega(ace, ofType: "ice"))
        #expect(!PokemonPool.legendaryIDs.contains(ace))
    }

    @Test func galarKeepsItsAceToDynamax() {
        let team = LeagueRosters.rematch(gym(.galar, "Raihan")).roster
        #expect(team.count == 6)
        #expect(team.last == 884)
    }

    @Test func everyLeagueTrainerHasAFullTeamWithAMegaAce() {
        for region in GymRegion.allCases where region != .galar {
            var trainers = GymCatalog.gyms(in: region)
            if let league = LeagueCatalog.league(for: region) {
                trainers += league.members.indices.map(league.opponent(at:))
            }
            for trainer in trainers {
                let team = LeagueRosters.rematch(trainer).roster
                #expect(team.count == LeagueRosters.size, "\(trainer.leader)")
                #expect(Set(team).count == team.count, "\(trainer.leader)")
                #expect(MegaRules.canMega(team.last!, ofType: trainer.type), "\(trainer.leader)")
                // The same team every time.
                #expect(LeagueRosters.rematch(trainer).roster == team)
            }
        }
    }

    @Test func theLeagueNetworkUsesTheLeagueTeams() {
        let falkner = LeagueHierarchy.npcs(.johto).first { $0.name == "Falkner" }!
        #expect(falkner.roster == LeagueRosters.rematch(gym(.johto, "Falkner")).roster)
        let cynthia = LeagueHierarchy.npcs(.sinnoh).first { $0.name == "Cynthia" }!
        #expect(cynthia.roster.last == 445)
    }

    @Test func megaTypesCoverEveryMegaSpecies() {
        #expect(MegaRules.species.allSatisfy { MegaRules.baseTypes[$0] != nil })
        #expect(MegaRules.species.contains(149) && MegaRules.species.contains(998))
        #expect(!MegaRules.species.contains(670) && !MegaRules.species.contains(718))
    }

    @Test func aTrainersMegaFollowsTheirType() {
        let x = MegaForm(formName: "charizard-mega-x", pokemonID: 10034, displayName: "Mega Charizard X", types: ["fire", "dragon"],
                         stats: .fallback, spritePath: nil, shinySpritePath: nil, stoneName: "Charizardite X", stoneSlug: nil)
        let y = MegaForm(formName: "charizard-mega-y", pokemonID: 10035, displayName: "Mega Charizard Y", types: ["fire", "flying"],
                         stats: .fallback, spritePath: nil, shinySpritePath: nil, stoneName: "Charizardite Y", stoneSlug: nil)
        #expect(MegaRules.trainerForm([x, y], type: "dragon", roll: 0.9)?.formName == "charizard-mega-x")
        #expect(MegaRules.trainerForm([x, y], type: "flying", roll: 0)?.formName == "charizard-mega-y")
        #expect(MegaRules.trainerForm([x, y], type: "fire", roll: 0)?.formName == "charizard-mega-x")
        #expect(MegaRules.trainerForm([x, y], type: "fire", roll: 0.99)?.formName == "charizard-mega-y")
        #expect(MegaRules.trainerForm([], type: "fire", roll: 0) == nil)
    }
}

@MainActor
struct LeagueRostersStoreTests {
    @Test func aBadgeBringsTheLeaderBackWithTheirLeagueTeam() throws {
        let (store, _) = try makeStore()
        let falkner = GymCatalog.gyms(in: .johto).first { $0.leader == "Falkner" }!
        #expect(store.gymOpponent(falkner).roster == [16, 17])
        store.extras.update { $0.badges.insert(falkner.id) }
        #expect(store.gymOpponent(falkner).roster.last == 18)
        #expect(store.gymOpponent(falkner).roster.count == 6)
    }

    @Test func aTitleBringsTheLeagueBackWithTheirLeagueTeams() throws {
        let (store, _) = try makeStore()
        let sinnoh = LeagueCatalog.league(for: .sinnoh)!
        let lorelei = LeagueCatalog.league(for: .kanto)!
        #expect(store.leagueOpponent(lorelei, stage: 0).roster == [87, 91, 80, 124, 131])
        store.extras.update { $0.champions.insert(GymRegion.kanto.rawValue) }
        #expect(store.leagueOpponent(lorelei, stage: 0).roster.count == 6)
        // Another region's title doesn't count.
        #expect(store.leagueOpponent(sinnoh, stage: 0).roster == sinnoh.members[0].roster)
    }
}
