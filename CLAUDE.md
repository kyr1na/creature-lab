# Creature Lab: notes for Claude

Roblox game (working title "Creature Lab"): players run a science lab, play short hands-on mini-games to
bioengineer cute, slightly unstable voxel creatures, then collect, show off and trade them.
It is the core of a wider brand (TikTok, YouTube, website, merch), so creatures and characters must be
original and merch-friendly.

Full design doc (source of truth for game design): https://claude.ai/artifact/EVfbAEgnupEFJ1mXhoxvfb

## Current phase

Phase 1 prototype: grey-box lab, DNA Splicer + Spark Starter mini-games, 4 ingredients, 10 creatures.
Mini-games are v2 (Splicer = timing + combos + golden genes; Spark = 3 pulses + overcharge) with sounds.

Decided next (see design doc): players will BOTH discover the 10 species AND build their own creatures in an
Assembly Bay (Spore-like, but original): experiments brew body parts, parts snap onto attach points,
colour with the Bio-Gel Mixer, Spark Starter brings it to life with a stability score. Creations are
saved as small data (parts + colours + name + designer) so they can be traded; "Designed by" stays forever.
Snap-on parts only (no free sculpting) for mobile + moderation; names go through TextService filtering.

## Project layout (Rojo, see default.project.json)

- `src/shared/` → ReplicatedStorage.Shared
  - `Config.luau`: ALL tunable numbers and content (ingredients, creatures, grades, odds, prices, mini-game tuning)
  - `CreatureFactory.luau`: builds placeholder voxel creature models (used by server and client)
- `src/server/` → ServerScriptService.Server
  - `Main.server.luau`: remotes, experiment sessions, rewards, lightning reveal, followers, players
  - `WorldBuilder.luau`: builds the grey-box lab from parts at server start
  - `PlayerData.luau`: DataStore load/save (store `CreatureLab_v1`)
- `src/client/` → StarterPlayerScripts.Client
  - `Main.client.luau`: HUD, panels (picker, reveal, log, shop, my creatures), experiment flow
  - `UI.luau`: UI helpers (panels, buttons, toasts, viewports) + juice (popText, burst, shake)
  - `Sfx.luau`: plays sounds listed in `Config.Sounds` (built-in Studio sounds for now)
  - `Minigames/`: one module per mini-game, each `Run(screenGui, ...) -> score 0-100`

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
and test pure logic (Config) in the `luau` runtime with stubbed Color3/Vector3.

## Known shortcuts to fix before launch

- Server trusts client mini-game scores (clamped + minimum time).
- Sounds are Studio built-ins (swap for Creator Store ones); creatures are placeholder blocks; no game passes / developer products yet.
