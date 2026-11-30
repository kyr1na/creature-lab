# Creature Lab: notes for Claude

Roblox game (working title "Creature Lab"): players run a science lab, play short hands-on mini-games to
bioengineer cute, slightly unstable voxel creatures, then collect, show off and trade them.
It is the core of a wider brand (TikTok, YouTube, website, merch), so creatures and characters must be
original and merch-friendly.

Full design doc (source of truth for game design): https://claude.ai/artifact/EVfbAEgnupEFJ1mXhoxvfb

## Current phase

Phase 1 prototype: grey-box lab, DNA Splicer + Spark Starter mini-games, 4 ingredients, 10 creatures.
Mini-games are v2 (Splicer = timing + combos + golden genes; Spark = 3 pulses + overcharge) with sounds.

Assembly Bay v1 is built: players BOTH discover the 10 species AND design their own creatures.
- Every experiment brews a body part: style = one of the two ingredients, slot = Eyes/Top/Back/Tail/Legs,
  variant from grade (Sloppy -> Mutated, Good -> Normal, Perfect -> Shiny). 20 parts x 3 variants.
- Discovered species unlock bodies. Parts snap onto fixed attach points; sizes S/M/L; 12-color palette.
- Stability (shared `Creations.Stability`) scales the Spark Starter zones; spark < 50 = quirky.
- Creations are stored as data `{ design, quirk, designerId, designerName }` in `data.creatures`
  alongside species `{ id, shiny, quirk }`. Use `CreatureFactory.BuildEntry(entry)` for either.
- Names go through TextService filtering on the server. Snap-on parts only (mobile + moderation).

Ingredient gathering is built: the Gathering Grounds (outside the lab's open front, z 40-104) has 12 spots,
3 per ingredient. Each spot runs a 2-3s micro-game (Goo=Scoop, Spark=Flash, Fluff=Pluck, Frost=Chip).
The server reserves the spot, checks distance, pays out (`Gathering.AmountFor`), empties it, and refills it
after `Config.Gathering.respawnSeconds`; refilled spots can be RARE (3x + coins, gold glow, server announce).

Trading is built: creatures + ingredients only (no coins). Every stored creature has a permanent `uid`
(old saves are migrated in PlayerData's reconcile); offers reference uids, never list positions.
Any change un-accepts both sides; both accept -> 3s countdown -> pure `Trading.Execute` re-checks
everything and swaps all-or-nothing -> both players saved immediately. Designer credit travels with creations.

Bio-Gel Mixer is built: palette has 14 colors; 1-6 are free, 7-14 are unlocked by matching them at the
mixer station. Their colors are computed from gel recipes (`Config.GelMixer.recipes`) so every target is
exactly reachable. A try costs the recipe's ingredient gels (tints free). The client only sends poured
amounts; the server checks them (`GelMixer.CleanAmounts`: capacity, pour-rate vs time) and scores the
color itself (`Config.MixGel` + `Config.GelScore`). Unlocked colors live in `data.colors` with STRING keys.

Save locking is built (`SessionLock.luau`, pure + tested; used by `PlayerData`). Saves are records
`{ format = "locked-save", data, lock = { jobId, time } }` (old raw saves are wrapped automatically).
Join = UpdateAsync claim (waits for another server to let go, takes over a stuck claim on the last try);
every save/autosave only writes if this server still owns the claim and refreshes it; leaving/shutdown
releases it. A server that lost its claim stops saving and kicks the player ("rejoin"). Always save via
`PlayerData.Save` (never SetAsync directly).

Not built yet: creature show.

## Project layout (Rojo, see default.project.json)

- `src/shared/` → ReplicatedStorage.Shared
  - `Config.luau`: ALL tunable numbers and content (ingredients, creatures, grades, odds, prices, mini-game tuning)
  - `CreatureFactory.luau`: builds species (`Build`) and player creations (`BuildCreation`, part builders per slot/style)
  - `Creations.luau`: design validation + stability rules (shared so preview == server)
- `src/server/` → ServerScriptService.Server
  - `Main.server.luau`: remotes, experiment sessions, rewards, lightning reveal, followers, players
  - `WorldBuilder.luau`: builds the grey-box lab from parts at server start
  - `PlayerData.luau`: DataStore load/save with session locking (store `CreatureLab_v1`)
  - `SessionLock.luau`: pure claim/save rules used inside UpdateAsync (tested)
  - `Gathering.luau`: gathering spots: reservations, rewards, respawn, rare spots
  - `Trading.luau`: trade requests, live trades, accept/countdown; `Trading.Execute` is pure (tested)
  - `GelMixer.luau`: color unlock sessions; `CleanAmounts` anti-cheat is pure (tested)
- `src/client/` → StarterPlayerScripts.Client
  - `Main.client.luau`: HUD, panels (picker, reveal, log, shop, my creatures), experiment flow
  - `UI.luau`: UI helpers (panels, buttons, toasts, viewports) + juice (popText, burst, shake)
  - `Sfx.luau`: plays sounds listed in `Config.Sounds` (built-in Studio sounds for now)
  - `IngredientIcon.luau`: code-drawn ingredient icons (or `Config.Ingredients[id].image` if set)
  - `AssemblyBay.luau`: the creature editor + bring-to-life flow
  - `Trade.luau`: player list, incoming request cards, trade window
  - `GelMixer.luau`: Bio-Gel Mixer station panel (color list, costs) -> `Minigames/BioGel.luau`
  - `Minigames/`: one module per mini-game, each `Run(screenGui, ...) -> score 0-100`
    (`Gather.luau` holds the four gathering micro-games)

## Rules

- New content and numbers go in `Config.luau`, not hard-coded in scripts.
- Every ingredient pair must map to a creature (no dead recipes).
- Mobile-first: every interaction must work with one finger; panels scale down on small screens.
- Server is the authority on coins, ingredients and creatures. Never trust client values beyond clamped scores.
- "Make it exist, make it good later": placeholder art is fine; keep models swappable.
- Monetization: nothing affecting creatures is Robux-only; show odds on anything random; never interrupt a mini-game with an offer.
- Original IP only: don't copy characters, names or art from existing games.

## Checking code

Studio isn't available in cloud sessions. At minimum, syntax-check with `luau-compile --binary <file>`
and run the pure-logic tests: `tests/run.sh path/to/luau` (Config, Creations, Gathering, Trading, GelMixer, SessionLock;
Roblox types are stubbed by the script). Add a `tests/*.test.luau` file when you add pure logic.
The Luau CLI (luau, luau-compile, luau-analyze) is in the luau-lang/luau GitHub releases (luau-ubuntu.zip).
A Studio place file can be built with Rojo: `rojo build default.project.json -o CreatureLab.rbxlx`.

## Known shortcuts to fix before launch

- Server trusts client mini-game scores (clamped + minimum time).
- Trades save both players separately (DataStores can't save two keys at once). If a server crashes in the
  split second between the two saves, one side's save can be lost. Rare; a trade receipt log could repair it.
- Sounds are Studio built-ins (swap for Creator Store ones); creatures are placeholder blocks; no game passes / developer products yet.
