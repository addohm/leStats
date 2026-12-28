# Changelog

All notable changes to leStats. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.1.0] - 2026-12-28

### Added

- Add a stat (the owner's idea): the Lines tab's **Add a stat** menu lists every stat leStats knows that the spec's guide leaves out, by group (Melee, Ranged, Spell, Healing, Tank). An added stat goes to the bottom of the readout, shown; the arrows move it, a cross removes it, and it's judged against the game's own cap (spell hit on a Discipline priest: the 17% spell cap against a boss), with its tooltip and, in advanced mode, a row on the Targets tab. Saved per spec; the Lines tab's Defaults removes them (2026-12-28).

### Changed

- Which lines show is chosen per spec, like their order: hiding a stat on one spec no longer hides it on the others. Choices saved before carry over to each of the class's specs (2026-12-28).

## [1.0.0] - 2026-12-27

The first full release: everything in 0.9.0-alpha, and the readout now grows from its centre.

### Changed

- The readout grows from its centre: it's kept by its top centre, so a longer or shorter line grows and shrinks evenly on both sides (the block grows down). A place saved before is converted on the first draw without moving; widths are even so the text stays crisp (2026-12-10, 0.9.1-dev).

## [0.9.0-alpha] - 2026-12-10

The first alpha: every class and spec's readout against a level 63 boss or the target, with
targets from its Wowhead Forever guide, hover tooltips per level, the options window, reordering
and advanced mode, and the release kit. Steps 4 to 9 are still to be tried in game (TESTING.md).

### Changed

- The readout is one compact line by default (the block is the option), and crit shows without its cap unless that's turned on; settings saved by 0.3.0 switch to compact once (2026-11-30).

### Fixed

- With no hostile target the readout measures against a level 63 raid boss at any level; it said `vs Boss (62)` on a level 59 character (2026-11-30).

### Added

- LISTING.md, the CurseForge and Wago page; the README rewritten for players (2026-12-10).
- leStats' own icon (the window, the minimap button, the AddOns list and the addon compartment) and the listing banner: three stat bars in the readout's colours against a gold target line (2026-12-10).
- The release kit's tools: `tools/update_data.cmd` checks the guide data against the WoWSims Forever sim's caps (and says when the guides are due a re-read), rebuilds it, tests it and offers to commit, push and install; `tools/make_release.py` builds the release zip (2026-12-10).
- Advanced mode (0.8.0-dev): a switch on the General tab adds the Targets tab, where you set your own target for any stat that has one, per spec, with the guide's number beside it, a Reset per line, and Reset this spec or all specs (asking first). Your targets move with the target's level and your weapon skill as the guides' do; a dim * marks them on the readout. Off, the guides' targets are used and yours are kept. The guide's link is there to copy (2026-12-10).
- Reordering the stats (0.7.1-dev): up and down arrows beside each line on the Lines tab move it on the readout; the order is saved per spec, and the tab's Defaults puts the guides' order back (2026-12-10).
- The options window (0.7.0-dev): `/lestats`, the minimap button or Options → AddOns opens leStats' own window, in the house style. General: leStats on or off for this character, the minimap button, the login line, the class-coloured window, resetting everything. Readout: one line or the block, scale, font, outline, panel, status dots, the amber band, the crit cap, fading out of combat, lock, samples, its place. Lines: the profile (from your talents, or pinned), a show box per line, the tooltips. Each tab has Defaults; changes in combat wait for its end. The minimap button's right-click locks or unlocks the readout; `/lestats on`, `off`, `minimap` (2026-12-08).
- The other families (0.6.0-dev): every spec now has its readout. Hunters: ranged hit, crit (and what the target takes off it), attack power and skill. Casters: spell hit against the spell cap (17% against a boss), spell damage for the spec's school, crit, penetration, haste. Healers: healing, mana, regen per 5 seconds, Spirit. Tanks: Defense against the point where the target can't crit (440 against a boss), avoidance (and where crits and crushing blows stop), block value, armor, health. Each with its tooltip (2026-12-08).
- Hover tooltips (0.5.0-dev), the owner's idea: hovering a stat on the readout (block or compact) shows its target against each level from a level 63 boss down to 60, coloured by how you stand at each, then its details; clicks still go through the readout. Hit, expertise, crit's cap and the attack table get the per-level list (2026-12-08).
- Profiles (0.4.0-dev): one per spec (28), picked from the talent tree with the most points (Bear form: Feral bear), or pinned with `/lestats profile <name>` (`auto` follows the talents again). Each has its Wowhead Forever guide's lines, order and targets, kept in `tools/guides.json` and generated into `Data/Guides.lua` by `tools/gen_data.py`. Melee specs see their lines (Fury: weapon skill to 305 first; Rogues: skill to 308); tanks count the boss's parries and blocks; a guide's target (set against a boss at the level's maximum weapon skill) moves as far as the cap does for the real target and skill: 8% hit is 5.5% against a level 61 and 6% with 305 skill, the owner's call. `/lestats status` says which profile and why. Every guide was read again for it (titles, dates, priorities); Fury's page now says hit to 9%, but 8% stays, as the owner ruled (2026-12-08).
- The readout (0.3.0-dev): a small block on screen with the melee lines (label left, value right, coloured green, amber or red against each target, or status dots), fading to 40% out of combat with no hostile target; `/lestats lock`, `unlock` (drag it), `compact` (one line), `test` (sample values) and `reset`. Stats the game hides show their last values, dimmed, with "(last seen)" (2026-11-30).
- The melee maths (0.2.0-dev): the WoWSims Forever attack table vs a level 63 boss or the hostile target (miss, dual-wield, dodge, parry, block, glancing, crit suppression, the crit cap), and the melee lines for Warriors and Rogues (hit, expertise, crit vs its cap, weapon skill, attack power, damage, the attack table), in `/lestats status`. Secret stats keep their last readable value (2026-11-30).
- The skeleton (0.1.0-dev): leStats loads, says its version and build at login, gathers stat events into one update per frame, and has `/lestats help`, `status` and `perf`. Tests run against a fake client; `tools/install_forever.cmd` installs it; TESTING.md lists what to check in game (2026-11-30).
- Standard docs: README, CLAUDE, CHANGELOG, DEPLOY, SECURITY and ROADMAP (2026-11-29).
- Filled in the docs with what's known so far (no code yet) and open questions (2026-11-29).
- The plan in ROADMAP.md: every class and spec, defaults from Wowhead's Forever guides, an advanced mode to tune and reset them; README, CLAUDE, DEPLOY and SECURITY describe it (2026-11-29).
- No Shaman tank profile: the owner ruled it out as not viable at endgame (2026-11-29).
- Hover tooltips added to the plan as step 5, the owner's idea: each stat's target against levels 63 down to 60, clicks still passing through (2026-12-08).
- The plan's questions settled: own settings window, guide numbers as defaults (Fury hit 8%, not the Classic 9%), tank profiles always count attacks from the front (2026-11-30).
- The mission, in the owner's words, opens README, ROADMAP and CLAUDE (2026-11-30).
