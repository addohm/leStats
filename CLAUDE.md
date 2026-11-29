# CLAUDE.md

Orientation for Claude working on leStats. Read this first.

## What this is

Nothing is built yet: the repo (GitHub `addohm/leStats`) holds only the
standard docs. There is no code, config or plan in it so far.

TODO: what is leStats? The name follows the le-prefixed WoW Forever addons
(leBoof, leProfit, leRep...): is it one of those, and what should it track?

## Layout

- `README.md`, `CHANGELOG.md`, `DEPLOY.md`, `SECURITY.md`, `ROADMAP.md`: the
  standard docs
- `CLAUDE.md`: this file

Add the code folders here as they appear.

## Workflow

1. Start from the latest: pull before changing anything.
2. Make the change with tests.
3. **Update the docs in the same commit.** Every change updates the docs it
   affects:
   - README.md: setup and usage
   - CHANGELOG.md: an entry under *Unreleased*
   - DEPLOY.md: when deploying or running it live changes
   - SECURITY.md: when secrets, access or permissions change
   - ROADMAP.md: when something on it is done, or new plans are made
   - this file: when the layout, workflow or conventions change
4. Run the checks, then commit. There are none yet (no code); add the lint
   and test commands here once they exist.

## Conventions

TODO: none set yet; fill in with the first code (language, style, naming).

## Don't

- Commit secrets (`.env`, keys, tokens).
