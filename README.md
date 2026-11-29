# Creature Lab: Prototype (Phase 1)

A grey-box prototype of the core loop: **pick 2 ingredients → DNA Splicer → Spark Starter → creature reveal → keep or sell**.
The scripts build the entire lab themselves, so you start from an empty Baseplate.

## What's in it

- A grey-box lab with 3 stations: **DNA Splicer** bench, **Spark Starter** machine (with lightning that everyone in the server sees), and the **Supply Shelf** shop
- 2 mini-games (tap-to-rotate DNA pieces, hold-and-release spark meter), working on mouse, touch, and Space
- Grades (Sloppy / Good / Perfect) that change shiny and quirk odds
- 4 ingredients → **10 creatures** (every ingredient pair makes one), with shiny and quirky variants
- Creatures you keep follow you around; you can switch or sell them in **My Creatures**
- **Creature Log** with silhouettes of the ones you haven't found
- Lab Coins, ingredient shop, leaderboard (Coins / Found), and a plaza board listing the server's latest discoveries
- Saving with DataStores (see setup step 4)

## Setup: Option A, Rojo (recommended)

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/) (the VS Code extension is easiest) and the Rojo plugin in Roblox Studio.
2. In this folder run `rojo serve`.
3. In Studio, open a new **Baseplate**, open the Rojo plugin, click **Connect**.
4. Optional, for saving: **Game Settings → Security → Enable Studio Access to API Services** (the place must be published first).
5. Press **Play**.

## Setup: Option B, copy and paste by hand

Create these in Studio's Explorer and paste each file's contents in:

| Studio location | Type | File |
| --- | --- | --- |
| ReplicatedStorage → Folder `Shared` | ModuleScript `Config` | `src/shared/Config.luau` |
| ReplicatedStorage → `Shared` | ModuleScript `CreatureFactory` | `src/shared/CreatureFactory.luau` |
| ServerScriptService → Folder `Server` | Script `Main` | `src/server/Main.server.luau` |
| ServerScriptService → `Server` | ModuleScript `WorldBuilder` | `src/server/WorldBuilder.luau` |
| ServerScriptService → `Server` | ModuleScript `PlayerData` | `src/server/PlayerData.luau` |
| StarterPlayer → StarterPlayerScripts → Folder `Client` | LocalScript `Main` | `src/client/Main.client.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `UI` | `src/client/UI.luau` |
| StarterPlayerScripts → `Client` → Folder `Minigames` | ModuleScript `DnaSplicer` | `src/client/Minigames/DnaSplicer.luau` |
| StarterPlayerScripts → `Client` → `Minigames` | ModuleScript `SparkStarter` | `src/client/Minigames/SparkStarter.luau` |

Names must match exactly (scripts find each other by name).

## Playtest checklist

- [ ] Walk to the DNA Splicer, press E (or tap the prompt), pick 2 ingredients, start
- [ ] DNA Splicer: tap pieces until they all lock green
- [ ] Spark Starter: hold, release in the green zone
- [ ] Lightning hits the pad, the creature appears there and in the reveal panel
- [ ] Keep it: it walks over and follows you, bouncing when you move
- [ ] Creature Log shows it; undiscovered ones are silhouettes
- [ ] Run out of an ingredient, then buy more at the Supply Shelf
- [ ] Test on phone size: Studio **Test → Device** emulator
- [ ] Test with 2 players: **Test → Clients and Servers → 2 Players**

**The big question for this phase: are the experiments fun to repeat?** Tune the numbers in `Config.luau`
(timer lengths, sweet-spot size, shiny odds, prices) before building anything new.

## Where to change things

- All numbers and creatures: `src/shared/Config.luau`
- Creature placeholder looks: `src/shared/CreatureFactory.luau` (swap for real models later)
- Lab layout: `src/server/WorldBuilder.luau`
- Mini-games: `src/client/Minigames/`

## Known prototype shortcuts (fix before launch)

- The server trusts the mini-game scores the client sends (it clamps them and enforces a minimum time). Move score checking to the server before real launch.
- No sounds yet. Add sound IDs from the Creator Store for sparks, locks, the reveal, and coins.
- Creature models are simple blocks; replace with Blender or Studio models.
- No game passes or developer products yet. See the Monetization section of the design doc.
