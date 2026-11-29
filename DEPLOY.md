# Deploying leStats

leStats is a WoW: Forever addon: it runs in the player's game client, not on a
server. Nothing is built yet. The plan is the owner's usual one: code written and
tested here against a fake client, tried in game on the owner's Windows PC, and
releases published on CurseForge and Wago (Forever, game version 1.60.1).

## First-time setup

TODO: once `tools/install_forever.cmd` exists: clone on the PC, check its `WOW`
path, run it, fully restart the game.

## Shipping a change

TODO: once there's code. Planned as the other addons: push to `main`, run
`tools\install_forever.cmd` on the PC (pull, mirror into AddOns, stamp the
build, say whether `/reload` is enough). Releases: bump `## Version`,
`tools/make_release.py`, commit the zip, tag `v<version>`, upload to CurseForge
and Wago with LISTING.md's text.

## Configuration

None on a server. In game, settings are saved per character in `leStatsCharDB`
(planned).

## Troubleshooting

TODO: once there's code (planned: `/lestats status`, `debug`, `perf`).
