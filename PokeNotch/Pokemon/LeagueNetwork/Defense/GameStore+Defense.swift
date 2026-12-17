//
//  GameStore+Defense.swift
//  PokeNotch
//
//  Keeping your region safe, in play (rules: DefenseRules.swift, threats:
//  DefenseCatalog.swift). Someone comes to your gym for help; the notch opens on
//  their town (DefenseScene) and you go fight the evil team, or calm the Pokémon out
//  of control, before the call runs out. Checked on demand, like the rest of the
//  League.
//

import Combine
import Foundation
import os
import SwiftData

extension GameStore {
    /// Pending encounters met after calming a Pokémon out of control.
    static let defenseTag = -5
    /// Calmed down, it's easier to catch.
    static let defenseCatchBonus = 0.1

    var defense: DefenseState { network.defense }

    private func updateDefense(_ change: (inout DefenseState) -> Void) {
        extras.update { change(&$0.leagueNetwork.defense) }
        objectWillChange.send()
    }

    /// "Gym Leader Kizz": how the people of your region call you.
    var defenseAddress: String {
        DefenseRules.address(leagueCareer.map { regionLeague($0).rank } ?? .gymLeader, name: trainerName)
    }

    /// A line of the catalog with you, your gym and the place in it.
    func defenseLine(_ line: String, _ incident: DefenseIncident) -> String {
        DefenseRules.fill(line, you: defenseAddress, name: trainerName,
                          gym: regionLeague(incident.gymRegion).gym?.name ?? "your gym", place: incident.place)
    }

    // MARK: - The calls

    /// Cheap: compares dates. A call comes about once a day while you have a gym.
    func defenseTick(now: Date = Date()) {
        guard let region = leagueCareer, regionLeague(region).isFounded else { return }
        if let incident = defense.incident {
            // A call from the region you left goes with it.
            guard incident.gymRegion == region else {
                updateDefense { $0.incident = nil; $0.nextAt = now.addingTimeInterval(DefenseBalance.firstDelay) }
                return
            }
            if let cleared = incident.clearedAt {
                // The town celebrated long enough (a calmed Pokémon goes back to the wild).
                if now >= cleared.addingTimeInterval(DefenseBalance.celebration) { updateDefense { $0.incident = nil } }
                return
            }
            // Not in the middle of its battle: someone else goes.
            if now >= incident.deadline, battle == nil { missDefense(incident, region: region, now: now) }
            return
        }
        guard let next = defense.nextAt else {
            updateDefense { $0.nextAt = now.addingTimeInterval(DefenseBalance.firstDelay) }
            return
        }
        guard now >= next else { return }
        let seed = Int.random(in: 1...Int(Int32.max))
        guard let incident = DefenseRules.incident(region, arc: defense.arc(region), now: now, seed: seed) else {
            updateDefense { $0.nextAt = DefenseRules.nextCall(after: now, peace: false, seed: seed) }
            return
        }
        updateDefense { $0.incident = incident; $0.nextAt = nil }
        let who = incident.caller?.name ?? "Someone"
        addNews(region, "\(who) came to your gym for help. \(incident.deed)", personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: "SOS: \(incident.place)!", sprite: incident.caller?.sprite,
                                    tone: .alert))
        Log.pokemon.info("defense: \(incident.threatID, privacy: .public) called")
    }

    /// The call the notch opens on: waiting for you (not put off), or its town
    /// celebrating once you've won.
    func pendingSOS(now: Date = Date()) -> DefenseIncident? {
        guard let incident = defense.incident, incident.gymRegion == leagueCareer else { return nil }
        if incident.isCleared { return incident }
        guard now < incident.deadline else { return nil }
        if let later = incident.laterUntil, now < later { return nil }
        return incident
    }

    /// Someone is waiting for you, even if you said "Later" (the siren on the notch,
    /// the caller at your gym's door).
    func sosWaiting(now: Date = Date()) -> DefenseIncident? {
        guard let incident = defense.incident, incident.gymRegion == leagueCareer, !incident.isCleared,
              now < incident.deadline else { return nil }
        return incident
    }

    /// You heard them out: the plea doesn't play again.
    func answerSOS() {
        guard defense.incident?.answered == false else { return }
        updateDefense { $0.incident?.answered = true }
    }

    /// "Later": the notch doesn't open on it for an hour.
    func putOffSOS(now: Date = Date()) {
        updateDefense { $0.incident?.laterUntil = now.addingTimeInterval(DefenseBalance.laterSeconds) }
    }

    /// The caller at your gym's door: the notch opens on the call again.
    func callBackSOS() {
        updateDefense { $0.incident?.laterUntil = nil }
    }

    /// Two days and nobody came: another League member goes, and it costs you a little.
    private func missDefense(_ incident: DefenseIncident, region: GymRegion, now: Date) {
        let stand = DefenseRules.standIn(region, state: regionLeague(region))
        var lost = 0
        updateRegion(region) { s in
            let before = s.lp
            s.lp = min(LeagueBalance.promotionLP, max(0, s.lp + DefenseBalance.missedLP))
            lost = before - s.lp
            s.reputation = max(0, s.reputation - DefenseBalance.missedReputation)
            if let stand {
                s.npcRating[stand.id] = max(-200, min(200, (s.npcRating[stand.id] ?? 0) + DefenseBalance.stepInRating))
            }
        }
        let who = stand.map { "\($0.rank.title) \($0.name)" } ?? "Another trainer"
        let finale = DefenseRules.isFinale(incident)
        let arc = DefenseRules.advanced(defense.arc(region)).arc
        updateDefense { d in
            d.incident = nil
            d.arcs[region.rawValue] = arc
            d.missed += 1
            d.nextAt = DefenseRules.nextCall(after: now, peace: finale, seed: incident.seed &+ 1)
            d.addLog(DefenseLogEntry(date: now, region: region, place: incident.place,
                                     text: "\(who) went to \(incident.place) in your place.", sprite: stand?.sprite,
                                     outcome: .missed, threatID: incident.threatID))
        }
        let cost = lost > 0 ? " You lost \(lost) LP." : ""
        addNews(region, "Nobody from your gym went to \(incident.place), so \(who) went instead.\(cost)",
                personal: true, now: now)
        postLeagueToast(LeagueToast(region: region, text: "\(who) saved \(incident.place)", sprite: stand?.sprite, tone: .bad))
        checkLeagueThresholds(region, now: now)
        Log.pokemon.info("defense: \(incident.threatID, privacy: .public) missed")
    }

    // MARK: - The battles

    /// The next battle of the open call.
    func defenseFoe(_ incident: DefenseIncident) -> LeagueFoe? {
        DefenseRules.foe(incident, index: incident.won, teamLevel: leagueTeamLevel())
    }

    func startDefenseBattle(now: Date = Date()) async {
        guard let region = leagueCareer, leagueBattleBlockReason(region) == nil, let gym = regionLeague(region).gym,
              let incident = defense.incident, incident.gymRegion == region, !incident.isCleared, now < incident.deadline,
              let foe = defenseFoe(incident) else { return }
        isBusy = true
        defer { isBusy = false }
        let index = incident.won
        let rogue = incident.rogue

        var players: [Combatant] = []
        for mon in teamMembers() { players.append(await combatant(for: mon)) }
        var opponents: [Combatant] = []
        for (i, m) in foe.team.enumerated() {
            opponents.append(await foeCombatant(for: m, training: foe.training, id: "defense-\(i)",
                                                shiny: rogue?.shiny == true))
        }
        // A Pokémon out of control brings its own power: a Mega Evolution, Dynamax.
        var theirs: BattleMechanic?
        if let rogue, let c = opponents.first {
            switch rogue.kind {
            case .rogueMega:
                if let mega = await opponentMegaTransform(speciesID: rogue.speciesID, name: c.name, level: c.level,
                                                          training: foe.training) {
                    opponents[0] = c.withMega(mega)
                    theirs = .mega
                }
            case .dynamax: theirs = .dynamax
            case .rage, .blocking, .frenzy, .titan: break
            }
        }
        guard battle == nil, !players.isEmpty, !opponents.isEmpty, defense.incident?.id == incident.id,
              defense.incident?.won == index else { return }
        extras.update { $0.seenSpecies.formUnion(foe.team.map(\.species)) }

        let team = DefenseRules.villainTeam(incident)
        let stage: BattleStage = rogue.map { .rogue($0.kind) }
            ?? .villains(team: team?.name ?? "", color: team?.color ?? 0xD8343C)
        let arena = Gym(region: region, leader: foe.name, type: gym.type, badge: "", aceLevel: 0,
                        roster: foe.team.map(\.species), title: foe.title, fixedLevel: foe.level, plainArena: true,
                        scenery: incident.art, stage: stage)
        guard let session = await trainerSession(
            gym: arena, player: players, opponent: opponents, trainerRegion: nil, theirs: theirs, story: true,
            opponentVariety: 0.1, intro: defenseIntro(incident, index: index, foe: foe)) else { return }
        let fighters = players.map(\.id)
        session.onFinish = { [weak self, weak session] won in
            self?.finishDefenseBattle(incident, index: index, foe: foe, won: won, fighters: fighters,
                                      detail: session.map(FightDetail.init(session:)))
                ?? GymBattleOutcome(pages: [], badgePage: nil)
        }
        giveBattleEXP(in: session)
        battle = session
        session.start()
        Log.pokemon.info("defense: battle \(index + 1) of \(incident.threatID, privacy: .public)")
    }

    /// What's said before the battle.
    private func defenseIntro(_ incident: DefenseIncident, index: Int, foe: LeagueFoe) -> [String] {
        if let rogue = incident.rogue {
            return [DefenseRules.rogueIntro(rogue)]
        }
        guard incident.foes.indices.contains(index) else { return [] }
        if let figure = DefenseRules.figure(incident, incident.foes[index]) {
            return DefenseRules.lines(incident, figure).intro.map { defenseLine($0, incident) }
        }
        return ["\(foe.name): \(defenseLine(foe.line, incident))"]
    }

    /// Pays out a battle of the call and returns the closing pages.
    func finishDefenseBattle(_ incident: DefenseIncident, index: Int, foe: LeagueFoe, won: Bool, fighters: [String],
                             detail: FightDetail? = nil, now: Date = Date()) -> GymBattleOutcome {
        guard let region = leagueCareer, let open = defense.incident, open.id == incident.id, open.won == index
        else { return GymBattleOutcome(pages: [], badgePage: nil) }
        let rank = regionLeague(region).rank
        let rogue = incident.rogue
        guard won else {
            updateDefense { $0.incident?.lost += 1 }
            recordFight(region, foe: foe, kind: .defense, won: false, manual: true, lp: 0, rank: rank, detail: detail, now: now)
            var pages = ["You're out of usable Pokémon!"]
            if let caller = incident.caller {
                pages.append("\(caller.name): \(defenseLine("Don't give up, {name}! Rest your team and come back.", incident))")
            }
            pages.append("You can try again until \(DefenseRules.day(incident.deadline, now: now)).")
            objectWillChange.send()
            return GymBattleOutcome(pages: pages, badgePage: nil)
        }

        let ids = Set(fighters)
        for mon in allOwned() where ids.contains(mon.uuid.uuidString) { addAffection(BondRules.battleWinGain, to: mon) }
        let prize = DefenseBalance.prize(incident.foes[index], rogue: rogue != nil)
        earnPrize(region, prize)
        updateDefense { $0.incident?.won += 1 }

        var pages: [String]
        if let rogue {
            pages = ["\(rogue.species) calmed down!", rogue.calmed]
        } else {
            pages = ["You defeated \(foe.fullName)!"]
            if let line = DefenseRules.defeatLine(incident, index: index) { pages.append(defenseLine(line, incident)) }
        }
        pages.append("You got \(GymBuilding.money(prize)) for your help.")
        if index + 1 >= incident.foes.count {
            pages += clearDefense(incident, region: region, foe: foe, detail: detail, now: now)
        } else {
            recordFight(region, foe: foe, kind: .defense, won: true, manual: true, lp: 0, rank: rank, detail: detail, now: now)
            pages.append(DefenseRules.nextLine(incident, after: index))
        }
        objectWillChange.send()
        Task { await checkEvolution() }
        return GymBattleOutcome(pages: pages, badgePage: nil)
    }

    /// The last battle is won: the town is safe.
    private func clearDefense(_ incident: DefenseIncident, region: GymRegion, foe: LeagueFoe, detail: FightDetail?,
                              now: Date) -> [String] {
        let step = DefenseRules.step(of: incident)
        let rank = regionLeague(region).rank
        var lp = 0
        updateRegion(region) { s in
            let before = s.lp
            s.lp = min(LeagueBalance.promotionLP, max(0, s.lp + DefenseBalance.lp(step)))
            lp = s.lp - before
            s.bestLP = max(s.bestLP, s.lp)
            s.reputation = min(100, s.reputation + DefenseBalance.reputation(step))
        }
        recordFight(region, foe: foe, kind: .defense, won: true, manual: true, lp: lp, rank: rank, detail: detail, now: now)
        let candy = DefenseBalance.candy(step)
        let best = regionLeague(region).bestLP
        extras.update {
            $0.candy += candy
            $0.leagueNetwork.bestLP = max($0.leagueNetwork.bestLP, best)
        }

        let finale = DefenseRules.isFinale(incident)
        let team = DefenseRules.villainTeam(incident)
        let rogue = incident.rogue
        let arc = DefenseRules.advanced(defense.arc(region)).arc
        let firstTime = finale && team.map { !defense.disbanded.contains($0.id) } == true
        let text: String
        if let rogue {
            text = "You calmed \(rogue.name) at \(incident.place)."
        } else if finale, let team {
            text = "You stopped \(team.boss.name) and \(team.name) at \(incident.place)."
        } else {
            text = "You drove \(team?.name ?? "the thieves") out of \(incident.place)."
        }
        updateDefense { d in
            d.incident?.clearedAt = now
            d.incident?.laterUntil = nil
            d.arcs[region.rawValue] = arc
            d.nextAt = DefenseRules.nextCall(after: now, peace: finale, seed: incident.seed &+ 1)
            if rogue != nil { d.calmed += 1 } else { d.saved += 1 }
            if finale, let team {
                d.bosses += 1
                d.disbanded.insert(team.id)
            }
            d.addLog(DefenseLogEntry(date: now, region: region, place: incident.place, text: text,
                                     sprite: rogue == nil ? (finale ? team?.boss.sprite : foe.sprite) : nil,
                                     pokemonID: rogue?.speciesID,
                                     outcome: rogue != nil ? .calmed : (finale ? .boss : .saved),
                                     threatID: incident.threatID))
        }
        addNews(region, "\(trainerName) answered the call. \(text)", personal: true, now: now)
        if finale, let team {
            addLegacy(region, firstTime ? "Stopped \(team.boss.name) and drove \(team.name) out of the region."
                                        : "Stopped \(team.boss.name) again at \(incident.place).", now: now)
        }
        postLeagueToast(LeagueToast(region: region, text: "\(incident.place) is safe!", sprite: trainerSpriteID, tone: .good))
        checkLeagueThresholds(region, now: now)
        Log.pokemon.info("defense: \(incident.threatID, privacy: .public) cleared")

        var pages: [String] = []
        // The story's climax is over: how it ends.
        if finale, let story = DefenseRules.story(of: incident) { pages.append(defenseLine(story.ending, incident)) }
        pages.append(lp > 0 ? "You got \(lp) LP and \(candy) candy." : "You got \(candy) candy.")
        if rogue != nil { pages.append("It's calm now. You can try to catch it!") }
        return pages
    }

    // MARK: - After

    /// The celebration is over (and a calmed Pokémon is caught or let go).
    func closeDefense(catching: Bool = false, now: Date = Date()) async {
        guard let incident = defense.incident, incident.isCleared else { return }
        updateDefense { $0.incident = nil }
        guard catching, let rogue = incident.rogue else { return }
        isBusy = true
        defer { isBusy = false }
        let resolved = try? await repository.resolve(idOrName: String(rogue.speciesID), shiny: rogue.shiny)
        let encounter = PendingEncounter(
            pokemonID: resolved?.pokemonID ?? rogue.speciesID,
            speciesID: resolved?.speciesID ?? rogue.speciesID,
            name: resolved?.name ?? rogue.species,
            isShiny: resolved?.isShiny ?? rogue.shiny,
            spriteLocalPath: resolved?.spriteLocalPath,
            evolutionChainID: resolved?.evolutionChainID,
            types: resolved?.types ?? [],
            milestoneXP: Self.defenseTag,
            captureRate: resolved?.captureRate ?? CaptureService.defaultCaptureRate
        )
        context.insert(encounter)
        setEncounterLevel(encounter, DefenseRules.level(.boss, rogue: true, teamLevel: leagueTeamLevel(), index: 0))
        extras.update { $0.encounterNotes[encounter.uuid.uuidString] = "Calmed down at \(rogue.place)" }
        markSeen(rogue.speciesID)
        save()
        currentEncounter = encounter
        objectWillChange.send()
        Log.pokemon.info("defense: \(rogue.id, privacy: .public) to catch")
    }

    // MARK: - What the notch shows

    /// Everything the call's scene draws, its lines filled in.
    func sosInfo(_ incident: DefenseIncident) -> DefenseSOSInfo {
        let rogue = incident.rogue
        let caller = incident.caller ?? DefenseCaller(name: "Someone", sprite: "youngster-gen4")
        let thanks: [String]
        if let rogue {
            thanks = [defenseLine("Thank you, {you}! \(rogue.place.prefix(1).uppercased() + rogue.place.dropFirst()) is safe "
                                  + "again thanks to you.", incident)]
        } else {
            thanks = (incident.chapter?.thanks ?? []).map { defenseLine($0, incident) }
        }
        let folk = DefenseCatalog.townsfolk
        let seed = abs(incident.seed)
        let story = DefenseRules.story(of: incident)
        return DefenseSOSInfo(
            incident: incident, team: DefenseRules.villainTeam(incident), story: story,
            chapter: story?.chapters.firstIndex { $0.id == incident.threatID }, rogue: rogue, caller: caller,
            plea: incident.plea.map { defenseLine($0, incident) }, thanks: thanks,
            mission: DefenseRules.missionLine(incident, foe: defenseFoe(incident)),
            foeSprites: incident.foes.indices.map { DefenseRules.sprite(incident, index: $0) ?? "rocketgrunt" },
            you: trainerSpriteID, partnerPath: activePokemon()?.spriteLocalPath,
            townsfolk: [folk[seed % folk.count], folk[(seed / 7 + 3) % folk.count]])
    }

    /// A saved town's thank-you, as its card shows it: "Bianca: Thank you, …!"
    func postcardLine(_ card: DefensePostcard) -> String {
        guard let thanks = card.thanks else { return card.entry.text }
        let line = DefenseRules.fill(thanks, you: defenseAddress, name: trainerName,
                                     gym: regionLeague(GymRegion(rawValue: card.entry.region) ?? .kanto).gym?.name ?? "your gym",
                                     place: card.entry.place)
        return card.caller.map { "\($0.name): \(line)" } ?? line
    }

    /// The calmed Pokémon's sprite (the red Gyarados is shiny).
    func rogueSpritePath(_ rogue: RogueThreat) async -> String? {
        (try? await repository.resolve(idOrName: String(rogue.speciesID), shiny: rogue.shiny))?.spriteLocalPath
    }

    func isDefenseCatch(_ encounter: PendingEncounter?) -> Bool {
        encounter?.milestoneXP == Self.defenseTag
    }
}
