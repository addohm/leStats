# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

## To check (0.2.0-dev, 2026-11-30: the melee maths)

Still no readout on screen: the melee lines show in chat with `/lestats status`, on a Warrior or a
Rogue. Compare them with the character sheet (and, for the crit cap, the WoWSims Forever
character sheet with the same gear).

1. No target: the first line says `vs Boss (63)`.
2. **Hit** matches the sheet's melee hit; at 300 weapon skill the cap says 8.0% (6.0% at 305).
   Dual-wielding (Rogue): the detail adds "white swings 27.0%".
3. **Expertise** matches the sheet's (main hand), shown against 6.5.
4. **Crit** matches the sheet's melee crit; the cap is
   100 - 40 (glancing) - hit still missing - (6.5 - expertise) + 4.8, e.g. 59.7 with 6.3% hit and
   3.1% expertise on one weapon. Within 0.1 of WoWSims' melee crit cap for the same gear.
5. **Weapon skill** reads `300 / 300`, or `300 (+5) / 300` with a skill bonus: the same as the
   weapon skill line in the sheet's damage tooltip.
6. **Attack power** and **Damage** match the sheet (Damage 100% with no damage buffs).
7. Target a hostile mob 1-2 levels above you: `vs 61` (or 62) and a lower hit cap (5.5 / 6.0).
   A skull: `vs Boss (63)`. A friendly player: `vs Boss (63)`.
8. In a dungeon or raid, `/lestats status` in combat: no Lua error. If it says "the game is hiding
   stats", note where.
9. On any other class, status says the melee lines are Warrior and Rogue for now.

## To check (0.1.0-dev, 2026-11-30: the skeleton)

This build only proves leStats installs and loads cleanly.

1. On the Windows PC, `tools\install_forever.cmd` installs it into
   `_forever_\Interface\AddOns\leStats` and says the build; fully restart the game.
2. leStats is in the AddOns list at the character screen, with no "out of date" mark.
3. At login, one chat line: `leStats: v0.2.0-dev build <commit> loaded. /lestats help lists the
   commands.` No Lua errors.
4. `/lestats help` lists help, status and perf, with the build.
5. `/lestats status` shows the class and level, and no "Events the client refused" line (if
   there is one, note the events it names).
6. `/lestats perf` after a few minutes of play (swap a weapon, target something, get a buff):
   each event's worst time stays well under a millisecond.

## Confirmed

Nothing yet.

## Problems

None yet.
