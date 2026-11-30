# Creature Lab: Prototype (Phase 1)

A grey-box prototype of the core loop: **pick 2 ingredients → DNA Splicer → Spark Starter → creature reveal → keep or sell**.
The scripts build the entire lab themselves, so you start from an empty Baseplate.

## What's in it

- A grey-box lab with 3 stations: **DNA Splicer** bench, **Spark Starter** machine (with lightning that everyone in the server sees), and the **Supply Shelf** shop
- 2 mini-games, working on mouse, touch, and Space:
  - **DNA Splicer:** genes scroll past; tap when one is in the zone. Combos, golden genes, PERFECT/GOOD/MISS
  - **Spark Starter:** 3 pulses that get harder; release in the green zone, and holding too long OVERCHARGES
- Sound effects and screen feedback (pop-up text, bursts, shake, goo splats)
- Grades (Sloppy / Good / Perfect) that change shiny and quirk odds
- 4 ingredients → **10 creatures** (every ingredient pair makes one), with shiny and quirky variants
- Creatures you keep follow you around; you can switch or sell them in **My Creatures**
- **Assembly Bay:** every experiment also brews a body part (20 parts, each Normal / Mutated / Shiny).
  Pick a body from a species you've discovered, snap on parts, choose sizes and colors, name it, and bring it
  to life with the Spark Starter. Less stable designs are harder to spark. Your name stays on it as the designer.
- **Gathering Grounds** (out the lab's open front): 12 spots (slime puddles, spark crystals, fluff bushes,
  frost rocks), each with a quick micro-game. Spots refill after 75 seconds; some come back RARE (gold glow, 3x)
- **Trading:** press **Trade** (top right), pick a player, and swap creatures and ingredients. Any change
  un-accepts both sides, both must accept, then a 3-second countdown before the swap. Designer credit stays.
- **Bio-Gel Mixer** (right side of the lab): 6 colors are free; mix gels to match the other 8 and unlock them
  for your creations. Each try costs the recipe's ingredients. 92%+ match = bonus coins
- Ingredient icons drawn in code (set `image` in `Config.Ingredients` to use uploaded images instead)
- **Creature Log** with silhouettes of the ones you haven't found
- Lab Coins, ingredient shop, leaderboard (Coins / Found), and a plaza board listing the server's latest discoveries
- Saving with DataStores (see setup step 4)

## Setup: Option A, Rojo (recommended)

1. Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/) (the VS Code extension is easiest) and the Rojo plugin in Roblox Studio.
2. In this folder run `rojo serve`.
3. In Studio, open a new **Baseplate**, open the Rojo plugin, click **Connect**.
4. Optional, for saving: **Game Settings → Security → Enable Studio Access to API Services** (the place must be published first).
   Saving uses session locking: if you join while your data is still open in another server, loading can take
   up to ~15 seconds while that server saves and lets go.
5. Press **Play**.

## Setup: Option B, copy and paste by hand

Easiest: open `CreatureLab.rbxlx` (build it with `rojo build default.project.json -o CreatureLab.rbxlx`).
Or create these in Studio's Explorer and paste each file's contents in:

| Studio location | Type | File |
| --- | --- | --- |
| ReplicatedStorage → Folder `Shared` | ModuleScript `Config` | `src/shared/Config.luau` |
| ReplicatedStorage → `Shared` | ModuleScript `CreatureFactory` | `src/shared/CreatureFactory.luau` |
| ReplicatedStorage → `Shared` | ModuleScript `Creations` | `src/shared/Creations.luau` |
| ServerScriptService → Folder `Server` | Script `Main` | `src/server/Main.server.luau` |
| ServerScriptService → `Server` | ModuleScript `WorldBuilder` | `src/server/WorldBuilder.luau` |
| ServerScriptService → `Server` | ModuleScript `PlayerData` | `src/server/PlayerData.luau` |
| ServerScriptService → `Server` | ModuleScript `Gathering` | `src/server/Gathering.luau` |
| ServerScriptService → `Server` | ModuleScript `Trading` | `src/server/Trading.luau` |
| ServerScriptService → `Server` | ModuleScript `GelMixer` | `src/server/GelMixer.luau` |
| ServerScriptService → `Server` | ModuleScript `SessionLock` | `src/server/SessionLock.luau` |
| StarterPlayer → StarterPlayerScripts → Folder `Client` | LocalScript `Main` | `src/client/Main.client.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `UI` | `src/client/UI.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `Sfx` | `src/client/Sfx.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `IngredientIcon` | `src/client/IngredientIcon.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `AssemblyBay` | `src/client/AssemblyBay.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `Trade` | `src/client/Trade.luau` |
| StarterPlayerScripts → `Client` | ModuleScript `GelMixer` | `src/client/GelMixer.luau` |
| StarterPlayerScripts → `Client` → `Minigames` | ModuleScript `BioGel` | `src/client/Minigames/BioGel.luau` |
| StarterPlayerScripts → `Client` → Folder `Minigames` | ModuleScript `DnaSplicer` | `src/client/Minigames/DnaSplicer.luau` |
| StarterPlayerScripts → `Client` → `Minigames` | ModuleScript `SparkStarter` | `src/client/Minigames/SparkStarter.luau` |
| StarterPlayerScripts → `Client` → `Minigames` | ModuleScript `Gather` | `src/client/Minigames/Gather.luau` |

Names must match exactly (scripts find each other by name).

## Playtest checklist

- [ ] Walk to the DNA Splicer, press E (or tap the prompt), pick 2 ingredients, start
- [ ] DNA Splicer: tap as genes cross the green zone; try for a combo and a golden gene
- [ ] Spark Starter: 3 pulses; release in the green zone; try overcharging once to see the goo
- [ ] Lightning hits the pad, the creature appears there and in the reveal panel
- [ ] Keep it: it walks over and follows you, bouncing when you move
- [ ] Creature Log shows it; undiscovered ones are silhouettes
- [ ] The reveal says which body part you brewed
- [ ] Assembly Bay (pink turntable on the left): pick a body, add parts, change sizes and colors, name it
- [ ] Bring it to life: the stability bar changes how hard the spark is; it should walk off the pad and follow you
- [ ] My Creatures shows it as "Designed by you"
- [ ] Walk out the front of the lab to the Gathering Grounds and try all four spot types
- [ ] The HUD counter bounces when you gather; used spots fade and come back after 75s
- [ ] Find a gold-glowing RARE spot (2 start rare) for 3x ingredients + coins
- [ ] Bio-Gel Mixer: pick a color, hold bottles to pour, watch the Match %, press MIX at 75%+
- [ ] In the Assembly Bay, locked colors are faded with a "?"; mixed ones become usable
- [ ] Trading needs 2 players: **Test → Clients and Servers → 2 Players → Start**
- [ ] Player 1: Trade → Request; Player 2: Accept on the card that appears on the right
- [ ] Add creatures and ingredients on both sides; any change clears both ACCEPTED badges
- [ ] Both accept, then a 3-second countdown; creatures swap and followers update; "by [name]" stays on creations
- [ ] Run out of an ingredient, then buy more at the Supply Shelf
- [ ] Test on phone size: Studio **Test → Device** emulator
- [ ] Test with 2 players: **Test → Clients and Servers → 2 Players**

**The big question for this phase: are the experiments fun to repeat?** Tune the numbers in `Config.luau`
(timer lengths, sweet-spot size, shiny odds, prices) before building anything new.

## Tests

Pure game logic (recipes, creations, gathering rewards, trades, gel mixing) has tests that run without Roblox:
`tests/run.sh path/to/luau` (get `luau` from the luau-lang/luau GitHub releases).

## Where to change things

- All numbers and creatures: `src/shared/Config.luau`
- Creature placeholder looks: `src/shared/CreatureFactory.luau` (swap for real models later)
- Lab layout: `src/server/WorldBuilder.luau`
- Mini-games: `src/client/Minigames/`

## Known prototype shortcuts (fix before launch)

- The server trusts the mini-game scores the client sends (it clamps them and enforces a minimum time). Move score checking to the server before real launch.
- Sounds are Roblox Studio's built-in ones (set in `Config.Sounds`). Swap for Creator Store sounds for better quality.
- Creature models are simple blocks; replace with Blender or Studio models.
- Trades save the two players one after the other; a server crash in between could lose one side's save (rare).
- No game passes or developer products yet. See the Monetization section of the design doc.
