# Deploying leStats

leStats is a WoW: Forever addon: it runs in the player's game client, not on a
server. The source is `addohm/leStats` on GitHub, branch `main`. Code is written
and tested here (against a fake client), tried in game on the owner's Windows PC,
and releases will be published on CurseForge and Wago (Forever, game version
1.60.1).

## First-time setup

On the Windows PC:

1. `git clone https://github.com/addohm/leStats.git` somewhere.
2. Check `WOW` at the top of `tools\install_forever.cmd` (default
   `C:\Program Files (x86)\World of Warcraft\_forever_`).
3. Run `tools\install_forever.cmd` from a terminal, then fully restart the game.

## Shipping a change

1. The change is committed and pushed to `main` here (tests pass first).
2. On the PC, run `tools\install_forever.cmd`. It:
   - pulls (`--ff-only`); if GitHub's history was rewritten, it prints the two
     commands that move the copy onto it;
   - mirrors `leStats\` into `<WOW>\Interface\AddOns\leStats`;
   - writes the commit into the installed `Build.lua` ("-dirty" with uncommitted
     changes);
   - packs `leStats-<version>.zip` from the last commit on the desktop;
   - says whether a full restart is needed (the `.toc` changed) or `/reload` will do.
3. In game, `/lestats help` shows the build.

Rolling back: check out an older commit in the PC's copy and run the script's
copy steps, or ask for a revert commit on `main` and run the script.

Releases (from step 9 of the plan, as the other addons): bump `## Version`,
`tools/make_release.py`, commit the zip, tag `v<version>`, upload to CurseForge
and Wago with LISTING.md's text. Between releases the version is `<next>-dev`.

## Configuration

None on a server. In game, the options window (`/lestats`, the minimap button or Options →
AddOns) sets everything; settings are saved per character in `leStatsCharDB` (`leStats.lua` in
the character's `SavedVariables` folder under the WoW folder's `WTF`).

## Troubleshooting

- `/lestats status`: the version and build, class and level, and any event the
  client refused to register (there should be none).
- `/lestats perf`: the slowest work since login, per event and update.
- Lua errors: turn on `/console scriptErrors 1` and copy the error text.
