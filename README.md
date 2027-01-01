# ChaseScore

ChaseScore shows a score for each player's gear, using the stat weights for their spec. It is a gear comparison, not a promise about how well someone plays.

This is the newest build, 0.7.0-alpha13. It is an alpha. Expect bugs, incomplete item reads and changes between builds.

## What is new in alpha13

**Your own score now counts the best set you have worn.**

### Fixed

- Your score could be lower than a full set you had really worn, because set bonuses and the hit limit were not weighed for the set as a whole. It now keeps the best set you wear in each spec, on every character you play, and does not go below it. If this affected you, your score goes up.
- On your own card, an older day showed the score of your best gear beside whatever you wore that day, such as PvP gear. Each day now shows the score of the gear in the picture.

### Also new

- A newer player list: almost 50,000 scores for over 40,000 players.

### Good to know

- The scoring has not changed. Other players are scored as before.
- After updating, wear your best set once in each spec so it can be kept.

## What was new in alpha12

**Your score will probably change. Your gear did not get worse.** 1,000 is now the best gear set a player can really wear, found by simulating thousands of sets for each spec. With the same gear, about three in four level 60s score lower, usually by about 35 points. Hunters drop the most, by about 90 to 130. Fury Warriors go up by about 45.

### Scoring

- Procs, on-use trinkets and set bonuses now count, and so do the new raid tier sets.
- Hit counts until your abilities stop missing a raid boss. After that it adds nothing, or about half as much with two weapons.
- Bears have their own score, places and 1,000 set. A druid in tank gear is no longer ranked against cats.
- Expertise counts for every melee spec, not only warriors.
- Assassination Rogues without two daggers score lower, because they cannot use Mutilate.
- Tank sets follow our own rule: enough threat first, then the most health and avoidance.
- Restoration Druid uses healing code the simulator's authors have not approved yet, so it may still change a little.

### Also new

- The gear planner and the Players board have a Bear button for druids.
- After you log in, a card says "Counting players..." until everyone is counted. Before, it could show a place that was far too high.
- A newer player list: over 44,000 scores for over 36,000 players.

### Good to know

- Point records and ranks start again, because old and new scores are never mixed.
- Players you have met get a new score when you look at them.

## What was new in alpha11

- The full player list is in: over 35,000 scores for about 30,000 players from the start. If you have read a player's gear yourself, your score is the one shown.
- The list loads in small steps after you log in, and an open board redoes itself less often.
- The Guilds page still counts only players you have met.

## What was new in alpha10

- Under level 60, 1,000 is now the best gear you could have at your level, not raid gear. Level 60 scores are the same as before.
- Players under 60 get their own places and colours: 50 to 59, 40 to 49, 30 to 39, 20 to 29 and under 20. Level 60s are listed first.
- The Roles page opens faster with a long player list.

## What was new in alpha8

- Three buttons and labels no longer sit on top of each other.

## What was new in alpha7

**Your score will look lower. Your gear did not get worse.** 1,000 is best in slot again, and that set now has Hyjal Summit, The Barrow Deeps, Onyxia and the raid tier sets in it.

### Scoring
- Crit and hit on gear count for damage casters, and crit counts for healers. They added nothing before.
- Expertise lines on gear count for warriors.
- After this update your game does not score everyone you have met all over again. Each player gets a new score when you look at them, and the board tells you how many are waiting.

### New
- A What's new window opens once after an update. A tick box turns it off.
- Lag guard: if ChaseScore ever gets heavy, its background work rests by itself for two minutes.
- Key bindings for the window, your target's card, looking for group, and on or off.
- Middle-click the minimap button to turn ChaseScore off or on. It tells you when it is off.
- Window size in Settings, and /cs reset if the window is lost off the screen.
- /cs help is ten short lines. /cs help all has every command.
- Looking for group: pick the dungeons you want, see who you already whispered, and keep ten saved ads.
- Guild boards: if a guild member's ChaseScore shares its board, those finished scores show on yours. A switch in Settings turns it off.
- A new icon.

### Good to know
- The point records and ranks start again, because old and new scores are never mixed.

## What was new in alpha6

- Gear export: ChaseScore writes your worn gear, enchants, talents and the wearable items in your bags, bank and mail to its own save file when you log out or `/reload`. Type `/cs export` to copy it into the simulator at [foreverdiff.gg/simulator](https://foreverdiff.gg/simulator) (Import my gear) or into wowsims. The bank and mail are read when you open them. The addon sends it nowhere.

## What was new in alpha5

- Setup and tutorial: opens when you ask for it and starts clean each time. `/cs tour` shows you around again.
- Records come pre-filled with the current best values, without names, so a fresh install no longer announces tiny records.
- Players board rows light up and open that player's card on a click. Your own portrait score shows without a `/reload`.

## What was new in alpha4

- Top-3 medals: gold, silver and bronze for the top three players you have seen in each spec's score and item level, and in each class's record stats. They show on the card, on the Players board and in the hover box.
- Armory link: other players' cards and Looking for more rows have an Armory button that gives you a copyable link to their Blizzard armory page. Set your region (US, EU, KR or TW) in Settings, under Where it comes from.
- Fairer scores: set bonuses, Expertise on gear and weapon skill now count. The score shown stops at 1,000 (the spec's best-in-slot kit); when gear beats that, the hover box also shows the raw number.
- Snapshot progress on the card: a button for each spec you played plus your best snapshots, with an All / Best switch.
- The Players board can show a player's numbers in another spec they were seen in, marked in silver.
- Sync is more reliable: fewer gear reads are dropped while items load, and older reads still waiting catch up instead of starving behind new ones.
- Your own spec: if ChaseScore shows the wrong spec for you, type `/cs spec` and the spec's name or short form (for a hunter: `bm`, `mm` or `sv`). It is used for your own card and score only and shows as "(set by you)". `/cs spec auto` goes back to your talents. Hunter specs are often guessed wrong at the moment; we are working on it.
- Smaller saved file and quicker reloads: each time you log out or `/reload`, ChaseScore keeps full gear for the 1,200 players you saw most recently, plus 1,500 more by name only. The character you are playing, your guild, record holders and anyone you noted, rated or marked are always kept. If you changed Settings > Players kept, ChaseScore keeps at least that many players. The first time a trim removes anything, it says so in chat. Removed data does not come back; type `/cs keep <number>` (up to 20,000) before your first `/reload` on this version to keep more.
- Looking for more has a ChaseScore button on the game's group finder and reads the group finder's own results.
- Less stutter on big saves: the heaviest walks over stored players are spread across frames.

## What was new in alpha3

- Rate your group after a finished run: give the group and each member 1 to 5 stars, with optional notes. Use Later, Skip or Done, and reopen ratings from Runs.
- The main window has one Feedback / Bug button. `/cs bug` and `/cs feedback` prepare a local report for you to copy to CurseForge comments. Nothing is sent automatically.
- Nearby party and raid members are inspected automatically when you are out of combat.

## Install

1. Open this repository's Releases page.
2. Download `ChaseScore-0.7.0-alpha13.zip` from the release's Assets. Do not download GitHub's automatic Source code zip.
3. Unzip it. Inside is one folder named `ChaseScore`.
4. Put that folder in `World of Warcraft/_forever_/Interface/AddOns/`.
5. Restart the game, or type `/reload` if it is already running. Enable ChaseScore in the AddOns list.

The final path should be `World of Warcraft/_forever_/Interface/AddOns/ChaseScore/ChaseScore.toc`. Avoid an extra nested ChaseScore folder. Replace an older ChaseScore folder when updating. This build is for WoW Forever, Interface 16001, not other WoW clients.

## Open it

Type `/cs`, click the minimap button, or set a key under Options, Keybindings, ChaseScore. The in-game Info tab explains the controls and what each number means.

- The hover box and Nameplates show the same gear score.
- Players is the ranked table of people whose gear you have read.
- Card shows a player's gear, score, stats and Collection. Collection has Gear and List views, Everything and spec sub-tabs, and worn versus best-owned items.
- Gear planner lets you try gear swaps and compare score, rank, item level and stats.
- Records keeps the best score and item level seen for each spec. Guilds compares guilds from the players you have seen.
- Vet helps you check a player before inviting them. Runs shows your dungeon runs and pulls.
- `/cs lfm` opens Looking for more, with game listings, filters and invitation screening. Automatic removal defaults to on for failing, fully-read players you invite through that window while you lead the group. There is a 10-second countdown and a Keep button. Turn automatic removal off if you do not want it. Unread players are not removed.

Scores depend on readable gear and the selected spec weights. An unknown or partial read is not a zero score. This public build does not include personal wealth/trading tools or auction-stock gear suggestions.

## Feedback and updates

Use the Feedback / Bug button, `/cs bug` or `/cs feedback` to write a report, copy it and paste it at https://www.curseforge.com/wow/addons/chasescore/comments. Bug reports ask what you did, what you expected and what happened; the build number and recent addon errors are added with known names removed. The last 20 reports stay on this computer. Nothing is sent automatically. Review your text before posting.

CurseForge link once this build is approved: https://www.curseforge.com/wow/addons/chasescore

The release zip comes with a player list: character names, guilds, levels, item levels, scores and the day each was read. It is made again for each release and is not kept in this repository.

Player records sync with other copies. Automatic sync does not send place or layer data by default. Zone-finder answers are opt-in; a deliberate join-layer request discloses that it includes your zone.

See `ATTRIBUTION.txt` for retained game-data credits. No additional licence grant is made by this repository.
