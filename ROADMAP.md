# Roadmap

What's done for leStats, and what's next. Update it in the same commit as the
change.

## The plan (drafted 2026-11-29, agreed 2026-11-30)

**The mission** (the owner, 2026-11-30): *A clean and simple visual aid that reports the player's raid readiness by showing the stats and highlighting anything lacking.*

leStats is a WoW: Forever addon: a small, quiet readout of the stats that matter for the
player's spec, measured against a level 63 raid boss (or the hostile target's level) and
coloured so it's clear at a glance what's capped, what isn't, and what's wasted.

It started as a rebuild of the owner's Classic WeakAura "Physical DPS Stats"
(https://wago.io/enNZAVX4m, v1.0.2), which covered Warriors and Rogues only. The owner then
widened it on 2026-11-29: **every class and spec**, each with defaults taken from a guide, and
an **advanced mode** where the player tunes those defaults and can reset them.

Decided by the owner, 2026-11-29:

- One profile per **spec** (Arms, Fury, Protection, Feral cat, Feral bear, ...), picked
  automatically, with a manual override.
- Defaults come from **Wowhead's Forever stat-priority guides**, one per spec.
- Advanced mode tunes **targets and lines**: each stat's target, which lines show, and their
  order.
- Tuning is saved **per character**.
- No Shaman tank profile: it's a meme spec, not viable at endgame. A Shaman who tanks uses
  Enhancement and can turn the tank lines on in advanced mode.

Decided by the owner, 2026-11-30:

- Settings live in leStats' **own window** (the house widgets, as leBoof and lecdm), with a small
  Options → AddOns entry that opens it.
- The **guide's numbers are the defaults.** Only Forever guides count: Classic figures (such as
  9% melee hit) are wrong for Forever, so every number is checked against the Forever page and
  the WoWSims Forever maths.
- **Front or behind isn't a setting:** tank profiles (Protection warrior and paladin, Feral bear)
  always count parry and block, with expertise to 14%; every other profile assumes it attacks
  from behind. No stance detection.
- Name: leStats (repo `addohm/leStats`); folder, `.toc`, title, SavedVariables and frames all
  use it; the slash command is `/lestats`.

Decided by the owner, 2026-12-08:

- **Targets move with weapon skill.** A guide's hit and expertise numbers assume skill at the
  level's maximum (300): with 305 skill, 8% hit becomes 6% and 6.5% expertise 6.0%, as the maths'
  caps move. A human with a sword is capped at 6%, not shown short of 8.
- **Hover tooltips** (the owner's idea): hovering a stat shows its target against each level from
  63 down, coloured by how the player stands at each; clicks still pass through. Built as step 5,
  before the other families.

Decided by the owner, 2026-12-10:

- **Every player can reorder the stats**, not only in advanced mode: up and down arrows beside each
  line's show box on the Lines tab, the order saved per spec; the tab's Defaults puts the guides'
  order back. Advanced mode is left with tuning targets.

Sources for every number below: the WoWSims Forever engine (`github.com/wowsims/forever`, read
at commit 0b9749a, 2026-11-29) for the maths, Blizzard's Forever UI code
(`github.com/Gethe/wow-ui-source`, branch `forever`, 1.60.1 build 71139, commit d9c22e3) for
which APIs exist, and the Wowhead Forever guides (listed under *Spec defaults*) for what each
spec aims for.

### WeakAura parity (kept, all of it)

The WeakAura is one left-justified text block, 10 pt outlined, updated every frame, for
Warriors and Rogues. Every line it had stays, with Forever's maths:

| WeakAura line | What it did | leStats |
|---|---|---|
| Crit: X% / cap% | `GetCritChance()` vs a crit cap; red when over | Melee **Crit** line, Forever cap |
| Hit: X% | green at 6% (skill ≥ def−10) or 9% | Melee **Hit** line, Forever cap (8% vs 63) |
| Skill: N | main-hand skill; green at ≥ def−15 | **Weapon skill** line, rank (+mod) / max |
| Attack Power: N | base + buffs + debuffs | **Attack power** line |
| Damage: N% | `UnitDamage` modifier; white at 100, green above, red below | **Damage** line, same colours |

Its hidden value (the boss's leftover miss/dodge/glancing) becomes an optional **Attack table**
line. Target defense is target level × 5; no target or an unreadable level counts as 63.

### Profiles

- A profile is one spec's list of **lines**, each with: shown or not, its place in the list,
  and (for capped stats) a **target** and how it's judged (*reach it*, or *don't go over it*).
  Every profile also records the guide it came from (URL, the date it was read, the patch).
- 28 profiles: 3 per class, plus Feral split into cat and bear. No Shaman tank profile (the
  owner's call, 2026-11-29).
- **Which profile:** the talent tree with the most points spent, read the way Blizzard's Forever
  talent frame does it (`C_ClassTalents.GetActiveConfigID()`, `C_Traits.GetConfigInfo().treeIDs`,
  `C_Traits.GetGroupDisplayInfoByTreeID`, `C_Traits.GetGroupCurrencyInfo(...).spent`). Forever
  has only one spec ID per class, so `C_SpecializationInfo.GetSpecialization` can't tell the
  trees apart. Druids in Bear form use the bear profile, otherwise the Feral tree means cat.
  No points spent (low level) means the class's first DPS profile. A per-character override
  ("always use Protection") beats the detection.
- Re-checked on `TRAIT_CONFIG_UPDATED`, `ACTIVE_COMBAT_CONFIG_CHANGED`, `PLAYER_TALENT_UPDATE`,
  `CHARACTER_POINTS_CHANGED`, `ACTIVE_TALENT_GROUP_CHANGED` (dual spec) and
  `UPDATE_SHAPESHIFT_FORM`.
- Loads for every class and is on for every class (the WeakAura was Warrior and Rogue only, and
  locked to one character name; leStats has no name gating).

### Lines

Grouped by family. A profile uses lines from any family (Enhancement uses melee and spell).

**Melee** (vs the target, main hand unless noted)

- **Hit:** `GetCombatRatingBonus(CR_HIT_MELEE) + GetHitModifier()`, e.g. `6.3%  −1.7`
  (what's still needed). A second figure for white swings only while dual-wielding
  (`IsDualWielding()`).
- **Expertise:** `GetExpertise()` (main hand %), progress to the dodge soft cap and, in profiles
  that attack from the front (tanks), to the parry hard cap.
- **Crit:** `GetCritChance()` against the crit cap, e.g. `24.7%`, red over the cap (wasted crit). The
  cap itself (`24.7% / cap 45.5`) is hidden by default (the owner, 2026-11-30); an option shows it.
- **Weapon skill:** `rank (+modifier) / maxRank` from `C_SkillInfo.GetSkillLineInfoByID`, the
  skill line picked like Blizzard's sheet (`PaperDollFrame_GetEquippedWeaponSkillID`): weapon
  subclass → line (1H sword 43, 1H axe 44, bow 45, gun 46, 1H mace 54, 2H sword 55, staff 136,
  2H mace 160, 2H axe 172, dagger 173, thrown 176, crossbow 226, wand 228, polearm 229, fist and
  unarmed 162), any druid form → Feral Combat 3014, shields and relics → none.
- **Glancing:** chance and damage penalty from the game's own `GetGlancingBlowChance(skill,
  def)` and `GetGlancingBlowPenalty(skill, def)` (what the Forever Skills tab uses).
- **Attack power:** `UnitAttackPower` base + buffs + debuffs (white, information only).
- **Damage:** `UnitDamage` modifier × 100; white at 100, green above, red below. It's the game's
  own modifier, and the game multiplies: a Protection warrior with Bastion (+10% with a shield)
  reads 110% in Battle Stance and 99% in Defensive Stance (1.10 × 0.90). Kept as it is (the
  owner, 2026-12-08).
- **Attack table** (optional, off by default): the boss's leftover miss / dodge / parry /
  glancing on one compact line.

**Ranged** (Hunters, and anyone with a ranged weapon the profile cares about)

- **Ranged hit:** `GetCombatRatingBonus(CR_HIT_RANGED) + GetRangedHitModifier()`; cap as melee
  specials (8% vs 63 at 300 skill). Ranged attacks can't be dodged, parried or glance.
- **Ranged crit:** `GetRangedCritChance()`, with the suppression it loses vs the target.
- **Ranged attack power:** `UnitRangedAttackPower`.
- **Ranged skill:** as weapon skill, ranged slot.

**Spell**

- **Spell hit:** `GetCombatRatingBonus(CR_HIT_SPELL) + GetSpellHitModifier()` vs the spell cap
  (17% vs 63; Forever has no 1% miss that can't be removed). Whether this includes school-only
  talent hit (Arcane Focus, Shadow Focus, Elemental Precision, Suppression...) must be checked in
  game first; if it doesn't, the profile adds the talent's rank read from the talent tree.
- **Spell crit:** `GetSpellCritChance()` (Forever's sheet calls it with no school).
- **Spell damage:** `GetSpellBonusDamage(school)` for the spec's school (Fire mage fire, Shadow
  priest shadow...); Blizzard's sheet shows the lowest of schools 2-7. Tunable in advanced mode.
- **Spell penetration:** `GetSpellPenetration()`.
- **Haste:** `UnitSpellHaste("player")` (melee profiles: `GetMeleeHaste()`, ranged:
  `GetRangedHaste()`).

**Healing**

- **Healing:** `GetSpellBonusHealing()`.
- **Regen:** `GetManaRegen()` (not casting, casting) × 5, shown as per 5 seconds; MP5 counts in
  both, Spirit only outside the five-second rule except the share from talents like Meditation.
- **Spirit, Intellect / max mana:** `UnitStat`, `UnitPowerMax`.
- Healing spells can't miss, so healer profiles hide hit.

**Tank** (vs the boss attacking the player, from the front)

- **Defense:** `UnitDefenseSkill("player")` (rank + modifier), shown `432 / 440`: 440 is where a
  level 63 boss can no longer crit (5% + 0.04% per point of its weapon skill, 315, over your
  Defense: Forever's sheet, `GetEnemyCritChance`). It moves with the target's level (435 against
  a 62); the amber band is 25 points (1% of crit).
- **Avoidance:** miss + dodge + parry + block against the target (`GetDodgeChance`,
  `GetParryChance`, `GetBlockChance`, Defense for miss; each of the last three 0.2 lower per level
  the attacker is above you, WoWSims `target.go`). Information only: no guide gives it a number.
  The detail says where crits and crushing blows (15%, a boss only) come off the table: at
  100 − the target's crit, since they come after avoidance in one roll.
- **Block value:** `GetShieldBlock()`, only with a shield (`C_PaperDollInfo.OffhandHasShield`).
- **Armor:** `UnitArmor` and its reduction vs 63
  (`C_PaperDollInfo.GetArmorEffectivenessAgainstTarget`, or vs level 63 without a target).
- **Health:** `UnitHealthMax("player")`.

### Formulas (vs a target of level L)

`d` = min(L − 60, 3), so a skull counts as 63. `def` = 5 × (60 + d). `skill` = the weapon's
`rank + modifier`; `cappedSkill` = min(skill, 5 × player level). `sd` = def − skill;
`bsd` = def − cappedSkill (skill above the level maximum doesn't change parry, glancing chance
or crit suppression). All in percent. From `sim/core/target.go:534-594`,
`spell_result.go:240-332`, `unit.go:1200-1245`, `character_sheet.go:62-81`:

- **Miss (specials, ranged):** 5 + 0.2·sd if sd > 10, else 5 + 0.1·sd; less hit; never below 0.
  Vs 63 at 300 skill: **8%**. 305 skill: 6%. 308: 5.7%. (No hit suppression: 8, not 9.)
- **Miss (white swings, dual-wielding):** the above + 19, so **27%** vs 63.
- **Dodge:** 5 + 0.1·sd, less expertise: **6.5%** vs 63.
- **Parry** (front only): 5 + 0.6·bsd if bsd > 10, else 5 + 0.1·bsd, less expertise: **14%** vs
  63 whatever the skill.
- **Block** (front only): min(5, 5 + 0.1·sd): **5%** vs 61-63.
- **Glancing** (white only): chance 10 + 2·bsd, so 10/20/30/40% vs 60-63, never lowered by skill;
  damage 65% of normal at 300 skill vs 63, 85% at 305, 95% at 308+. The game's
  `GetGlancingBlowChance` / `GetGlancingBlowPenalty` give both; the formula is the test.
- **Crit suppression:** 0.2·bsd (or 0.04·bsd when the target is lower), plus 1.8 vs level 63+
  (the 1.8 only applies as far as the player has crit beyond class base and Agility; leStats
  assumes the full 1.8): **4.8%** vs 63. Melee and ranged only; spells have none.
- **Melee crit cap:** 100 − glancing − white miss left − dodge left − (parry left + block, front
  only) + suppression. Headroom = cap − sheet crit; over the cap is wasted crit.
- **Spell miss:** 4/5/6% vs 60/61/62 (4 + d), **17%** vs 63; less spell hit; never below 0.
- **Boss vs player (tank):** boss crit 5 + 0.2·d (**5.6%** vs 63), less 0.04 per Defense point
  above 300: 0 at **440**. Each of the player's miss, dodge, parry and block drop 0.2 per level
  of d. Crushing blows: 15% from a level 63 boss, pushed off by avoidance ≥ 102.4%.
- **Hit and expertise against the WeakAura's Classic numbers:** Forever hit is rating + modifier
  (10 rating = 1%); one hit rating feeds melee, ranged and spell. Expertise (10 rating = 1%)
  takes 1:1 off both dodge and parry. Other level-60 ratings: crit 14, haste 10, dodge 12, parry
  15, block 5 per 1%; Defense 1 per point.

### Colours and targets

- Status colours, muted: green `#5BD16B` at the target, amber `#E6B84D` within 1% of it (the band
  is an option), red `#E05A5A` short of it, neutral `#D8D8D8` for lines with no target.
- *Don't go over* targets (the crit cap) are green under and red over.
- A guide's target assumes a level 63 boss and weapon skill at the level's maximum. It moves as
  far as the maths' cap does for the real target and skill: 8% hit is 5.5% against a level 61,
  and 6% with 305 skill; 6.5% expertise is 5.5% against a level 61, and 6.0% with 305 skill (the
  owner, 2026-12-08). Lines the guide gives no number (Fury's expertise) use the maths' cap and
  say "the guide gives no number".
- Option: a 6 px status dot before the value instead of colouring the text.
- Where a value can't be read yet (no weapon, form change mid-way), the line shows `–`.

### Advanced mode

- Off by default: the readout uses the guide's defaults. The switch is on the General tab.
- On, the window gains a **Targets** tab for the spec in use (and a picker for the others):
  - for lines with a target, an edit box (empty: the guide's) with the guide's value beside it
    (`guide 8.0`, or `guide: none (the cap)`) and a **Reset** for that line;
  - **Reset this spec** and **Reset all specs**, each asking first;
  - the guide's title, dates and link (a copy box: addons can't open a browser).
- A player's target is set like a guide's: against a level 63 boss with weapon skill at the
  level's maximum, so it moves with the target's level and skill the same way (`Lines.Goal`).
- A tuned target puts a small dim `*` after its label on the readout (and in `/lestats status`);
  its detail gives the guide's number.
- Only what the player changed is saved; untouched lines follow the guide data, so a guide
  update reaches them automatically. Turned off, the guides' targets rule and the player's wait.

### Look and feel

```
vs Boss (63)          Protection
Defense       432 (+12) / 440
Avoidance        71.2 / 102.4
Hit                8.0%     ✓
Expertise         3.1 / 6.5
Crit                    24.7%
Attack power             1252
Damage                   100%
```

- One block, label left and value right in aligned columns, about 150-170 px wide; no title bar,
  no thick border. Header: `vs Boss (63)` with no hostile target, else `vs <level>`; the profile
  name on the right, dim.
- Background: none, or a subtle dark panel (about 35% alpha, 1 px soft edge). Toggle.
- The game's default UI font, 10-11 pt, thin outline or shadow; values a little brighter than
  labels. Optional font choice through LibSharedMedia if it's installed (no other libraries).
- Fade: full opacity in combat or with a hostile target, about 40% otherwise (option, or hide);
  a smooth 0.2 s fade.
- Click-through when locked; unlock to drag (a soft blue wash and a tooltip while unlocked);
  scale 0.6-1.6; snapped to whole pixels. Kept by its top centre, so it grows from the centre
  (the owner, 2026-12-10); its width is always even, so its edges stay on whole pixels.
- **Hover tooltips** (step 5, the owner's idea, 2026-12-08): hovering a stat (a row of the block,
  a part of the compact line) shows its tooltip while clicks still pass through: the readout takes
  mouse motion but not clicks (`SetMouseMotionEnabled(true)`, `SetMouseClickEnabled(false)`, as
  Blizzard's Cooldown Manager does for its tooltips). For stats whose target depends on the
  target's level (hit, expertise, crit and its cap, the attack table; later spell and ranged hit
  and Defense), the tooltip lists it per level, coloured by how the player stands:

  ```
  Hit 6.3%
  vs 63 (boss)  8.0  -1.7
  vs 62         6.0  ok
  vs 61         5.5  ok
  ```

  The others show their detail (the guide's note, the maths' cap). Options: tooltips on (the
  default) or off, and the lowest level listed (60 by default, from 63 down); until the settings
  window, the defaults.
- **Compact**, the default (the owner, 2026-11-30): one line, e.g. `Hit 8.0  Exp 3.1  Crit 24.7  AP 1252`,
  each part coloured. The block above is the option.
- Version alone in the UI; the build only in chat (login line, `/lestats help`).

### Settings and commands

- Per-line show boxes (step 7): a line on by default can be hidden, one off by default turned on
  (`show[key]` false or true, per character).
- Per-line up and down arrows beside them (the owner, 2026-12-10): the order is saved per spec
  (`order[profile]`, the line keys); a line a guide update adds goes after the saved ones.
- Options: look (background, font size, outline, dot or text colour, amber band, scale, compact or block, the crit cap,
  fade alpha or hide, lock, tooltips and their lowest level), behaviour (on/off for this character, profile override), per-line
  show boxes, and the Advanced switch, all in leStats' own window. Options → AddOns has a small
  entry (icon, name and version, an Enable box, an "Open leStats" button) that opens it.
- `/lestats` opens the settings; `/lestats lock | unlock | reset | compact | test | help |
  status | debug | perf`. `test` shows sample values to place the frame; `reset` puts the frame
  back and asks before resetting settings.
- A minimap button and the addon compartment entry, as the other addons (minimap angle 175,
  clear of Nothing Wasted at 200).
- Moving the frame and changing settings wait until combat ends (`PLAYER_REGEN_ENABLED`).

### Saved data

- `leStatsCharDB` (SavedVariablesPerCharacter): look, position, the profile override, the lines
  shown (`show[line]`), each spec's order (`order[profile]`) and its own targets
  (`tuned[profile][line]`, advanced mode), plus a `version` field for later migrations.
- Defaults live in `ns.DEFAULTS` and the guide data; `CopyDefaults` fills in what's missing.

### Forever rules it keeps to

- `## Interface: 16001`, installed to `_forever_\Interface\AddOns\leStats`.
- Reads only the player's own stats, the target's level and whether it's hostile, nothing
  else: no combat log, no other units' health or threat.
- **Secret values:** Forever tags nearly every stat API `SecretWhenUnitStatsRestricted`
  (`GetCritChance`, the hit modifiers, `GetCombatRatingBonus`, `GetExpertise`, `UnitAttackPower`,
  `UnitDamage`, `UnitDefenseSkill`, `GetDodgeChance`...). Every value is checked with
  `issecretvalue` before any maths. While stats are secret, leStats keeps the last readable
  values, dims them and adds "(last seen)" to the header (and to the tooltips, from step 5),
  and catches up when they're readable again. `UnitLevel`, `UnitCanAttack` and `C_SkillInfo` aren't tagged; they're guarded anyway
  (nil, −1, secret → 63). Never a Lua error.
- **Events, not timers:** no OnUpdate. Recalculate on `UNIT_STATS`, `UNIT_ATTACK_POWER`,
  `UNIT_RANGED_ATTACK_POWER`, `UNIT_DAMAGE`, `UNIT_RANGEDDAMAGE`, `UNIT_ATTACK_SPEED`,
  `UNIT_SPELL_HASTE`, `UNIT_ATTACK`, `UNIT_RESISTANCES`, `COMBAT_RATING_UPDATE`,
  `SPELL_POWER_CHANGED`, `PLAYER_DAMAGE_DONE_MODS`, `PLAYER_EQUIPMENT_CHANGED`,
  `UNIT_INVENTORY_CHANGED`, `SKILL_LINES_CHANGED`, `UNIT_AURA` (player), `UNIT_LEVEL`,
  `PLAYER_TARGET_CHANGED`, `UPDATE_SHAPESHIFT_FORM`, `PLAYER_ENTERING_WORLD`,
  `ADDON_RESTRICTION_STATE_CHANGED` and the talent events above; all coalesced into at most one
  update per frame. The fade is the only animation.
- Works in combat; display only, nothing automated, no protected calls.

### Guide data and the update script

- The defaults live in `tools/guides.json` (per spec: guide URL, title, date read, patch, the
  priority list as written, and the lines with their targets). `tools/gen_data.py` turns it into
  `leStats/Data/Guides.lua`, which is never edited by hand.
- Wowhead blocks scripts, so guide changes are read by Claude when asked ("check the guides")
  and written into `guides.json` with the date.
- `tools/update_data.cmd` / `.py`, owner-run, like leProfit's: pull, fetch the WoWSims Forever
  spec caps (`ui/specs/*/*/spec.ts`) and list any that differ from `guides.json`, regenerate
  the data, run the tests, offer to commit, push and install.

### Done means

- On a level 60 Warrior with no target, the block reads `vs Boss (63)`, and hit, expertise and
  the crit cap match the WoWSims Forever character sheet for the same gear within 0.1%.
- Each role checked once in game: a melee DPS, a hunter, a caster, a healer, a tank (Defense and
  avoidance against the character sheet).
- The right profile is picked after a respec, a dual-spec swap and a druid form change.
- Swapping a weapon, gaining a buff or targeting a lower-level mob updates within a frame,
  without a hitch.
- Advanced mode: a tuned target survives `/reload` and logout, shows its `*`, and each reset
  puts the guide value back.
- No Lua errors in instances, in combat, or with secret values.

## Spec defaults (from Wowhead's Forever guides, read again 2026-12-08)

The data is `tools/guides.json` (each guide's URL, title, author's last update, patch and the
date read); this table is a summary of it. Every guide is at
`https://www.wowhead.com/forever/guide/classes/<class>/<spec>/stat-priority-pve-<role>`, and all
say patch 1.60.1. Wowhead draws the guide text by script, so the pages' headers were read directly
and their lists through search summaries, each checked against the WoWSims Forever maths. Several
say their order is speculative (the beta was capped at level 30). Targets are vs a level 63 boss.

Where a guide and the maths disagree (2026-12-08):

- **Fury** now says "hit until 9%" while its own text says 305 weapon skill lowers the cap from 8%
  to 6%. 9% is the Classic figure: the owner ruled 8% on 2026-11-30, and it stays.
- **Rogues** say hit 8% next to weapon skill 308, where specials need 5.7%. The target follows
  the skill (the owner, 2026-12-08), so it's 5.7% at 308; 17% (poisons) and 27% (white swings)
  are in the line's note. **Fury's** 8% is 6% at its 305 the same way, as its own text says.
- **Frost** says "hit until 11-12% (you'll get 5-6 from talents)": 17% in all, as the other
  casters.
- **Balance** still says "16% chance to miss" next to its 17% cap; 17% is right (no 1% floor in
  Forever).
- **Feral cat** labels 6.5% "reduced dodge/parry": it removes dodges only, which is all a cat
  meets from behind.

| Profile | Guide's priority | Targets |
|---|---|---|
| Arms | Hit until 8% > Expertise until 6.5% > Crit > Strength > Agility > Haste > Hit after 8% | hit 8, exp 6.5 |
| Fury | Weapon skill until 305 > Hit until 9% (8% kept: 9% is the Classic figure, the owner 2026-11-30) > Expertise > Crit > Strength > Agility > Stamina | skill 305, hit 8 |
| Protection (warrior) | Defensive: Stamina > Defense until 440 > Armor > Agility > Defense after 440 > Parry > Dodge > Block value > Expertise 6.5% > Block chance > AP/Strength > Hit 8% > Crit > Expertise 14% > Haste; balanced: Expertise 6.5% > Stamina > Hit 8% > Expertise 14% > Crit > ...; offensive: Expertise 6.5% > Hit 8% > Expertise 14% > Crit > AP/Strength > ... | def 440, exp 6.5, hit 8 |
| Assassination | Hit until 8% (abilities) > Expertise to 6.5% > Weapon skill to 308 > Hit to 17% (poisons) > Agility > Crit > Haste > Strength > Attack power > Stamina | hit 8, exp 6.5, skill 308 |
| Combat | Hit until 8% (abilities) > Expertise to 6.5% > Weapon skill to 308 > Hit to 17% (poisons) > Agility > Crit > Haste > Strength > Attack power > Stamina | hit 8, exp 6.5, skill 308 |
| Subtlety | Hit until 8% (abilities) > Expertise to 6.5% > Weapon skill to 308 > Hit to 17% (poisons) > Agility > Crit > Haste > Strength > Attack power > Stamina | hit 8, exp 6.5, skill 308 |
| Beast Mastery | Hit until 8% > Crit > Haste > Agility > Intellect > Ranged attack power > Spirit > Stamina | ranged hit 8 |
| Marksmanship | Hit until 8% > Crit > Haste > Agility > Intellect > Ranged attack power > Spirit > Stamina | ranged hit 8 |
| Survival | Hit 8% > Crit > Haste > Agility > Intellect > Strength > Attack power > Spirit > Stamina | ranged hit 8 |
| Arcane | Hit until 17% > Spell damage > Crit > Haste > Spell penetration > Intellect > Spirit > Stamina | spell hit 17 |
| Fire | Hit until 17% > Spell damage (incl. fire) > Crit > Haste > Spell penetration > Intellect > Spirit > Stamina | spell hit 17 |
| Frost | Hit until 11-12% (you'll get 5-6 from talents) > Crit > Spell damage (frost and arcane) > Intellect > Spirit > Stamina | spell hit 17 |
| Affliction | Spell power (or shadow damage) > Crit > Hit > Haste > Intellect > Spell penetration > Spirit | spell hit 17 |
| Demonology | Spell power (or fire/shadow damage) > Hit > Crit > Haste > Spell penetration > Intellect > Spirit | spell hit 17 |
| Destruction | Spell power (or fire damage) > Hit > Crit > Haste > Spell penetration > Intellect > Spirit | spell hit 17 |
| Discipline | Healing > Intellect > Spirit > Crit > Spell damage > Stamina | none |
| Holy (priest) | Healing > Intellect > MP5 > Spirit > Crit > Stamina | none |
| Shadow | Hit until 17% > Crit > Shadow damage > Intellect > Spirit > Stamina | spell hit 17 |
| Balance | Spell penetration > Hit until 17% > Crit > Haste > Spell damage > Arcane/Nature damage > Intellect > Spirit > Stamina | spell hit 17 |
| Feral (cat) | Crit > Hit (8% cap) > Reduced dodge/parry (6.5% cap) > Haste > Weapon DPS > Agility = Strength > Attack power > Intellect > Spirit > Stamina | hit 8, exp 6.5 |
| Feral (bear) | Defensive: Stamina > Defense to 440 > Armor > Agility > Avoidance; offensive: Expertise (6.5% soft cap, 14% hard cap) > Hit to 8% > Crit > Haste > Weapon DPS > Strength > Agility > Feral Combat skill | def 440, exp 6.5, hit 8 |
| Restoration (druid) | Healing > Crit > Haste > Spirit > Intellect > MP5 > Stamina | none |
| Elemental | Haste > Hit until 17% > Crit > Spell penetration > Spell damage > Nature/Fire damage > Intellect > Spirit > Stamina | spell hit 17 |
| Enhancement | Hit to at least 8% > Expertise to 6.5% > Crit > Haste > Intellect > Strength > Spell damage > Spell penetration > Agility > Attack power > Spirit > Stamina | hit 8, exp 6.5 |
| Restoration (shaman) | Healing > Crit > Haste > Intellect > Spirit > MP5 > Stamina | none |
| Holy (paladin) | Healing > Intellect > Crit > Spirit = MP5 | none |
| Protection (paladin) | Defensive: Stamina > Defense until 440 > Armor > Agility > Block chance > Defense after 440 > Spell power > Parry > Dodge > Strength > Hit 8% > Expertise 6.5% > Crit > Hit 17% (spells) > Expertise 14% > Haste > Intellect; balanced: Stamina > Spell power > Hit 8% > Defense until 440 > ...; offensive: Spell power > Hit 8% > Expertise 6.5% > Crit > ... | def 440, hit 8, exp 6.5 |
| Retribution | Hit > Expertise > Crit > Haste > Weapon skill > Weapon DPS > Strength > Spell damage > Agility > Intellect > Attack power > Spell penetration > Stamina | hit 8, exp 6.5 |

## Done means

- On a level 60 Warrior with no target, the block reads `vs Boss (63)`, and hit, expertise and
  the crit cap match the WoWSims Forever character sheet for the same gear within 0.1%.
- Each role checked once in game: a melee DPS, a hunter, a caster, a healer, a tank (Defense and
  avoidance against the character sheet).
- The right profile is picked after a respec, a dual-spec swap and a druid form change.
- Swapping a weapon, gaining a buff or targeting a lower-level mob updates within a frame,
  without a hitch.
- Advanced mode: a tuned target survives `/reload` and logout, shows its `*`, and each reset
  puts the guide value back.
- No Lua errors in instances, in combat, or with secret values.

## Spec defaults (from Wowhead's Forever guides, read 2026-11-29; Fury corrected 2026-11-30)

Every guide is at `https://www.wowhead.com/forever/guide/classes/<class>/<spec>/stat-priority-pve-<role>`.
Most say their order is speculative (the beta was capped at level 30). Targets are vs a level 63
boss. Read through search results (Wowhead blocks direct reads); each will be checked again when
`guides.json` is written.

| Profile | Guide's priority | Targets |
|---|---|---|
| Arms | Hit to 8 > Expertise to 6.5 > Crit > Str > Agi > Haste > Hit past 8 | hit 8, exp 6.5 |
| Fury | Weapon skill to 305 > Hit to 8 > Crit > Str > Agi > Sta | skill 305, hit 8 |
| Protection (warrior), guide 2026-11-21, 1.60.1 | defensive / balanced / offensive lists; Defense 440 in the defensive list | def 440, hit 8, exp 6.5 / 14 |
| Assassination | Hit to 8 > Exp to 6.5 > Skill to 308 > Hit to 17 (poisons) > Agi > Crit > Haste > Str > AP > Sta | hit 8 then 17, exp 6.5, skill 308 |
| Combat | as Assassination | hit 8 then 17, exp 6.5, skill 308 |
| Subtlety | Hit to 8 > Exp to 6.5 > Hit to 17, then to 27 (DW) | hit 8 / 17 / 27, exp 6.5 |
| Beast Mastery | Hit to 8 > Crit > Haste > Agi > Int > RAP > Spi > Sta | ranged hit 8 |
| Marksmanship | as Beast Mastery | ranged hit 8 |
| Survival | Hit > Crit > Haste > Agi > Str > AP > Int > Spi > Sta | ranged hit 8 |
| Arcane | Hit to 17 > Spell damage > Crit > Pen > Haste > Int > Spi > Sta | spell hit 17 |
| Fire | as Arcane (fire damage) | spell hit 17 |
| Frost | Hit to 11-12 from gear (+ talents = 17) > Crit > Spell damage > Int > Spi > Sta | spell hit 17 |
| Affliction | Spell damage (shadow) > Crit > Hit > Haste > Pen > Int > Spi | spell hit 17 |
| Demonology | Spell damage > Hit > Crit > Haste > Pen > Int > Spi | spell hit 17 |
| Destruction | Spell damage (fire) > Crit > Hit > Haste > Pen > Int > Spi | spell hit 17 |
| Discipline | Healing > Int > Spi > Crit > Spell damage > Sta | none |
| Holy (priest) | Healing > Int > MP5 > Spi > Crit > Sta | none |
| Shadow | Hit to 17 > Crit > Shadow damage > Int > Spi > Sta | spell hit 17 |
| Balance | Hit to 17 > Spell damage > Pen > Crit > Haste > Int > Spi > Sta | spell hit 17 |
| Feral (cat) | Crit > Hit to 8 > Exp to 6.5 > Haste > Weapon DPS > Agi/Str > AP > Int > Spi > Sta | hit 8, exp 6.5 |
| Feral (bear), 1.60.1 | defensive: Sta > Defense to 440 > Armor > Agi > avoidance; offensive: Exp > Hit 8 > Crit > Haste > Feral skill > ... | def 440, hit 8, exp 6.5 |
| Restoration (druid) | Healing > Crit > Haste > Spi > Int > MP5 > Sta | none |
| Elemental | Haste > Hit to 17 > Crit > Pen > Spell damage > Int > Spi > Sta | spell hit 17 |
| Enhancement | Hit to 8 (more helps) > Exp to 6.5 > Crit > Str > Int > Pen > Haste > Agi > Spell damage > AP > Spi > Sta | hit 8, exp 6.5 |
| Restoration (shaman) | Healing > Crit > Haste > Int > Spi > MP5 > Sta | none |
| Holy (paladin) | Healing > Int > Crit > Spi | none |
| Protection (paladin) | Sta > Defense to 440 > Armor > Agi; Exp soft 6.5 / hard 14 | def 440, exp 6.5 / 14 |
| Retribution | Hit to 8 > Exp to 6.5 (14 hard) > Crit > Haste | hit 8, exp 6.5 |

## Done

- Standard docs (2026-11-29).
- The plan above, drafted from the owner's proposal and additions (2026-11-29).
- Its questions settled by the owner (2026-11-30).
- Step 1, the skeleton (2026-11-30, 0.1.0-dev): `leStats/` (`.toc`, `Build.lua`, `Core.lua`,
  `Util.lua`), the tests (lupa runner, fake client with Forever's events and secret values,
  smoke scenarios), `tools/install_forever.cmd`, TESTING.md. It loads, prints its version and
  build, gathers events into one update per frame, and has `help`, `status` and `perf`.
- Step 2, the melee maths (2026-11-30, 0.2.0-dev): `Combat.lua` (the WoWSims Forever attack
  table, tested against WoWSims' own per-level values) and `Melee.lua` (the sheet's melee stats,
  secret-safe, and the WeakAura's lines plus expertise and the attack table), shown in
  `/lestats status` for Warriors and Rogues.
- Step 3, the readout (2026-11-30, 0.3.0-dev): `UI/Readout.lua`, the block (header, label left,
  value right, muted status colours or dots), compact mode, the fade (0.2 s, 40% or hidden out of
  combat with no hostile target), lock and drag (click-through when locked, whole-unit position,
  nothing moves in combat), test mode, stale values dimmed with "(last seen)"; commands `lock`,
  `unlock`, `compact`, `test`, `reset` (asks before resetting settings).
- Steps 1 to 3 tried in game by the owner (2026-12-08): as expected.
- Step 4, the profiles (2026-12-08, 0.4.0-dev): `tools/guides.json` (every class's trees in the
  talent frame's order, every spec's guide, priority, lines and targets), `tools/gen_data.py`
  (checks it, writes `Data/Guides.lua`; the tests fail if they differ), `Profiles.lua` (the tree
  with the most points, Bear form, `/lestats profile` to pin one), and the melee lines following
  the profile: its order and targets, tanks from the front.
- Step 9, the release kit (2026-12-10): `tools/update_data.cmd/.py` (compares the WoWSims Forever
  caps with the guides' targets, rebuilds, tests, commits, installs), `tools/make_release.py`,
  the icon and banner (`art/make_logo.py`, `leStats/Media/Icon.tga`), `LISTING.md`, the README
  for players, TESTING.md's first-upload checks. Released as **0.9.0-alpha**
  (`release/leStats-0.9.0-alpha.zip`, tag `v0.9.0-alpha`).
- **Released 1.0.0** (2026-12-27, the owner's call): 0.9.0-alpha plus the readout growing from
  its centre (`release/leStats-1.0.0.zip`, tag `v1.0.0`).
- **Released 1.1.0** (2026-12-28, the owner's request: "users need to be able to add/remove
  particular stats", e.g. spell hit on a Discipline priest for Razuvious' Mind Control): Add a
  stat on the Lines tab (any stat leStats knows, per spec, judged against the game's cap, removed
  with a cross), and the show boxes per spec (`release/leStats-1.1.0.zip`, tag `v1.1.0`; built
  and released straight away, no -dev build, at the owner's word).
- Step 8, advanced mode (2026-12-10, 0.8.0-dev): the switch on the General tab; the Targets tab
  (`UI/Targets.lua`: a spec picker, the guide's title, dates and link to copy, a box per line with
  a target and the guide's number beside it, Reset per line, Reset this spec and Reset all specs,
  asking first); `Lines.Tuned`, `SetTuned`, `ns.db.tuned`; the dim `*`. Tabs can now come and go
  (`shown`).
- Reordering (2026-12-10, 0.7.1-dev): up and down arrows per line on the Lines tab, the order
  saved per spec (`Lines.Entries`, `Lines.Move`); Defaults restores the guides' order.
- Step 7, the settings (2026-12-08, 0.7.0-dev): leStats' own window in the house style
  (`UI/Theme.lua`, `UI/Widgets.lua`, `UI/Window.lua` as Lecdm's, `UI/Pages.lua`): General (on or
  off for this character, minimap button, login line, class colour, reset all, commands),
  Readout (layout, colours and the amber band, the crit cap, fading, lock, samples, its place)
  and Lines (the profile, auto or pinned; a show box per line; the tooltips), each with
  Defaults. The Options → AddOns entry (Enable box, Open button), the minimap button and
  compartment entry (`UI/Minimap.lua`: click for the window, right-click to lock). `/lestats`
  opens the window. Every change goes through `ns.Set` (after combat). The icon is the
  character sheet's Stats tab until the art.
- Step 6, the other families (2026-12-08, 0.6.0-dev): `Lines.lua` (the shared core: one snapshot
  of what the profile needs, its lines in order, the tooltip rows, `/lestats status`), with each
  family registering its reading and lines: `Melee.lua`, `Ranged.lua` (ranged hit, crit, attack
  power, skill), `Spell.lua` (spell hit, crit, damage for the school, penetration, haste of the
  profile's kind, healing, regen, Spirit, mana) and `Tank.lua` (Defense, avoidance, block value,
  armor, health); `Combat.SpellMiss` and `Combat.Defender`. Every spec now has its readout and
  tooltips. Spell hit's detail splits rating from talents and buffs for the in-game check.
- Step 5, the hover tooltips (2026-12-08, 0.5.0-dev): a region over each stat (a row of the
  block, a part of the compact line, which is now one text per part) that takes the mouse's
  movement but not its clicks; the tooltip shows the stat, its target against each level from 63
  down to 60 (hit, expertise, crit's cap, the attack table), coloured, the target's level marked,
  then the detail. It follows the numbers while open. Settings `tooltips` and `tooltipLowest`
  (defaults until the settings window).

## Next

Every step of the plan is done, released as 1.0.0, then 1.1.0. Next: what the owner and players find in game
(TESTING.md, including the spell hit talents check), then the guides read again as they change
(`tools\update_data.cmd` says when), and the ideas below if wanted.

## Ideas

- Stat weights computed from the WoWSims Forever engine for the player's gear, instead of only
  the guide's order.
- A "what to fix next" hint: the highest-priority stat still short of its target.
