# leStats

**A clean and simple visual aid that reports the player's raid readiness by showing the stats and highlighting anything lacking.**

A WoW: Forever addon for every class and spec: a small, quiet readout of the
stats that matter for your spec (hit, expertise, crit and its cap, weapon skill,
spell hit, healing, Defense, avoidance...), measured against a level 63 raid
boss or your target, and coloured so you can see at a glance what's capped and
what isn't. The targets come from each spec's Wowhead Forever guide; advanced
mode lets you tune them and reset them.

**Early days:** every spec has a profile, picked from your talents, with its
guide's lines, order and targets:

- melee: hit, expertise, crit and its cap, weapon skill, attack power, damage;
- hunters: ranged hit, crit, attack power, skill;
- casters: spell hit, spell damage for the spec's school, crit;
- healers: healing, mana, regen, Spirit;
- tanks: Defense (440 against a boss), avoidance, plus their melee lines, measured
  from the front, where the boss also parries and blocks.

Advanced mode lets you set your own targets; the first release comes next. The design is in
[ROADMAP.md](ROADMAP.md).

## Getting started

On Windows: clone `addohm/leStats` and run `tools\install_forever.cmd` from a
terminal. It pulls the latest, copies the addon into
`_forever_\Interface\AddOns\leStats` and stamps the build; then fully restart
the game. Details in [DEPLOY.md](DEPLOY.md).

Developing: `python3 -m venv .venv && .venv/bin/pip install lupa`, then
`.venv/bin/python tests/run_tests.py` runs the checks against a fake client.
`tools\update_data.cmd` checks the guide data against the WoWSims Forever sim and
rebuilds it; `python3 tools/make_release.py` builds the release zip (DEPLOY.md).

## Usage

`/lestats`, the minimap button (right-click locks or unlocks the readout) or Options →
AddOns → leStats opens the options window:

- **General:** leStats on or off for this character, the minimap button, the login line,
  the window in your class colour, resetting every setting, the commands
- **Readout:** one line or the block, scale, font size, outline, the dark panel, status
  dots, how close to a target is amber, the crit cap, how it fades out of combat, and
  buttons to move it, show sample values or put it back
- **Lines:** the profile in use (from your talents, or pinned), a show box and up and down
  arrows for each of its lines (the order is saved per spec), and the tooltips (on or off,
  and how far down the levels go)

Each tab has a Defaults button. Changes made in combat wait until it ends.

- `/lestats help`: the version, build and commands
- `/lestats general`, `readout`, `lines`: open the window on a tab
- `/lestats on`, `off`: turn leStats on or off for this character; `/lestats minimap`
  shows or hides the minimap button
- `/lestats unlock`: drag the readout where you want it; `/lestats lock` when done
  (locked, clicks go through it)
- `/lestats compact`: switch between one line (the default) and the full block
- `/lestats test`: sample values on the readout, to place and judge it
- `/lestats profile`: which spec's profile is in use and why;
  `/lestats profile fury` (any of your class's specs) pins one,
  `/lestats profile auto` follows your talents again. A druid in Bear form uses
  Feral (bear)
- `/lestats reset`: the readout back in its place, then a question whether to reset
  every setting

The readout is full strength in combat or with a hostile target, and fades to 40%
otherwise. Moving it and changing settings wait until combat ends.

Hover over a stat for its tooltip: its target against each level from a level 63 boss down
to 60, coloured by how you stand at each (capped against a 62 but not a boss, say), then the
details. Clicks still go through the readout to the world.

- `/lestats status`: what leStats sees: class and level, the profile (your points in each
  talent tree, its guide and priority), and every line vs a level 63 boss or your hostile
  target, with its details
- `/lestats perf`: what its work has cost since login; `/lestats perf reset` clears it

**Advanced mode** (a switch on the General tab) adds a **Targets** tab: your own target for any
stat that has one, per spec, with the guide's number beside it and a Reset for each, or for the
whole spec or every spec. Like the guides', your target is against a level 63 boss and moves with
your target's level and weapon skill. A dim `*` marks it on the readout. Turned off, the guides'
targets are used again and yours are kept. `/lestats targets` opens the tab.

See ROADMAP.md for the full plan.

## Docs

- [CHANGELOG.md](CHANGELOG.md): what changed in each version
- [DEPLOY.md](DEPLOY.md): how it's deployed
- [SECURITY.md](SECURITY.md): secrets, access, reporting problems
- [ROADMAP.md](ROADMAP.md): what's done and what's next
- [TESTING.md](TESTING.md): what to check in game
- [CLAUDE.md](CLAUDE.md): notes for Claude working on it
