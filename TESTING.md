# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

## To check (0.5.0-dev, 2026-12-08: hover tooltips)

1. Hover over Hit on the compact line: a tooltip with `Hit` and your value, then `vs 63 (boss)`,
   `vs 62`, `vs 61`, `vs 60`, each with the target and what's missing (or `ok`), green, amber
   or red; then the cap. The same for Exp, and Crit shows its cap at each level. Skill, AP and
   Dmg show just the stat.
2. With the tooltip open, clicks still go through: click the ground under the readout, and
   right-drag the camera starting over it.
3. Target a level 61 mob: its row says `vs 61 (target)`.
4. `/lestats compact` for the block: each row has the same tooltip. The parts of the compact
   line sit as they did, evenly spaced.
5. In combat, hover a stat: the tooltip shows and follows the numbers (gain a buff); no Lua
   errors, no hitch.
6. `/lestats unlock`: the tooltips also say how to drag it, and dragging still works from
   over a stat.

## To check (0.4.0-dev, 2026-12-08: the profiles)

On your Protection warrior; the rest where you have the characters.

1. After installing, fully restart the game (the `.toc` changed). No Lua errors.
2. `/lestats status`: `Profile: Protection (from the talents: Arms 5, Fury 0, Protection 31)`,
   with your own points: the tree names and numbers match the talent frame. Then the guide's
   title and the priority.
3. The readout: the Protection guide's order, `Exp Hit Crit Skill AP Dmg` (Defense and avoidance
   come with step 6). `/lestats compact`:
   the block says `Protection` top right. Expertise's detail in `/lestats status` adds "parries
   at 14.0", and the crit cap (`/lestats status`) is lower than before: from the front the boss
   also parries and blocks.
4. `/lestats profile fury`: Weapon skill comes first, against 305, and expertise says "the guide
   gives no number" in `/lestats status`. `/lestats profile arms`: Hit first. `/lestats profile auto`: back to Protection.
   In combat, `/lestats profile arms` says it will wait, and does it when combat ends.
5. `/lestats profile` alone names the profile in use and your class's choices.
6. Swap talents or dual spec (if you can): the profile follows, without a `/reload`.
7. A druid, if you have one: Bear form shows `Feral (bear)`, Cat form and caster form the tree's
   profile. A Rogue: Weapon skill against 308.
8. A hunter, caster or healer: no readout yet; `/lestats status` says `<spec>: no lines yet`.
9. With weapon skill above your level's maximum (+5 from gear or a racial), the hit target drops
   with it: at 305, hit is green from 6.0% and expertise reads `/ 6.0` (the guide's 8 and 6.5
   assume 300).

## Confirmed

- 0.3.1-dev, 2026-12-08: steps 1 to 3 (the skeleton, the melee maths, the readout with compact
  by default and the crit cap hidden), tried by the owner in game: as expected.

## Problems

None yet.
