# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

## To check (0.1.0-dev, 2026-11-30: the skeleton)

There's no readout yet: this build only proves leStats installs and loads cleanly.

1. On the Windows PC, `tools\install_forever.cmd` installs it into
   `_forever_\Interface\AddOns\leStats` and says the build; fully restart the game.
2. leStats is in the AddOns list at the character screen, with no "out of date" mark.
3. At login, one chat line: `leStats: v0.1.0-dev build <commit> loaded. /lestats help lists the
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
