# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

Released as 1.0.0 on 2026-12-27, the owner's call, and 1.1.0 on 2026-12-28. The lists below
still stand where they haven't been ticked off; results go under Confirmed or Problems with the
version.

## To check (1.1.0, 2026-12-28: add a stat)

1. After installing, `/reload`. Your show boxes are as they were, on each of your specs.
2. On a Discipline priest (or any spec), `/lestats lines`: **Add a stat** below the lines opens a
   menu by group; Spell → Spell hit. It joins the bottom of the readout, judged against 17%
   against a boss (red if short), with its tooltip; on the Lines tab it says "(added)" and has a
   cross. The arrows move it.
3. Respec or pin Holy: no spell hit there. Hide a stat on one spec: the other still shows it.
4. The cross removes it; it's back in the menu. The tab's Defaults removes added stats too.
5. Advanced mode: the added stat has a row on the Targets tab ("guide: none (the cap)").

## To check (0.9.1-dev, 2026-12-10: growing from the centre)

1. After installing (`/reload` is enough), the readout is where you left it.
2. Target a mob 1-2 levels up (`vs 61` joins the line) or gain a digit: the line grows evenly
   on both sides; its middle stays put. Drop the target: it shrinks back the same way.
3. `/lestats unlock`, drag it, `/lock`, `/reload`: same place. The text is crisp, not blurry.

## Before the first upload (0.9.0-alpha, 2026-12-10)

Steps 4 to 9 haven't been tried in game yet. The lists below have every check; these matter most,
in this order (a full game restart first: there are new files):

1. No Lua errors at login, in the open world, in a dungeon, in combat (and if values dim with
   "(last seen)", where).
2. On the Protection warrior: `/lestats status` names Protection from your talents; the line
   reads `Def ... Avoid ... Exp ... Hit ...`, with Defense and avoidance close to the sheet's.
3. Hover a stat: its levels; click the ground and right-drag the camera from over the readout.
4. `/lestats`: the window, its four tabs (Targets with advanced mode), Defaults, changes in
   combat waiting.
5. On any caster you have: Spell hit against the sheet's, and whether hit talents count (0.6.0
   list, item 6).
6. The icon in the AddOns list, the addon compartment and the minimap button.

## To check (0.8.0-dev, 2026-12-10: the icon)

1. After installing, fully restart the game (a new file, the icon). The AddOns list, the addon
   compartment, the minimap button and the options window's title show leStats' icon (three
   bars: green, amber, red, and a gold line), not the Stats tab's.

## To check (0.8.0-dev, 2026-12-10: advanced mode)

The `.toc` changed (a new file): fully restart the game after installing.

1. No Targets tab at first; `/lestats targets` says to turn on advanced mode. Tick Advanced mode
   on the General tab: a Targets tab appears after Lines.
2. Targets: Spec shows your spec `(in use)`; the guide's title and dates; click the link box:
   the link is selected, Ctrl+C copies it (typing over it puts it back).
3. Each line with a target: an empty box, `guide 440` (or `guide: none (the cap)`), Reset greyed.
   Type a number, Enter: the box shows it, Reset lights up, the readout measures against it and
   the line has a dim `*` (compact and block); its tooltip's levels move from it.
4. Letters and Enter: chat says it isn't a target. An empty box and Enter, or Reset: the guide's.
5. Spec: another spec shows its own lines and targets; yours for it don't touch the readout.
6. Reset this spec / Reset all specs: each asks first, then clears.
7. Untick Advanced mode: the tab goes (the window goes back to General if it was on it), the
   readout uses the guides' targets, no `*`. Tick it again: your targets are back.
8. `/reload`: your targets stay.

## To check (0.7.1-dev, 2026-12-10: reordering)

1. `/lestats lines`: each line has ↑ and ↓ beside its box; the first has no ↑, the last no ↓.
2. On Protection, ↑ on Expertise: the readout reads `Def ... Exp ... Avoid ...` at once, and
   the tab shows the new order. `/reload`: it stays.
3. Pin Fury (the Profile picker): its order is the guide's; back to From your talents:
   Protection's order is still yours.
4. Defaults on the Lines tab: the guide's order again.
5. In combat, ↑ says it will happen when combat ends, and it does.

## To check (0.7.0-dev, 2026-12-08: the options window)

The `.toc` changed (new files, the icon): fully restart the game after installing.

1. At login the chat line says `/lestats for the options`. A minimap button (the Stats tab's
   icon) sits at the left edge of the minimap; hover it: name, click, right-click, profile.
2. `/lestats`: the window, dark with a gold edge, tabs General, Readout, Lines; Escape closes it;
   drag it by the edge and resize it from the corner, then `/reload`: same place and size.
3. General: untick Enable: the readout goes and the minimap icon greys; tick it: back. Untick the
   minimap button, then `/lestats minimap`: back. Class colour: the edge and tab turn your
   class's colour.
4. Readout: each control changes the readout at once (one line or block, scale, font size,
   outline, panel, dots, amber band, crit cap, fading). Unlock and lock from the button; sample
   values on and off; Put it back. Defaults puts the tab back.
5. Lines: the profile line says your talents; pick Fury, Arms, then From your talents: the
   readout follows. Untick a line: it leaves the readout; tick Attack table: it appears.
   Tooltips off: hovering shows nothing. The lowest level changes the tooltips' list.
6. In combat, tick something: chat says it will happen when combat ends, and it does.
7. Options → AddOns → leStats: the icon, `leStats` and the version (no build), the Enable box
   and the Open button (it closes the game menu and opens the window).
8. The addon compartment (the minimap's addon menu): leStats is there with the icon; click opens
   the window, right-click locks or unlocks.
9. Minimap button: right-click unlocks the readout (blue wash), again locks it; drag the button
   round the minimap.

## To check (0.6.0-dev, 2026-12-08: every spec's lines)

On the Protection warrior first. The `.toc` changed: fully restart the game after installing.

1. The compact line now starts `Def 432 Avoid 40.9 Exp ...` (your numbers). Defense matches the
   character sheet's (base + gear) and reads `/ 440`: green at 440, amber from 415.
2. Hover Defense: 440 / 435 / 430 / 425 against 63 to 60, each `ok` or what's missing. Its detail:
   how often a boss crits you (0 at 440).
3. Avoidance: about the sheet's dodge + parry + block + miss, less 0.6 each for a boss's three
   levels (check the detail's parts against the sheet). Hover: a boss's row says `crush 15%`,
   the lower ones don't.
4. Take the shield off: block drops out of avoidance. `/lestats status` shows Block value, Armor
   and Health (off on the readout unless turned on later): armor says what it takes off a boss's
   hits, close to the sheet's armor tooltip for a level 63.
5. A hunter, if you have one: `Hit 5.0  Crit 20.0  Haste ...  RAP ...  Skill 300` with your
   numbers; ranged hit against 8%, the bow/gun skill from the ranged slot.
6. A caster: `Hit ...  SP ...  Crit ...`. **Spell hit check:** with a hit talent (Shadow Focus,
   Suppression, Precision, Tidal Focus, Nature's Reach), compare Spell hit with the sheet's, and look at
   its detail in `/lestats status` (`rating X + talents and buffs Y`): note whether the talent's
   hit is in Y. School-only talents may not be.
7. A healer: `Heal ...  Mana ...  MP5 ...  Spi ...  Crit ...`; MP5 is while casting, the detail
   gives both.
8. Gear swaps, buffs, a level 61-62 target: the numbers change at once; no Lua errors; `/lestats
   perf` stays well under a millisecond.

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
- 0.9.1-dev, 2026-12-27: the owner called it ready to release as 1.0.0 (no item-by-item results
  recorded).

## Problems

None yet.
