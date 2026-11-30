# leStats

**A clean and simple visual aid that reports the player's raid readiness by showing the stats and highlighting anything lacking.**

A WoW: Forever addon for every class and spec: a small, quiet readout of the
stats that matter for your spec (hit, expertise, crit and its cap, weapon skill,
spell hit, healing, Defense, avoidance...), measured against a level 63 raid
boss or your target, and coloured so you can see at a glance what's capped and
what isn't. The targets come from each spec's Wowhead Forever guide; advanced
mode lets you tune them and reset them.

**Early days:** Warriors and Rogues get the melee readout (hit, expertise, crit and
its cap, weapon skill, attack power, damage); the other classes and specs come with
the profiles. The design is in
[ROADMAP.md](ROADMAP.md).

## Getting started

On Windows: clone `addohm/leStats` and run `tools\install_forever.cmd` from a
terminal. It pulls the latest, copies the addon into
`_forever_\Interface\AddOns\leStats` and stamps the build; then fully restart
the game. Details in [DEPLOY.md](DEPLOY.md).

Developing: `python3 -m venv .venv && .venv/bin/pip install lupa`, then
`.venv/bin/python tests/run_tests.py` runs the checks against a fake client.

## Usage

- `/lestats help`: the version, build and commands
- `/lestats unlock`: drag the readout where you want it; `/lestats lock` when done
  (locked, clicks go through it)
- `/lestats compact`: switch between one line (the default) and the full block
- `/lestats test`: sample values on the readout, to place and judge it
- `/lestats reset`: the readout back in its place, then a question whether to reset
  every setting

The readout is full strength in combat or with a hostile target, and fades to 40%
otherwise. Moving it and changing settings wait until combat ends.

- `/lestats status`: what leStats sees: class and level, and for Warriors and Rogues the melee
  lines vs a level 63 boss or your hostile target (hit, expertise, crit and its cap, weapon
  skill, attack power, damage, what's left of the boss's attack table)
- `/lestats perf`: what its work has cost since login; `/lestats perf reset` clears it

Planned: `/lestats` opens the settings window. See ROADMAP.md for the full plan.

## Docs

- [CHANGELOG.md](CHANGELOG.md): what changed in each version
- [DEPLOY.md](DEPLOY.md): how it's deployed
- [SECURITY.md](SECURITY.md): secrets, access, reporting problems
- [ROADMAP.md](ROADMAP.md): what's done and what's next
- [TESTING.md](TESTING.md): what to check in game
- [CLAUDE.md](CLAUDE.md): notes for Claude working on it
