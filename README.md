# leStats

**A clean and simple visual aid that reports the player's raid readiness by showing the stats and highlighting anything lacking.**

A WoW: Forever addon for every class and spec: a small, quiet readout of the stats that matter
for your spec, measured against a level 63 raid boss (or your hostile target), and coloured so
you see at a glance what's there and what's lacking. Green at the target, amber close, red
short; crit turns red over its cap, where it's wasted.

## What it shows

Your spec is picked from your talents (a druid in Bear form is Feral bear), and each spec's
lines, order and targets come from its Wowhead Forever guide. The maths behind each cap is the
WoWSims Forever sim's.

- **Melee:** hit, expertise, crit and its cap, weapon skill, attack power, damage (and, if you
  turn it on, what's left of the boss's attack table)
- **Hunters:** ranged hit, crit, attack power, ranged skill, haste
- **Casters:** spell hit (17% against a boss), spell damage for your school, crit
- **Healers:** healing, mana, mana regen while casting, Spirit, crit
- **Tanks:** Defense (440: a boss can't crit you), avoidance (and where crushing blows stop),
  plus their melee lines, measured from the front, where the boss also parries and blocks

Targets move with your target's level and your weapon skill: 8% hit against a boss is 5.5%
against a level 61, and 6% with 305 skill. Hover over a stat for its target against each level
from 63 down to 60, and the details. Clicks go through the readout to the world, tooltips or not.

## Getting started

Players: unzip `leStats-<version>.zip` into `_forever_\Interface\AddOns`, then fully restart
the game.

From the source, on Windows: clone `addohm/leStats` and run `tools\install_forever.cmd` from a
terminal. It pulls the latest, copies the addon into `_forever_\Interface\AddOns\leStats` and
stamps the build. Details in [DEPLOY.md](DEPLOY.md).

Developing: `python3 -m venv .venv && .venv/bin/pip install lupa`, then
`.venv/bin/python tests/run_tests.py` runs the checks against a fake client.
`tools\update_data.cmd` checks the guide data against the WoWSims Forever sim and rebuilds it;
`python3 tools/make_release.py` builds the release zip (DEPLOY.md).

## Usage

The readout is one line by default; the block (one stat a row, what it's measured against on
top) is an option. It's full strength in combat or with a hostile target and fades out of the
way otherwise.

`/lestats`, the minimap button (right-click locks or unlocks the readout) or Options → AddOns →
leStats opens the options window:

- **General:** leStats on or off for this character, the minimap button, the login line, the
  window in your class colour, advanced mode, resetting every setting, the commands
- **Readout:** one line or the block, scale, font size, outline, the dark panel, status dots,
  how close to a target is amber, the crit cap, how it fades out of combat, and buttons to
  move it, show sample values or put it back
- **Lines:** the spec in use (from your talents, or pinned), a show box and up and down arrows
  for each of its lines, **Add a stat** for any stat its guide leaves out (spell hit on a
  Discipline priest, for Mind Control on Razuvious), with a cross to remove it again, and the
  tooltips (on or off, and how far down the levels go). What shows, what's added and the order
  are saved per spec. An added stat is judged against the game's own cap, like the guide's.
- **Targets** (advanced mode): your own target for any stat that has one, per spec, with the
  guide's number beside it and a Reset for each, or for the whole spec or every spec. Like the
  guides', yours is against a level 63 boss and moves the same way. A dim `*` marks it on the
  readout. Turned off, the guides' targets are used again and yours are kept.

Each tab has a Defaults button. Changes made in combat wait until it ends.

| Command | |
| --- | --- |
| `/lestats` | Open or close the options window |
| `/lestats general`, `readout`, `lines`, `targets` | Open a tab |
| `/lestats unlock`, `lock` | Drag the readout where you want it; locked, clicks go through it |
| `/lestats compact` | One line or the block |
| `/lestats test` | Sample values, to place and judge it |
| `/lestats profile fury` | Pin a spec (any of your class's); `/lestats profile auto` follows your talents |
| `/lestats on`, `off`, `minimap` | leStats on or off for this character; the minimap button |
| `/lestats reset` | The readout back in its place, then whether to reset every setting |
| `/lestats status` | What leStats sees: your talents, the spec and its guide, every line |
| `/lestats perf` | What its work has cost since login (`perf reset` clears it) |
| `/lestats help` | The version, build and commands |

## Docs

- [CHANGELOG.md](CHANGELOG.md): what changed in each version
- [DEPLOY.md](DEPLOY.md): how it's installed, checked and released
- [LISTING.md](LISTING.md): the CurseForge and Wago page
- [SECURITY.md](SECURITY.md): secrets, access, reporting problems
- [ROADMAP.md](ROADMAP.md): the plan, what's done and what's next
- [TESTING.md](TESTING.md): what to check in game
- [CLAUDE.md](CLAUDE.md): notes for Claude working on it
