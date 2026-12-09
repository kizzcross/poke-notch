//
//  LegendChoice.swift
//  PokeNotch
//
//  A new Champion's legendary. Regions whose games came in pairs (Gold & Silver,
//  Ruby & Sapphire…) let you choose which of their legends comes with you: the
//  region's dialogue, then one panel per legend in its home and its version's
//  color. Hoenn and Sinnoh add the third version's legend (Emerald's Rayquaza,
//  Platinum's Giratina). Kanto has only Mewtwo, who still just appears.
//  The ones you didn't take wait for a rematch: win the League again, against an
//  Elite Four a little stronger for each legend you already have, and the next
//  one comes.
//
//  Pure data — unit tested.
//

import Foundation

nonisolated struct LegendOption: Sendable, Equatable, Identifiable {
    let speciesID: Int
    let name: String
    /// How the dialogue calls it: "the guardian of the seas".
    let title: String
    let types: [String]
    /// Its version and that version's color (Lugia: Silver).
    let version: String
    let color: UInt32
    /// Where it lives (a Showdown background, see GymBackdropArt).
    let art: String

    var id: Int { speciesID }
}

nonisolated struct LegendChoiceScene: Sendable, Equatable {
    let region: GymRegion
    /// The ones still waiting (all of them the first time).
    let legends: [LegendOption]
    /// The dialogue before the choice, one text box per line.
    let intro: [String]
    /// After a rematch (one legend already taken).
    var isRematch = false

    /// Only one left: no choice, it just joins you.
    var isLast: Bool { legends.count == 1 }

    /// The text box once the legends are shown.
    var prompt: String {
        isLast ? "\(legends[0].name) wants to travel with you!" : "Which legend will you take with you?"
    }

    /// The text box while one is selected.
    static func selected(_ legend: LegendOption) -> String {
        "\(legend.name), \(legend.title)."
    }

    /// "Are you sure?", and who waits for a rematch.
    func confirm(_ legend: LegendOption) -> String {
        let others = legends.filter { $0.speciesID != legend.speciesID }
        let question = "So it's \(legend.name), \(legend.title)?"
        switch others.count {
        case 0: return question
        case 1: return question + " \(others[0].name) will wait for your rematch."
        default: return question + " The others will wait for your rematch."
        }
    }

    static func answered(_ legend: LegendOption) -> [String] {
        ["\(legend.name) answered your call!", "Now catch it with your Master Ball!"]
    }
}

nonisolated enum LegendChoiceCatalog {
    /// The legends still waiting for you (`taken`: the ones the League already gave
    /// you), or nil when none is left or the region has only one (Kanto's Mewtwo).
    static func scene(_ region: GymRegion, taken: Set<Int> = []) -> LegendChoiceScene? {
        let all = legends(region)
        let left = all.filter { !taken.contains($0.speciesID) }
        guard all.count > 1, !left.isEmpty else { return nil }
        if left.count == all.count { return LegendChoiceScene(region: region, legends: left, intro: intro(region)) }
        return LegendChoiceScene(region: region, legends: left, intro: rematchIntro(region, left: left), isRematch: true)
    }

    /// The region has more than one legend to give (all but Kanto).
    static func hasChoice(_ region: GymRegion) -> Bool { legends(region).count > 1 }

    static func legend(_ speciesID: Int, in region: GymRegion) -> LegendOption? {
        legends(region).first { $0.speciesID == speciesID }
    }

    /// How much stronger the Elite Four and the Champion get in a rematch for the
    /// next legend: 5% more for each legend the League already gave you (on top of
    /// LeagueRules.training).
    static func rematchTraining(taken: Int) -> Double { 0.05 * Double(max(0, taken)) }

    static func rematchIntro(_ region: GymRegion, left: [LegendOption]) -> [String] {
        let stirring = "Something is stirring over \(region.name) once again…"
        if left.count == 1 {
            let legend = left[0]
            return [stirring,
                    "\(legend.name), \(legend.title), has been waiting ever since you became Champion.",
                    "You defended your title against an even stronger Elite Four. You've earned this one too."]
        }
        // In English whatever the Mac's language (the game's text is English).
        let names = left.dropLast().map(\.name).joined(separator: ", ") + " and " + left[left.count - 1].name
        return [stirring,
                "\(names) have been waiting ever since you became Champion.",
                "You defended your title against an even stronger Elite Four, and you've earned another legend.",
                "Only one of them will travel with you."]
    }

    private static let earned = "You won the League, and you've earned this. Only one of them will travel with you."

    static func legends(_ region: GymRegion) -> [LegendOption] {
        switch region {
        case .kanto:
            []
        case .johto:
            [LegendOption(speciesID: 250, name: "Ho-Oh", title: "the guardian of the skies", types: ["fire", "flying"],
                          version: "Gold", color: 0xD9A520, art: "fx/bg-mountain.png"),
             LegendOption(speciesID: 249, name: "Lugia", title: "the guardian of the seas", types: ["psychic", "flying"],
                          version: "Silver", color: 0xB4C0CC, art: "fx/bg-deepsea.png")]
        case .hoenn:
            [LegendOption(speciesID: 383, name: "Groudon", title: "who raised the land", types: ["ground"],
                          version: "Ruby", color: 0xD0213A, art: "fx/bg-volcanocave.png"),
             LegendOption(speciesID: 382, name: "Kyogre", title: "who filled the seas", types: ["water"],
                          version: "Sapphire", color: 0x2C5BC9, art: "sprites/gen6bgs/bg-orassea.jpg"),
             LegendOption(speciesID: 384, name: "Rayquaza", title: "who rules the sky above", types: ["dragon", "flying"],
                          version: "Emerald", color: 0x1FA05A, art: "sprites/gen6bgs/bg-skypillar.jpg")]
        case .sinnoh:
            [LegendOption(speciesID: 483, name: "Dialga", title: "the master of time", types: ["steel", "dragon"],
                          version: "Diamond", color: 0x6FA8E8, art: "fx/bg-mountain.png"),
             LegendOption(speciesID: 484, name: "Palkia", title: "the master of space", types: ["water", "dragon"],
                          version: "Pearl", color: 0xE8A8C8, art: "fx/bg-river.png"),
             LegendOption(speciesID: 487, name: "Giratina", title: "who rules the world beyond", types: ["ghost", "dragon"],
                          version: "Platinum", color: 0xA9AFB5, art: "fx/bg-dampcave.png")]
        case .unova:
            [LegendOption(speciesID: 643, name: "Reshiram", title: "the dragon of truth", types: ["dragon", "fire"],
                          version: "White", color: 0xF0F0F0, art: "fx/bg-desert.png"),
             LegendOption(speciesID: 644, name: "Zekrom", title: "the dragon of ideals", types: ["dragon", "electric"],
                          version: "Black", color: 0x34343A, art: "fx/bg-thunderplains.png")]
        case .kalos:
            [LegendOption(speciesID: 716, name: "Xerneas", title: "the legend of life", types: ["fairy"],
                          version: "X", color: 0x1E6FD9, art: "fx/bg-forest.png"),
             LegendOption(speciesID: 717, name: "Yveltal", title: "the legend of destruction", types: ["dark", "flying"],
                          version: "Y", color: 0xD7263D, art: "sprites/gen6bgs/bg-darkcity.jpg")]
        case .galar:
            [LegendOption(speciesID: 888, name: "Zacian", title: "the hero's sword", types: ["fairy"],
                          version: "Sword", color: 0x00A4E4, art: "fx/bg-forest.png"),
             LegendOption(speciesID: 889, name: "Zamazenta", title: "the hero's shield", types: ["fighting"],
                          version: "Shield", color: 0xC3195D, art: "fx/bg-earthycave.png")]
        case .paldea:
            [LegendOption(speciesID: 1007, name: "Koraidon", title: "the legend of the distant past",
                          types: ["fighting", "dragon"], version: "Scarlet", color: 0xE0303A, art: "fx/bg-meadow.png"),
             LegendOption(speciesID: 1008, name: "Miraidon", title: "the legend of the far future",
                          types: ["electric", "dragon"], version: "Violet", color: 0x7E3FB8, art: "fx/bg-thunderplains.png")]
        }
    }

    static func intro(_ region: GymRegion) -> [String] {
        switch region {
        case .kanto:
            []
        case .johto:
            ["The bells of the old tower in Ecruteak are ringing all across Johto…",
             "From your first badge to this victory, two legends have been watching your journey.",
             "Ho-Oh, who brings the rainbow to the skies, and Lugia, who sleeps deep beneath the sea, have come to meet the new Champion.",
             earned]
        case .hoenn:
            ["The sky over Sootopolis turns dark, and the sea begins to roar…",
             "Three legends of Hoenn felt your victory, from deep under the earth to the top of the Sky Pillar.",
             "Groudon, who raised the land, Kyogre, who filled the seas, and Rayquaza, who rules the sky, have come to meet the new Champion.",
             earned]
        case .sinnoh:
            ["High on Spear Pillar, at the top of Mount Coronet, the air itself begins to bend…",
             "Since the day you left home, the legends who made Sinnoh have been watching you.",
             "Dialga, master of time, Palkia, master of space, and Giratina, from the world beyond, have come to meet the new Champion.",
             earned]
        case .unova:
            ["Lightning and white flames light up the clouds over Dragonspiral Tower…",
             "The two dragons of Unova have been waiting to see who would become its Champion.",
             "Reshiram, who seeks the truth, and Zekrom, who follows its ideals, have come to meet you.",
             earned]
        case .kalos:
            ["A tree of light and a great shadow with wings spread open appear over Kalos…",
             "The legends of life and destruction have watched your journey from the very start.",
             "Xerneas, who gives life, and Yveltal, who takes it away, have come to meet the new Champion.",
             earned]
        case .galar:
            ["A thick mist rolls out of the Slumbering Weald and covers all of Galar…",
             "The two heroes who saved Galar long ago have been watching you become its Champion.",
             "Zacian, the hero's sword, and Zamazenta, the hero's shield, have come out of the mist to meet you.",
             earned]
        case .paldea:
            ["A roar echoes up from Area Zero, at the bottom of Paldea's Great Crater…",
             "Two legends, one from the distant past and one from the far future, have been watching your journey.",
             "Koraidon and Miraidon have climbed out of the crater to meet the new Champion.",
             earned]
        }
    }
}
