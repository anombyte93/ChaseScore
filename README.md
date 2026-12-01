# ChaseScore

ChaseScore shows a score for each player's gear, using the stat weights for their spec. It is a gear comparison, not a promise about how well someone plays.

This is the newest build, ahead of CurseForge approval: 0.7.0-alpha3. It is an alpha. Expect bugs, incomplete item reads and changes between builds.

## What is new in alpha3

- Rate your group after a finished run: give the group and each member 1 to 5 stars, with optional notes. Use Later, Skip or Done, and reopen ratings from Runs.
- The main window has one Feedback / Bug button. `/cs bug` and `/cs feedback` prepare a local report for you to copy to CurseForge comments. Nothing is sent automatically.
- Nearby party and raid members are inspected automatically when you are out of combat.
- Looking for more (`/cs lfm`) and the Collection Gear/List views remain included.

## Install

1. Open this repository's Releases page.
2. Download `ChaseScore-0.7.0-alpha3.zip` from the release's Assets. Do not download GitHub's automatic Source code zip.
3. Unzip it. Inside is one folder named `ChaseScore`.
4. Put that folder in `World of Warcraft/_forever_/Interface/AddOns/`.
5. Restart the game, or type `/reload` if it is already running. Enable ChaseScore in the AddOns list.

The final path should be `World of Warcraft/_forever_/Interface/AddOns/ChaseScore/ChaseScore.toc`. Avoid an extra nested ChaseScore folder. Replace an older ChaseScore folder when updating. This build is for WoW Forever, Interface 16001, not other WoW clients.

## Open it

Type `/cs`. The in-game Info tab explains the controls and what each number means.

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

Player records sync with other copies. Automatic sync does not send place or layer data by default. Zone-finder answers are opt-in; a deliberate join-layer request discloses that it includes your zone.

See `ATTRIBUTION.txt` for retained game-data credits. No additional licence grant is made by this repository.
