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

## Checking the guide data

`tools\update_data.cmd` (double-click it on the PC) runs `tools/update_data.py`,
asking before each change: it pulls, reads each spec's stat caps from the WoWSims
Forever sim (`ui/specs/<class>/<spec>/spec.ts` on GitHub) and lists where they
differ from `tools/guides.json` (it changes nothing there: the guides' numbers are
the defaults), rebuilds `leStats/Data/Guides.lua`, runs the tests (it can set up
`.venv` with lupa), then offers to commit, push and install. It warns when the
guides were read more than 30 days ago: Wowhead can't be read by a script, so the
guides are read again by asking Claude to "check the guides".

## Releases

The owner's pattern, as the other addons: `## Version` bumped in `leStats/leStats.toc`, the
CHANGELOG's *Unreleased* entries moved under the version, `tools/make_release.py` builds
`release/leStats-<version>.zip` from the committed `leStats/` folder (no build stamp, no
LICENSE), the zip committed, the commit tagged `v<version>` and pushed with `--tags`, and the
zip published on both CurseForge and Wago with LISTING.md's text (no upload key here: the owner
uploads). Between releases the version is `<next>-dev`.

- 0.9.0-alpha, 2026-12-10: `release/leStats-0.9.0-alpha.zip`, tag `v0.9.0-alpha`; the first
  release, for upload as an alpha on both sites. It adds files, so players fully restart the
  game after installing.
- 1.0.0, 2026-12-27: `release/leStats-1.0.0.zip`, tag `v1.0.0`; the first full release, for
  upload as a release (not an alpha or beta) on both sites. Since 0.9.0-alpha only the readout's
  growing from its centre changed and no files were added: `/reload` is enough after updating.
- 1.1.0, 2026-12-28: `release/leStats-1.1.0.zip`, tag `v1.1.0`, a release on both sites: Add a
  stat and per-spec show boxes. No files added: `/reload` is enough. Released straight from
  1.0.0 without a -dev build (the owner's word).

## Configuration

None on a server. In game, the options window (`/lestats`, the minimap button or Options →
AddOns) sets everything; settings are saved per character in `leStatsCharDB` (`leStats.lua` in
the character's `SavedVariables` folder under the WoW folder's `WTF`).

## Troubleshooting

- `/lestats status`: the version and build, class and level, and any event the
  client refused to register (there should be none).
- `/lestats perf`: the slowest work since login, per event and update.
- Lua errors: turn on `/console scriptErrors 1` and copy the error text.
