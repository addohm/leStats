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

The plan is in ROADMAP.md (*The plan*), agreed 2026-11-30, and built in the
steps under *Next*. Steps 1 (skeleton), 2 (melee maths), 3 (the readout), 4
(profiles), 5 (hover tooltips), 6 (the other families), 7 (the options window),
8 (advanced mode) and 9 (the release kit) are done, released as 1.0.0 (2026-12-27);
1.1.0 (2026-12-28) adds any stat to a spec:
every spec has a profile picked from the talents and sees its lines on screen,
each with a tooltip; the options have their own window, and advanced mode tunes
targets. Next is what the owner finds in game. Discuss any change to the plan with the
owner first.

The maths comes from the WoWSims Forever engine (`github.com/wowsims/forever`),
the APIs from Blizzard's Forever UI code (`github.com/Gethe/wow-ui-source`,
branch `forever`, the `Camelot` folders). Check both before trusting a number or
an API; never fill gaps from memory of original Classic. Guide numbers come from
Wowhead's Forever pages only (`wowhead.com/forever/...`): never Classic, Era or SoD
guides. Wowhead blocks direct reads and search summaries can blend in Classic
pages, so cross-check every number with the WoWSims maths.

## Layout

- `leStats/`: the addon.
  - `leStats.toc`: the file list, `## Version` (the only version source),
    SavedVariables. A `.toc` change needs a full game restart, not `/reload`.
  - `Build.lua`: `ns.build = nil` here; the install script stamps the commit
    into the installed copy.
  - `Core.lua`: settings (`ns.DEFAULTS`, `Migrate`), events gathered into one
    update on the next frame (`ns.OnUpdate`, `ns.Soon`), combat state
    (`ns.InCombat`, `ns.AfterCombat` for what must wait until combat ends),
    `ns.Set` (a setting's change: after combat, then `ns.Refresh` applies it
    everywhere), `ns.Enabled`, `ns.ICON`, slash commands.
  - `Util.lua`: `ns.Try`, secret values (`ns.IsSecret`, `ns.Num`), timing for
    `/lestats perf` (`ns.Timed`).
  - `Combat.lua`: the attack-table maths, pure functions (no game calls), the
    WoWSims Forever formulas: `Combat.Hand`, `Combat.Melee` (caps, what's left,
    the crit cap), `Combat.SpellMiss`, `Combat.Defender` (a target attacking a
    tank: crit, miss, avoidance, crushing blows). Tested against WoWSims' own
    expected values.
  - `Data/Guides.lua`: generated from `tools/guides.json`, never edited by hand:
    per class its three trees' profiles in the talent frame's order; per
    profile its guide, priority and lines (`key`, `target` vs a level 63 boss,
    `shown`, `note`).
  - `Profiles.lua`: which profile applies (`ns.Profile.key`, `.data`): the tree
    with the most points (C_Traits, as Forever's talent frame), Bear form,
    or one pinned with `/lestats profile` (`ns.db.profile`). Worked out again
    only after talent, dual spec and form events (`Invalidate`).
  - `Lines.lua`: the shared core. Families register `Read(s, profile)`,
    `make[key](s, entry)` and `levels[key](s, entry, level)`; it reads one
    snapshot of what the profile needs, keeps the last readable value of each
    stat while the game hides them (`Keep`, `Fetch`, `stale`), makes the
    profile's lines in its order (`key`, `label`, `text`, `short`, `status`,
    `detail`, `optional`, `entry`, `profile`, `added`; in the player's order per
    spec, `Entries`, `Move`, `ns.db.order`; the stats the player added to a spec
    beyond its guide, `ProfileLines`, `Addable`, `Add`, `Remove`, `GROUPS`,
    `ns.db.added`; which show, per spec, `Shown`, `SetShown`, `ns.db.shown`;
    the player's own targets in advanced mode, `Tuned`,
    `SetTuned`, `ns.db.tuned`, marked `tuned`), the tooltip rows (`Levels`, 63
    down to the player's lowest level), the header and `/lestats status`. A guide's target
    assumes a boss and skill at the level's maximum; it moves as far as the
    maths' cap does for the real target and skill (`Goal`).
  - The families, as Forever's character sheet reads them: `Melee.lua` (hit,
    expertise, crit and its cap, weapon skill, AP, damage, the attack table;
    `Melee.SkillLine`, `Melee.Skill`), `Ranged.lua`, `Spell.lua` (spell and
    healing lines, haste) and `Tank.lua` (Defense, avoidance, block value,
    armor, health).
  - `UI/Readout.lua`: the on-screen block (or one compact line, one text per
    part), kept by its top centre (`position = { x, y, "TOP" }`, an even width) so
    it grows from the centre: draws the lines, fades, lock and drag, test mode, and the hover
    tooltips (a region over each stat that takes mouse movement but not clicks;
    per-level rows from `Lines.Levels`, worked out on hover). Redraws only on
    `ns.Soon`'s update; fonts are restyled only in `Readout.Apply` (settings
    changes).
  - The options window, in the house style (as Lecdm's): `UI/Theme.lua` (gold
    or class colour), `UI/Widgets.lua` (option rows and `UI.Stack`),
    `UI/Window.lua` (tabs, Defaults, resize, the Options → AddOns entry),
    `UI/Pages.lua` (General, Readout, Lines: show boxes, arrows, Add a stat and
    the remove cross), `UI/Targets.lua` (the Targets
    tab, there only in advanced mode: a page's `shown`), `UI/Minimap.lua` (the
    minimap button and the addon compartment).
- `tests/`: `run_tests.py` (the checks), `wowmock.lua` (a fake client: events
  from Forever's API docs only, secret values that error when touched),
  `smoke.lua` (the scenarios).
- `tools/guides.json`: every class's trees and every spec's profile, from the
  Wowhead Forever guides (URL, title, dates, priority, lines and targets).
  `tools/gen_data.py` checks it (Forever URLs only, known lines) and writes
  `Data/Guides.lua`; the tests fail if the two differ.
- `tools/install_forever.cmd`: the owner runs it on the PC (CRLF, see DEPLOY.md).
- `tools/update_data.cmd` / `.py`: the owner's updater (as leProfit's, in revtunnel's
  style): pull, compare each spec's WoWSims Forever caps with `guides.json` (it
  lists, never changes), rebuild `Data/Guides.lua`, test, commit, push, install.
  Keep it in step with the data. The tests check its `parse_caps` on a sample.
- `tools/make_release.py`: `release/leStats-<version>.zip` from the committed
  `leStats/` folder.
- `TESTING.md`: the in-game checklist for the current build.
- The standard docs: README, CHANGELOG, DEPLOY, SECURITY, ROADMAP, this file.

- `art/make_logo.py`: draws the icon (`art/lestats-icon-<size>.png`, and the game's
  `leStats/Media/Icon.tga`) and the listing banner (`art/lestats-banner.png`); needs
  Pillow and the Inter fonts in `.scratch/fonts`. Don't open the rendered images to
  check them: sample pixels instead.

- `LISTING.md`: the CurseForge and Wago page (summary, description, screenshots to
  take, release notes); keep its feature list in step with README.md.

- `release/`: the release zips (`tools/make_release.py`), each committed on its own
  and tagged `v<version>` (DEPLOY.md).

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
4. Run the checks, then commit:
   `.venv/bin/python tests/run_tests.py` (first time:
   `python3 -m venv .venv && .venv/bin/pip install lupa`). It checks Lua 5.1
   syntax, the `.toc` against the files on disk, new globals against
   `ALLOWED_GLOBALS`, reads of undefined globals, and runs `smoke.lua`. There's
   no linter, as in the other addons.
5. Push, then tell the owner "Pushed: <commit>". The owner tries it in game with
   `tools\install_forever.cmd`; add what to check to TESTING.md.

## Conventions

As the sibling addons (leBoof, lecdm, leProfit in the workspaces next to this
one):

- Lua 5.1, no libraries (LibSharedMedia optional, fonts only), tabs, `local _, ns = ...`.
  Each file opens with a comment saying what it's for; comments say why, plainly.
- New settings go in `ns.DEFAULTS`; a moved or renamed one bumps `SCHEMA` and is
  carried over in `Migrate` (Core.lua).
- Every new global (a named frame, a slash command) goes in `ALLOWED_GLOBALS` in
  `tests/run_tests.py`; every `.lua` file in the `.toc`.
- New events must be in Forever's API docs and in `KNOWN_EVENTS` in
  `tests/wowmock.lua`.
- Names: `leStats` folder and title, `leStatsCharDB` (per character), `/lestats`,
  `leStats-<version>.zip`, tags `v<version>`.
- Version alone in any UI; the build number only in chat.
- Moving the readout goes through `ns.AfterCombat`; changing a setting through
  `ns.Set` (which waits the same way, then applies it everywhere).
- Status colours are muted: green `5BD16B`, amber `E6B84D`, red `E05A5A`,
  plain `D8D8D8` (UI/Readout.lua).
- Check every stat value with `issecretvalue` before maths; events, not timers.
- Guide data is generated from `tools/guides.json`; never edit `Data/Guides.lua`.
  After changing `guides.json`, run `python3 tools/gen_data.py` and commit both.

## Don't

- Commit secrets (`.env`, keys, tokens).
