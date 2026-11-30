# CLAUDE.md

Orientation for Claude working on leStats. Read this first.

## What this is

**The mission** (the owner's words): *A clean and simple visual aid that reports the player's raid readiness by showing the stats and highlighting anything lacking.* Judge every change
against it, and keep it simple.

leStats is a WoW: Forever addon (Interface 16001): a small readout of the stats
that matter for the player's spec, against a level 63 boss or the target's level,
coloured against each stat's target. Every class and spec has a profile with
defaults from Wowhead's Forever guides; advanced mode lets the player tune them
and reset them. It started as a rebuild of the owner's "Physical DPS Stats"
WeakAura, which it keeps full parity with.

**Nothing is built yet.** The plan is in ROADMAP.md (*The plan*), drafted
2026-11-29, its questions settled 2026-11-30, and waiting for the owner's go.
Don't write code until the owner says so; discuss changes to the plan first.

The maths comes from the WoWSims Forever engine (`github.com/wowsims/forever`),
the APIs from Blizzard's Forever UI code (`github.com/Gethe/wow-ui-source`,
branch `forever`, the `Camelot` folders). Check both before trusting a number or
an API; never fill gaps from memory of original Classic. Guide numbers come from
Wowhead's Forever pages only (`wowhead.com/forever/...`): never Classic, Era or SoD
guides. Wowhead blocks direct reads and search summaries can blend in Classic
pages, so cross-check every number with the WoWSims maths.

## Layout

- `README.md`, `CHANGELOG.md`, `DEPLOY.md`, `SECURITY.md`, `ROADMAP.md`: the
  standard docs
- `CLAUDE.md`: this file

Planned (ROADMAP *Next*), following leBoof/lecdm/leProfit: `leStats/` (the
addon: `.toc`, `Build.lua`, `Core.lua`, feature files, `UI/`, generated
`Data/Guides.lua`), `tools/` (`install_forever.cmd`, `gen_data.py`,
`update_data.cmd/.py`, `make_release.py`), `tests/` (lupa runner, fake client,
smoke test), `release/`, `art/`, plus TESTING.md and LISTING.md. Update this list
as they appear.

## Workflow

1. Start from the latest: pull before changing anything.
2. Make the change with tests.
3. **Update the docs in the same commit.** Every change updates the docs it
   affects:
   - README.md: setup and usage
   - CHANGELOG.md: an entry under *Unreleased*
   - DEPLOY.md: when deploying or running it live changes
   - SECURITY.md: when secrets, access or permissions change
   - ROADMAP.md: when something on it is done, or new plans are made
   - this file: when the layout, workflow or conventions change
4. Run the checks, then commit. There are none yet (no code); add the lint
   and test commands here once they exist.

## Conventions

Set with the first code; the plan is to follow the sibling addons (leBoof,
lecdm, leProfit in the workspaces next to this one):

- Lua 5.1, no libraries (LibSharedMedia optional, fonts only), tabs, `local _, ns = ...`.
- Names: `leStats` folder and title, `leStatsCharDB` (per character), `/lestats`,
  `leStats-<version>.zip`, tags `v<version>`.
- Version alone in any UI; the build number only in chat.
- Check every stat value with `issecretvalue` before maths; events, not timers.
- Guide data is generated from `tools/guides.json`; never edit `Data/Guides.lua`.

## Don't

- Commit secrets (`.env`, keys, tokens).
