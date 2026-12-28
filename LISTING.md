# leStats: CurseForge and Wago listing

Copy-paste material for the project pages. Placeholders are in [brackets]. Keep the feature list
in step with README.md.

---

## Basics

| Field | Value |
| --- | --- |
| Name | leStats |
| Slug | `lestats` |
| Game version | WoW: Forever (Interface 16001) |
| Author | addohm |
| License | [choose: All Rights Reserved, MIT, GPLv3 ...] |
| Source | [https://github.com/addohm/leStats, if the repo is public] |
| Issues | [https://github.com/addohm/leStats/issues, if public] |

**Images**
- Avatar: `art/lestats-icon-400.png`
- Banner / header: `art/lestats-banner.png` (1600x500)

**Categories**
- CurseForge: Combat (main), Class, Miscellaneous
- Wago: Combat (main), Class

**Summary** (the one-liner under the name)

> Raid readiness at a glance: the stats that matter for your spec, against a level 63 boss,
> with anything lacking highlighted.

**Short tagline** (for images or a Discord post)

> Raid readiness at a glance.

---

## Description

*(Paste as Markdown. Both sites accept it.)*

### leStats

**A clean and simple visual aid that reports your raid readiness by showing the stats and
highlighting anything lacking. For WoW: Forever, every class and spec.**

One small line on your screen (or a block, if you like) with the stats that matter for your
spec, measured against a level 63 raid boss: green at the target, amber close, red short. Crit
turns red over its cap, where it's wasted. Target a mob and it's measured against that mob's
level instead.

The maths is tested against the WoWSims Forever sim's own numbers. Reports of anything wrong or
missing are very welcome.

#### Every spec, from its guide

- Your spec is picked from your talents, and follows a respec, dual spec and Bear form. Or pin
  one.
- Each spec's stats, their order and their targets come from its Wowhead Forever stat guide
  (all 28: three per class, Feral cat and bear). Forever's numbers, not Classic's: 8% melee hit
  against a boss, 17% spell hit, no 1% spell miss you can't remove.
- **Melee:** hit, expertise, crit and its cap, weapon skill, attack power, damage, and what's
  left of the boss's attack table if you want it.
- **Hunters:** ranged hit, crit (and what a boss takes off it), attack power, skill, haste.
- **Casters:** spell hit, spell damage for your school, crit.
- **Healers:** healing, mana, regen while casting, Spirit, crit.
- **Tanks:** Defense against 440 (where a boss can't crit you), avoidance and where crushing
  blows stop, plus hit and expertise from the front, where the boss also parries and blocks.

#### Right for your target and your weapon

- Targets move with your target's level: 8% hit against a boss is 5.5% against a level 61.
- And with your weapon skill: at 305 skill, 6% hit is the cap.
- Hover over a stat: its target against each level from 63 down, coloured by how you stand at
  each, and the details. Clicks still go through the readout to the world.

#### Your way

- One line or a block, scale, font size, outline, a dark panel or none, status dots or coloured
  values, how close counts as amber.
- Show or hide any line, add any stat the guide leaves out (spell hit on a healer, say), and put
  them in your own order: all saved per spec.
- Fades out of the way out of combat with no hostile target (or hides).
- **Advanced mode:** set your own target for any stat, per spec, with the guide's number beside
  it and a reset for each. A dim * on the readout marks your own.

#### Commands

| Command | |
| --- | --- |
| `/lestats` | Open or close the options window |
| `/lestats unlock`, `lock` | Move the readout |
| `/lestats compact` | One line or the block |
| `/lestats profile fury` | Pin a spec; `/lestats profile auto` follows your talents |
| `/lestats status` | What leStats sees, line by line |
| `/lestats help` | All commands |

The minimap button and the game's addon menu by the minimap open the options too.

#### Good to know

- **Secret stats:** when the game hides stats (in some instances, in combat), leStats keeps
  the last values it could read, dims them and says "(last seen)". It never errors.
- **The guides' numbers are the defaults.** Where a guide gives no number (Fury's expertise),
  the sim's cap is used and the line says so.
- Spell hit counts what the character sheet counts; whether every school talent (Shadow Focus,
  Suppression) is in it is still being checked in game.
- No libraries, no automation: it only reads your stats and your target's level, and shows them.

---

## Screenshots to take

1. The compact line on a Protection warrior in a dungeon, one stat red, one amber.
2. The block on a caster, with the header `vs Boss (63)` and spell hit short.
3. A stat's tooltip: its target against levels 63 to 60.
4. The options window's Lines tab: show boxes, the up and down arrows, an added stat with its cross.
5. The Targets tab in advanced mode, with one target of your own and the `*` on the readout.

---

## Release notes

### 1.1.0 (2026-12-28)

Add any stat to your spec's readout: the Lines tab's **Add a stat** lists every stat leStats
knows that your spec's guide leaves out (spell hit on a Discipline priest, for Fear, Penance or
Mind Control on Razuvious, say). It's judged against the game's own cap, has its tooltip and, in
advanced mode, your own target; a cross takes it off again. Which stats show is now chosen per
spec too, like the order: hiding one on Fury no longer hides it on Arms. Your choices so far carry
over to each of your class's specs.

### 1.0.0 (2026-12-27)

The first full release. Everything in 0.9.0-alpha, and the readout now grows from its centre: a
longer or shorter line grows and shrinks evenly on both sides, so it stays where you put it.

### 0.9.0-alpha (2026-12-10)

The first alpha. Every class and spec has a readout of the stats that matter for it, against a
level 63 boss or your target, with targets from its Wowhead Forever guide: melee, ranged,
spell, healing and tank lines; hover tooltips with each level's target; the options window
(look, fading, show, hide and order the lines, pin a spec); advanced mode for your own targets.
