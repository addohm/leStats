# Security

## Reporting a problem

TODO: who to tell, and how. Please don't open a public issue for a
vulnerability.

## Secrets

None planned: the addon reads only the player's own stats and the target's
level, and sends nothing to other players or anywhere else. The planned update
script only downloads public data (WoWSims Forever on GitHub). Never commit
secrets all the same.

## Access

The code lives at `addohm/leStats` on GitHub, owned by addohm; this workspace
pushes to it with a deploy key. Releases are uploaded to CurseForge and Wago by
the owner.

TODO: will the repository be public, and under which license (leProfit and leRep
are public, GPLv3)?
