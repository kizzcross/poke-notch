<div align="center">
  <img src="docs/images/icon.png" alt="PokeNotch icon" width="128" height="128">

  # PokeNotch

  ### A Pokémon partner that lives in your MacBook's notch.

  Your partner sits next to the camera while you work. Typing and commits earn it EXP,
  wild Pokémon show up as you go, and your team dances when music plays. Run your own gym,
  make rivals, and fight your way up to **World Star**. Below the notch
  sits the **PokéDock**, a dock that replaces the macOS Dock and holds **31 Pokétch apps**:
  a watch, a pomodoro, your weekly Claude usage shown as PP, and more.

  <br>

  [![Platform](https://img.shields.io/badge/macOS-26.3%2B-111?logo=apple&logoColor=white)](#install)
  [![Swift](https://img.shields.io/badge/SwiftUI%20%2B%20AppKit-F05138?logo=swift&logoColor=white)](#how-it-works)
  [![License](https://img.shields.io/badge/license-Apache%202.0-3D9BE9)](LICENSE)
  [![Local first](https://img.shields.io/badge/data-100%25%20local-4CC764)](#privacy)
  [![Pix](https://img.shields.io/badge/me%20pague%20um%20caf%C3%A9-Pix-32BCAD?logo=pix&logoColor=white)](#-me-pague-um-café--buy-me-a-coffee)

  <br><br>

  <a href="https://github.com/kizzcross/poke-notch/releases/latest/download/PokeNotch.dmg"><img src="https://img.shields.io/badge/Download%20for%20macOS-PokeNotch.dmg-E3350D?style=for-the-badge&logo=apple&logoColor=white" alt="Download PokeNotch for macOS" height="40"></a>

  <sub>macOS 26.3+ · Apple Silicon and Intel · <a href="#install">install steps</a> · <a href="#if-macos-says-it-cant-verify-pokenotch">"can't verify"?</a> · <a href="#let-typing-earn-exp-input-monitoring">typing EXP</a> · <a href="#troubleshooting">troubleshooting</a> · <a href="https://github.com/kizzcross/poke-notch/releases">all releases</a><br>🇧🇷 <a href="docs/INSTALL-pt-BR.md"><b>Guia completo de instalação em português</b></a></sub>

  <br>

  <table><tr><td>
  ⚠️ <b>On first launch, macOS says it "could not verify PokeNotch is free of malware."</b><br>
  It isn't malware. PokeNotch just isn't notarized by Apple, which needs a paid developer account. Click <b>Done</b>, then go to <b>System Settings ▸ Privacy & Security ▸ Open Anyway</b>. <a href="#if-macos-says-it-cant-verify-pokenotch">Step by step</a>.<br>
  Either way, the code is open: every line is right here, and the <code>.dmg</code> is built by GitHub Actions from it. Read it and draw your own conclusions.<br><br>
  🇧🇷 <b>O macOS vai dizer que não conseguiu verificar se o PokeNotch está livre de malware.</b> Não é vírus: o app só não é notarizado pela Apple. Clique em <b>OK</b> e vá em <b>Ajustes do Sistema ▸ Privacidade e Segurança ▸ Abrir Mesmo Assim</b>. De qualquer forma, o código é aberto: tá tudo aqui no GitHub, e o <code>.dmg</code> é montado pelo próprio GitHub a partir dele. Dá uma olhada e tire suas próprias conclusões. <a href="docs/INSTALL-pt-BR.md">Passo a passo em português</a>.
  </td></tr></table>

  <br><br>

  <img src="docs/screenshots/hero.png" alt="PokeNotch: your gym in the League with your partner and team in the notch, the Claude PP app and the PokéDock in Liquid Glass" width="100%">

</div>

---

## Highlights

- **A partner in the notch.** Pick a starter from any generation. It idles by the camera, runs while you type fast, jumps when you commit, naps when you're away and sleeps at night.
- **Work earns EXP.** Each keystroke counts toward EXP (only the count is kept, never what you type). GitHub commits, merged PRs, reviews and closed issues count too. Level up, evolve, and raise friendship.
- **Catch them all while you work.** Wild Pokémon appear at milestones, with night spawns, over 50 festivals a year, monthly swarms, a daily outbreak that lasts the whole day, Community Days and shinies. You catch them with a Poké Ball throw in the notch.
- **Wild Pokémon grow with you.** Every wild Pokémon has a level that follows your team. On day one you meet a Bagon, never a Salamence, and legendaries wait until you've earned eight badges.
- **A real game underneath.** Raids, Gyms, the Elite Four and Champion, trainers who challenge you on the road, Mega Evolution, eggs, a PC Box, and a regional Pokédex with rewards.
- **Battles that look like the DS games.** Real battle backgrounds, your Pokémon seen from behind, the light HP boxes, the white text box and the HGSS party screen.
- **Legendary moves with their own animations.** Dialga's Roar of Time lays a giant clock over the battle, Zekrom's Bolt Strike calls a bolt down from the sky and Rayquaza dives back as a comet with Dragon Ascent. Every Legendary and Mythical Pokémon with a move of its own has one.
- **The League comes back stronger.** Your first battle against a Gym Leader, the Elite Four or a Champion is the one from their game. Beat them, and they return with six Pokémon of their type and an ace that Mega Evolves, like Falkner's Mega Pidgeot and Cynthia's Mega Garchomp. In Galar, the ace Dynamaxes.
- **A new cup drawn every week, with no bans.** Like the VGC's rule sets, each rotation decides how many legendaries, mythicals and starters fight at full power, which two types are featured and what kind of team gets a boost. Any team can battle. Some just fight better than others, and the Party screen shows you who.
- **EXP exactly like Pokémon X & Y.** Every Pokémon you defeat pays your party right away, with the games' own formula and numbers. Whoever fought it gets it all and the rest of the party gets half, thanks to the Exp. Share. After the battle, a window shows what each Pokémon earned.
- **Mythical events, like in the games.** Mythical Pokémon never show up in the wild. They come in their own events, each with its own ticket and its own place. During the meteor showers, the Aurora Ticket takes you to Birth Island, where a meteor falls on a strange triangle and Deoxys comes down from space. On the new moon, Darkrai waits on Newmoon Island. Mew hides in the grass of Faraway Island, Jirachi sleeps on Wish Hill during the Star Festival, and Shaymin hides among the flowers of Flower Paradise. On New Year's Eve, Victini chases Team Plasma off Liberty Garden and writes a giant V of fire across the sky. Arceus comes down a staircase of light at Spear Pillar, and Celebi comes out of the GS Ball in Ilex Forest. Manaphy hatches from its egg in Samiya under the sea, Keldeo comes out of the rain at Pledge Grove, Hoopa pops out of its golden rings in Dahara City, and Genesect breaks out of its capsule at the P2 Laboratory.
- **Your legend for winning the League.** Become Champion and choose one of the region's legends, like you chose your starter: Ho-Oh or Lugia, Reshiram or Zekrom. Win a rematch and the other one is yours too.
- **Your own gym after the League.** Beat a region's League and found a gym there. Challengers arrive while you work, and you climb from Gym Leader to the Elite Four and Champion.
- **A fighter's career.** Every League fight goes on your record, like a UFC fighter's. Win to get famous, from Rookie to World Star to Legend, and climb a world ranking with every Gym Leader, Elite Four member and Champion from all eight regions.
- **Rivals who remember you.** Eight people keep crossing your path. Each one has their own team, their own story and their own lines, over 200 in all. They visit your gym, talk about your last fight and grow up with you.
- **Kyurem becomes Black or White Kyurem.** The Bag holds the Key Items that fuse Pokémon and change their form: Kyurem, Necrozma, Calyrex, Giratina, Rotom, Arceus and 16 more. Each item has its own place in the game, and the Bag tells you where.
- **A gym you build yourself.** Wins pay prize money. Spend it on a battle court, stands, a training hall, gym trainers, a healing room and a candy garden, and watch your gym fill up on screen. Move to a new region and you start from zero, but your stars come with you.
- **Protect your region.** A Gym Leader keeps their region safe. People come to your gym asking for help: Team Rocket took over a street, a red Gyarados is raging in the Lake of Rage, a giant Drednaw is out of control in the Wild Area. Go and battle, and the town is saved. Every region has its own evil team, with its grunts, admins and boss, and they're always up to something: one story at a time, each building up to its own climax.
- **A World Championship every month, in a new city.** Sixteen trainers, one knockout bracket, and your rivals are invited. It opens on the notch with all sixteen walking out under the lights of Wyndon Stadium or Lumiose City. Every battle is on TV, with a live score, a crowd and an announcer. Before each round you pick who you think will win the other battles, and the World Champion lifts the trophy on a podium with the host region's Professor. Then the next race starts from zero, like after a big esports major: every battle you win earns points, the top 8 go straight to the next one, and the next 16 fight for the last 8 places in a qualifier. After every World Championship you get the stats and the MVP, and every trainer in the race has a profile that changes every day.
- **Battle your friends with a message.** Copy your code, send it by any chat, and your whole team walks into your friend's gym. No accounts, no servers.
- **A picture of your gym to show off.** You, your team and everything you built, in one click.
- **Your game is backed up every day.** PokeNotch keeps a copy of each of the last 7 days on your Mac, and one click brings any of them back.
- **One-click updates.** When a new version is out, the notch tells you. Click, and you're on it with your save untouched.
- **A Trainer Card like the DS one.** It changes colour as you earn stars, or you can give it your own look, like in Black and White: pick from 16 colours and 5 patterns. Bronze, Silver and Gold still have to be earned with stars. Every world title you win puts a trophy on the front. Flip it over to see your records: your Hall of Fame debut, your League rank and wins, your world titles and MVPs, your best League win streak, and how many Mythicals, legends, shinies and key items you have. Your whole party stands on the back too. Flip it once more to meet your Pokémon: your first one and how many days you've been together, your best friend, the one you've trained the most and your latest catch, or your World Championship MVP if you have one. It also shows your totals since you started. One more flip opens your badge case with all 64 badges from every region, and the ones you haven't earned yet are greyed out. It saves as an image you can share, with all of it on it.
- **The PokéGear.** A music player for whatever is playing (Music, Spotify, browsers) with a tuning dial, an equalizer, and your party dancing along the bottom. Press Back to go to the main menu while the music keeps playing, and pick Radio in the menu to come back.
- **The PokéDock.** A full dock replacement with magnification, launch bounce, drag-to-reorder and resizing. It has 14 looks, from Liquid Glass and frosted to Poké Ball and Master Ball, and it hides the macOS Dock if you want.
- **31 Pokétch apps.** These are dock widgets redrawn as Pokétch apps. Pin any of them to the dock as a live tile.

---

## Your partner, in the notch

Hover the notch to open it. The menu under the camera has **League** (once you've beaten one), **Partner**, **Party**, **Battle**, **PC Box**, **Bag**, **Pokédex** and **Trainer**.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-partner.png" alt="Partner screen"></td>
    <td width="50%"><img src="docs/screenshots/notch-party.png" alt="Party screen"></td>
  </tr>
  <tr>
    <td align="center"><b>Partner:</b> level, EXP, friendship, today's commits and keys, and candy to feed it.</td>
    <td align="center"><b>Party:</b> the HGSS party screen. Pick a Pokémon to see its <b>Summary</b> (info, stats, moves), make it your partner, feed it or choose its moves. The tags show what this rotation does to each one.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-box.png" alt="PC Box: the party tray is out and Tentacruel is in your hand, ready to join a full party"></td>
    <td width="50%"><img src="docs/screenshots/notch-trainer.png" alt="Trainer Card"></td>
  </tr>
  <tr>
    <td align="center"><b>PC Box:</b> move Pokémon like the games. Take out your party, pick a Pokémon up and drop it where it goes. Sort the Box by Pokédex number, level, name, type, or with legendaries, mythicals or starters first, and click a type under the Box to see only that type.</td>
    <td align="center"><b>Trainer Card:</b> drawn like the DS card. Pick its colour and pattern, flip it to see your records, your party, your Pokémon's story and every badge, and save it as an image.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-league.png" alt="Your gym in the League"></td>
    <td width="50%"><img src="docs/screenshots/notch-music.png" alt="PokéGear music player in the notch"></td>
  </tr>
  <tr>
    <td align="center"><b>League:</b> your own gym, with your team walking around. Today a rival came to visit.</td>
    <td align="center"><b>PokéGear:</b> the music player, with the party dancing.</td>
  </tr>
</table>

### How you level up

| What you do | What your partner gets |
| --- | --- |
| Type (anywhere on the Mac) | EXP and Pokéwalker steps. Held keys don't count. |
| Commit, merge a PR, review, close an issue | A big EXP boost (each one counts once) |
| Keep a daily streak | Mystery Eggs, candy and Community Day odds |
| Hit EXP milestones | A wild Pokémon at your team's level appears in the notch |
| Spend time together and pet it | Friendship, which unlocks friendship evolutions |

Evolutions use real PokéAPI rules: level, friendship, time of day and branches (Eevee → Espeon by day, Umbreon by night). Your whole team can evolve, not only your partner, and nobody evolves without asking you first. When a different evolution is still to come, the screen says so: Scyther is offered Kleavor at level 30, and you're told that Scizor comes at level 36.

**No stones, no trading, and every evolution is still yours to get.** Pokémon that need a stone or a trade in the games evolve by level here. For example, Pikachu becomes Raichu at level 30, with no Thunder Stone needed. See [every evolution that works differently](docs/EVOLUTIONS.md).

> 🇧🇷 **Em português:** veja [todas as evoluções que mudaram](docs/EVOLUCOES-pt-BR.md).

### The whole party grows together, like in X & Y

Battle EXP works exactly like in Pokémon X & Y. Each Pokémon you defeat is worth its species' base EXP times its level, and a trainer's Pokémon is worth half again as much. Every Pokémon of yours that fought it gets all of that, and the rest of your party gets half, thanks to the Exp. Share. A Pokémon with two hearts of affection or more gets 20% more, and a Pokémon that fainted gets nothing.

You see it happen like in the games. "Garchomp gained 2892 Exp. Points!", and its EXP bar fills up. "The rest of your team gained Exp. Points thanks to the Exp. Share!" Then "Pichu grew to Lv. 19!" When the battle is over, a window shows your whole party with what each Pokémon earned, and every bar fills up level by level.

Every species grows at its own pace, like in the games: Slow, Medium Fast, Erratic and the rest. The Exp. Points on the Summary are the games' own numbers. A Pokémon behind the others catches up by itself, because its next level costs far fewer points, but nobody shoots up: an Elite Four run is worth a few levels, not twenty.

Your partner gets the EXP from your work, and every other Pokémon in your party gets half of it, like the Exp. Share. Every party earns at the same rate: which Pokémon you bring only matters in battle, and the rotation decides that.

Battles with friends give no EXP, like link battles in X & Y. Raids and your gym's Training Hall pay your whole team their own EXP.

### Wild Pokémon at the right level

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-wild-level.png" alt="A wild level 31 Shelgon in the notch"></td>
    <td width="50%">
      <b>Every wild Pokémon has a level, and it follows your team.</b> When your team is level 10, most wild Pokémon are between levels 7 and 10. Catch one and it joins you at that level, ready to battle.
      <br><br>
      Each species also has a lowest level it can show up at: the level it evolves at here, and a higher one for strong Pokémon. You won't find a level 3 Salamence, but you can find a Bagon. Salamence waits until your team is around level 50, and it stays rare, like Dragonite, Tyranitar, the Ultra Beasts and the Paradox Pokémon.
      <br><br>
      In the picture, a wild Shelgon at level 31. Bagon evolves at 30, so Shelgon never shows up below that.
    </td>
  </tr>
</table>

- **Some show up already evolved.** Once you're past a Pokémon's evolution level, it may come evolved. A Caterpie met at level 40 can already be a Butterfree.
- **Legendaries start showing up after your first eight badges,** at level 50 or more. Until then, the legendary milestones and the surprise legendaries wait for you. The legend you choose as Champion comes at the level of the Champion you beat.
- **Legendaries stay rare.** After one shows up, the others rest for a week. The next sure one comes after 20,000 EXP of work, from typing, commits and pull requests. EXP from battles doesn't count. Any wild Pokémon has a small chance of being a legendary too.
- **Mythical Pokémon only come in their events,** like in the games. Mew, Jirachi, Deoxys and the others never show up in the wild or in raids.
- **Your save carries over.** The Pokémon you already caught keep their levels, and a wild Pokémon still waiting in the notch gets a fair level when it shows up.

#### Mythical events

In the games, you never found a Mythical Pokémon in the grass. A ticket came during an event and took you to a faraway place. PokeNotch does the same. Once you have eight badges, each event's ticket arrives in your Bag while the event is on. Open the notch and you go there. Each place has a little ritual from its game, and after it the Mythical stands before you, with five Ultra Balls to catch it. Every place looks like a wild encounter in the DS games. You see the place's own battle background, the things to touch are little pixel sprites, and after the ritual the screen flashes white twice. Then the Mythical comes in on its patch of ground, first as a dark shape and then in its own colors. If it gets away, come back the next day of the event. You can visit once a day, and once you catch it, the place is quiet.

| Mythical | Ticket | Place | When |
| --- | --- | --- | --- |
| Deoxys | Aurora Ticket | Birth Island | The meteor showers: August 11 to 14 and December 12 to 15 |
| Darkrai | Member Card | Newmoon Island | The day of every new moon |
| Mew | Old Sea Map | Faraway Island | The Partners' Birthday (February 26 to 28) and the Pirate Days (September 18 to 20) |
| Jirachi | Comet Shard | Wish Hill | The Star Festival: July 5 to 9 |
| Shaymin | Oak's Letter | Flower Paradise | Earth Days (April 20 to 24) and the Blossom Festival (September 22 to 28) |
| Victini | Liberty Pass | Liberty Garden | The New Year Fireworks (December 31 to January 2) and the Harvest Festival (November 22 to 28) |
| Arceus | Azure Flute | Spear Pillar | The Sun and Moon Days: March 20 to 23 |
| Celebi | GS Ball | Ilex Forest | Rainforest Days (September 4 to 8) and the Days of Memory (November 2 to 4) |
| Manaphy | Manaphy Egg | Samiya | Ocean Days (June 5 to 9) and Beach Week (January 10 to 16) |
| Keldeo | Sword Crest | Pledge Grove | Dojo Week (May 12 to 18) and Thunder Week (March 24 to 30) |
| Hoopa | Golden Ring | Dahara City | April Fools (April 1) and the Psychic Fair (January 22 to 28) |
| Genesect | Plasma Card | P2 Laboratory | Fossil Week (August 17 to 23) and Programmers' Day (the 256th day of the year) |

**Deoxys on Birth Island.** During the meteor showers, the ship takes you to Birth Island, as in FireRed and LeafGreen.

Shooting stars twinkle over the rocky top of the island at night, and a strange blue triangle stands there. Touch it and it hops somewhere else. Keep touching it until it shines, and a meteor falls on it. The triangle shatters, and Deoxys comes down from space. You get five Ultra Balls to catch it. If it gets away, come back the next day while the meteors still fall. You can visit once a day, and once you catch it, the island is quiet.

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/event-birth-island.png" alt="The triangle on Birth Island under the shooting stars"></td>
    <td width="33%"><img src="docs/screenshots/event-meteor.png" alt="The triangle shines as a meteor falls on it"></td>
    <td width="33%"><img src="docs/screenshots/event-deoxys.png" alt="Deoxys stands on Birth Island"></td>
  </tr>
  <tr>
    <td align="center"><b>The triangle:</b> touch it, and it hops somewhere else on the island.</td>
    <td align="center"><b>The meteor:</b> after the last touch, it shines and a meteor falls on it.</td>
    <td align="center"><b>Deoxys:</b> it comes down from space, and you get five Ultra Balls.</td>
  </tr>
</table>

**Darkrai on Newmoon Island.** As in Diamond and Pearl, you fall asleep at the Harbor Inn in Canalave City, and a sailor takes you to Newmoon Island. There's no moon over the dark forest. A shadow in a purple haze watches you from between the trees, and every time you touch it, it slips away somewhere else while the fog grows thicker. At last the shadow glides into the clearing and grows, the forest goes dark, and Darkrai comes out of it.

**Mew on Faraway Island.** As in Emerald, the Old Sea Map takes you to an island covered in tall grass. One patch is rustling, with a pink tail peeking out. Touch it and it runs off to another patch, until you corner it. Then the grass shakes hard and bursts in a cloud of leaves, and Mew floats there.

**Jirachi on Wish Hill.** No game had a place for Jirachi, so this one comes from Tanabata and its movie. Stars fill the sky over a quiet hill at night, and a golden crystal sleeps above the grass. Touch a wishing star, and your wish rises up and keeps shining in the sky. After the seventh wish, the Millennium Comet crosses the sky, the crystal shatters, and Jirachi wakes up from its thousand-year sleep.

**Shaymin in Flower Paradise.** As in Platinum, Oak's Letter takes you to the stone tablet on Route 224. You write a message of thanks on it, and a path opens across the sea to Flower Paradise, where the Gracidea are still closed. Touch a glowing bud and it blooms, and the next one starts to glow. After the last one the whole field bursts into bloom, petals fly in the wind, and Shaymin pops out of the flowers.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/event-darkrai.png" alt="Darkrai stands in the clearing on Newmoon Island"></td>
    <td width="50%"><img src="docs/screenshots/event-mew.png" alt="Mew floats over the tall grass of Faraway Island"></td>
  </tr>
  <tr>
    <td align="center"><b>Newmoon Island:</b> Darkrai comes out of the darkness.</td>
    <td align="center"><b>Faraway Island:</b> Mew jumps out of the grass.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/event-jirachi.png" alt="The Millennium Comet crosses the sky over Wish Hill"></td>
    <td width="50%"><img src="docs/screenshots/event-shaymin.png" alt="Shaymin among the flowers of Flower Paradise"></td>
  </tr>
  <tr>
    <td align="center"><b>Wish Hill:</b> the Millennium Comet wakes Jirachi.</td>
    <td align="center"><b>Flower Paradise:</b> Shaymin comes out of the flowers.</td>
  </tr>
</table>

**Victini in Liberty Garden.** As in Black and White, the Liberty Pass takes you on the boat from Castelia City to the little island with the lighthouse. But Team Plasma got there first, and their grunts are hiding behind the bushes on the beach, looking for Victini. The grunts are the real Team Plasma Grunt from Black and White. Touch a grunt and he runs off, and the lighthouse's lamp burns warmer with every grunt gone. When the last one runs away, the lamp blazes and a giant V of fire is written across the sky. Then Victini comes out under it.

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/event-victini-grunt.png" alt="A Team Plasma grunt hides behind a bush in Liberty Garden"></td>
    <td width="33%"><img src="docs/screenshots/event-victini-v.png" alt="A V of fire is written over the beach of Liberty Garden"></td>
    <td width="33%"><img src="docs/screenshots/event-victini.png" alt="Victini on the beach of Liberty Garden"></td>
  </tr>
  <tr>
    <td align="center"><b>Team Plasma:</b> touch the grunts to chase them off the island.</td>
    <td align="center"><b>The V:</b> once the grunts are gone, a V of fire is written in the sky.</td>
    <td align="center"><b>Victini:</b> it comes out under its V.</td>
  </tr>
</table>

**Arceus at Spear Pillar.** As in Diamond and Pearl, the Azure Flute takes you to the ruins at the top of Mt. Coronet, under the stars. You play the flute, and its notes float in the air. Touch a note and it becomes a step of light. After the last note the staircase climbs into the sky, a column of light falls down it from the Hall of Origin, and Arceus comes down the stairs.

**Celebi in Ilex Forest.** As in Crystal, Kurt looks at the GS Ball all night and tells you to take it to the shrine in Ilex Forest. You put it before the little wooden shrine. Little green lights drift between the trees, and each one you touch flies into the shrine. After the last one the GS Ball shakes, leaves swirl around it, it bursts open, and Celebi flies out.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/event-arceus.png" alt="Arceus at the foot of the staircase of light at Spear Pillar"></td>
    <td width="50%"><img src="docs/screenshots/event-celebi.png" alt="Celebi in Ilex Forest, where the shrine stood"></td>
  </tr>
  <tr>
    <td align="center"><b>Spear Pillar:</b> Arceus comes down the staircase of light.</td>
    <td align="center"><b>Ilex Forest:</b> Celebi comes out of the GS Ball.</td>
  </tr>
</table>

**Manaphy in Samiya.** Manaphy's egg came from Pokémon Ranger, so here a Pokémon Ranger gives you the Manaphy Egg. It wants to go home to Samiya, the Sea Temple from Manaphy's movie. You dive down to the dark seabed and set the egg down there. Bubbles of light drift around it. Touch one and it floats into the egg, which glows brighter. After the last one the egg wobbles, cracks and hatches in a burst of light, and Manaphy floats up.

**Keldeo in Pledge Grove.** As in Black 2 and White 2, you cross the Moor of Icirrus in the rain to the quiet pond at Pledge Grove. Hoofprints of light shine in the shallow water. Touch them and something gallops off, leaving faint prints behind it. After the last ones, a blade of light cuts through the rain, and Keldeo stands in the middle of the pond. The games never had a ticket for Keldeo, so the Sword Crest is new. It carries the marks of the three Swords.

**Hoopa in Dahara City.** No game had a place for Hoopa, so this one comes from its movie. A little golden ring falls out of the sky and grows big enough to step through, and you come out in the desert by Dahara City. Golden rings keep popping up over the sand, and something giggles inside every one you touch. After the last one a big golden ring opens in the middle of the desert, and Hoopa pops out of it. Hoopa brings its Prison Bottle along, so you can unbind it whenever you want.

**Genesect at the P2 Laboratory.** As in Black and White, Genesect waits in Team Plasma's old lab out at sea, and the Plasma Card opens its doors. Inside, a glass capsule holds a fossil from 300 million years ago, with Genesect's four Drives on its base. Switches flash red on the walls. Each one you throw turns green, and another Drive lights up. After the last one lightning crawls over the capsule, the glass bursts, and Genesect stands there on the floor.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/event-manaphy.png" alt="Manaphy on the seabed at Samiya"></td>
    <td width="50%"><img src="docs/screenshots/event-keldeo.png" alt="Keldeo stands in the rain at Pledge Grove"></td>
  </tr>
  <tr>
    <td align="center"><b>Samiya:</b> Manaphy hatches from its egg.</td>
    <td align="center"><b>Pledge Grove:</b> a blade of light cuts the rain, and Keldeo is there.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/event-hoopa.png" alt="Hoopa in its big golden ring in the desert by Dahara City"></td>
    <td width="50%"><img src="docs/screenshots/event-genesect.png" alt="Genesect stands where its capsule was at the P2 Laboratory"></td>
  </tr>
  <tr>
    <td align="center"><b>Dahara City:</b> Hoopa pops out of the big ring.</td>
    <td align="center"><b>P2 Laboratory:</b> the capsule bursts, and Genesect breaks out.</td>
  </tr>
</table>

### Battles

Battles look like the DS games: a real battle background, your Pokémon seen from behind, the light HP boxes and the white text box. The battle plays itself. You can switch Pokémon, skip ahead or run.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-fight.png" alt="A gym battle"></td>
    <td width="50%"><img src="docs/screenshots/notch-raid.png" alt="A raid"></td>
  </tr>
  <tr>
    <td align="center"><b>Trainer battles:</b> gym leaders, the League and trainers met on the road.</td>
    <td align="center"><b>Raids:</b> every key you type is a hit and every commit hits hard.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-gyms.png" alt="Gyms and the League"></td>
    <td width="50%"><img src="docs/screenshots/notch-leader-moves.png" alt="Teaching a Pokémon the moves Gym Leaders gave you"></td>
  </tr>
  <tr>
    <td align="center"><b>Gyms → Elite Four → Champion:</b> the real leaders and their teams, region by region, with every badge in the case.</td>
    <td align="center"><b>Every badge brings a move:</b> beat Brock and Rock Tomb is yours to teach, whenever you want.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-starter-egg.png" alt="Picking a starter Egg after eight badges"></td>
    <td width="50%"><img src="docs/screenshots/notch-bag.png" alt="The Bag"></td>
  </tr>
  <tr>
    <td align="center"><b>Eight badges bring an Egg:</b> the Professor lets you pick one of the region's three starters.</td>
    <td align="center"><b>The Bag:</b> Key Items that fuse Pokémon and change their form, and where to find the ones you're missing.</td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/screenshots/notch-fusion.png" alt="Kyurem and Zekrom become Black Kyurem" width="50%"></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><b>Fusions:</b> Kyurem and Zekrom become Black Kyurem. Separate them whenever you want.</td>
  </tr>
</table>

- **Moves from Gym Leaders:** all 64 leaders teach a different move. Use it as many times as you like, on any Pokémon that can learn it in the games. Badges you already have count too.
- **Starter Eggs:** earn a region's eight badges and choose your Egg in Gyms. There's one for every region.
- **Raids:** shields that only commits break, enrage at 25% HP and a 72h timer. Catch the boss when it falls, at its raid level: 12 for 1★, 20 for 2★, 35 for 3★, 50 for 4★ and 65 for 5★. The stronger raids open as you go. You need your first badge for 2★, three badges for 3★, eight for 4★ and a Champion title for 5★.
- **Gyms and the League:** set who leads with **Order**. In the League, your HP carries over from battle to battle. The Elite Four's strength follows the world ranking: the member ranked lowest is the easiest to beat, the highest is the toughest, and the Champion is the toughest of all.
- **Choose your legend:** become Champion and the region's legends come to meet you, like picking your first starter. Johto offers Ho-Oh or Lugia, Hoenn offers Groudon, Kyogre or Rayquaza, and so on up to Koraidon or Miraidon in Paldea. Each one stands in its own home, framed in its version's color, and the one you choose comes for your Master Ball. The ones you leave wait for a rematch: win the League again, against an Elite Four that gets a little stronger each time, and the next one comes.
- **Trainers on the road:** while you type, a trainer may challenge you. Every Pokémon you defeat pays EXP, and a win brings items such as X Attack, X Speed and Lucky Egg, or an Egg.
- **The Bag:** pick a Key Item, pick a Pokémon and click **Use**. Separate them any time, and the one inside comes back exactly as it was. See [every Key Item and where to find it](docs/KEY_ITEMS.md). (🇧🇷 [em português](docs/ITENS-CHAVE-pt-BR.md))
- **Special raids:** once you're a Champion, Kyurem comes for a 5-star raid when Zekrom or Reshiram is on your side. Necrozma and Calyrex have theirs too.
- **Your team:** carry six Pokémon from day one. No slots to unlock. Bring as many legendaries as you like: the rotation decides how many fight at full power.
- **The PC Box works like the games:** press **Party** and your party comes out next to the Box. Click a Pokémon to pick it up, and it follows your pointer until you click where it goes. Drop it on another Pokémon and the two swap places, on a free party slot and it joins your party, or on the Box and it goes back. Your partner always stays in the party. **Withdraw** and **Deposit** still work from each Pokémon's menu, and Withdraw into a full party puts the Pokémon in your hand so you can drop it on the one that goes to the Box.
- **Ten ways to sort the Box:** Pokédex number, your party first, level, newest, name, type, favorites, or legendaries, mythicals or starters first (a starter's evolutions count too). The party's "Add from Box" list uses the same order.
- **Find a type in one click:** the 18 type icons sit under the Box. Click Fire and the Box shows only your Fire types, in its fire colors, with FIRE on its plate. A Pokémon with two types shows under both. Click Fire again to see everyone, and point at a type to see how many you have. Types you have none of are faded.
- **Moves:** pick the four moves each Pokémon battles with from the Party: the ones it learned and the ones Gym Leaders gave you. They're used in every battle. There are almost 400 moves, each working as in the games: Fake Out strikes first and makes the foe flinch on the first turn only, Seismic Toss and Night Shade deal damage equal to the user's level, Super Fang halves the foe's HP, Water Spout gets weaker as the user's HP drops, and Dream Eater only works on a sleeping foe.
- **Stat moves:** Swords Dance, Dragon Dance, Nasty Plot, Calm Mind, Bulk Up, Quiver Dance, Shell Smash, Agility and Geomancy. Pick up to two in **Moves** and your Pokémon uses them only when it's safe, before it attacks with its stats raised. Gym Leaders and other trainers do the same, so watch out when a foe starts dancing. When a stat goes up or down, stripes rise or sink through the Pokémon, like in the DS games.
- **Legendary moves:** every Legendary and Mythical Pokémon with a move of its own can use it, and each one has its own animation. Dialga's Roar of Time lays a giant clock over the battle with its hands racing backwards, Zekrom's Bolt Strike calls a huge bolt down from the sky, Giratina's Shadow Force opens a void under the foe, Rayquaza flies out of sight and dives back as a comet with Dragon Ascent, Zacian swings a giant sword with Behemoth Blade, Victini burns a V into the foe, Miraidon drifts down a neon road, and Kyurem's three ice moves each look different. Spacial Rend tears space open, Origin Pulse fills the screen with light and Photon Geyser shoots a pillar of light into the clouds.
- **Sleep:** Darkrai's Dark Void throws a ball of darkness that swallows the foe and puts it to sleep. A sleeping Pokémon can't move for one to three turns, with little Zs floating over its head, until it wakes up. Dark Void lands only half the time, as in the newest games. Pick it in **Moves** once your Darkrai learns it at level 66, and trainers' Darkrai bring it along.

#### Legendary moves, each with its own animation

Every Legendary and Mythical Pokémon with a move of its own plays its own animation when it uses it. Here are six of them, taken from battles in the notch.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/legend-roar-of-time.png" alt="Dialga uses Roar of Time on Palkia"></td>
    <td width="50%"><img src="docs/screenshots/legend-bolt-strike.png" alt="Zekrom uses Bolt Strike on Reshiram"></td>
  </tr>
  <tr>
    <td align="center"><b>Roar of Time:</b> Dialga lays a giant clock over the battle, and its hands race backwards until the blast hits.</td>
    <td align="center"><b>Bolt Strike:</b> Zekrom charges in wrapped in electricity, and a huge bolt comes down from the sky.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/legend-dragon-ascent.png" alt="Rayquaza dives at Groudon with Dragon Ascent"></td>
    <td width="50%"><img src="docs/screenshots/legend-shadow-force.png" alt="Giratina uses Shadow Force on Palkia"></td>
  </tr>
  <tr>
    <td align="center"><b>Dragon Ascent:</b> Rayquaza flies out of sight and dives back down as a comet.</td>
    <td align="center"><b>Shadow Force:</b> Giratina opens a void under the foe and strikes it from the shadows.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/legend-behemoth-blade.png" alt="Zacian swings Behemoth Blade at Mewtwo"></td>
    <td width="50%"><img src="docs/screenshots/legend-dark-void.png" alt="Darkrai puts Cresselia to sleep with Dark Void"></td>
  </tr>
  <tr>
    <td align="center"><b>Behemoth Blade:</b> Zacian swings a sword almost as long as the battlefield.</td>
    <td align="center"><b>Dark Void:</b> Darkrai swallows the foe in darkness and puts it to sleep.</td>
  </tr>
</table>

### Rotations: a new cup every week

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-rotation.png" alt="The Legends Cup rotation in the Party tab"></td>
    <td width="50%">
      <b>No bans, ever. Every team can battle, but every week the rules change who fights best.</b> Each rotation is a cup with its own rules, like the VGC's rule sets: how many legendaries fight at full power, how many mythicals (they count apart), how many starters, and which two types are featured.
      <br><br>
      Past a limit, a Pokémon still battles, but 10% to 20% weaker. A bonus makes it 3% to 12% stronger, and a featured type adds 10%. In the Grassroots Cup a team of legendaries is weaker than a team without them. In the Legends Cup you can bring as many as you like, but they only get a small bonus, because they're already strong.
      <br><br>
      Open <b>Party ▸ Rotation</b> to see every rule, what it does to your party, how many days are left and which cup comes next.
    </td>
  </tr>
</table>

- **Ten cups:** Classic (one legendary, one mythical, two starters), Starter Cup (every starter +12%), Grassroots (no legendaries or mythicals: everyone +10%), Union (three of a type: +12%), Legends Cup (bring them all: +3% each, and no featured type bonus for them), Rising Star (Pokémon that can still evolve: +12%), Mythic Cup, Rainbow (five types or more: +8%), Twin Legends (two legendaries at full power) and Open Cup (no limits).
- **Party order counts.** Under a limit, the first ones in your party fight at full power.
- **You see it on every stat.** A Pokémon's Summary shows how much this cup changes each of its stats, in gold when they go up and in red when they go down, with the reason underneath.
- **Drawn at random.** Every Monday a new cup and two featured types are drawn. The same cup never comes twice in a row and a featured type never stays on, and the longer a cup or a type has been away, the likelier it is to come back.
- **Same for everyone.** The draw is the same on every Mac, so you and your friends are always in the same cup. Against a friend, the rules apply to both teams.
- **Where it counts:** gyms, the League, trainers on the road, your gym's challengers, the World Championship and friends. Raids are about your work, so they don't use it.
- **The rotation is the only rule about your party.** There are no type pairs to collect and no team bonuses to chase. Your EXP, catches and raids are the same whoever is in your party.

### Mega Evolution, powered by your work

<p align="center">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/mega-ring.png" alt="Mega Ring" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/charizardite-x.png" alt="Charizardite X" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/lucarionite.png" alt="Lucarionite" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/gardevoirite.png" alt="Gardevoirite" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/gengarite.png" alt="Gengarite" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/scizorite.png" alt="Scizorite" width="40">
</p>

Some Pokémon only show their strongest form to a trainer they trust completely. In PokeNotch, that trust grows while you work, and your work is what sets it off. Here's the quest:

- [ ] 🏅 Win eight Gym Badges, and the **Mega Ring** is yours.
- [ ] 💎 Find your Pokémon's **Mega Stone**. Mega Raid bosses drop their own, the League brings one every seven wins in a row, Korrina gives you her Lucario with its Lucarionite, and a Pokémon at the very top of friendship may find its own. Rayquaza needs no stone: as in the games, it Mega Evolves when it knows Dragon Ascent.
- [ ] ❤️ Grow your bond to **four hearts**. Pet your partner, keep it by your side while you work (there's no daily limit on that) and win battles together.
- [ ] ⚡ Fill the **Mega Gauge** by typing, committing and merging pull requests, then press **Mega Evolve**.

Your partner Mega Evolves right there in the notch, on the Partner screen or in your own gym, where it walks around in its Mega form. For the next half hour you earn 25% more EXP, your raid hits do half again as much damage (the raid screen marks it MEGA), and wild Pokémon of its types come looking for you. Every surge raises its Mega Level, until one surge lasts a whole hour.

In battle you don't need the gauge. When Mega Evolution is your battle rule, your partner Mega Evolves once per battle if it holds its stone and your bond is strong, just like in the games. Be careful, because Diantha and every League trainer you've already beaten can do it too.

See [the full Mega Evolution guide](docs/MEGA_EVOLUTION.md), with every way to find a stone. (🇧🇷 [em português](docs/MEGA-EVOLUCAO-pt-BR.md))

### One special move per battle: Mega Evolution, Dynamax or Z-Move

<p align="center">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/key-stone.png" alt="Key Stone" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/dynamax-band.png" alt="Dynamax Band" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/items/z-ring.png" alt="Z-Ring" width="40">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/10196.png" alt="Gigantamax Charizard" width="72">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/10199.png" alt="Gigantamax Pikachu" width="72">
  <img src="https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/10202.png" alt="Gigantamax Gengar" width="72">
</p>

Trainer battles follow the rule of the World Coronation Series: each side brings one special move per battle. Choose yours with the button on the Party screen, and your partner is the one who uses it: Mega Evolution and Dynamax the first time it comes out, a Z-Move when it counts.

- **Mega Evolution:** your partner Mega Evolves if it holds its Mega Stone.
- **Dynamax:** your partner grows giant for three turns, with twice its HP. It can't flinch or be forced out, and its moves become Max Moves that never miss and leave something behind: harsh sunlight, rain, a sandstorm, a terrain, or a stat drop on the foe. While a giant is out, red clouds roll over the battle.
- **Gigantamax:** the 34 Pokémon with a Gigantamax form take it, with their own look and their own G-Max Move. Gigantamax Charizard's G-Max Wildfire keeps burning the other side for four turns. Giants are drawn to scale too, so Gigantamax Centiskorch towers over Gigantamax Pikachu.
- **Z-Move:** once per battle your partner unleashes its full-force Z-Move, and it saves it for the moment that counts: to finish off a foe its own move can't, on a super-effective hit, when it's down to half its HP, or against the foe's last Pokémon. The arena goes dark, a Z-Crystal of the move's type spins in over your partner and pours into it, and a golden aura bursts out. Each of the 18 Z-Moves has its own big animation, and each one ends in a dome of light that swallows the foe. Inferno Overdrive throws a giant fireball, Continental Crush drops a boulder, Hydro Vortex spins up a whirlpool and Black Hole Eclipse opens a black hole. It never misses, and you don't need any Z-Crystals. A small gold Z on the HP box tells you a Z-Move is still to come.
- **Exclusive Z-Moves:** some Pokémon have a Z-Move of their own, like the G-Max Moves of Gigantamax. Pikachu has Catastropika, Snorlax has Pulverizing Pancake, Mew has Genesis Supernova and Decidueye, Incineroar and Primarina each have theirs. Kommo-o's Clangorous Soulblaze raises all its stats, and the Tapus' Guardian of Alola takes three quarters of the foe's HP. Marshadow, Lycanroc, Mimikyu, Solgaleo, Lunala and Necrozma have theirs too. There are 16 in all.
- **The first battle is the one from their game.** The first time you face a Gym Leader, the Elite Four or a Champion, they bring their original team and only what they had there: Galar's trainers Dynamax, and Diantha's Gardevoir Mega Evolves, as in X & Y.
- **Then they come back with their League team.** Beat them, and in rematches and in the League Network they bring six Pokémon of their type, fully evolved. Outside Galar their ace Mega Evolves, Legends: Z-A's Megas included: Falkner brings Mega Pidgeot, Lance Mega Dragonite, Malva Mega Chandelure and Cynthia Mega Garchomp. Galar's trainers Dynamax their ace.
- **Against Leon, all three are allowed,** for him and for you. His Charizard Gigantamaxes.

<table>
  <tr>
    <td width="33%"><img src="docs/screenshots/z-power.png" alt="Zekrom surrounds itself with its Z-Power"></td>
    <td width="33%"><img src="docs/screenshots/z-continental-crush.png" alt="Groudon drops a boulder on Rayquaza with Continental Crush"></td>
    <td width="33%"><img src="docs/screenshots/z-inferno-overdrive.png" alt="Reshiram's Inferno Overdrive ends in a dome of fire"></td>
  </tr>
  <tr>
    <td align="center"><b>Z-Power:</b> the Z-Crystal pours into Zekrom, and a golden aura bursts out.</td>
    <td align="center"><b>Continental Crush:</b> Groudon drops a giant boulder on the foe.</td>
    <td align="center"><b>Inferno Overdrive:</b> the fireball hits, and a dome of fire swallows the foe.</td>
  </tr>
</table>

### The League Network: from Gym Leader to World Star

Beating the League is where the second game starts. Found your own gym, pick its type, room and badge, and let your party defend it while you work. Challengers come every few hours. Your gym handles most of them, and the big fights wait for you. Win to earn LP (League Points), take a seat in the Elite Four, and then go for the title. At 1000 LP you face the one whose seat you're taking, in an even fight: your level, as many Pokémon as you, and they always bring their special move. Lose and you stay where you are. Want a new challenge? Move to another region and climb again: your record, your rivals and your gym stars go with you.

Your room is alive, too. Click any Pokémon walking around it and it answers you: it turns to you, cries, hops and shows off its type. A fire type puffs out a little flame, a ghost fades away and comes back with a grin, and how it feels about you shows in a bubble and in the text box. Click the same one again and again and it spins for joy, then gets annoyed. Click yourself and your whole team turns to look at you.

#### Your record, like a real fighter

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-record.png" alt="Your League record, with every fight"></td>
    <td width="50%"><img src="docs/screenshots/notch-world.png" alt="The world ranking"></td>
  </tr>
  <tr>
    <td align="center"><b>Record:</b> every fight you've had, in every region. Who you faced, how many of your team were left standing, and who got the knockouts.</td>
    <td align="center"><b>World ranking:</b> you against more than 100 Gym Leaders, Elite Four members and Champions. Can you pass Leon?</td>
  </tr>
</table>

- **Get famous by winning.** Rookie, Prospect, Sensation, Star, World Star, Legend. Strong opponents give more fame, and losing costs some.
- **Fame alone isn't enough.** To be a Star you must reach the Elite Four. A World Star has won a title. A Legend has won three.
- **Pull off an upset.** Beat someone you were expected to lose to and it's marked on your record forever.
- **Wins in a row pay.** Every 7 League wins in a row bring a Mega Stone for one of your Pokémon. At 21 you get a Mystery Egg, and at 49 a shining Pokémon shows up for you to catch. The wins your gym gets while you're away count too, but one loss starts the count again.

#### Build your gym, from an empty room to a legend

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-gym-start.png" alt="A new gym with nothing built"></td>
    <td width="50%"><img src="docs/screenshots/notch-gym-full.png" alt="The same gym with everything built"></td>
  </tr>
  <tr>
    <td align="center"><b>Day one:</b> a Small Gym. Four walls and your team.</td>
    <td align="center"><b>Later:</b> a Legendary Gym. You and your team up front, a full crowd and a golden Ho-Oh behind you.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-build.png" alt="The Build screen"></td>
    <td width="50%"><img src="docs/screenshots/notch-past-gyms.png" alt="Past gyms and golden statues"></td>
  </tr>
  <tr>
    <td align="center"><b>Build:</b> every fight pays. Fights you play yourself pay double, and a promotion pays a lot more.</td>
    <td align="center"><b>Past gyms:</b> every gym you ever ran, and the golden statues you've raised.</td>
  </tr>
  <tr>
    <td colspan="2" align="center"><img src="docs/screenshots/notch-decor.png" alt="The Decor screen" width="50%"></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><b>Decor:</b> choose what shows in your gym, one thing at a time, and see it right away. Hidden things keep working.</td>
  </tr>
</table>

Six parts, three levels each. Each one shows up in your gym (hide any of it in Decor) and does something for you:

| Part | What it does | At the top level |
| --- | --- | --- |
| **Battle Floor** | Your gym's type gets better stats and hits harder | Stage lights over the court |
| **Stands** | Bigger prizes from every fight | A packed grandstand, +80% prize money |
| **Training Hall** | Your team gets Exp. when the gym wins on its own | Triple Exp. |
| **Gym Trainers** | Your gym loses fewer fights while you're away | Three trainers, 30% fewer losses |
| **Healing Room** | A loss costs less LP | A full clinic, half the LP |
| **Candy Garden** | Candy for you to pick every day | Three candy a day |

- **Five stars to earn.** Small, Town, City, Grand, Master and Legendary Gym. The fifth star is the region's golden statue.
- **Eight statues to collect.** Mewtwo, Ho-Oh, Rayquaza, Dialga, Reshiram, Xerneas, Zacian and Koraidon, one per region.
- **A new region is a fresh start.** Your new gym starts empty, but you pack one part to bring along. Every star you earned makes prizes bigger for good and gives you money to start with.

#### Rivals who remember you

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-talk.png" alt="A rival talking to you in your gym"></td>
    <td width="50%"><img src="docs/screenshots/notch-rivals.png" alt="Your rivals"></td>
  </tr>
  <tr>
    <td align="center"><b>They come to see you.</b> Not every visit is a fight. Hear their story, one part at a time, and they'll leave you something.</td>
    <td align="center"><b>From "just met" to lifelong rival.</b> The score between you, their own record, and the team you've seen so far.</td>
  </tr>
</table>

<img src="docs/screenshots/notch-challengers.png" alt="Two rivals waiting for a battle" width="100%">

| Rival | Who they are |
| --- | --- |
| **Ren** | The strategist. Has a notebook about you, and it keeps growing. |
| **Lívia** | Your biggest fan. A kid who started training because of you. |
| **Marco** | The loudest mouth in the League. Every fight is a show. |
| **Mira** | The courier. Always eleven minutes late. |
| **Kaito** | Lost a title fight by one Pokémon, twenty years ago. |
| **Yuna** | Dreams your fights before they happen. Dreams lie half the time. |
| **Fabio** | No house, no town. Walked three regions to fight you. |
| **Zara** | Has never lost. She's waiting for you in the Elite Four. |

- **They know your career.** Unbeaten, Champion, new region: they noticed, and they'll say so.
- **They have careers too.** They win and lose while you're away, and they're in the world ranking with you.
- **You don't meet them all at once.** Some come for your wins, some for your fame, and one only after your first loss or your 12th win.

#### Protect your region

You're not only a trainer anymore. As a member of the League, keeping your region safe is part of the job. Every day or so, someone comes to your gym asking for help. The notch opens on their town at night, in the colour of the team that took it over, with the scared people in the street and the one who came for you. Answer the call and battle. Win, and the smoke clears, the villains are gone and the town cheers.

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/defense-call.png" alt="A clerk asks for help: Team Rocket grunts in Celadon City"></td>
    <td width="50%"><img src="docs/screenshots/defense-boss.png" alt="Giovanni waits at Silph Co. in his dark aura"></td>
  </tr>
  <tr>
    <td align="center"><b>A call for help:</b> the people of Celadon City came to your gym. Team Rocket is in the Game Corner.</td>
    <td align="center"><b>The boss:</b> after the grunts and the admins, Giovanni himself is waiting at Silph Co.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/defense-rogue.png" alt="The red Gyarados raging in the Lake of Rage"></td>
    <td width="50%"><img src="docs/screenshots/defense-saved.png" alt="Silph Co. is free, with confetti falling"></td>
  </tr>
  <tr>
    <td align="center"><b>A Pokémon out of control:</b> the red Gyarados is raging in the Lake of Rage. Calm it down, and you may catch it.</td>
    <td align="center"><b>Saved:</b> the town celebrates, and everyone knows who came.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/defense-gym-alert.png" alt="Bianca runs into your gym under red and blue alarm lights"></td>
    <td width="50%"><img src="docs/screenshots/defense-board.png" alt="Team Plasma's wanted posters and the cards from the towns you saved"></td>
  </tr>
  <tr>
    <td align="center"><b>Someone at your door:</b> the lights turn red and blue, your team makes room, and your partner turns to see who came.</td>
    <td align="center"><b>The Defense page:</b> a wanted poster for each of them, stamped once you win, and a card from every town you saved.</td>
  </tr>
</table>

| Region | The evil team | Their boss | Out of control |
| --- | --- | --- | --- |
| **Kanto** | Team Rocket | Giovanni | A sleeping Snorlax, a raging Electabuzz, Tauros, Onix and Arcanine |
| **Johto** | Team Rocket's comeback | Archer | The red Gyarados, a Sudowoodo in the way, Miltank, Ursaring and a singing Lapras |
| **Hoenn** | Team Magma and Team Aqua, in turns | Maxie and Archie | An invisible Kecleon, a raging Salamence, a stranded Wailord, Aggron and Camerupt |
| **Sinnoh** | Team Galactic | Cyrus | A frenzied Kleavor, a raging Garchomp, the Psyduck of Route 210, Spiritomb and Abomasnow |
| **Unova** | Team Plasma | Ghetsis | Volcarona, Haxorus, a Darmanitan statue, Bouffalant and Eelektross |
| **Kalos** | Team Flare | Lysandre | Rogue Mega Absol, Gengar, Houndoom, Ampharos and Pinsir |
| **Galar** | Macro Cosmos | Chairman Rose | Dynamax Drednaw, Coalossal, Sandaconda, Corviknight and Copperajah |
| **Paldea** | Team Star | Cassiopeia | The Titans Klawf, Orthworm, Bombirdier and Dondozo, and a raging Cetitan |

- **One story at a time, and they never run out.** Each team has stories from its own games: three each, six in Hoenn. Team Rocket chases a little Cubone through Lavender Town, digs up the fossils of Mt. Moon, takes over Silph Co. Each story has its own title, places, people and lines, and builds up in three chapters: a few grunts, then an admin, then an admin and the boss at its climax. Then things calm down for a couple of days, and the next story starts small again somewhere else. No story is harder than another, and once you've seen them all they come back in a new order.
- **The wanted board.** The Defense page in the League shows the story's title and pins up a poster for everyone in it. The ones you haven't met are dark shapes, the ones you beat get a DEFEATED stamp, and the bottom shows where they'll strike next. The call itself tells you how far along the story is, up to its finale.
- **A card from every town you save.** It shows the place and the person who came to your gym. Click it and they thank you again.
- **Pokémon out of control.** Between chapters, a wild Pokémon causes trouble, one of five in every region, so it's rarely the same one. A sleeping Snorlax blocks the road, a rogue Mega Evolves in the middle of the battle, a Pokémon Dynamaxes in the Wild Area. Calm it down and it trusts you: try to catch it with your Poké Balls.
- **Don't keep them waiting.** You have two days. "Later" gives you an hour, and the siren on the closed notch keeps blinking red and blue. If nobody comes, another League member goes in your place, you lose a little LP, and the story moves on without you.
- **What you get.** LP, reputation, candy and prize money, more for an admin and much more for a boss. Stopping a boss goes on your legacy.

#### The World Championship

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/worlds-opening.png" alt="The opening ceremony: the sixteen trainers walk out under the lights of Wyndon Stadium"></td>
    <td width="50%"><img src="docs/screenshots/worlds-broadcast.png" alt="A quarterfinal on TV: the score bug says Geeta 6, Blue 5, and the crowd is in front of the field"></td>
  </tr>
  <tr>
    <td align="center"><b>The opening:</b> the sixteen walk out under the spotlights, the crowd in front and camera flashes in the stands.</td>
    <td align="center"><b>On TV:</b> every battle has a live score, a crowd that cheers, and an announcer for the big moments.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/worlds-picks.png" alt="The bracket with your picks: right ones get a tick, wrong ones a cross"></td>
    <td width="50%"><img src="docs/screenshots/worlds-final.png" alt="The final in Lumiose City: Blue and Lance face each other across the trophy"></td>
  </tr>
  <tr>
    <td align="center"><b>Your picks:</b> say who wins each battle before it starts. Get them right and you win candy and prize money.</td>
    <td align="center"><b>The final:</b> two trainers and their aces, face to face across the trophy. Watch it, and you see who wins.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-worlds.png" alt="The World Championship bracket, with your semifinal in the middle"></td>
    <td width="50%"><img src="docs/screenshots/worlds-crowned.png" alt="Diantha on the top step of the podium with the trophy, Professor Sada beside it, and the MVP Gardevoir on the big screen"></td>
  </tr>
  <tr>
    <td align="center"><b>The bracket:</b> sixteen trainers, four rounds. Your battle is always in the middle.</td>
    <td align="center"><b>The podium:</b> gold, silver and bronze, the host region's Professor hands over the trophy, and the MVP goes up on the big screen.</td>
  </tr>
</table>

Every month, from the 21st to the 28th, sixteen trainers meet in a knockout. Cynthia, Leon, Blue, Iris: they all want it too. And every month it's played somewhere else: Wyndon Stadium, Lumiose City, Sootopolis City, Castelia City, the Indigo Plateau or Mesagoza.

- **The big moments open on the notch.** The opening ceremony, your own battle, the final and the new World Champion. The city's name is on the arena while you battle.
- **Every battle is on TV.** The score bug shows how many Pokémon each trainer has left, the crowd cheers when someone goes down, and the announcer speaks up for a comeback or the last Pokémon standing.
- **Watch the battles live.** While a round is on, pick any battle on the Worlds page and watch it. The two trainers fight it out in front of you with their own special moves, and whoever wins goes through. The ones nobody watches are decided on the round's second day.
- **Pick your winners.** Before each round, say who you think will win the other battles. Every right pick pays, and a perfect bracket earns a crystal trophy for your gym.
- **A real podium.** The champion on the top step with the trophy, silver and bronze beside them, and the host region's Professor to hand it over. Win it, and it's you up there with your partner.
- **They've been at it for years.** You just got here, but the others haven't: two years of championships were played before yours, with the same rules. Blue may have seven titles, Diantha may be the one defending it, and the opening ceremony tells you who's back for more.
- **Upsets make the news.** When a low seed knocks out a favourite, everyone in the League hears about it.
- **Your rivals are invited.** Up to two of the rivals you know best get a place, so the final could be against someone who remembers every fight you've had.
- **Neutral ground.** Your gym gives you no bonus here. Each round lasts two days, the opponents get stronger, and if you can't make it your team fights on its own.
- **The biggest prize there is.** A world title goes on your record forever, with prize money, candy and a lot of fame. Your Trainer Card shows a trophy for each one.

#### After the World Championship

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/worlds-race.png" alt="The race to the January World Championship: you are 9th with 373 points, just behind Lucian"></td>
    <td width="50%"><img src="docs/screenshots/worlds-qualifier.png" alt="The World Qualifier: sixteen trainers, your battle against Koga in round two"></td>
  </tr>
  <tr>
    <td align="center"><b>The race:</b> every battle you win earns points. The top 8 go straight to the next World Championship.</td>
    <td align="center"><b>The qualifier:</b> the next 16 fight for 8 places. Three wins and you're in, three losses and you're out.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/worlds-stats.png" alt="The stats of the December World Championship: Diantha's Gardevoir is the MVP with 13 knockouts"></td>
    <td width="50%"><img src="docs/screenshots/worlds-profile.png" alt="Diantha's profile: two world titles, 3rd in the race and up 3 today, her points this month, her form, her team and her last championships"></td>
  </tr>
  <tr>
    <td align="center"><b>The stats:</b> the MVP, the most knockouts, the cleanest win, the biggest upset and how your picks went.</td>
    <td align="center"><b>A profile for everyone:</b> their place in the race, how they did today, their form, their team and their history.</td>
  </tr>
</table>

A world title isn't the end. Like after a big esports major, the next race starts the day after the final, and everyone starts from zero.

- **The race to Worlds.** Every League win earns points: 5 for a normal challenger, 15 for a strong one, a rival, a title challenger or an evil team, 20 to keep your seat and 25 for a promotion. Every other battle you win counts too, a trainer on the road, a gym or a raid: 3 points each, for the first 15 of the day. The other trainers win their battles too, every day, so the race moves even while you're away. Your LP and rank don't change.
- **Your first race starts right away.** Whatever day you get PokeNotch with this, or found your gym, you don't wait for the 29th. The race opens that day and counts the battles you already won since the last race would have started. Everyone else gets the same days, so nobody starts ahead.
- **Straight in, or through the qualifier.** On the 14th the race closes. The top 8 go straight to the World Championship. Places 9 to 24 play the World Qualifier, five rounds from the 14th to the 18th, each one against someone with a record like yours. Three wins and you're in. Can't make it on the day? Your team fights on its own.
- **Stats and an MVP.** When the champion is crowned, every battle has its box score: who knocked out whom. The MVP is the champion's best Pokémon, and if it's yours, it goes on your Trainer Card with the month it won.
- **Profiles that live.** Open any trainer from the race, the qualifier or the bracket to see their profile: their place, how far they moved today, their points this month, their last results, their team, their titles and MVPs, and what they have to say about it all.

#### Battle your friends

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/notch-friends.png" alt="Your friends, ready to battle"></td>
    <td width="50%"><img src="docs/screenshots/gym-photo.png" alt="A picture of your gym"></td>
  </tr>
  <tr>
    <td align="center"><b>Friends:</b> everyone whose code you pasted, the score between you, and their team.</td>
    <td align="center"><b>Gym photo:</b> open your gym's Menu and pick Photo, then copy it, save it or drag it into a chat.</td>
  </tr>
</table>

- **Your team fits in a message.** Click **Copy my code** and send it on WhatsApp, Discord or anywhere else. Your friend pastes it and battles your team with your moves, your lines and your Mega.
- **Teams change, the score stays.** When a friend trains a new team, they send a new code. Paste it and only their team changes.
- **An even match if you want it.** Battle the teams exactly as they are, or make everyone level 50 like in the link battles of the games.
- **For the score, not for EXP.** Like link battles in X & Y, friend battles give no EXP. Your first win of the day still pays candy.
- **No server in the middle.** The whole team travels inside the text. Nothing is uploaded, your Mac opens no ports, and these battles never cost you LP.

---

## The PokéDock

PokeNotch ships its own dock. Your apps sit on the left and live Pokétch tiles on the right.

<img src="docs/screenshots/dock-liquid-glass.png" alt="PokéDock in Liquid Glass" width="100%">
<img src="docs/screenshots/dock-poke-ball.png" alt="PokéDock in the Poké Ball theme" width="100%">

- **Feels like the Dock.** Magnification, launch animations (bounce, pulse, shake), open-app marks (a Poké Ball, a dot or a dash), drag to reorder, and drag files onto apps.
- **Resizable.** Drag a separator, or right-click for sizes from 24 to 128 pt.
- **On all your screens.** Every screen has the PokéDock. You can also keep it on the main screen, on the other ones, or have it follow your mouse.
- **Plays well with macOS.** Hide the macOS Dock, set it to auto-hide, or leave it alone. Quitting PokeNotch puts it back the way it was. The PokéDock gets out of the way in Mission Control and when you choose auto-hide.
- **Turn it off any time** from Settings or the menu bar icon.

### 14 looks, every knob

Pick a theme, then fine-tune the surface (Liquid Glass, clear glass, three frost levels, solid or none), the color, strength, accent, corners, border, glow, shine and tile style.

<img src="docs/screenshots/dock-themes.png" alt="Dock themes and fine-tune settings" width="100%">

---

## Pokétch apps

These are 31 dock widgets redrawn as Pokétch apps. Open them from the catalog, or tap **Edit** to pin any of them to the dock as a live tile.

<img src="docs/screenshots/app-catalog.png" alt="The Pokétch catalog" width="100%">

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/app-claude.png" alt="Claude PP"></td>
    <td width="50%"><img src="docs/screenshots/app-walker.png" alt="Pokéwalker"></td>
  </tr>
  <tr>
    <td align="center"><b>Claude PP:</b> your weekly Claude Code usage as PP, with your top moves (models), projects and a training log. A 5-hour line shows only on plans that have one.</td>
    <td align="center"><b>Pokéwalker:</b> your party walks a route. They rest when the Mac is calm and run when it's busy. Steps earn watts.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/app-radio.png" alt="Radio"></td>
    <td width="50%"><img src="docs/screenshots/app-weather.png" alt="Weather"></td>
  </tr>
  <tr>
    <td align="center"><b>Radio:</b> the PokéGear for whatever is playing, with a dial you can seek.</td>
    <td align="center"><b>Weather:</b> battle weather for your city, plus a 4-day forecast.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/app-github.png" alt="GitHub"></td>
    <td width="50%"><img src="docs/screenshots/app-pomodoro.png" alt="Pomodoro"></td>
  </tr>
  <tr>
    <td align="center"><b>GitHub:</b> PRs waiting on you, and your own PRs with check status shown as conditions (OK / PSN / SLP).</td>
    <td align="center"><b>Pomodoro:</b> focus, short break and long break. Your partner calls you back.</td>
  </tr>
</table>

<details>
<summary><b>All 31 apps</b></summary>

| | App | What it does |
| --- | --- | --- |
| 🕐 | **Watch** | The time here and in a faraway city. |
| ⏱️ | **Stopwatch** | Counts up, with laps. |
| ⏲️ | **Timer** | Counts down. Your partner calls when it ends. |
| 🍅 | **Pomodoro** | Focus, short break, long break. |
| 📅 | **Countdown** | Days left until a day you care about. |
| 📈 | **Time EXP** | The EXP the day, week, month and year have gained. |
| 🗓️ | **Calendar** | Today's date and what's coming up. |
| ✅ | **Quests** | Your Reminders as a quest log. |
| 📝 | **Memo Pad** | A note that stays in the Pokétch. |
| 📻 | **Radio** | What's playing, with controls. |
| 🔋 | **Mac HP** | Your Mac's charge and time left. |
| 📊 | **Activity** | Live CPU and memory use. |
| 🌀 | **Fans** | Fan speed and how hot the Mac runs. |
| 🌐 | **Network** | Upload and download speed right now. |
| 🎨 | **Sketch** | Pick any color on screen; its code is copied. |
| 📋 | **Copycat** | Everything you copied, with pins. |
| 😀 | **Emotes** | One click copies an emoji. |
| 📸 | **Snap** | Recent screenshots, ready to drag out. |
| 💧 | **Fresh Water** | One glass at a time toward today's goal. |
| 📐 | **Converter** | Length, weight, temperature and data. |
| 😴 | **Hypnosis** | Puts the keyboard and mouse to sleep so you can clean them. |
| 👟 | **Pokéwalker** | Sits when the Mac is calm, runs when it's busy. |
| 🤖 | **Claude PP** | Your weekly Claude usage, as PP. |
| 🐙 | **GitHub** | Pull requests waiting, yours with checks. |
| ⛅ | **Weather** | Battle weather for your city. |
| 🎒 | **App Bag** | Your apps, sorted into Bag pockets. |
| ⚡ | **Field Moves** | Shortcuts your partner uses as field moves. |
| 🕊️ | **Fly** | Fly straight to the sites you open every day. |
| 🔎 | **Dowsing** | Reacts to new files in a folder. |
| 📦 | **Item Storage** | Drop files mid-drag; pick them up later. |
| 🔗 | **Link Trade** | Drop files to trade them over AirDrop. |

</details>

---

## Privacy

PokeNotch is **local first**. There's no account, no analytics and no server of its own.

- **Keystrokes are counted, never recorded.** The event tap is listen-only and keeps a number, not the keys.
- **Your save stays on your Mac** in `~/Library/Application Support/PokeNotch`: a versioned SwiftData store, with automatic backups and a `.pokenotch` export/import.
- **The GitHub token lives in the Keychain** and is only sent to `api.github.com`.
- **Claude PP reads Claude Code's local logs** (`~/.claude/projects`). It reads token counts, model and folder name only, never your prompts, and from `~/.claude.json` only your plan tier.
- **Friend battles need no connection.** A friend code is plain text that you copy and send yourself. PokeNotch runs no server and opens no ports.
- **Updates are checked against a file on GitHub Releases**, once a day. Nothing about you or your Mac is sent, every update is signed, and you can turn the check off in **Settings ▸ About**.
- **Network calls:** [PokéAPI](https://pokeapi.co) for species data and sprites (cached on disk), [Open-Meteo](https://open-meteo.com) for weather, and GitHub if you connect it.

---

## Install

> 🇧🇷 **Em português:** o [guia completo de instalação](docs/INSTALL-pt-BR.md) cobre tudo isto passo a passo, com os nomes dos menus do macOS em português.

### Requirements

- A Mac with a notch, running **macOS 26.3 or later**. Macs without a notch get a notch-shaped bar.
- **Xcode 26**, only if you build from source.

### Download

1. Download **[PokeNotch.dmg](https://github.com/kizzcross/poke-notch/releases/latest/download/PokeNotch.dmg)**. It's always the newest release; older ones are on the [Releases page](https://github.com/kizzcross/poke-notch/releases).
2. Open it. A window shows **PokeNotch** on the left and **Applications** on the right: drag PokeNotch onto Applications.
3. Open PokeNotch from Applications (or Spotlight). The first time, macOS warns you. That's expected, see the next step.

> [!WARNING]
> On first launch macOS says it **could not verify PokeNotch is free of malware**. That's expected and it isn't a virus. Follow the steps right below to allow it once.

### If macOS says it can't verify PokeNotch

On first launch macOS says **"Apple could not verify 'PokeNotch' is free of malware that may harm your Mac or compromise your privacy."** It's not a virus warning: macOS shows it for every app that isn't *notarized* by Apple. Notarization needs a paid Apple Developer account, which PokeNotch doesn't have yet.

Either way, the code is open. Every line is in this repository, the `.dmg` is built by GitHub Actions straight from it ([the workflow](.github/workflows/release.yml)), and you can [build it yourself](#build-from-source). Read it and draw your own conclusions.

You only allow it once:

1. On the warning, click **Done**, not **Move to Trash**.
2. Open **System Settings ▸ Privacy & Security** (*Ajustes do Sistema ▸ Privacidade e Segurança*).
3. Scroll down to **Security**. It says *"PokeNotch" was blocked to protect your Mac.* Click **Open Anyway** (*Abrir Mesmo Assim*) and confirm with your password or Touch ID.
4. Open PokeNotch again and click **Open Anyway** on the last prompt. That's it.

Right-click ▸ Open no longer skips this on macOS 15 and later. If macOS instead says **"PokeNotch is damaged and can't be opened"**, or you'd rather use Terminal, run this once, then open the app again:

```bash
xattr -dr com.apple.quarantine /Applications/PokeNotch.app
```

If you update by hand, macOS may ask once more. Allow it the same way. Updates installed by PokeNotch itself don't need this.

### Let typing earn EXP (Input Monitoring)

PokeNotch counts **how many** keys you press, never **which** ones. macOS asks for permission first, and it takes a minute:

1. Click the PokeNotch icon in the menu bar ▸ **Settings** (or press ⌘,).
2. Open **Productivity** and turn on **Keyboard XP**.
3. macOS shows one or two prompts: one to *receive keystrokes* (**Input Monitoring**) and one to *control this computer* (**Accessibility**). Click **Open System Settings** on them, or use the **Open Input Monitoring** and **Open Accessibility** buttons in PokeNotch.
4. In **System Settings ▸ Privacy & Security**, turn **PokeNotch** on under **Input Monitoring** (*Monitoramento de Entrada*) and under **Accessibility** (*Acessibilidade*) if it's listed there. If PokeNotch isn't in a list, click **+** and pick it from Applications.
5. Back in PokeNotch, click **Start**. It should say **"Counting your keystrokes"**. If it doesn't, quit PokeNotch and open it again.

Updating from 2.0.0 or older makes macOS forget this permission one last time: from 2.0.1 on, every release has the same signature, so macOS should keep it. If typing stops earning EXP, PokeNotch tells you in the notch and in its menu. Turn PokeNotch **off and on again** in Input Monitoring (and Accessibility). If that doesn't work, remove it with **−** and add it again with **+**.

### Connect GitHub (commit EXP)

1. Menu bar icon ▸ **Settings ▸ GitHub** ▸ **Create token**. GitHub opens with a classic token named PokeNotch and the **repo** scope ticked; **repo** is what lets it see commits in private repositories.
2. Create it, copy it, paste it in PokeNotch and click **Connect**. The token stays in your Mac's Keychain.

If a commit doesn't count, check these:

- It has to be **pushed** to GitHub. Commits that only exist on your Mac don't count.
- Any **branch** counts, not just `main`. Merges don't count, and the same work never counts twice (rebase, amend or squash).
- Your git email (`git config user.email`) has to be one of the emails on your GitHub account (**GitHub ▸ Settings ▸ Emails**), or GitHub can't tell the commit is yours.
- In a **private** repository, the token needs the **repo** scope. Use a **classic** token: a fine-grained one only sees one owner's repositories.
- In an **organization** that uses SSO, authorize the token for it: **GitHub ▸ Settings ▸ Developer settings ▸ Tokens (classic) ▸ Configure SSO**.
- If **Settings ▸ GitHub** says macOS blocked your token (it can happen after an update), click **Try Again**, type your Mac's password and choose **Always Allow**. Your token is still there.
- GitHub can take a few minutes to show a new commit. PokeNotch checks every 10 minutes, and **Sync Now** checks right away.

**Settings ▸ GitHub ▸ Check my last commit** looks at your latest push on GitHub and tells you which of these it is.

### Updating (your save is kept)

Your game doesn't live inside the app. It's in `~/Library/Application Support/PokeNotch`, so replacing the app never touches your Pokémon, badges or progress.

The update that gives wild Pokémon levels keeps the levels of the Pokémon you already have. A wild Pokémon still waiting in the notch gets a level when it shows up.

**From the version after 1.3.7, PokeNotch updates itself.** Once a day it checks for a newer version. When there is one, the text box in the notch says so: click it (or **menu bar icon ▸ Update to PokeNotch…**), then **Install Update**. Nothing is installed without your click, and macOS doesn't ask you to allow the app again. To turn the check off: **Settings ▸ About**.

On 1.3.7 or older, update by hand one last time:

1. *(Optional, for peace of mind)* **Settings ▸ Productivity ▸ Export Save…** saves your whole game to a `.pokenotch` file.
2. Quit PokeNotch: menu bar icon ▸ **Quit PokeNotch**. Quitting also puts the macOS Dock back.
3. Download the new **[PokeNotch.dmg](https://github.com/kizzcross/poke-notch/releases/latest/download/PokeNotch.dmg)**, open it, drag **PokeNotch** into **Applications** and click **Replace**.
4. Open PokeNotch. If macOS says it can't verify it, allow it again under **Privacy & Security ▸ Open Anyway**. Each build you download by hand needs this once.

From 1.3.1 on, the first launch of a new version also writes a backup of your game on its own. After 1.4.0, PokeNotch also keeps a copy of each of the last 7 days. You can see the backups under **Settings ▸ Productivity ▸ Show Backups**. **Import Save…** restores any backup or exported file.

**Want to start from zero?** **Settings ▸ Productivity ▸ Start a new game…** saves your current game to the backups, then lets you choose a new starter. Your settings, notes and PokéDock stay. On 1.4.0 or older the button is called **Reset account…** and makes no copy, so use **Export Save…** first.

- If typing stops earning EXP after an update, turn PokeNotch off and on again in **Privacy & Security ▸ Input Monitoring**.
- Don't remove the old version with an "uninstaller" app (AppCleaner and the like). Those also delete `~/Library/Application Support/PokeNotch`, and your save with it. Dragging the new app over the old one is all it takes.

### Troubleshooting

**I opened PokeNotch and nothing shows up.**
It has no Dock icon. It lives in the notch (hover over it) and in a **Poké Ball icon in the menu bar**, top right. That icon opens **Settings** (⌘,) and **Quit PokeNotch**. To open it when your Mac starts: **Settings ▸ General ▸ Launch at Login**.

**The notch disappeared, or it won't open.**
**Settings ▸ General ▸ Something Not Working?** has two buttons that keep your game: **Restart PokeNotch** quits it and opens it again, and **Reset Settings to Default** puts the notch's settings back as they came. Your save, the PokéDock, your GitHub token, Launch at Login and the macOS permissions stay as they are. Up to 2.0.2, the **Show PokeNotch** switch worked backwards: if you touched it, leave it on, then quit PokeNotch and open it again.

**macOS says it "could not verify PokeNotch is free of malware", or that it's "damaged".**
Expected for an app that isn't notarized. See [If macOS says it can't verify PokeNotch](#if-macos-says-it-cant-verify-pokenotch).

**The macOS Dock is gone.**
The PokéDock offers to hide it. To get it back: menu bar icon ▸ **Restore macOS Dock**, or just quit PokeNotch, which puts it back as it was. To turn the PokéDock off: menu bar icon ▸ uncheck **Show PokéDock**.
If PokeNotch crashed or was deleted while the Dock was hidden, toggling "Automatically hide and show the Dock" in System Settings won't bring it back, because PokeNotch also sets a very long show delay. Run this in Terminal:

```bash
defaults delete com.apple.dock autohide-delay; defaults write com.apple.dock autohide -bool false; killall Dock
```

**Typing doesn't earn EXP.**
See [Let typing earn EXP](#let-typing-earn-exp-input-monitoring). If it stopped after an update, turn PokeNotch off and on again in **Input Monitoring**.

**My commits don't earn EXP.**
**Settings ▸ GitHub ▸ Check my last commit** says why. The usual causes are in [Connect GitHub](#connect-github-commit-exp).

**The notch looks off, or icons hide under the real notch.**
Since 1.3.4, PokeNotch measures your Mac's real notch, so it fits any scale in **System Settings ▸ Displays** (Default, More Space, Larger Text or a custom resolution), even if you change it while the app is open. If it still looks off, check you're on the newest version (**Settings ▸ About**).

**Uninstalling.**
1. If you connected GitHub, click **Disconnect** in **Settings ▸ GitHub** (it removes the token from your Keychain).
2. Quit PokeNotch (this restores the macOS Dock) and delete it from Applications.
3. *(Optional)* To delete your save too, remove `~/Library/Application Support/PokeNotch` (Finder ▸ **Go ▸ Go to Folder…**).
4. *(Optional)* Remove PokeNotch from **Privacy & Security ▸ Input Monitoring** and **Accessibility** with **−**.

**Still stuck?** [Open an issue](https://github.com/kizzcross/poke-notch/issues) with what happened, your macOS version and your PokeNotch version (**Settings ▸ About**). A screenshot or a photo of the screen helps a lot.

### Build from source

```bash
git clone https://github.com/kizzcross/poke-notch.git
cd poke-notch
```

Then either open `PokeNotch.xcodeproj` in Xcode and run the **PokeNotch** scheme, or build and launch from the terminal:

```bash
# One time: a self-signed dev certificate, so macOS keeps the Input Monitoring grant across rebuilds
scripts/make-dev-cert.sh

# Build, sign with the dev cert and launch
scripts/dev-run.sh
```

To make the same files a release ships:

```bash
scripts/make-dmg.sh   # → build/release/PokeNotch.dmg, PokeNotch.zip, SHA256SUMS.txt
```

Releases are built and published by GitHub Actions when a `v*` tag is pushed. See [`docs/RELEASING.md`](docs/RELEASING.md).

### First run

1. Go through the welcome in the notch and **pick your starter**.
2. Let typing earn EXP: see **[Input Monitoring](#let-typing-earn-exp-input-monitoring)** above.
3. Optional: connect **GitHub** for commit and PR EXP: see **[Connect GitHub](#connect-github-commit-exp)** above.
4. The **PokéDock** greets you with a welcome card. Choose whether to hide the macOS Dock, then pick a look.

---

## How it works

| Piece | What it is |
| --- | --- |
| **Notch** | A non-activating `NSPanel` over the hardware notch. SwiftUI views animate one notch shape between collapsed, expanded, music, HUD and event states. |
| **Game** | `GameStore` on top of a versioned **SwiftData** schema. Small extras (dock prefs, Pokétch state) live in a tolerant `extras.json`. |
| **Pokémon data** | `PokeAPIClient` with an on-disk TTL cache, an evolution graph and sprite cache, plus cries. No art or sound is bundled. A small table of who evolves from whom and base stat totals (made from the PokéAPI by `scripts/make-species-facts.swift`) ships with the app, so wild levels work offline. |
| **Productivity** | A listen-only `CGEventTap` (counts only) and a GitHub poller, both feeding `XPService` → levels, evolutions and encounters. |
| **PokéDock** | Its own panels at Dock level, with a 60 Hz pointer poll for magnification and auto-hide. It's `.transient` so it disappears in Mission Control. Looks are drawn with Liquid Glass (`glassEffect`), behind-window blur or solid paint. |
| **Pokétch** | One `PoketchHub` that samples CPU, memory, network, battery and SMC fans only while something is on screen. Each app's rules are pure, tested logic. |
| **Media** | `MediaRemote` through an Apple-signed helper process, so it works with Music, Spotify and browsers. |

The project has over **650 tests** (Swift Testing) covering the rules, XP, evolutions, battles, the save format and the dock layout.

```bash
xcodebuild -project PokeNotch.xcodeproj -scheme PokeNotch \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM="" test
```

See [`docs/ROADMAP.md`](docs/ROADMAP.md) for what's done and what's next.

---

## Contributing

Issues and PRs are welcome. Start with [CONTRIBUTING.md](CONTRIBUTING.md). The short version: build and tests must be green, keystrokes are never recorded, and tokens stay in the Keychain.

---

## ☕ Me pague um café / Buy me a coffee

If PokeNotch made your workday a little more fun, you can buy me a coffee with **Pix** 🇧🇷.

Se o PokeNotch deixou seu dia de trabalho mais divertido, me pague um café via **Pix**:

**Chave Pix:** `jvcastrocunha@gmail.com`

Thank you! Obrigado! 💛

---

## Credits

- Built on **[NotchLand](https://github.com/scienceLabwork/NotchLand)** by Rudra Shah (Apache 2.0): the notch window, animations, media, HUD and calendar groundwork.
- Pokémon data and sprites from **[PokéAPI](https://pokeapi.co)**. Weather from **[Open-Meteo](https://open-meteo.com)**.

## Legal

PokeNotch is an unofficial, non-commercial **fan project**. It is not affiliated with, endorsed by or sponsored by Nintendo, Creatures Inc., GAME FREAK or The Pokémon Company. Pokémon and Pokémon character names are trademarks of Nintendo. No game artwork ships with the app; sprites are downloaded from PokéAPI at runtime.

The code is licensed under the [Apache License 2.0](LICENSE). See [NOTICE](NOTICE) for attributions.
