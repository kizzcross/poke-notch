//
//  DefenseCatalog.swift
//  PokeNotch
//
//  Who threatens each region, and where. Once you have a seat in a region's League,
//  keeping it safe is part of the job: its evil team is always up to something, one
//  story at a time (the places and people of its own games, see ThreatArc), and now
//  and then a Pokémon goes out of control somewhere (the red Gyarados, Legends: Z-A's rogue Megas,
//  Galar's wild Dynamax, Paldea's Titans). The rules are in DefenseRules.swift, the
//  game in GameStore+Defense.swift, the scenes in DefenseScene.swift.
//
//  Lines can say {you} ("Gym Leader Kizz"), {name} ("Kizz"), {gym} (your gym's name)
//  and {place}. They fit the DS text box: 110 letters at most (tested).
//

import Foundation

// MARK: - People

/// Who comes to ask for your help (a Showdown trainer sprite).
nonisolated struct DefenseCaller: Sendable, Equatable {
    let name: String
    let sprite: String
}

/// An evil team's admin or boss.
nonisolated struct VillainFigure: Sendable, Equatable {
    let id: String
    let name: String
    /// "Rocket Executive", "Team Rocket Boss".
    let title: String
    let sprite: String
    /// Their type (their special move in battle, see DynamaxRules.signature).
    let type: String
    let roster: [Int]
    /// Before the battle.
    let intro: [String]
    /// When you beat them.
    let defeat: String
}

/// The grunts' look: their title, sprites and Pokémon.
nonisolated struct GruntLook: Sendable, Equatable {
    /// "Team Rocket Grunt".
    let title: String
    let sprites: [String]
    let names: [String]
    let pool: [Int]
    let intro: [String]
    let defeat: [String]
}

nonisolated struct VillainTeam: Sendable, Equatable, Identifiable {
    let id: String
    /// "Team Rocket".
    let name: String
    /// The team's colour (its alarms and tags).
    let color: UInt
    let grunts: GruntLook
    let admins: [VillainFigure]
    let boss: VillainFigure
}

// MARK: - What happens

/// One battle of a chapter.
nonisolated enum ThreatFoe: Sendable, Equatable {
    case grunt
    case admin(Int)
    case boss
}

/// One chapter of an evil team's plan: where, who calls you, and who's there.
nonisolated struct ThreatChapter: Sendable, Equatable, Identifiable {
    let id: String
    let team: String
    let place: String
    /// The place's battle background (Showdown art, see GymBackdropArt).
    let art: String
    /// How far down the picture the scene looks.
    var focus: Double = 0.4
    /// Night falls on the place while it's in danger.
    var night = false
    let caller: DefenseCaller
    /// The news when it starts ("Team Rocket broke into a house in Cerulean City.").
    let deed: String
    /// What the caller says when they find you.
    let plea: [String]
    let foes: [ThreatFoe]
    /// Grunts of another look than the team's (Galar's Team Yell).
    var grunts: GruntLook? = nil
    /// What the caller says once it's over.
    let thanks: [String]
}

/// What an admin or the boss says in one story (their own intro and defeat are the
/// ones of their team's first story).
nonisolated struct FigureLines: Sendable, Equatable {
    let intro: [String]
    let defeat: String
}

/// One of an evil team's stories: a title of its own and three chapters that build up
/// to its climax (grunts, then an admin, then an admin and the boss). No story is
/// harder than another or comes "after" another: they're things that happen. Once one
/// ends, things calm down, and the next one starts small again.
nonisolated struct ThreatArc: Sendable, Equatable, Identifiable {
    let id: String
    let team: String
    /// "The Silph Co. takeover".
    let title: String
    /// The last page once the boss is beaten.
    let ending: String
    /// What the admins and the boss say in this story, by their id.
    var lines: [String: FigureLines] = [:]
    let chapters: [ThreatChapter]

    /// Who you face in it, as they first show up: the grunts, the admins, the boss.
    var cast: [ThreatFoe] {
        var cast: [ThreatFoe] = []
        for foe in chapters.flatMap(\.foes) where !cast.contains(foe) { cast.append(foe) }
        return cast
    }
}

/// How a Pokémon is out of control.
nonisolated enum RogueKind: String, Sendable, Equatable {
    /// Furious (the red Gyarados): a red aura.
    case rage
    /// In the way, asleep or hiding, until you wake it.
    case blocking
    /// Hisui's frenzied nobles, come back through a space-time distortion.
    case frenzy
    /// Legends: Z-A's rogue Mega Evolutions: it Mega Evolves in the battle.
    case rogueMega
    /// Galar's wild Dynamax: it Dynamaxes in the battle.
    case dynamax
    /// Paldea's Titans: huge, and much stronger than they look.
    case titan

    /// Extra training in its battle (see BattleStats.compute).
    var training: Double {
        switch self {
        case .rage: 0.35
        case .blocking: 0.25
        case .frenzy: 0.4
        case .rogueMega: 0.3
        case .dynamax: 0.2
        case .titan: 0.6
        }
    }

    /// Its aura in the scenes and in battle.
    var aura: UInt {
        switch self {
        case .rage: 0xFF3B2F
        case .blocking: 0x9FB4D8
        case .frenzy: 0xFFB13B
        case .rogueMega: 0xB04CFF
        case .dynamax: 0xFF2E63
        case .titan: 0xFFD54A
        }
    }

    /// "rogue Mega", "Titan"…, for news.
    var label: String {
        switch self {
        case .rage: "raging"
        case .blocking: "stubborn"
        case .frenzy: "frenzied"
        case .rogueMega: "rogue"
        case .dynamax: "Dynamax"
        case .titan: "Titan"
        }
    }
}

/// A Pokémon out of control somewhere in the region.
nonisolated struct RogueThreat: Sendable, Equatable, Identifiable {
    let id: String
    let speciesID: Int
    /// "the red Gyarados".
    let name: String
    /// Its species' name ("Sudowoodo", when people only saw "the odd tree").
    let species: String
    let kind: RogueKind
    /// The red Gyarados is shiny.
    var shiny = false
    let place: String
    let art: String
    var focus: Double = 0.4
    var night = false
    let caller: DefenseCaller
    let deed: String
    let plea: [String]
    /// Once it's calm.
    let calmed: String
}

/// Everything that can threaten one region.
nonisolated struct RegionThreats: Sendable {
    let region: GymRegion
    /// One team, or two (Hoenn: Magma and Aqua).
    let teams: [VillainTeam]
    /// The region's stories, in the order they first come (Hoenn: Magma's, then Aqua's…).
    let arcs: [ThreatArc]
    let rogues: [RogueThreat]

    func team(_ id: String) -> VillainTeam? { teams.first { $0.id == id } }

    var chapters: [ThreatChapter] { arcs.flatMap(\.chapters) }
}

// MARK: - The catalog

nonisolated enum DefenseCatalog {
    static func threats(_ region: GymRegion) -> RegionThreats {
        switch region {
        case .kanto: kanto
        case .johto: johto
        case .hoenn: hoenn
        case .sinnoh: sinnoh
        case .unova: unova
        case .kalos: kalos
        case .galar: galar
        case .paldea: paldea
        }
    }

    static let allArcs: [ThreatArc] = GymRegion.allCases.flatMap { threats($0).arcs }
    static var allChapters: [ThreatChapter] { allArcs.flatMap(\.chapters) }
    static var allRogues: [RogueThreat] { GymRegion.allCases.flatMap { threats($0).rogues } }

    private static let arcByChapter: [String: ThreatArc] = Dictionary(
        allArcs.flatMap { arc in arc.chapters.map { ($0.id, arc) } }, uniquingKeysWith: { first, _ in first })

    static func chapter(_ id: String) -> ThreatChapter? { arcByChapter[id]?.chapters.first { $0.id == id } }
    /// The story a chapter belongs to.
    static func arc(ofChapter id: String) -> ThreatArc? { arcByChapter[id] }
    static func rogue(_ id: String) -> RogueThreat? { allRogues.first { $0.id == id } }

    /// People of the town, scared and then cheering (Showdown trainer sprites).
    static let townsfolk = ["youngster-gen4", "lass-gen4", "pokekid", "gentleman", "schoolkid", "beauty",
                            "pokefan", "pokefanf", "worker", "lady", "backpacker"]

    // MARK: Kanto: Team Rocket

    private static let rocketGrunts = GruntLook(
        title: "Team Rocket Grunt", sprites: ["rocketgrunt", "rocketgruntf"],
        names: ["Kyle", "Dina", "Rocco", "Jessa", "Brett", "Lina"],
        pool: [20, 24, 42, 89, 97, 105, 110, 169, 229, 28],
        intro: ["This is Team Rocket business. A League trainer has no say here!",
                "You think a title scares Team Rocket? Think again!",
                "Hand over your Pokémon and nobody gets hurt!"],
        defeat: ["Ugh… The boss is going to hear about this!",
                 "Team Rocket never forgets a face. Remember that!",
                 "Fine, fine! I'm leaving! Don't follow me!"])

    private static let kanto = RegionThreats(
        region: .kanto,
        teams: [VillainTeam(
            id: "rocket", name: "Team Rocket", color: 0xD8343C, grunts: rocketGrunts,
            admins: [
                VillainFigure(id: "petrel", name: "Petrel", title: "Rocket Executive", sprite: "petrel", type: "poison",
                              roster: [110, 42, 20, 89],
                              intro: ["Petrel: Game Corner tokens make Team Rocket rich, and you want to close the place?",
                                      "Petrel: The boss told me to keep pests away. You look like a pest to me."],
                              defeat: "Petrel: Tch! Take the hideout, then. The boss is already gone."),
                VillainFigure(id: "ariana", name: "Ariana", title: "Rocket Executive", sprite: "ariana", type: "poison",
                              roster: [24, 45, 430, 229],
                              intro: ["Ariana: Silph Co. belongs to Team Rocket now. Every floor, every Master Ball.",
                                      "Ariana: Go home, little League trainer. This is no place for you."],
                              defeat: "Ariana: Impossible… Giovanni will finish what I couldn't."),
                VillainFigure(id: "proton-kanto", name: "Proton", title: "Rocket Executive", sprite: "proton",
                              type: "poison", roster: [42, 110, 89, 169],
                              intro: ["Proton: They call me the scariest guy in Team Rocket. Want to find out why?"],
                              defeat: "Proton: Tch. Fine. You win this round."),
                VillainFigure(id: "archer-kanto", name: "Archer", title: "Rocket Executive", sprite: "archer",
                              type: "dark", roster: [229, 110, 169, 430],
                              intro: ["Archer: Team Rocket's business is none of the League's concern."],
                              defeat: "Archer: … Impressive. The boss will want to hear about you."),
            ],
            boss: VillainFigure(id: "giovanni", name: "Giovanni", title: "Team Rocket Boss", sprite: "giovanni", type: "ground",
                                roster: [53, 34, 31, 51, 115, 464],
                                intro: ["Giovanni: So you're the trainer the people of Kanto call for.",
                                        "Giovanni: Pokémon are tools for making money. Let me show you how it's done."],
                                defeat: "Giovanni: What a battle… Team Rocket disbands today. But we will meet again."))],
        arcs: [ThreatArc(
            id: "kanto-rocket-silph", team: "rocket", title: "The Silph Co. takeover",
            ending: "Team Rocket scattered into the night. Kanto can breathe again, for now.",
            chapters: [
            ThreatChapter(id: "kanto-rocket-1", team: "rocket", place: "Cerulean City", art: "fx/bg-city.png", focus: 0.45,
                          caller: DefenseCaller(name: "Policeman Dale", sprite: "policeman-gen4"),
                          deed: "Team Rocket broke into a house in Cerulean City.",
                          plea: ["{you}! Thank goodness you came!",
                                 "Team Rocket broke into a house here in Cerulean City and took the family's TM.",
                                 "They're still on the street out back. Please, stop them before they get away!"],
                          foes: [.grunt, .grunt],
                          thanks: ["You got the TM back! The family is waiting at the door to thank you.",
                                   "Cerulean City sleeps easy tonight, {name}. People will remember this."]),
            ThreatChapter(id: "kanto-rocket-2", team: "rocket", place: "Celadon City", art: "fx/bg-city.png", focus: 0.3,
                          night: true,
                          caller: DefenseCaller(name: "Clerk Mina", sprite: "clerk"),
                          deed: "Team Rocket has a hideout under the Celadon Game Corner.",
                          plea: ["{you}, you have to see this. There's a switch behind the poster in the Game Corner.",
                                 "It opens a stairway down to a Team Rocket hideout! They've been stealing Pokémon.",
                                 "An executive is giving the orders down there. Nobody else dares to go in."],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["The hideout is empty and every stolen Pokémon is back with its trainer.",
                                   "The Game Corner closes tonight. Celadon owes you one, {name}!"]),
            ThreatChapter(id: "kanto-rocket-3", team: "rocket", place: "Silph Co.", art: "sprites/gen6bgs/bg-darkcity.jpg",
                          focus: 0.02,
                          caller: DefenseCaller(name: "Silph Scientist Ito", sprite: "scientist"),
                          deed: "Team Rocket took over Silph Co. in Saffron City.",
                          plea: ["{you}! Team Rocket took over Silph Co. and locked the whole building!",
                                 "They want the Master Ball and the people who made it. The president is up on the 11F.",
                                 "Giovanni himself is up there. You're the only one who can face him."],
                          foes: [.admin(1), .boss],
                          thanks: ["Silph Co. is free! The president wants to shake your hand himself.",
                                   "Saffron City is cheering for you, {name}. Kanto is safe again."]),
        ])] + kantoStories,
        rogues: [
            RogueThreat(id: "kanto-snorlax", speciesID: 143, name: "the sleeping Snorlax", species: "Snorlax", kind: .blocking,
                        place: "Route 12", art: "fx/bg-route.png", focus: 0.45,
                        caller: DefenseCaller(name: "Hiker Rod", sprite: "hiker"),
                        deed: "A huge Snorlax fell asleep on Route 12, blocking the way to Lavender.",
                        plea: ["{you}! A Snorlax fell asleep on Route 12 days ago. It's as big as a house!",
                               "Nobody can get to Lavender Town. If you wake it up, it'll be grumpy, so be ready!"],
                        calmed: "Snorlax yawned and sat up. It doesn't look angry any more, just hungry."),
            RogueThreat(id: "kanto-electabuzz", speciesID: 125, name: "the wild Electabuzz", species: "Electabuzz", kind: .rage,
                        place: "the Power Plant", art: "fx/bg-thunderplains.png", focus: 0.35, night: true,
                        caller: DefenseCaller(name: "Worker Sam", sprite: "worker"),
                        deed: "A wild Electabuzz is draining the Power Plant, and Vermilion is dark.",
                        plea: ["{you}, the lights went out in all of Vermilion City!",
                               "A wild Electabuzz got into the Power Plant and it's eating every spark. It's furious!"],
                        calmed: "Electabuzz let go of the cables. The lights of Vermilion City are coming back on."),
            RogueThreat(id: "kanto-tauros", speciesID: 128, name: "the raging Tauros", species: "Tauros", kind: .rage,
                        place: "the Safari Zone", art: "fx/bg-meadow.png", focus: 0.45,
                        caller: DefenseCaller(name: "Janine", sprite: "janine"),
                        deed: "A raging Tauros broke out of the Safari Zone near Fuchsia City.",
                        plea: ["{you}! A Tauros broke through the Safari Zone fence, and it's charging at everything!",
                               "Its tails are whipping like mad. My father would know what to do, but he's away. Please!"],
                        calmed: "Tauros stops pawing the ground and snorts. It's calm enough to walk back on its own."),
            RogueThreat(id: "kanto-onix", speciesID: 95, name: "the raging Onix", species: "Onix", kind: .rage,
                        place: "Rock Tunnel", art: "fx/bg-earthycave.png", focus: 0.4, night: true,
                        caller: DefenseCaller(name: "Hiker Lenny", sprite: "hiker-gen4"),
                        deed: "A raging Onix is smashing the walls of Rock Tunnel.",
                        plea: ["{you}, an Onix is thrashing around in Rock Tunnel. The whole cave is shaking!",
                               "Rocks keep falling on the path to Lavender Town. Somebody's going to get hurt!"],
                        calmed: "Onix curls up in a long, quiet coil. The rocks stop falling."),
            RogueThreat(id: "kanto-arcanine", speciesID: 59, name: "the wild Arcanine", species: "Arcanine", kind: .rage,
                        place: "Cinnabar Volcano", art: "fx/bg-volcanocave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Firebreather Otis", sprite: "firebreather"),
                        deed: "A wild Arcanine is setting fires on Cinnabar Volcano.",
                        plea: ["{you}! A wild Arcanine is running across the volcano on Cinnabar Island, setting fires!",
                               "It's so fast, nobody can get close. I breathe fire for a living, and even I'm scared!"],
                        calmed: "Arcanine lies down and pants. Its fur is still warm, but its eyes are gentle now."),
        ])

    // MARK: Johto: Team Rocket returns

    private static let johto = RegionThreats(
        region: .johto,
        teams: [VillainTeam(
            id: "rocket-johto", name: "Team Rocket", color: 0xD8343C, grunts: rocketGrunts,
            admins: [
                VillainFigure(id: "proton", name: "Proton", title: "Rocket Executive", sprite: "proton", type: "poison",
                              roster: [42, 110, 89, 169],
                              intro: ["Proton: They call me the scariest guy in Team Rocket. Want to find out why?",
                                      "Proton: Our radio waves make Pokémon angry. Isn't that something?"],
                              defeat: "Proton: Fine, shut off the radio. We still have the Radio Tower."),
                VillainFigure(id: "ariana-johto", name: "Ariana", title: "Rocket Executive", sprite: "ariana",
                              type: "poison", roster: [24, 45, 430, 229],
                              intro: ["Ariana: The Radio Tower is ours. Soon all of Johto will hear Giovanni's call.",
                                      "Ariana: And you'd stop us? Don't make me laugh."],
                              defeat: "Ariana: Archer is waiting for you upstairs. He won't be so gentle."),
                VillainFigure(id: "petrel-johto", name: "Petrel", title: "Rocket Executive", sprite: "petrel",
                              type: "poison", roster: [110, 42, 20, 89],
                              intro: ["Petrel: Ha! I'm a master of disguise. You didn't even know it was me!"],
                              defeat: "Petrel: Tch! Fine. Archer will deal with you."),
            ],
            boss: VillainFigure(id: "archer", name: "Archer", title: "Rocket Executive", sprite: "archer", type: "dark",
                                roster: [229, 110, 169, 430, 24, 89],
                                intro: ["Archer: Three years we waited for Giovanni to come back.",
                                        "Archer: Today we call him over the radio, and nobody will stop us. Not even you."],
                                defeat: "Archer: We couldn't do it… Fall back, all of you! Team Rocket will rise again."))],
        arcs: [ThreatArc(
            id: "johto-rocket-radio", team: "rocket-johto", title: "The Radio Tower",
            ending: "The radio plays music again. Team Rocket ran off before Giovanni ever heard them.",
            chapters: [
            ThreatChapter(id: "johto-rocket-1", team: "rocket-johto", place: "Slowpoke Well", art: "fx/bg-dampcave.png",
                          focus: 0.4,
                          caller: DefenseCaller(name: "Kurt", sprite: "kurt"),
                          deed: "Team Rocket is cutting off Slowpoke's tails in Azalea Town.",
                          plea: ["{you}! Team Rocket is down in the Slowpoke Well, cutting off Slowpoke's tails to sell!",
                                 "I went down myself and fell and hurt my back. Please, go in my place!"],
                          foes: [.grunt, .grunt],
                          thanks: ["The Slowpoke are safe, and Team Rocket ran out of Azalea Town.",
                                   "Ow, my back… Thank you, {name}. Come by later and I'll make you some Poké Balls."]),
            ThreatChapter(id: "johto-rocket-2", team: "rocket-johto", place: "Mahogany Town",
                          art: "fx/bg-earthycave.png", focus: 0.45,
                          caller: DefenseCaller(name: "Hiker Russell", sprite: "hiker"),
                          deed: "A strange signal from Mahogany Town is making Pokémon angry.",
                          plea: ["{you}, something's wrong. The Magikarp in the Lake of Rage are evolving and going wild.",
                                 "The signal comes from under the souvenir shop in Mahogany Town. It's a Rocket hideout!",
                                 "There's an executive down there with the machine. Please, shut it off!"],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["The machine is off and the Lake of Rage is calm again.",
                                   "The fishermen can't believe it. You did it, {name}!"]),
            ThreatChapter(id: "johto-rocket-3", team: "rocket-johto", place: "Goldenrod Radio Tower",
                          art: "sprites/gen6bgs/bg-darkcity.jpg", focus: 0.02,
                          caller: DefenseCaller(name: "The Director", sprite: "gentleman"),
                          deed: "Team Rocket took over the Radio Tower in Goldenrod City.",
                          plea: ["{you}… They locked me out of my own Radio Tower!",
                                 "Team Rocket wants to call Giovanni back over the radio. Every station in Johto!",
                                 "Their executives are up on the top floor. Please, give us back the Radio Tower!"],
                          foes: [.admin(1), .boss],
                          thanks: ["The Radio Tower is back on the air, and the first thing it says is your name.",
                                   "All of Goldenrod City is out on the street, {name}. Johto is safe again!"]),
        ])] + johtoStories,
        rogues: [
            RogueThreat(id: "johto-red-gyarados", speciesID: 130, name: "the red Gyarados", species: "Gyarados", kind: .rage, shiny: true,
                        place: "the Lake of Rage", art: "fx/bg-beach.png", focus: 0.35, night: true,
                        caller: DefenseCaller(name: "Fisherman Hal", sprite: "sailor"),
                        deed: "A red Gyarados is raging in the Lake of Rage.",
                        plea: ["{you}! There's a Gyarados in the Lake of Rage, and it's red! Bright red!",
                               "It's thrashing so hard the waves reach the town. Nobody dares go near it."],
                        calmed: "The red Gyarados stopped thrashing. It's floating quietly, watching you."),
            RogueThreat(id: "johto-sudowoodo", speciesID: 185, name: "the odd tree", species: "Sudowoodo", kind: .blocking,
                        place: "Route 36", art: "fx/bg-forest.png", focus: 0.5,
                        caller: DefenseCaller(name: "Aroma Lady Fran", sprite: "aromalady"),
                        deed: "An odd tree that wiggles is blocking Route 36.",
                        plea: ["{you}, there's an odd tree on Route 36. It wasn't there yesterday!",
                               "When you get close it wiggles. Could you give it some water? It might be a Pokémon!"],
                        calmed: "Sudowoodo stopped pretending to be a tree. It looks a little embarrassed."),
            RogueThreat(id: "johto-miltank", speciesID: 241, name: "the charging Miltank", species: "Miltank", kind: .rage,
                        place: "Moomoo Farm", art: "sprites/gen6bgs/bg-meadow.jpg", focus: 0.45,
                        caller: DefenseCaller(name: "Picnicker Cara", sprite: "picnicker"),
                        deed: "A Miltank is charging around Moomoo Farm.",
                        plea: ["{you}! One of the Miltank at Moomoo Farm is charging at everyone who comes near!",
                               "Something scared her, and now she won't stop. Please, calm her before she gets hurt!"],
                        calmed: "Miltank stops and moos softly. She lets you scratch her ear, then walks back to the barn."),
            RogueThreat(id: "johto-ursaring", speciesID: 217, name: "the raging Ursaring", species: "Ursaring", kind: .rage,
                        place: "Mt. Silver", art: "fx/bg-mountain.png", focus: 0.4, night: true,
                        caller: DefenseCaller(name: "Ace Trainer Kay", sprite: "acetrainer-gen4dp"),
                        deed: "A raging Ursaring came down from Mt. Silver.",
                        plea: ["{you}, a huge Ursaring came down from Mt. Silver. It's tearing up the trail!",
                               "Even the trainers who train up there turned back. It needs someone really strong."],
                        calmed: "Ursaring sniffs the air, sits down heavily and starts licking honey off its paw."),
            RogueThreat(id: "johto-lapras", speciesID: 131, name: "the singing Lapras", species: "Lapras", kind: .blocking,
                        place: "Union Cave", art: "fx/bg-dampcave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Ruin Maniac Jo", sprite: "ruinmaniac"),
                        deed: "A Lapras won't leave the underground lake of Union Cave.",
                        plea: ["{you}, a Lapras is singing on the underground lake of Union Cave, and it won't leave.",
                               "Its song echoes so loud the Zubat are going crazy. Maybe it'll listen to a strong trainer."],
                        calmed: "Lapras stops singing and looks at you with big, gentle eyes."),
        ])

    // MARK: Hoenn: Team Magma and Team Aqua

    private static let hoenn = RegionThreats(
        region: .hoenn,
        teams: [
            VillainTeam(
                id: "magma", name: "Team Magma", color: 0xD0462E,
                grunts: GruntLook(title: "Team Magma Grunt", sprites: ["magmagrunt", "magmagruntf"],
                                  names: ["Ash", "Cinder", "Blaze", "Ember", "Flint", "Coal"],
                                  pool: [262, 323, 42, 219, 324, 343, 322],
                                  intro: ["Team Magma will expand the land! Your League can't stop us!",
                                          "More land for people and Pokémon! Stay out of our way!"],
                                  defeat: ["Hot, hot, hot! I'm getting out of here!",
                                           "Maxie will be furious… Fine, I'm leaving!"]),
                admins: [
                    VillainFigure(id: "tabitha", name: "Tabitha", title: "Magma Admin", sprite: "tabitha", type: "fire",
                                  roster: [323, 262, 42, 324],
                                  intro: ["Tabitha: Hehehe! The meteorite goes into the volcano and the land grows!",
                                          "Tabitha: Nobody passes while I guard the summit."],
                                  defeat: "Tabitha: Hehe… Maxie already has what he needs. You're too late."),
                    VillainFigure(id: "courtney", name: "Courtney", title: "Magma Admin", sprite: "courtney",
                                  type: "ground", roster: [323, 344, 219, 262],
                                  intro: ["Courtney: … Leader Maxie said to analyze you. Analysis: you're in the way.",
                                          "Courtney: … I'll remove you."],
                                  defeat: "Courtney: … Leader Maxie… I'm sorry."),
                ],
                boss: VillainFigure(id: "maxie", name: "Maxie", title: "Team Magma Leader", sprite: "maxie-gen3",
                                    type: "fire", roster: [262, 169, 344, 324, 219, 323],
                                    intro: ["Maxie: People need more land. That is all Team Magma has ever wanted.",
                                            "Maxie: You protect this region? Then you'll understand. Or you'll fall."],
                                    defeat: "Maxie: Perhaps I was wrong… Perhaps the land is fine as it is. Team Magma, withdraw.")),
            VillainTeam(
                id: "aqua", name: "Team Aqua", color: 0x2F6FD6,
                grunts: GruntLook(title: "Team Aqua Grunt", sprites: ["aquagrunt", "aquagruntf"],
                                  names: ["Wade", "Marina", "Brook", "Coral", "Reef", "Gil"],
                                  pool: [262, 319, 42, 73, 320, 318, 261],
                                  intro: ["Team Aqua will expand the sea! Out of our way, landlubber!",
                                          "The sea is the mother of all life! You wouldn't get it!"],
                                  defeat: ["Glub… Archie won't like this one bit!",
                                           "I'm swimming out of here! You haven't seen the last of Team Aqua!"]),
                admins: [
                    VillainFigure(id: "matt", name: "Matt", title: "Aqua Admin", sprite: "matt", type: "water",
                                  roster: [319, 262, 73, 321],
                                  intro: ["Matt: Hoo-hah! You're strong? Then let's go all out! Hoo-hah!",
                                          "Matt: The museum's submarine parts are ours! Unless you can stop me!"],
                                  defeat: "Matt: Hoo-hah! That was great! But the boss is already on his way!"),
                    VillainFigure(id: "shelly", name: "Shelly", title: "Aqua Admin", sprite: "shelly", type: "water",
                                  roster: [319, 262, 130, 73],
                                  intro: ["Shelly: Ahahaha! A League trainer, here? This is our hideout, sweetie.",
                                          "Shelly: Archie has the submarine. You'll never reach him."],
                                  defeat: "Shelly: Ahaha… you're tough. Archie will want to meet you."),
                ],
                boss: VillainFigure(id: "archie", name: "Archie", title: "Team Aqua Leader", sprite: "archie-gen3",
                                    type: "water", roster: [262, 169, 89, 73, 321, 319],
                                    intro: ["Archie: Hah! The sea made all life. We'll give the world back to it!",
                                            "Archie: You came all this way to stop me? Then show me what you've got!"],
                                    defeat: "Archie: Bwahaha… you won fair and square. Team Aqua, pull out! The sea can rest.")),
        ],
        arcs: [
            ThreatArc(id: "hoenn-magma-meteorite", team: "magma", title: "The stolen meteorite",
                      ending: "Team Magma ran off, and the land stays as it is. Hoenn is safe for now.",
                      chapters: [
                ThreatChapter(id: "hoenn-magma-1", team: "magma", place: "Meteor Falls", art: "fx/bg-earthycave.png",
                              focus: 0.4,
                              caller: DefenseCaller(name: "Professor Cozmo", sprite: "scientist"),
                              deed: "Team Magma stole Professor Cozmo's meteorite at Meteor Falls.",
                              plea: ["{you}! Team Magma took my meteorite! I was studying it at Meteor Falls.",
                                     "They want to throw it into Mt. Chimney. Please, catch them inside the falls!"],
                              foes: [.grunt, .grunt],
                              thanks: ["My meteorite! You brought it back, {name}. Science thanks you!",
                                       "Fallarbor Town is talking about nothing else. Thank you!"]),
                ThreatChapter(id: "hoenn-magma-2", team: "magma", place: "Mt. Chimney", art: "fx/bg-mountain.png",
                              focus: 0.35,
                              caller: DefenseCaller(name: "Hiker Clark", sprite: "hiker"),
                              deed: "Team Magma is on the summit of Mt. Chimney with a strange machine.",
                              plea: ["{you}, Team Magma took the cable car and set up a machine on the summit.",
                                     "The ground is shaking! If that volcano erupts, Lavaridge Town is in danger!"],
                              foes: [.grunt, .grunt, .admin(0)],
                              thanks: ["The machine is off and Mt. Chimney is quiet again.",
                                       "Lavaridge Town's hot springs are open, and the first bath is on them, {name}!"]),
                ThreatChapter(id: "hoenn-magma-3", team: "magma", place: "Magma Hideout",
                              art: "fx/bg-volcanocave.png", focus: 0.4,
                              caller: DefenseCaller(name: "Professor Birch", sprite: "birch"),
                              deed: "Team Magma is waking something deep inside the Magma Hideout.",
                              plea: ["{you}! Team Magma dug a hideout into Jagged Pass, inside the volcano!",
                                     "Maxie is down there trying to make the land grow. Hoenn could dry up!",
                                     "You're the only one strong enough. Please, stop him!"],
                              foes: [.admin(1), .boss],
                              thanks: ["The rain is back, and Hoenn is just as it should be. Thanks to you.",
                                       "Team Magma ran off. I'll write about this in my research, {name}!"]),
            ]),
            ThreatArc(id: "hoenn-aqua-devon", team: "aqua", title: "The Devon Goods",
                      ending: "Team Aqua sailed away, and the sea is calm again. Hoenn is safe for now.",
                      chapters: [
                ThreatChapter(id: "hoenn-aqua-1", team: "aqua", place: "Rusturf Tunnel", art: "fx/bg-dampcave.png",
                              focus: 0.4,
                              caller: DefenseCaller(name: "Devon Researcher", sprite: "scientist"),
                              deed: "Team Aqua stole the Devon Goods and ran into Rusturf Tunnel.",
                              plea: ["{you}! Team Aqua stole the Devon Goods from our lab in Rustboro!",
                                     "They ran into Rusturf Tunnel. If those parts leave Hoenn, we're ruined!"],
                              foes: [.grunt, .grunt],
                              thanks: ["The Devon Goods! Mr. Stone will be so relieved.",
                                       "Devon Corporation won't forget this, {name}."]),
                ThreatChapter(id: "hoenn-aqua-2", team: "aqua", place: "Slateport City", art: "fx/bg-beach.png",
                              focus: 0.35,
                              caller: DefenseCaller(name: "Captain Stern", sprite: "sailor"),
                              deed: "Team Aqua stormed the Oceanic Museum in Slateport City.",
                              plea: ["{you}! Team Aqua is in the Oceanic Museum, and they want my submarine parts!",
                                     "They've got the whole second floor. Please, get them out before they take it all!"],
                              foes: [.grunt, .grunt, .admin(0)],
                              thanks: ["The museum is safe and so are my parts. Thank you, {name}!",
                                       "Slateport's market is throwing you a party tonight!"]),
                ThreatChapter(id: "hoenn-aqua-3", team: "aqua", place: "Aqua Hideout", art: "fx/bg-deepsea.png",
                              focus: 0.4,
                              caller: DefenseCaller(name: "Mr. Stone", sprite: "mrstone"),
                              deed: "Team Aqua is getting ready to flood Hoenn from their hideout in Lilycove.",
                              plea: ["{you}, Team Aqua stole Captain Stern's submarine. They're going to the sea floor.",
                                     "Archie wants the sea to cover everything. Hoenn would drown!",
                                     "Their hideout is in Lilycove. Please, it has to be you."],
                              foes: [.admin(1), .boss],
                              thanks: ["The sun came out over Lilycove. Hoenn is safe, {name}.",
                                       "Team Aqua ran off. Devon will help you however we can."]),
            ]),
        ] + hoennStories,
        rogues: [
            RogueThreat(id: "hoenn-kecleon", speciesID: 352, name: "the invisible Pokémon", species: "Kecleon", kind: .blocking,
                        place: "Route 120", art: "fx/bg-forest.png", focus: 0.45,
                        caller: DefenseCaller(name: "Steven", sprite: "steven"),
                        deed: "Something invisible is blocking the bridge on Route 120.",
                        plea: ["{you}, something invisible is blocking the bridge on Route 120.",
                               "I lent you my Devon Scope. Look through it and wake whatever is hiding there!"],
                        calmed: "Kecleon stopped hiding. It looks at you, curious, its colors changing."),
            RogueThreat(id: "hoenn-salamence", speciesID: 373, name: "the raging Salamence", species: "Salamence", kind: .rage,
                        place: "Meteor Falls", art: "fx/bg-mountain.png", focus: 0.25,
                        caller: DefenseCaller(name: "Dragon Tamer Ash", sprite: "hiker"),
                        deed: "A raging Salamence is burning the trees over Meteor Falls.",
                        plea: ["{you}! A Salamence came out of Meteor Falls and it won't stop breathing fire!",
                               "It's setting the trees on Route 114 alight. Please, hurry!"],
                        calmed: "Salamence landed and folded its wings. Its eyes aren't angry any more."),
            RogueThreat(id: "hoenn-wailord", speciesID: 321, name: "the stranded Wailord", species: "Wailord", kind: .blocking,
                        place: "Pacifidlog Town", art: "sprites/gen6bgs/bg-orassea.jpg", focus: 0.45,
                        caller: DefenseCaller(name: "Swimmer Dana", sprite: "swimmerf-gen4"),
                        deed: "A huge Wailord is stuck in the shallows by Pacifidlog Town.",
                        plea: ["{you}! A Wailord got stuck in the shallows by Pacifidlog Town, and it's blocking the currents.",
                               "Pacifidlog floats on logs, and the whole town is drifting away! Please, help it move."],
                        calmed: "Wailord blows a great spout of water and slides back into the deep sea."),
            RogueThreat(id: "hoenn-aggron", speciesID: 306, name: "the raging Aggron", species: "Aggron", kind: .rage,
                        place: "Granite Cave", art: "fx/bg-earthycave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Brawly", sprite: "brawly"),
                        deed: "A raging Aggron is ramming the walls of Granite Cave.",
                        plea: ["{you}! An Aggron in Granite Cave is ramming the walls, and the cave is coming down!",
                               "It thinks we came to dig up its mountain. Whoa, it hits hard! Let's calm it down together."],
                        calmed: "Aggron gives a low rumble and turns back to guard its mountain. No more ramming."),
            RogueThreat(id: "hoenn-camerupt", speciesID: 323, name: "the erupting Camerupt", species: "Camerupt", kind: .rage,
                        place: "Jagged Pass", art: "fx/bg-mountain.png", focus: 0.45,
                        caller: DefenseCaller(name: "Kindler Axle", sprite: "kindler-gen3"),
                        deed: "A raging Camerupt is spitting lava along Jagged Pass.",
                        plea: ["{you}, a Camerupt is erupting on Jagged Pass! Its humps are spitting lava everywhere!",
                               "The path down from Mt. Chimney is on fire. Please, calm it before it reaches Lavaridge!"],
                        calmed: "The smoke from Camerupt's humps thins out. It yawns and sits down on the warm rocks."),
        ])

    // MARK: Sinnoh: Team Galactic

    private static let sinnoh = RegionThreats(
        region: .sinnoh,
        teams: [VillainTeam(
            id: "galactic", name: "Team Galactic", color: 0x48B8C4,
            grunts: GruntLook(title: "Team Galactic Grunt", sprites: ["galacticgrunt", "galacticgruntf"],
                              names: ["Orion", "Vega", "Nova", "Altair", "Lyra", "Rigel"],
                              pool: [435, 432, 42, 454, 437, 430, 434],
                              intro: ["Team Galactic is building a new world. You won't be in it!",
                                      "The boss's plan is bigger than your whole League!"],
                              defeat: ["Our new world… we'll get there anyway!",
                                       "I'm out of here. Galactic HQ will hear about you!"]),
            admins: [
                VillainFigure(id: "jupiter", name: "Jupiter", title: "Galactic Commander", sprite: "jupiter",
                              type: "poison", roster: [435, 169, 437, 432],
                              intro: ["Jupiter: The Eterna Building is ours, and so is the statue's secret.",
                                      "Jupiter: You protect Sinnoh? Funny. Sinnoh won't exist much longer."],
                              defeat: "Jupiter: Hmph. Go ahead, win here. Cyrus already has what he needs."),
                VillainFigure(id: "saturn", name: "Saturn", title: "Galactic Commander", sprite: "saturn",
                              type: "poison", roster: [454, 437, 435, 169],
                              intro: ["Saturn: The boss is busy. You'll talk to me first.",
                                      "Saturn: The Red Chain is almost ready. Nothing you do can change that."],
                              defeat: "Saturn: … Go, then. Maybe you can stop him. I'm not sure I want him to win."),
                VillainFigure(id: "mars", name: "Mars", title: "Galactic Commander", sprite: "mars",
                              type: "normal", roster: [432, 437, 169, 42],
                              intro: ["Mars: Oh, a League trainer? You're cute. Now get out of Team Galactic's way."],
                              defeat: "Mars: Ugh! Losing is the worst! Fine, fine, I'm going!"),
            ],
            boss: VillainFigure(id: "cyrus", name: "Cyrus", title: "Team Galactic Boss", sprite: "cyrus", type: "dark",
                                roster: [229, 430, 169, 130, 461, 435],
                                intro: ["Cyrus: Spirit makes the world incomplete. I'll make a new one, without it.",
                                        "Cyrus: Your feelings for your Pokémon are exactly what I want to erase."],
                                defeat: "Cyrus: … Interesting. Team Galactic is yours to scatter. I'm leaving."))],
        arcs: [ThreatArc(
            id: "sinnoh-galactic-chain", team: "galactic", title: "The Red Chain",
            ending: "Team Galactic scattered, and the sky over Sinnoh is still the same sky.",
            chapters: [
            ThreatChapter(id: "sinnoh-galactic-1", team: "galactic", place: "Valley Windworks", art: "fx/bg-meadow.png",
                          focus: 0.45,
                          caller: DefenseCaller(name: "Lass Kayla", sprite: "lass-gen4"),
                          deed: "Team Galactic locked the Valley Windworks with a worker inside.",
                          plea: ["{you}! Team Galactic locked my dad inside the Valley Windworks!",
                                 "They want the electricity for something. Please, get him out!"],
                          foes: [.grunt, .grunt],
                          thanks: ["Dad's out and he's fine! Thank you, thank you, {name}!",
                                   "Floaroma Town brought you a whole basket of Honey."]),
            ThreatChapter(id: "sinnoh-galactic-2", team: "galactic", place: "Eterna City", art: "fx/bg-city.png",
                          focus: 0.4,
                          caller: DefenseCaller(name: "Professor Rowan", sprite: "rowan"),
                          deed: "Team Galactic is holding Pokémon in their building in Eterna City.",
                          plea: ["{you}. Team Galactic has taken Pokémon into their building in Eterna City.",
                                 "A commander is with them. I'm too old to go in there. You are not."],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["Every Pokémon is back with its trainer. Well done.",
                                   "Eterna City asks me to tell you: you're always welcome there, {name}."]),
            ThreatChapter(id: "sinnoh-galactic-3", team: "galactic", place: "Spear Pillar",
                          art: "sprites/gen6bgs/bg-skypillar.jpg", focus: 0.25, night: true,
                          caller: DefenseCaller(name: "Barry", sprite: "barry"),
                          deed: "Team Galactic climbed Mt. Coronet to Spear Pillar with the Red Chain.",
                          plea: ["{you}! Team Galactic went up Mt. Coronet with a red chain! I'll fine you if you're late!",
                                 "Cyrus wants to make a new world up on Spear Pillar. The sky is turning strange!",
                                 "I tried to stop them and I couldn't. You've got to do it!"],
                          foes: [.admin(1), .boss],
                          thanks: ["The sky is blue again over Mt. Coronet. You saved the whole world, {name}!",
                                   "Team Galactic ran off. Okay, okay, no fine this time!"]),
        ])] + sinnohStories,
        rogues: [
            RogueThreat(id: "sinnoh-kleavor", speciesID: 900, name: "the frenzied Kleavor", species: "Kleavor", kind: .frenzy,
                        place: "Eterna Forest", art: "fx/bg-forest.png", focus: 0.4,
                        caller: DefenseCaller(name: "Dawn", sprite: "dawn"),
                        deed: "A frenzied Kleavor came out of a space-time distortion in Eterna Forest.",
                        plea: ["{you}! A space-time distortion opened in Eterna Forest, and a Kleavor came out of it!",
                               "It's glowing gold and cutting down the trees. It's like the old stories of Hisui!"],
                        calmed: "The gold light left Kleavor. It lowers its axes and looks around, lost."),
            RogueThreat(id: "sinnoh-garchomp", speciesID: 445, name: "the raging Garchomp", species: "Garchomp", kind: .rage,
                        place: "Wayward Cave", art: "fx/bg-earthycave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Cyclist Pia", sprite: "cyclist"),
                        deed: "A raging Garchomp is tearing through Wayward Cave under Cycling Road.",
                        plea: ["{you}! Something is tearing through Wayward Cave, right under Cycling Road!",
                               "It's a Garchomp, and the whole road is shaking. Please, before the bridge falls!"],
                        calmed: "Garchomp stopped digging. It sits down with a heavy thud, calm now."),
            RogueThreat(id: "sinnoh-psyduck", speciesID: 54, name: "the dizzy Psyduck", species: "Psyduck", kind: .blocking,
                        place: "Route 210", art: "fx/bg-route.png", focus: 0.45,
                        caller: DefenseCaller(name: "Cynthia", sprite: "cynthia"),
                        deed: "Psyduck with terrible headaches are blocking Route 210.",
                        plea: ["{you}, the Psyduck on Route 210 all have terrible headaches, and they won't move an inch.",
                               "The biggest one stands in front. If it calms down, the others will follow it."],
                        calmed: "Psyduck blinks, holds its head and wanders off. The others waddle after it."),
            RogueThreat(id: "sinnoh-spiritomb", speciesID: 442, name: "the angry Spiritomb", species: "Spiritomb", kind: .rage,
                        place: "the Hallowed Tower", art: "sprites/gen6bgs/bg-darkmeadow.jpg", focus: 0.4, night: true,
                        caller: DefenseCaller(name: "Hex Maniac Luna", sprite: "hexmaniac-gen6"),
                        deed: "Something angry came out of the Hallowed Tower on Route 209.",
                        plea: ["{you}… someone cracked the Odd Keystone in the Hallowed Tower, and something came out.",
                               "It's a Spiritomb, made of 108 spirits, and every one of them is angry. Please, settle them."],
                        calmed: "The purple swirl around Spiritomb slows down. Its spirits whisper now instead of screaming."),
            RogueThreat(id: "sinnoh-abomasnow", speciesID: 460, name: "the raging Abomasnow", species: "Abomasnow", kind: .rage,
                        place: "Route 217", art: "fx/bg-icecave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Candice", sprite: "candice"),
                        deed: "A raging Abomasnow is whipping up a blizzard on Route 217.",
                        plea: ["{you}! An Abomasnow on Route 217 is making a blizzard so strong, nobody can see a thing!",
                               "Travelers are lost in the snow on the way to Snowpoint. Let's focus and calm it down!"],
                        calmed: "Abomasnow shakes the snow off its back. The blizzard turns into soft, gentle flakes."),
        ])

    // MARK: Unova: Team Plasma

    private static let unova = RegionThreats(
        region: .unova,
        teams: [VillainTeam(
            id: "plasma", name: "Team Plasma", color: 0x3E7CD8,
            grunts: GruntLook(title: "Team Plasma Grunt", sprites: ["plasmagrunt-gen5bw", "plasmagruntf"],
                              names: ["Nate", "Opal", "Bram", "Ivy", "Sven", "Thea"],
                              pool: [505, 510, 569, 560, 552, 42, 110, 89],
                              intro: ["Pokémon deserve to be free! Hand yours over to Team Plasma!",
                                      "Team Plasma will liberate every Pokémon in Unova, starting with yours!"],
                              defeat: ["You… you're good to your Pokémon. Why does that make me feel bad?",
                                       "Retreat! Retreat! Team Plasma, regroup!"]),
            admins: [
                VillainFigure(id: "zinzolin", name: "Zinzolin", title: "Seven Sage", sprite: "zinzolin", type: "ice",
                              roster: [615, 461, 614, 478],
                              intro: ["Zinzolin: Brr. Cold storage suits our purposes. The stolen Pokémon stay quiet.",
                                      "Zinzolin: And now a League trainer comes to warm things up. How tiresome."],
                              defeat: "Zinzolin: Brrr… Ghetsis will not be pleased. Not pleased at all."),
                VillainFigure(id: "colress", name: "Colress", title: "Team Plasma Scientist", sprite: "colress",
                              type: "steel", roster: [601, 462, 606, 479],
                              intro: ["Colress: I only want to know how far Pokémon can go. Will you help me find out?",
                                      "Colress: The Plasma Frigate's cannon is mine. Let's test it against you!"],
                              defeat: "Colress: Fascinating! So that is the power of trust between trainer and Pokémon."),
                VillainFigure(id: "rood", name: "Rood", title: "Seven Sage", sprite: "rood", type: "psychic",
                              roster: [528, 518, 510, 623],
                              intro: ["Rood: I serve Team Plasma, young one. I believed we were freeing Pokémon."],
                              defeat: "Rood: You love your Pokémon, and they love you back. I see it now."),
            ],
            boss: VillainFigure(id: "ghetsis", name: "Ghetsis", title: "Team Plasma Leader", sprite: "ghetsis",
                                type: "dark", roster: [563, 626, 537, 625, 604, 635],
                                intro: ["Ghetsis: Liberation was only words. I will rule Unova, and Pokémon will obey.",
                                        "Ghetsis: You are the trainer they call for? Then despair, in front of them all!"],
                                defeat: "Ghetsis: This cannot be! Team Plasma… finished? By a League trainer?!"))],
        arcs: [ThreatArc(
            id: "unova-plasma-frozen", team: "plasma", title: "The frozen city",
            ending: "The Plasma Frigate sailed away, and Unova is warming up again. For now, it's over.",
            chapters: [
            ThreatChapter(id: "unova-plasma-1", team: "plasma", place: "Nacrene City", art: "sprites/gen6bgs/bg-library.jpg",
                          focus: 0.15,
                          caller: DefenseCaller(name: "Bianca", sprite: "bianca"),
                          deed: "Team Plasma stole the Dragon Skull from the Nacrene Museum.",
                          plea: ["{you}! Oh no oh no! Team Plasma just ran out of the Nacrene Museum!",
                                 "They took the Dragon Skull! The museum people are crying. Can you catch them?"],
                          foes: [.grunt, .grunt],
                          thanks: ["The Dragon Skull is back in its case! You're amazing, {name}!",
                                   "Everyone at the museum wants a picture with you. Me too!"]),
            ThreatChapter(id: "unova-plasma-2", team: "plasma", place: "Driftveil City", art: "fx/bg-city.png",
                          focus: 0.35, night: true,
                          caller: DefenseCaller(name: "Hugh", sprite: "hugh"),
                          deed: "Team Plasma is hiding stolen Pokémon in the cold storage of Driftveil City.",
                          plea: ["{you}. Team Plasma took my little sister's Purrloin years ago. They're still at it.",
                                 "They've got stolen Pokémon in the cold storage by the docks. A Sage is with them.",
                                 "I can't do it alone. Come with me. Now!"],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["We got them all out. Every Pokémon is going home.",
                                   "… Thanks, {name}. Really. I won't forget this."]),
            ThreatChapter(id: "unova-plasma-3", team: "plasma", place: "Opelucid City", art: "fx/bg-icecave.png",
                          focus: 0.35,
                          caller: DefenseCaller(name: "Professor Juniper", sprite: "juniper"),
                          deed: "The Plasma Frigate froze Opelucid City solid.",
                          plea: ["{you}, the Plasma Frigate flew over Opelucid City and froze it solid!",
                                 "Ghetsis is aboard. He wants all of Unova frozen until it obeys him.",
                                 "People are trapped in the ice. You're our only chance!"],
                          foes: [.admin(1), .boss],
                          thanks: ["The ice is melting! Opelucid City is coming back to life.",
                                   "Team Plasma ran off. Unova owes you everything, {name}."]),
        ])] + unovaStories,
        rogues: [
            RogueThreat(id: "unova-volcarona", speciesID: 637, name: "the raging Volcarona", species: "Volcarona", kind: .rage,
                        place: "the Relic Castle", art: "fx/bg-desert.png", focus: 0.35,
                        caller: DefenseCaller(name: "Ruin Maniac Oz", sprite: "ruinmaniac"),
                        deed: "Volcarona woke up in the Relic Castle, and the desert is burning.",
                        plea: ["{you}! Something woke up deep in the Relic Castle. The sand is so hot it glows!",
                               "It's Volcarona, the sun of the desert, and it's furious. Please, calm it down!"],
                        calmed: "Volcarona folds its burning wings. The desert air is cooling down."),
            RogueThreat(id: "unova-haxorus", speciesID: 612, name: "the raging Haxorus", species: "Haxorus", kind: .rage,
                        place: "Village Bridge", art: "fx/bg-river.png", focus: 0.4,
                        caller: DefenseCaller(name: "Ranger Ana", sprite: "pokemonrangerf"),
                        deed: "A raging Haxorus is cutting through the Village Bridge.",
                        plea: ["{you}! A Haxorus is slashing at the Village Bridge. The whole village lives on it!",
                               "Its tusks cut through steel. If the bridge falls, the river takes everything."],
                        calmed: "Haxorus stops slashing and lowers its head. Its tusks shine in the sun."),
            RogueThreat(id: "unova-darmanitan", speciesID: 555, name: "the sleeping Darmanitan", species: "Darmanitan", kind: .blocking,
                        place: "the Desert Resort", art: "fx/bg-desert.png", focus: 0.45,
                        caller: DefenseCaller(name: "Backpacker Kiyo", sprite: "backpacker"),
                        deed: "A Darmanitan statue is blocking the Desert Resort. It's alive!",
                        plea: ["{you}, there's a statue in the middle of the Desert Resort road. Except it isn't a statue!",
                               "It's a Darmanitan, asleep in Zen Mode. If you wake it up, it'll be furious!"],
                        calmed: "Darmanitan stretches, yawns out a puff of flame and trots off into the dunes."),
            RogueThreat(id: "unova-bouffalant", speciesID: 626, name: "the raging Bouffalant", species: "Bouffalant", kind: .rage,
                        place: "Route 10", art: "fx/bg-route.png", focus: 0.45,
                        caller: DefenseCaller(name: "Veteran Hal", sprite: "veteran-gen4"),
                        deed: "A raging Bouffalant is charging at everyone on Route 10.",
                        plea: ["{you}! A Bouffalant is charging at everyone on Route 10, right before Victory Road!",
                               "Its afro takes any hit like a cushion. Young trainers keep bouncing right off it!"],
                        calmed: "Bouffalant snorts, shakes its huge afro and steps aside to let you pass."),
            RogueThreat(id: "unova-eelektross", speciesID: 604, name: "the raging Eelektross", species: "Eelektross", kind: .rage,
                        place: "Chargestone Cave", art: "fx/bg-thunderplains.png", focus: 0.4, night: true,
                        caller: DefenseCaller(name: "Elesa", sprite: "elesa"),
                        deed: "A raging Eelektross is shocking everyone in Chargestone Cave.",
                        plea: ["{you}, an Eelektross is loose in Chargestone Cave. The floating stones are sparking like mad!",
                               "Nobody can get through to Mistralton. It's a shocking show, and not the good kind."],
                        calmed: "Eelektross lets go of the stones and slips away into the dark. The sparks die down."),
        ])

    // MARK: Kalos: Team Flare

    private static let kalos = RegionThreats(
        region: .kalos,
        teams: [VillainTeam(
            id: "flare", name: "Team Flare", color: 0xF0582A,
            grunts: GruntLook(title: "Team Flare Grunt", sprites: ["flaregrunt", "flaregruntf"],
                              names: ["Rouge", "Blaise", "Coco", "Fleur", "Remy", "Gigi"],
                              pool: [229, 668, 454, 560, 42, 262, 510, 310],
                              intro: ["Team Flare is so stylish, isn't it? And you're so… not.",
                                      "Only Team Flare gets to live in the beautiful world. Not you!"],
                              defeat: ["Ugh, my suit is ruined! Look what you did!",
                                       "So unfashionable to lose… Retreating, très vite!"]),
            admins: [
                VillainFigure(id: "mable", name: "Mable", title: "Team Flare Scientist", sprite: "mable", type: "fire",
                              roster: [229, 668, 310, 323],
                              intro: ["Mable: The Power Plant feeds our machine. Lumiose can sit in the dark.",
                                      "Mable: Please don't touch anything. These are very expensive experiments."],
                              defeat: "Mable: Hmm. The data says I lost. The data is never wrong."),
                VillainFigure(id: "xerosic", name: "Xerosic", title: "Team Flare Scientist", sprite: "xerosic",
                              type: "poison", roster: [169, 687, 452, 454],
                              intro: ["Xerosic: Mwahaha! The ultimate weapon wakes beneath Geosenge Town!",
                                      "Xerosic: Shall we test my new gadgets on you first?"],
                              defeat: "Xerosic: Mwaha… ha. Lysandre is in the lab. He won't stop. He can't."),
                VillainFigure(id: "bryony", name: "Bryony", title: "Team Flare Scientist", sprite: "bryony",
                              type: "dark", roster: [510, 437, 310, 668],
                              intro: ["Bryony: Team Flare only wants a beautiful world. You're spoiling the view."],
                              defeat: "Bryony: How unfashionable of me, losing like that."),
            ],
            boss: VillainFigure(id: "lysandre", name: "Lysandre", title: "Team Flare Boss", sprite: "lysandre",
                                type: "fire", roster: [620, 430, 668, 625, 130, 229],
                                intro: ["Lysandre: The world is full of people who only take. I will give it back its beauty.",
                                        "Lysandre: You protect Kalos? Then you will watch it reborn, without them."],
                                defeat: "Lysandre: So my beautiful world must wait… Team Flare, fall back."))],
        arcs: [ThreatArc(
            id: "kalos-flare-weapon", team: "flare", title: "The ultimate weapon",
            ending: "Team Flare ran off, and Kalos is still beautiful. For now, it's over.",
            chapters: [
            ThreatChapter(id: "kalos-flare-1", team: "flare", place: "Glittering Cave", art: "fx/bg-earthycave.png",
                          focus: 0.4,
                          caller: DefenseCaller(name: "Trevor", sprite: "trevor"),
                          deed: "Team Flare is stealing fossils from Glittering Cave.",
                          plea: ["{you}! Men in red suits are digging up the fossils in Glittering Cave!",
                                 "They said the fossils were for some kind of machine. That can't be good!"],
                          foes: [.grunt, .grunt],
                          thanks: ["The fossils are safe! The Fossil Lab in Ambrette Town is so grateful.",
                                   "I wrote it all down in my Pokédex notes. You were incredible, {name}!"]),
            ThreatChapter(id: "kalos-flare-2", team: "flare", place: "the Kalos Power Plant",
                          art: "fx/bg-thunderplains.png", focus: 0.35, night: true,
                          caller: DefenseCaller(name: "Shauna", sprite: "shauna"),
                          deed: "Team Flare took over the Kalos Power Plant, and Lumiose City is in the dark.",
                          plea: ["{you}! The whole of Lumiose City just went dark!",
                                 "Team Flare took over the Power Plant on Route 13. They're stealing the electricity!",
                                 "A scientist is with them. Let's go, let's go!"],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["The lights of Lumiose City are back! The Prism Tower is shining again!",
                                   "Everybody in the café is talking about you, {name}!"]),
            ThreatChapter(id: "kalos-flare-3", team: "flare", place: "Geosenge Town",
                          art: "sprites/gen6bgs/bg-darkmeadow.jpg", focus: 0.12, night: true,
                          caller: DefenseCaller(name: "Professor Sycamore", sprite: "sycamore"),
                          deed: "Team Flare's ultimate weapon is rising beneath Geosenge Town.",
                          plea: ["{you}, the ground is splitting open in Geosenge Town.",
                                 "Team Flare is raising an ancient weapon from under the stones. It could end Kalos.",
                                 "Lysandre is in their secret lab. Please. Only you can reach him in time."],
                          foes: [.admin(1), .boss],
                          thanks: ["The weapon is gone, back under the earth where it belongs.",
                                   "Team Flare ran off. Kalos is still beautiful because of you, {name}."]),
        ])] + kalosStories,
        rogues: [
            RogueThreat(id: "kalos-absol", speciesID: 359, name: "the rogue Mega Absol", species: "Absol", kind: .rogueMega,
                        place: "Lumiose City", art: "sprites/gen6bgs/bg-city.jpg", focus: 0.1, night: true,
                        caller: DefenseCaller(name: "Policeman Luc", sprite: "policeman-gen7"),
                        deed: "A rogue Mega Absol is loose in the streets of Lumiose City.",
                        plea: ["{you}! A Pokémon Mega Evolved on its own in Lumiose City, with nobody to guide it!",
                               "It's an Absol, wrapped in a strange dark light. It's out of control!"],
                        calmed: "The Mega light faded. Absol is back to normal, and it's looking at you."),
            RogueThreat(id: "kalos-gengar", speciesID: 94, name: "the rogue Mega Gengar", species: "Gengar", kind: .rogueMega,
                        place: "Lumiose City", art: "sprites/gen6bgs/bg-darkcity.jpg", focus: 0.02,
                        caller: DefenseCaller(name: "Reporter Elle", sprite: "reporter"),
                        deed: "A rogue Mega Gengar is haunting the alleys of Lumiose City.",
                        plea: ["{you}! There's a rogue Mega Evolution in the alleys tonight. I saw it with my own eyes!",
                               "A Mega Gengar, laughing in the dark. People won't leave their homes."],
                        calmed: "The Mega light faded from Gengar. It grins at you, and this time it's friendly."),
            RogueThreat(id: "kalos-houndoom", speciesID: 229, name: "the rogue Mega Houndoom", species: "Houndoom", kind: .rogueMega,
                        place: "Rouge Plaza", art: "sprites/gen6bgs/bg-darkcity.jpg", focus: 0.3, night: true,
                        caller: DefenseCaller(name: "Emma", sprite: "emma"),
                        deed: "A rogue Mega Houndoom is breathing fire in Rouge Plaza.",
                        plea: ["{you}! A Houndoom Mega Evolved on its own in Rouge Plaza, and nobody's holding its stone!",
                               "It's breathing fire at the cafés. Looker says this is a job for you. Please!"],
                        calmed: "The Mega glow fades. Houndoom lowers its horns and lies down by the fountain."),
            RogueThreat(id: "kalos-ampharos", speciesID: 181, name: "the rogue Mega Ampharos", species: "Ampharos", kind: .rogueMega,
                        place: "the Prism Tower", art: "fx/bg-city.png", focus: 0.2, night: true,
                        caller: DefenseCaller(name: "Worker Remy", sprite: "worker-gen6"),
                        deed: "A rogue Mega Ampharos is draining the power of the Prism Tower.",
                        plea: ["{you}, a rogue Mega Ampharos climbed the Prism Tower! It's drinking up all the power!",
                               "Half of Lumiose is blinking on and off. Please, bring it down safely."],
                        calmed: "The light on Ampharos's tail softens, and the Prism Tower glows steady again."),
            RogueThreat(id: "kalos-pinsir", speciesID: 127, name: "the rogue Mega Pinsir", species: "Pinsir", kind: .rogueMega,
                        place: "Vert Plaza", art: "fx/bg-forest.png", focus: 0.45,
                        caller: DefenseCaller(name: "Gardener Lise", sprite: "gardener"),
                        deed: "A rogue Mega Pinsir is cutting down the trees of Vert Plaza.",
                        plea: ["{you}! A Mega Pinsir is flying around Vert Plaza, cutting through the trees!",
                               "These trees are older than the Prism Tower. Please, stop it before the park is gone!"],
                        calmed: "Pinsir's wings fold away. It lands on a branch, a plain Pinsir again, and quiet at last."),
        ])

    // MARK: Galar: Macro Cosmos and the Darkest Day

    private static let galar = RegionThreats(
        region: .galar,
        teams: [VillainTeam(
            id: "macrocosmos", name: "Macro Cosmos", color: 0x7A4BD6,
            grunts: GruntLook(title: "Macro Cosmos Staff", sprites: ["leaguestaff", "leaguestafff"],
                              names: ["Hector", "Dora", "Neil", "Rhea", "Owen", "Tess"],
                              pool: [600, 437, 597, 878, 823, 632, 599],
                              intro: ["Chairman Rose's orders. Please step aside, it's for Galar's future.",
                                      "Macro Cosmos has every permit it needs. Unlike you."],
                              defeat: ["I'll have to file a report about this…",
                                       "This wasn't in the schedule. Excuse me!"]),
            admins: [
                VillainFigure(id: "sordward", name: "Sordward", title: "Galarian Royal", sprite: "sordward",
                              type: "steel", roster: [865, 768, 625, 870],
                              intro: ["Sordward: We are the true kings of Galar! The Pokémon shall rage for us!",
                                      "Sordward: Shielbert, brother! Shall we show this commoner our sword?"],
                              defeat: "Sordward: Unthinkable! Outdone by a commoner! Brother, we retreat!"),
                VillainFigure(id: "oleana", name: "Oleana", title: "Macro Cosmos Secretary", sprite: "oleana",
                              type: "poison", roster: [569, 478, 350, 758],
                              intro: ["Oleana: The chairman's plan must not be interrupted. Not by you. Not by anyone.",
                                      "Oleana: I'll deal with this myself. Efficiently."],
                              defeat: "Oleana: … The chairman is at the top of the tower. Do what you must."),
                VillainFigure(id: "shielbert", name: "Shielbert", title: "Galarian Royal", sprite: "shielbert",
                              type: "steel", roster: [437, 601, 851, 863],
                              intro: ["Shielbert: I am Shielbert, of Galar's true royal line. Kneel, commoner."],
                              defeat: "Shielbert: Unthinkable… Brother, they've beaten me too!"),
            ],
            boss: VillainFigure(id: "rose", name: "Rose", title: "Chairman", sprite: "rose", type: "steel",
                                roster: [601, 598, 863, 589, 823, 879],
                                intro: ["Rose: Galar will run out of energy in a thousand years. I'll fix that today.",
                                        "Rose: Even if the Darkest Day has to come first. You'll understand someday."],
                                defeat: "Rose: Ha… I was so sure. Macro Cosmos is yours to clean up. I'll answer for it."))],
        arcs: [ThreatArc(
            id: "galar-cosmos-darkest", team: "macrocosmos", title: "The Darkest Day",
            ending: "The sky over Galar is blue again. Macro Cosmos will have a lot to explain.",
            chapters: [
            ThreatChapter(id: "galar-cosmos-1", team: "macrocosmos", place: "the Wild Area", art: "fx/bg-meadow.png",
                          focus: 0.45,
                          caller: DefenseCaller(name: "Hop", sprite: "hop"),
                          deed: "Team Yell is blocking the Wild Area, and Macro Cosmos is digging behind them.",
                          plea: ["{you}! Team Yell won't let anyone into the Wild Area!",
                                 "And behind them, Macro Cosmos is digging up Wishing Stars. Something's off, mate!"],
                          foes: [.grunt, .grunt],
                          grunts: GruntLook(title: "Team Yell Grunt", sprites: ["yellgrunt", "yellgruntf"],
                                            names: ["Gaz", "Tammy", "Reg", "Shaz", "Kev", "Lou"],
                                            pool: [828, 560, 510, 860, 675, 877],
                                            intro: ["Oi! Team Yell's in charge 'ere! Nobody gets past!",
                                                    "Y'want through? Get through US first, then!"],
                                            defeat: ["Oi oi oi! That's not fair, that is!",
                                                     "Right, we're off. But we're tellin' Marnie!"]),
                          thanks: ["The Wild Area is open again! And Macro Cosmos packed up and left. Brilliant!",
                                   "Wait till Lee hears about this, {name}. You were amazing!"]),
            ThreatChapter(id: "galar-cosmos-2", team: "macrocosmos", place: "Hammerlocke", art: "fx/bg-city.png",
                          focus: 0.3, night: true,
                          caller: DefenseCaller(name: "Sonia", sprite: "sonia"),
                          deed: "Pokémon are going wild in the Hammerlocke vault.",
                          plea: ["{you}, two men calling themselves the true kings of Galar broke into the vault.",
                                 "They're forcing Pokémon to Dynamax with stolen Wishing Stars. They're going wild!",
                                 "The stadium staff are helping them. Please, I'll be right behind you!"],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["The vault is quiet and the Pokémon are calm. The tapestry wasn't even scratched!",
                                   "I'm writing this down for my book, {name}. You're in chapter one."]),
            ThreatChapter(id: "galar-cosmos-3", team: "macrocosmos", place: "Rose Tower",
                          art: "sprites/gen6bgs/bg-darkcity.jpg", focus: 0.02,
                          caller: DefenseCaller(name: "Professor Magnolia", sprite: "magnolia"),
                          deed: "Chairman Rose started the Darkest Day from Rose Tower in Wyndon.",
                          plea: ["{you}… The sky over Galar has turned red. Rose has started the Darkest Day.",
                                 "Dynamax energy is pouring out of every Power Spot. Pokémon are going wild everywhere.",
                                 "He is at the top of Rose Tower, in Wyndon. Please, dear. Stop him."],
                          foes: [.admin(1), .boss],
                          thanks: ["The red sky is gone. The Darkest Day is over before it began.",
                                   "Macro Cosmos will be under new management. All of Galar thanks you, {name}."]),
        ])] + galarStories,
        rogues: [
            RogueThreat(id: "galar-drednaw", speciesID: 834, name: "the Dynamax Drednaw", species: "Drednaw", kind: .dynamax,
                        place: "the Wild Area", art: "fx/bg-river.png", focus: 0.4,
                        caller: DefenseCaller(name: "Ranger Ted", sprite: "pokemonranger"),
                        deed: "A wild Drednaw Dynamaxed by the lake in the Wild Area.",
                        plea: ["{you}! A Power Spot went off by the lake, and a Drednaw Dynamaxed on its own!",
                               "It's biting rocks in half! The campers had to run. Please, bring it down!"],
                        calmed: "Drednaw shrank back to its size and sits by the water, puffing."),
            RogueThreat(id: "galar-coalossal", speciesID: 839, name: "the Dynamax Coalossal", species: "Coalossal", kind: .dynamax,
                        place: "Galar Mine No. 2", art: "fx/bg-volcanocave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Worker Gus", sprite: "worker"),
                        deed: "A Dynamax Coalossal is burning inside Galar Mine No. 2.",
                        plea: ["{you}! A Coalossal Dynamaxed down in the mine, and the whole tunnel is on fire!",
                               "Half the crew is still on the other side. Please, there's no time!"],
                        calmed: "Coalossal is back to its size. Its coal glows softly, warm and calm."),
            RogueThreat(id: "galar-sandaconda", speciesID: 844, name: "the Dynamax Sandaconda", species: "Sandaconda", kind: .dynamax,
                        place: "the Dusty Bowl", art: "fx/bg-desert.png", focus: 0.4,
                        caller: DefenseCaller(name: "Gordie", sprite: "gordie"),
                        deed: "A Dynamax Sandaconda is whipping up a sandstorm in the Dusty Bowl.",
                        plea: ["{you}, a Sandaconda Dynamaxed in the Dusty Bowl! Its sandstorm is blotting out the sun!",
                               "Campers are stuck in their tents out there. Let's sort this out, yeah?"],
                        calmed: "Sandaconda shrinks back to its size and coils up in the sand. The air clears."),
            RogueThreat(id: "galar-corviknight", speciesID: 823, name: "the Dynamax Corviknight", species: "Corviknight", kind: .dynamax,
                        place: "the Giant's Cap", art: "fx/bg-mountain.png", focus: 0.35,
                        caller: DefenseCaller(name: "Bea", sprite: "bea"),
                        deed: "A Dynamax Corviknight is circling over the Giant's Cap.",
                        plea: ["{you}. A Corviknight Dynamaxed over the Giant's Cap. Its wings are blowing people over.",
                               "The Corviknight taxis are all grounded. I want to face it with you. Let's go."],
                        calmed: "Corviknight shrinks, lands on a rock and folds its steel wings."),
            RogueThreat(id: "galar-copperajah", speciesID: 879, name: "the Dynamax Copperajah", species: "Copperajah", kind: .dynamax,
                        place: "Route 8", art: "sprites/gen6bgs/bg-earthycave.jpg", focus: 0.4,
                        caller: DefenseCaller(name: "Melony", sprite: "melony"),
                        deed: "A Dynamax Copperajah is sitting across Route 8.",
                        plea: ["{you}, a Copperajah Dynamaxed on Route 8. It's sitting right across the road to Circhester!",
                               "Every time it swings its trunk, the old ruins shake. Please be careful, dear."],
                        calmed: "Copperajah shrinks back down and trundles off, swinging its trunk happily."),
        ])

    // MARK: Paldea: Team Star

    private static let paldea = RegionThreats(
        region: .paldea,
        teams: [VillainTeam(
            id: "star", name: "Team Star", color: 0xE9B53A,
            grunts: GruntLook(title: "Team Star Grunt", sprites: ["punkguy", "punkgirl"],
                              names: ["Zeke", "Moxie", "Dash", "Pixie", "Rook", "Jinx"],
                              pool: [945, 966, 454, 317, 668, 198, 403],
                              intro: ["Team Star doesn't do school, and we don't do League trainers!",
                                      "Star Barrage incoming! Hope you're ready, 'cause we're not stopping!"],
                              defeat: ["Not cool… not cool at all!",
                                       "Ugh, fine! The boss will deal with you!"]),
            admins: [
                VillainFigure(id: "giacomo", name: "Giacomo", title: "Team Star Boss", sprite: "giacomo", type: "dark",
                              roster: [983, 966, 625, 197],
                              intro: ["Giacomo: You've got some nerve, stepping into Segin Squad's base.",
                                      "Giacomo: Let's drop the beat. Starmobile, go!"],
                              defeat: "Giacomo: … Fine. You beat Segin Squad. The others won't be so easy."),
                VillainFigure(id: "eri", name: "Eri", title: "Team Star Boss", sprite: "eri", type: "fighting",
                              roster: [454, 766, 448, 979],
                              intro: ["Eri: Caph Squad doesn't run. We stand together. That's what Team Star is.",
                                      "Eri: You want to reach Cassiopeia? You go through me."],
                              defeat: "Eri: … Strong. Go on, then. She's waiting for you."),
                VillainFigure(id: "mela", name: "Mela", title: "Team Star Boss", sprite: "mela", type: "fire",
                              roster: [324, 229, 966, 936],
                              intro: ["Mela: Schedar Squad's in charge here. You want a fight? You got one!"],
                              defeat: "Mela: … Ugh. You're the real deal. I'll give you that."),
                VillainFigure(id: "atticus", name: "Atticus", title: "Team Star Boss", sprite: "atticus", type: "poison",
                              roster: [435, 89, 970, 966],
                              intro: ["Atticus: Hark, an intruder in Navi Squad's base. Thy blade shall be tested."],
                              defeat: "Atticus: Alas, my poison was not enough. Thou art strong."),
                VillainFigure(id: "ortega", name: "Ortega", title: "Team Star Boss", sprite: "ortega", type: "fairy",
                              roster: [184, 40, 927, 966],
                              intro: ["Ortega: Ruchbah Squad's base, my rules. Don't you dare call me a kid!"],
                              defeat: "Ortega: That's not fair! I'm telling Cassiopeia!"),
            ],
            boss: VillainFigure(id: "penny", name: "Cassiopeia", title: "Team Star Leader", sprite: "penny", type: "fairy",
                                roster: [197, 134, 135, 136, 470, 700],
                                intro: ["Cassiopeia: So you're the one taking down my squads. Everyone's talking about you.",
                                        "Cassiopeia: Team Star started to protect each other. Let's see if you get it."],
                                defeat: "Cassiopeia: … Okay. You win this one. Tell the school we'll talk. Thanks."))],
        arcs: [ThreatArc(
            id: "paldea-star-starfall", team: "star", title: "Operation Starfall",
            ending: "The base is quiet, and Team Star's kids are heading back to class. For now, it's over.",
            chapters: [
            ThreatChapter(id: "paldea-star-1", team: "star", place: "Mesagoza", art: "fx/bg-city.png", focus: 0.45,
                          caller: DefenseCaller(name: "Mr. Jacq", sprite: "jacq"),
                          deed: "Team Star is scaring students away from Naranja Academy in Mesagoza.",
                          plea: ["{you}! Team Star is standing at the academy gates. The students are too scared to go in!",
                                 "They say they'll only listen to someone stronger. That sounds like you!"],
                          foes: [.grunt, .grunt],
                          thanks: ["The gates are open and the students are back in class. Wonderful!",
                                   "The whole academy is buzzing about you, {name}!"]),
            ThreatChapter(id: "paldea-star-2", team: "star", place: "Segin Squad's base", art: "fx/bg-desert.png",
                          focus: 0.35,
                          caller: DefenseCaller(name: "Iono", sprite: "iono"),
                          deed: "Team Star's Segin Squad closed the road to the West Province.",
                          plea: ["Ahoy, you there, {you}! Iono's stream just caught Team Star blocking the West Province!",
                                 "Their boss rides a giant Starmobile! Wanna be the star of my next stream?"],
                          foes: [.grunt, .grunt, .admin(0)],
                          thanks: ["The road is open! My chat is going wild, {name}! You're trending!",
                                   "Everyone's watching! Give the camera a wave!"]),
            ThreatChapter(id: "paldea-star-3", team: "star", place: "Team Star's last base", art: "fx/bg-mountain.png",
                          focus: 0.3, night: true,
                          caller: DefenseCaller(name: "Professor Sada", sprite: "sada"),
                          deed: "Team Star's leader, Cassiopeia, is waiting in their last base.",
                          plea: ["{you}. The last squad of Team Star is waiting for you, and their leader with them.",
                                 "They call her Cassiopeia. End this, so those children can come home."],
                          foes: [.admin(1), .boss],
                          thanks: ["The squad gave up, and every one of them is going back to school.",
                                   "Paldea is a calmer place now. Well done, {name}."]),
        ])] + paldeaStories,
        rogues: [
            RogueThreat(id: "paldea-klawf", speciesID: 950, name: "the Titan Klawf", species: "Klawf", kind: .titan,
                        place: "the Stony Cliff", art: "fx/bg-mountain.png", focus: 0.4,
                        caller: DefenseCaller(name: "Backpacker Cruz", sprite: "backpacker"),
                        deed: "A Titan Klawf is throwing boulders down the Stony Cliff.",
                        plea: ["{you}! There's a Klawf on the Stony Cliff, and it's HUGE. A Titan!",
                               "It's throwing boulders down onto the road. Nobody can get through!"],
                        calmed: "The Titan Klawf shrinks a little and settles down on its rock, worn out."),
            RogueThreat(id: "paldea-orthworm", speciesID: 968, name: "the Titan Orthworm", species: "Orthworm", kind: .titan,
                        place: "the East Province", art: "fx/bg-desert.png", focus: 0.35,
                        caller: DefenseCaller(name: "Worker Paz", sprite: "worker"),
                        deed: "A Titan Orthworm is tunneling under the East Province.",
                        plea: ["{you}! Something giant is tunneling under the East Province! The ground keeps caving in!",
                               "It's a Titan Orthworm, and it's heading for the town. Please!"],
                        calmed: "The Titan Orthworm pokes out of the ground, calm, and blinks at you."),
            RogueThreat(id: "paldea-bombirdier", speciesID: 962, name: "the Titan Bombirdier", species: "Bombirdier", kind: .titan,
                        place: "the Open Sky", art: "fx/bg-route.png", focus: 0.45,
                        caller: DefenseCaller(name: "Larry", sprite: "larry"),
                        deed: "A Titan Bombirdier is dropping rocks on the West Province.",
                        plea: ["{you}. There's a Titan Bombirdier over the West Province, dropping rocks on people.",
                               "I'd rather not deal with it, honestly. But somebody has to. That's you, I suppose."],
                        calmed: "The Titan Bombirdier lands, worn out, and lets go of the last rock it was carrying."),
            RogueThreat(id: "paldea-dondozo", speciesID: 977, name: "the Titan Dondozo", species: "Dondozo", kind: .titan,
                        place: "Casseroya Lake", art: "fx/bg-river.png", focus: 0.4,
                        caller: DefenseCaller(name: "Hassel", sprite: "hassel"),
                        deed: "A Titan Dondozo is thrashing in Casseroya Lake.",
                        plea: ["{you}, a Titan Dondozo is thrashing in Casseroya Lake, and a little Tatsugiri is steering it!",
                               "Its waves are reaching the shore. A false dragon, perhaps, but a real danger. Shall we?"],
                        calmed: "The Titan Dondozo sinks to the bottom of the lake, and its Tatsugiri hops off its head."),
            RogueThreat(id: "paldea-cetitan", speciesID: 975, name: "the raging Cetitan", species: "Cetitan", kind: .rage,
                        place: "Glaseado Mountain", art: "fx/bg-icecave.png", focus: 0.4,
                        caller: DefenseCaller(name: "Grusha", sprite: "grusha"),
                        deed: "A raging Cetitan is sliding down Glaseado Mountain.",
                        plea: ["{you}. A Cetitan is sliding down Glaseado Mountain way too fast. It's knocking skiers over.",
                               "I can't watch anyone get hurt on these slopes again. Please. Calm it down."],
                        calmed: "Cetitan slows down and stops, breathing out a soft, cold cloud."),
        ])
}
