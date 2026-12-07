//
//  XPService.swift
//  PokeNotch
//
//  The single entry point for granting XP. No feature mutates XP directly — every
//  grant goes through `award(...)` so counts stay consistent and level-ups cascade
//  through LevelService. Operates on the SwiftData store.
//

import Foundation
import SwiftData
import os

@MainActor
final class XPService {
    private let context: ModelContext
    private let levels: LevelService
    /// In-memory character remainder (< charactersPerXP). Lost on restart (bounded,
    /// < 1 XP).
    private(set) var characterBuffer: Int = 0
    /// Extra account-wide XP multiplier supplied by the game layer (Pokédex, focus,
    /// rested buffs). Defaults to 1 so the service stays deterministic in tests.
    var perkMultiplier: () -> Double = { 1 }
    /// Extra keyboard-only multiplier (music groove). Defaults to 1.
    var keyboardPerkMultiplier: () -> Double = { 1 }
    /// Extra commit-only multiplier (gym badges). Defaults to 1.
    var commitPerkMultiplier: () -> Double = { 1 }
    /// Extra days that count as active for the streak (meeting-heavy days). Empty by default.
    var extraActiveDays: () -> Set<Date> = { [] }
    /// Called with whoever gains a level: the partner, the team or the Box.
    var onLevelUp: (OwnedPokemon) -> Void = { _ in }

    init(context: ModelContext, levels: LevelService = LevelService()) {
        self.context = context
        self.levels = levels
    }

    // MARK: - Singletons (fetch-or-create)

    func playerProgress() -> PlayerProgress {
        if let existing = try? context.fetch(FetchDescriptor<PlayerProgress>()).first {
            return existing
        }
        let created = PlayerProgress()
        context.insert(created)
        return created
    }

    func gameSettings() -> GameSettings {
        if let existing = try? context.fetch(FetchDescriptor<GameSettings>()).first {
            return existing
        }
        let created = GameSettings()
        context.insert(created)
        return created
    }

    func activePokemon() -> OwnedPokemon? {
        let descriptor = FetchDescriptor<OwnedPokemon>(predicate: #Predicate { $0.isActive })
        return try? context.fetch(descriptor).first
    }

    func teamMembers() -> [OwnedPokemon] {
        let descriptor = FetchDescriptor<OwnedPokemon>(predicate: #Predicate { $0.inTeam })
        return (try? context.fetch(descriptor)) ?? []
    }

    /// EXP earned by working: typing, commits, pull requests, quests (what `award`
    /// pays, kept per day). Battle and candy EXP (`grant`) isn't in it.
    func workXP() -> Int {
        let days = (try? context.fetch(FetchDescriptor<DailyActivity>())) ?? []
        return days.reduce(0) { $0 + $1.xpEarned }
    }

    func todayActivity(now: Date = Date()) -> DailyActivity {
        let day = Calendar.current.startOfDay(for: now)
        let descriptor = FetchDescriptor<DailyActivity>(predicate: #Predicate { $0.date == day })
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let created = DailyActivity(date: day)
        context.insert(created)
        return created
    }

    // MARK: - Awarding

    /// Core grant. `amount` is clamped to >= 0. Updates global progress + today's
    /// activity, then applies the XP to the active Pokémon (cascading level-ups).
    @discardableResult
    func award(_ amount: Int, source: XPSource, metadata: String? = nil, now: Date = Date()) -> XPAwardOutcome {
        let active = activePokemon()
        // The active companion's LEVEL (and evolution stage) speeds up XP gain, and
        // account-wide prestige stars add a small permanent boost. These stack with
        // the daily-streak multiplier.
        let streakMult = ProductivityStreak.multiplier(streak: streakDays(now: now))
        let companionMult = active.map(Self.companionMultiplier) ?? 1
        let prestigeMult = prestigeMultiplier()
        let grant = Int((Double(max(0, amount)) * streakMult
                         * companionMult * prestigeMult * perkMultiplier()).rounded())
        let progress = playerProgress()
        progress.totalXP += grant
        progress.lastUpdatedAt = now

        let today = todayActivity(now: now)
        today.xpEarned += grant

        var outcome = XPAwardOutcome(xpApplied: grant, newLevel: 0, levelsGained: 0, reachedMaxLevel: false)
        // What the partner's work is worth in Exp. Points, measured before it levels.
        let earnedPoints = active.map {
            EXPBridge.points(forAppXP: grant, level: $0.level, currentXP: $0.currentXP, growth: Self.growth(of: $0))
        } ?? 0

        if let mon = active {
            let result = levels.apply(xp: grant, level: mon.level, currentXP: mon.currentXP)
            mon.level = result.level
            mon.currentXP = result.currentXP
            mon.totalXP += grant
            outcome = XPAwardOutcome(
                xpApplied: grant,
                newLevel: result.level,
                levelsGained: result.levelsGained,
                reachedMaxLevel: result.reachedMax
            )
            if result.levelsGained > 0 { onLevelUp(mon) }
        }

        // The rest of the party shares the partner's work like X & Y's Exp. Share:
        // half its Exp. Points. One behind gains more levels from them because its
        // growth curve needs fewer points for its next level (GameEXP).
        let shared = Int(Double(earnedPoints) * Self.sharedFraction)
        if shared > 0, let active {
            for member in teamMembers() where member.uuid != active.uuid {
                applyPoints(shared, to: member)
            }
        }

        save()
        if outcome.didLevelUp {
            Log.xp.info("level up: \(source.rawValue, privacy: .public) +\(grant) -> Lv.\(outcome.newLevel)")
        }
        return outcome
    }

    /// One valid commit == `settings.xpPerCommit`. Dedup by SHA is the caller's job
    /// (GitHubService / ProcessedCommit) — this only awards.
    @discardableResult
    func awardCommit(metadata: String? = nil, now: Date = Date()) -> XPAwardOutcome {
        let settings = gameSettings()
        let progress = playerProgress()
        progress.lifetimeCommits += 1
        todayActivity(now: now).commitCount += 1
        let boosted = Int((Double(settings.xpPerCommit) * Self.commitRate * commitPerkMultiplier()).rounded())
        return award(boosted, source: .githubCommit, metadata: metadata, now: now)
    }

    /// Records a batch of typed characters (never the content), converting whole
    /// XP and carrying the remainder forward.
    /// Fixed conversion rate — 1 XP per 70 characters typed (not user-editable).
    static let charactersPerXP = 70

    @discardableResult
    func recordKeyboardCharacters(_ count: Int, now: Date = Date()) -> XPAwardOutcome {
        guard count > 0 else { return .none }
        let progress = playerProgress()
        progress.lifetimeCharacters += count
        todayActivity(now: now).characterCount += count

        let converter = KeyboardXPConverter(charactersPerXP: Self.charactersPerXP)
        let result = converter.convert(buffer: characterBuffer, addedCharacters: count)
        characterBuffer = result.remainder

        guard result.xp > 0 else {
            save()
            return .none
        }
        let boosted = Int((Double(result.xp) * Self.keyboardRate * keyboardPerkMultiplier()).rounded())
        return award(max(result.xp, boosted), source: .keyboard, now: now)
    }

    /// X & Y Exp. Points for one Pokémon (battles): the levels X & Y would give it.
    @discardableResult
    func grant(points: Int, to mon: OwnedPokemon) -> EXPBridge.Gain {
        let gain = applyPoints(points, to: mon)
        let progress = playerProgress()
        progress.totalXP += gain.appXP
        progress.lastUpdatedAt = Date()
        save()
        return gain
    }

    /// A whole battle's Exp. Points, in order (one save).
    func grant(points gains: [(mon: OwnedPokemon, points: Int)]) {
        guard !gains.isEmpty else { return }
        let progress = playerProgress()
        for gain in gains { progress.totalXP += applyPoints(gain.points, to: gain.mon).appXP }
        progress.lastUpdatedAt = Date()
        save()
    }

    @discardableResult
    private func applyPoints(_ points: Int, to mon: OwnedPokemon) -> EXPBridge.Gain {
        let gain = EXPBridge.add(points, level: mon.level, currentXP: mon.currentXP, growth: Self.growth(of: mon))
        guard gain.appXP > 0 || gain.levelsGained > 0 else { return gain }
        mon.level = gain.level
        mon.currentXP = gain.currentXP
        mon.totalXP += gain.appXP
        if gain.levelsGained > 0 { onLevelUp(mon) }
        return gain
    }

    /// Its species' growth curve (Slow, Medium Fast…).
    nonisolated static func growth(of mon: OwnedPokemon) -> GrowthRate {
        ExpYield.growth(pokemonID: mon.pokemonID > 0 ? mon.pokemonID : mon.speciesID)
    }

    /// Applies XP directly to a specific Pokémon (expedition rewards). Bypasses the
    /// active-companion routing since the reward is for the members who went.
    func grant(xp amount: Int, to mon: OwnedPokemon) {
        guard amount > 0 else { return }
        let result = levels.apply(xp: amount, level: mon.level, currentXP: mon.currentXP)
        mon.level = result.level
        mon.currentXP = result.currentXP
        mon.totalXP += amount
        if result.levelsGained > 0 { onLevelUp(mon) }
        let progress = playerProgress()
        progress.totalXP += amount
        progress.lastUpdatedAt = Date()
        save()
    }

    // MARK: - Work EXP rates

    /// Typing and commit EXP rates. They used to come from the party's types (the
    /// old Boosts); now they're the same for every party, set where a full party
    /// used to be, and the rotation is what the party's makeup changes.
    static let keyboardRate = 2.0
    static let commitRate = 2.5
    /// Each other party member gets this share of the Exp. Points the partner's work
    /// is worth, like X & Y's Exp. Share: half. (It was 75% of the partner's EXP, ×3
    /// for one behind, and a Pokémon 25 levels behind gained 30 levels in a day.)
    static let sharedFraction = 1 / XYExperience.expShareDivisor

    // MARK: - Level & prestige multipliers (pure)

    static let companionLevelPerLevel = 0.01   // +1% XP per companion level…
    static let companionLevelCap = 0.50        // …capped at +50%.
    static let companionStagePerStage = 0.05   // +5% per evolution stage (evolving pays off).
    static let prestigePerStar = 0.01          // +1% per prestige star…
    static let prestigeCap = 0.15              // …capped at +15%.

    /// The active companion's XP multiplier from its level and evolution stage. The
    /// level bonus starts above Lv.1 (a fresh companion gives no bonus yet).
    nonisolated static func companionMultiplier(_ mon: OwnedPokemon) -> Double {
        1.0 + min(companionLevelCap, companionLevelPerLevel * Double(max(0, mon.level - 1)))
            + companionStagePerStage * Double(max(0, mon.currentEvolutionStage))
    }

    /// Permanent account-wide XP bonus from all prestige stars.
    func prestigeMultiplier() -> Double {
        let stars = (try? context.fetch(FetchDescriptor<OwnedPokemon>()))?.reduce(0) { $0 + $1.prestige } ?? 0
        return 1.0 + min(Self.prestigeCap, Self.prestigePerStar * Double(stars))
    }

    /// Consecutive-day productivity streak (includes today, since a grant is happening).
    func streakDays(now: Date = Date()) -> Int {
        let days = (try? context.fetch(FetchDescriptor<DailyActivity>()))?.map(\.date) ?? []
        var set = Set(days)
        set.formUnion(extraActiveDays())
        set.insert(Calendar.current.startOfDay(for: now))
        return ProductivityStreak.streak(activeDays: set, today: now)
    }

    private func save() {
        do {
            try context.save()
        } catch {
            Log.xp.error("save failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
