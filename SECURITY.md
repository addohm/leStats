# Security

## Reporting a problem

TODO: who to tell, and how. Please don't open a public issue for a
vulnerability.

## Secrets

None: the addon reads only the player's own stats, talents and the target's
level, and sends nothing to other players or anywhere else. `tools/update_data.py`
only downloads public files (the WoWSims Forever spec pages on GitHub) and pushes
with the owner's own git. If secrets are ever added, list each one here by name
(never its value), where it lives and how to rotate it. Never commit them.

## Access

- Source: `addohm/leStats` on GitHub, owned by addohm; this workspace pushes to it
  with a deploy key. Releases are uploaded to CurseForge and Wago by the owner.
- No production: the addon runs in each player's game client.
- In game, leStats only reads and displays: no protected calls, no combat log,
  nothing automated.

TODO: will the repository be public, and under which license (leProfit and leRep
are public, GPLv3)?
