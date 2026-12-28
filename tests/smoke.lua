-- leStats' scenarios, run by run_tests.py after the addon has loaded and ADDON_LOADED and
-- PLAYER_LOGIN have fired. ns is the addon's namespace, WM the fake client (wowmock.lua).
local function check(cond, msg) if not cond then error(msg, 2) end end
-- A line's show choice for the spec in use (ns.db.shown is per spec).
local function setShow(key, v)
	local pk = ns.Profile.key
	ns.db.shown[pk] = ns.db.shown[pk] or {}
	ns.db.shown[pk][key] = v
end
local function shownChoice(key)
	local t = ns.db.shown[ns.Profile.key]
	return t and t[key]
end

-- Settings: per character, with every default filled in and the layout version set.
check(ns.db == leStatsCharDB, "ns.db is leStatsCharDB")
check(ns.db.loginMessage == true, "the login line is on by default")
check(ns.db.version == ns.DEFAULTS.version, "the settings carry the layout version")
check(ns.db.compact == true and ns.db.show.critCap == false, "compact by default, the crit cap hidden")
-- Settings saved before 0.3.1 (layout 1) had the block by default: they move to compact.
local old = ns.CopyDefaults({ version = 1, compact = false, fontSize = 13 }, ns.DEFAULTS)
ns.Migrate(old)
check(old.compact == true and old.fontSize == 13 and old.version == ns.DEFAULTS.version, "old settings move to compact, keep the rest")
local kept = ns.CopyDefaults({ loginMessage = false }, ns.DEFAULTS)
check(kept.loginMessage == false and kept.version, "filling in defaults keeps what the player set")

-- The login line: the version and, in chat only, the build.
check(WM.Printed("leStats.*v" .. WM.version:gsub("%-", "%%-") .. " loaded"), "the login line shows the version")
check(#ns.missingEvents == 0, "every event registered: " .. table.concat(ns.missingEvents, ", "))
ns.build = "abc1234"
check(ns.Version(true):find("build abc1234"), "the version for chat carries the build")
check(not ns.Version():find("build"), "the version for a window doesn't")

-- The first update runs on the frame after login.
local runs = 0
ns.OnUpdate("count", function() runs = runs + 1 end)
WM.RunTimers()
runs = 0

-- Many events at once share one update, on the next frame.
for _ = 1, 5 do WM.Fire("UNIT_STATS", "player") end
WM.Fire("COMBAT_RATING_UPDATE")
WM.Fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
WM.Fire("UNIT_AURA", "player")
check(runs == 0, "nothing runs before the next frame")
WM.RunTimers()
check(runs == 1, "a burst of events makes one update, not " .. runs)

-- Unit events: the player's own, and the target's level; nobody else's.
runs = 0
WM.Fire("UNIT_STATS", "target")
WM.Fire("UNIT_AURA", "party1")
WM.RunTimers()
check(runs == 0, "another unit's stats or auras don't update")
WM.Fire("UNIT_LEVEL", "target")
WM.RunTimers()
check(runs == 1, "the target's level does")
WM.Fire("PLAYER_TARGET_CHANGED")
WM.RunTimers()
check(runs == 2, "a new target does")

-- Secret values are never used: ns.Num only passes plain numbers.
check(ns.IsSecret(WM.SECRET), "a secret value is recognised")
check(ns.Num(WM.SECRET) == nil, "a secret value isn't a number leStats uses")
check(ns.Num(5.5) == 5.5 and ns.Num("5") == nil and ns.Num(nil) == nil, "plain numbers pass, others don't")

-- Slash commands.
WM.ClearPrinted()
SlashCmdList.LESTATS("help")
check(WM.Printed("build abc1234") and WM.Printed("/lestats status"), "help shows the build and the commands")
SlashCmdList.LESTATS("")
check(ns.Window.IsShown(), "/lestats alone opens the options window")
SlashCmdList.LESTATS("")
check(not ns.Window.IsShown(), "and again closes it")
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("Class: WARRIOR, level 60"), "status shows the class and level")
WM.level = WM.SECRET
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("level %?"), "a secret level shows as ?")
WM.level = 60
WM.ClearPrinted()
SlashCmdList.LESTATS("perf")
check(WM.Printed("the slowest") and WM.Printed("worst .* ms, %d+ times"), "perf lists the slowest work")
local timed = {}
for _, t in ipairs(ns.Timings()) do timed[t.name] = t.n end
check(timed.UNIT_STATS and timed.count and timed.lines and timed.profile, "events and each update are timed")
SlashCmdList.LESTATS("perf reset")
WM.ClearPrinted()
SlashCmdList.LESTATS("perf")
check(WM.Printed("nothing timed yet"), "perf reset clears the timings")
WM.ClearPrinted()
SlashCmdList.LESTATS("Bogus")
check(WM.Printed("unknown command 'bogus'"), "an unknown command says so")

-- The combat maths -----------------------------------------------------------------------------

local function near(a, b) return math.abs(a - b) < 1e-9 end

-- Against each target level, at 300 skill: WoWSims Forever's own expected values
-- (sim/core/attack_table_test.go, TestPlayerAttackTableAgainstEachTargetLevel), in percent.
-- level, miss, dodge, parry, block, glance, glance min, glance max, crit suppression (skill part)
for _, w in ipairs({
	{ 55, 2.5, 2.5, 2.5, 2.5, 0, 0.91, 0.99, -1.0 },
	{ 56, 3.0, 3.0, 3.0, 3.0, 0, 0.91, 0.99, -0.8 },
	{ 57, 3.5, 3.5, 3.5, 3.5, 0, 0.91, 0.99, -0.6 },
	{ 58, 4.0, 4.0, 4.0, 4.0, 0, 0.91, 0.99, -0.4 },
	{ 59, 4.5, 4.5, 4.5, 4.5, 0, 0.91, 0.99, -0.2 },
	{ 60, 5.0, 5.0, 5.0, 5.0, 10, 0.91, 0.99, 0 },
	{ 61, 5.5, 5.5, 5.5, 5.0, 20, 0.91, 0.99, 1.0 },
	{ 62, 6.0, 6.0, 6.0, 5.0, 30, 0.80, 0.90, 2.0 },
	{ 63, 8.0, 6.5, 14.0, 5.0, 40, 0.55, 0.75, 3.0 },
	{ 64, 8.0, 6.5, 14.0, 5.0, 40, 0.55, 0.75, 3.0 },
}) do
	local level = ns.Combat.TargetLevel(60, w[1])
	local h = ns.Combat.Hand(60, level, 300)
	local got = { h.miss, h.dodge, h.parry, h.block, h.glance, h.glanceMin, h.glanceMax, h.suppression }
	for i, name in ipairs({ "miss", "dodge", "parry", "block", "glance", "glance min", "glance max", "suppression" }) do
		check(near(got[i], w[i + 1]), ("vs level %d: %s %s, WoWSims says %s"):format(w[1], name, got[i], w[i + 1]))
	end
	local aura = ns.Combat.AuraSuppression(60, level)
	check(near(aura, w[1] >= 63 and 1.8 or 0), ("vs level %d: aura suppression %s"):format(w[1], aura))
end

-- Weapon skill vs a level 63 boss: miss drops (8, 7.2, 6, 5.7, 5); parry, glance chance and crit
-- suppression don't move above 300; the glancing penalty shrinks.
for _, w in ipairs({ { 300, 8.0, 0.65 }, { 304, 7.2, 0.81 }, { 305, 6.0, 0.85 }, { 308, 5.7, 0.95 }, { 315, 5.0, 0.95 } }) do
	local h = ns.Combat.Hand(60, 63, w[1])
	check(near(h.miss, w[2]), ("%d skill: miss %s, want %s"):format(w[1], h.miss, w[2]))
	check(near(h.parry, 14) and near(h.glance, 40) and near(h.suppression, 3), w[1] .. " skill: parry, glance, suppression stay")
	check(math.abs((h.glanceMin + h.glanceMax) / 2 - w[3]) < 1e-9, ("%d skill: glancing hits do %s"):format(w[1], (h.glanceMin + h.glanceMax) / 2))
end
check(near(ns.Combat.Hand(60, 63, 295).miss, 9.0), "skill under the maximum raises miss")

-- The crit cap, worked by hand: 100 - glance - miss left - dodge left (- parry - block from the
-- front) + suppression.
local function cap(o)
	o.playerLevel, o.targetLevel, o.skill = 60, o.targetLevel or 63, o.skill or 300
	return ns.Combat.Melee(o).critCap
end
check(near(cap({}), 100 - 40 - 8 - 6.5 + 4.8), "crit cap, one weapon, no hit: 50.3")
check(near(cap({ dualWield = true }), 100 - 40 - 27 - 6.5 + 4.8), "crit cap dual-wielding: 31.3")
check(near(cap({ front = true }), 100 - 40 - 8 - 6.5 - 14 - 5 + 4.8), "crit cap from the front: 31.3")
check(near(cap({ hit = 8, expertise = 6.5 }), 100 - 40 + 4.8), "capped hit and expertise: 64.8")
check(near(cap({ hit = 9, dualWield = true }), 100 - 40 - 18 - 6.5 + 4.8), "dual-wield white misses left: 18")
check(near(cap({ targetLevel = 60 }), 100 - 10 - 5 - 5), "vs level 60: no suppression, 80")
check(near(cap({ glance = 35 }), 100 - 35 - 8 - 6.5 + 4.8), "the game's glancing chance wins over the formula")
local m = ns.Combat.Melee({ playerLevel = 60, targetLevel = 63, skill = 300, hit = 12, expertise = 20, crit = 60 })
check(m.missLeft == 0 and m.dodgeLeft == 0 and near(m.critHeadroom, 64.8 - 60), "nothing goes below 0; headroom = cap - crit")
check(ns.Combat.TargetLevel(60, -1) == 63 and ns.Combat.TargetLevel(60, 70) == 63 and ns.Combat.TargetLevel(60, nil) == 63,
	"skulls, high levels and no level count as a level 63 boss")

-- The melee lines ----------------------------------------------------------------------------------

-- The class or talents changed under the test: work the profile out again, then the lines.
local function lines()
	ns.Profile.Invalidate()
	ns.Profile.Update()
	ns.Lines.Update()
	local by = {}
	for _, l in ipairs(ns.Lines.lines or {}) do by[l.key] = l end
	return by, ns.Lines.snapshot
end

-- A warrior with a two-handed sword at 300 skill, 6.3% hit, 3.1% expertise, 24.7% crit, no target.
-- No talent points yet: the Arms profile (hit to 8, expertise to 6.5).
WM.class, WM.level = "WARRIOR", 60
WM.slots[16] = 1001
WM.items[1001] = { 2, Enum.ItemWeaponSubclass.Sword2H }
WM.skillLines[55] = { name = "Two-Handed Swords", rank = 300, modifier = 0, maxRank = 300 }
WM.stats = { hitRating = 3.0, hitMod = 3.3, crit = 24.7, expertise = 3.1, ap = { 1000, 300, -48 }, damage = 1, dualWield = false }
local l, s = lines()
check(ns.Lines.Header(s) == "vs Boss (63)", "no target: vs Boss (63), not " .. ns.Lines.Header(s))
check(l.hit.text == "6.3%  -1.7" and l.hit.status == "bad", "hit short of 8: " .. l.hit.text .. " " .. l.hit.status)
check(l.expertise.text == "3.1 / 6.5" and l.expertise.status == "bad", "expertise: " .. l.expertise.text)
check(l.crit.text == "24.7%" and l.crit.status == "good" and l.crit.short == "Crit 24.7", "crit, the cap hidden by default: " .. l.crit.text)
ns.db.show.critCap = true
l = lines()
-- 100 - 40 - (8 - 6.3) - (6.5 - 3.1) + 4.8 = 59.7
check(l.crit.text == "24.7% / cap 59.7" and l.crit.status == "good", "crit under the cap, shown: " .. l.crit.text)
check(l.skill.text == "300 / 300" and l.skill.status == "good", "weapon skill: " .. l.skill.text)
check(l.ap.text == "1252" and l.ap.status == "none", "attack power is base + buffs + debuffs: " .. l.ap.text)
check(l.damage.text == "100%" and l.damage.status == "none", "damage at 100% is neutral")
check(l.table.optional and l.table.text == "Miss 1.7  Dodge 3.4  Glance 40", "the attack table line: " .. l.table.text)
check(not s.stale, "nothing secret, nothing stale")

-- Closer: within 1% is amber; at the cap green.
WM.stats.hitMod = 4.5
l = lines()
check(l.hit.status == "near" and l.hit.text == "7.5%  -0.5", "hit within 1%: " .. l.hit.text .. " " .. l.hit.status)
WM.stats.hitMod = 5.0
l = lines()
check(l.hit.status == "good" and l.hit.text == "8.0%", "hit at the cap: " .. l.hit.text)

-- Too much crit is red; damage above 100% green, below red.
WM.stats.crit = 70
WM.stats.damage = 1.05
l = lines()
check(l.crit.status == "bad" and l.crit.detail:find("wasted"), "crit over the cap is wasted")
check(l.damage.text == "105%" and l.damage.status == "good", "damage above 100% is green")
WM.stats.damage = 0.9
l = lines()
check(l.damage.status == "bad", "damage below 100% is red")
WM.stats.crit, WM.stats.damage = 24.7, 1

-- Weapon skill above the maximum shows the modifier and lowers the hit cap, and the guide's 8% (set
-- at 300 skill) with it: 6.3% is enough at 305. Expertise's 6.5% drops to 6.0.
WM.skillLines[55].modifier = 5
l = lines()
check(l.skill.text == "300 (+5) / 300", "skill with a modifier: " .. l.skill.text)
check(l.hit.status == "good" and l.hit.detail == "cap 6.0%", "305 skill: the hit cap is 6%: " .. l.hit.detail)
WM.stats.hitMod = 3.3
l = lines()
check(l.hit.status == "good" and l.hit.text == "6.3%", "305 skill: 6.3% is capped: " .. l.hit.text)
check(l.expertise.text == "3.1 / 6.0", "305 skill: expertise to 6.0: " .. l.expertise.text)
WM.stats.hitMod = 5.0
WM.skillLines[55].modifier = 0

-- Targets: a hostile level 61, a skull, a friendly one.
WM.target = { level = 61, hostile = true }
l, s = lines()
check(ns.Lines.Header(s) == "vs 61" and l.hit.detail == "cap 5.5%", "a level 61 target: " .. ns.Lines.Header(s) .. ", " .. l.hit.detail)
-- The guide's targets are against a boss: against a level 61 they drop as far as the caps do.
check(l.expertise.text == "3.1 / 5.5", "expertise vs 61: " .. l.expertise.text)
WM.target = { level = -1, hostile = true }
l, s = lines()
check(ns.Lines.Header(s) == "vs Boss (63)", "a skull is a boss")
WM.target = { level = 61, hostile = false }
l, s = lines()
check(ns.Lines.Header(s) == "vs Boss (63)", "a friendly target doesn't count")
WM.target = { level = WM.SECRET, hostile = true }
l, s = lines()
check(ns.Lines.Header(s) == "vs Boss (63)", "a secret target level counts as a boss")
WM.target = nil

-- Secret stats: the last readable value stays, marked stale; no error.
WM.stats.crit = WM.SECRET
WM.stats.hitMod = WM.SECRET
l, s = lines()
check(s.stale and l.crit.text:find("^24.7%%") and l.hit.text == "8.0%", "secret stats keep their last values")
local report = table.concat(ns.Lines.Report(), "\n")
check(report:find("hiding stats"), "status says the game is hiding stats")
WM.stats.crit, WM.stats.hitMod = 24.7, 5.0
l, s = lines()
check(not s.stale, "readable again: not stale")

-- A rogue with two daggers (Assassination: weapon skill to 308): the white-swing cap shows, then the
-- guide's note; skill from the dagger line.
WM.class = "ROGUE"
WM.treeNames = { "Assassination", "Combat", "Subtlety" }
WM.items[1002] = { 2, Enum.ItemWeaponSubclass.Dagger }
WM.slots[16] = 1002
WM.skillLines[173] = { name = "Daggers", rank = 300, modifier = 0, maxRank = 300 }
WM.stats.dualWield = true
l = lines()
check(l.hit.detail == "cap 8.0%, white swings 27.0%, then 17% for poisons, 27% for white swings", "dual-wield: " .. l.hit.detail)
check(l.skill.text == "300 / 308" and l.skill.status == "bad", "the dagger's skill line, to the guide's 308: " .. l.skill.text)
WM.stats.dualWield = false
WM.treeNames = { "Arms", "Fury", "Protection" }

-- Skill lines: empty hands are unarmed, a druid form is Feral Combat, a shield has none.
WM.slots[16] = nil
check(ns.Melee.SkillLine(16) == 162, "an empty main hand is unarmed")
WM.items[1003] = { Enum.ItemClass.Armor, 6 }
WM.slots[17] = 1003
check(ns.Melee.SkillLine(17) == nil, "a shield has no weapon skill")
WM.class, WM.form = "DRUID", 1
check(ns.Melee.SkillLine(16) == 3014, "a druid in a form uses Feral Combat")
WM.form = 0

-- A class with no profile (none in Forever, but the game may not say): no lines.
WM.class = "MONK"
lines()
check(ns.Lines.lines == nil, "no lines without a profile")
check(ns.Lines.Report()[1]:find("No lines for this class"), "status says so")

-- /lestats status shows the lines.
WM.class = "WARRIOR"
WM.slots[16] = 1001
ns.Profile.Invalidate()
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("vs Boss %(63%)") and WM.Printed("Hit: 8.0%% %[ok%]") and WM.Printed("Crit: 24.7%% / cap"),
	"status prints the melee lines")

-- Profiles -----------------------------------------------------------------------------------------

-- The guide data: nine classes of three trees, 28 profiles, every guide a Forever one.
local G, count = ns.Guides, 0
for class, c in pairs(G.classes) do
	check(#c.trees == 3, class .. " has three trees")
	for _, key in ipairs(ns.Profile.ForClass(class)) do
		check(G.profiles[key] and G.profiles[key].class == class, class .. ": " .. key)
		count = count + 1
	end
end
check(count == 28, "28 profiles: " .. count)
for key, p in pairs(G.profiles) do
	check(p.guide.url:find("^https://www%.wowhead%.com/forever/"), key .. ": a Forever guide")
end

-- Which profile: the tree with the most points, in the talent frame's order (the game hands the
-- trees back out of order), the first of equals, the first DPS profile with none spent.
local function profile(talents)
	WM.talents = talents
	ns.Profile.Invalidate()
	ns.Profile.Update()
	return ns.Profile.key
end
WM.class = "WARRIOR"
check(profile({ 0, 0, 0 }) == "warrior_arms", "no points: Arms")
check(profile({ 31, 20, 0 }) == "warrior_arms", "31 in Arms: Arms")
check(profile({ 20, 31, 0 }) == "warrior_fury", "31 in Fury: Fury")
check(profile({ 5, 0, 31 }) == "warrior_protection", "31 in Protection: Protection")
check(profile({ 10, 10, 0 }) == "warrior_arms", "equal points: the first")
WM.configID = nil
check(profile({ 0, 0, 31 }) == "warrior_arms", "talents not loaded yet: the first profile for now")
WM.configID = 7
ns.Soon()
WM.RunTimers()
check(ns.Profile.key == "warrior_protection", "asked again on the next update once they load")

-- Worked out again after a talent change, not on every stat event.
WM.talents = { 31, 0, 0 }
WM.Fire("UNIT_STATS", "player")
WM.RunTimers()
check(ns.Profile.key == "warrior_protection", "a stat event doesn't re-read the talents")
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()
check(ns.Profile.key == "warrior_arms", "a talent change does")
WM.talents = { 0, 0, 31 }
WM.Fire("ACTIVE_TALENT_GROUP_CHANGED")
WM.RunTimers()
check(ns.Profile.key == "warrior_protection", "so does a dual spec swap")

-- Druids: Feral is cat, Bear form is bear whatever the tree.
WM.class, WM.treeNames = "DRUID", { "Balance", "Feral Combat", "Restoration" }
check(profile({ 0, 31, 20 }) == "druid_feral_cat", "a Feral druid: cat")
WM.formID = 8
check(profile({ 0, 31, 20 }) == "druid_feral_bear", "in Dire Bear Form: bear")
WM.formID = 5
check(profile({ 31, 0, 0 }) == "druid_feral_bear", "in Bear Form: bear")
WM.formID = nil
WM.Fire("UPDATE_SHAPESHIFT_FORM")
WM.RunTimers()
check(ns.Profile.key == "druid_balance", "out of the form: back to the talents' profile")

-- Pinning a profile, and back to the talents.
WM.ClearPrinted()
SlashCmdList.LESTATS("profile feral")
check(WM.Printed("no single profile matches 'feral'") and WM.Printed("Feral %(cat%), Feral %(bear%)"), "an unclear name lists the choices")
SlashCmdList.LESTATS("profile feral bear")
WM.RunTimers()
check(ns.db.profile == "druid_feral_bear" and ns.Profile.key == "druid_feral_bear" and ns.Profile.pinned, "pinned: bear")
WM.ClearPrinted()
SlashCmdList.LESTATS("profile")
check(WM.Printed("profile: Feral %(bear%) %(pinned"), "profile alone says which and why")
SlashCmdList.LESTATS("profile auto")
WM.RunTimers()
check(ns.db.profile == nil and ns.Profile.key == "druid_balance" and not ns.Profile.pinned, "auto: the talents again")
WM.Fire("PLAYER_REGEN_DISABLED")
WM.ClearPrinted()
SlashCmdList.LESTATS("profile restoration")
check(ns.db.profile == nil and WM.Printed("when combat ends"), "pinning waits for the end of combat")
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
check(ns.Profile.key == "druid_restoration", "and happens then")
SlashCmdList.LESTATS("profile auto")
WM.RunTimers()
-- A profile pinned for another class (a copied settings file) is ignored.
ns.db.profile = "warrior_fury"
check(profile({ 0, 0, 31 }) == "druid_restoration" and not ns.Profile.pinned, "another class's profile is ignored")
ns.db.profile = nil

-- Fury: weapon skill to 305 first; its guide gives expertise no number, so the cap, marked.
WM.class, WM.treeNames = "WARRIOR", { "Arms", "Fury", "Protection" }
WM.slots[16] = 1001
WM.talents = { 17, 34, 0 }
WM.stats = { hitRating = 3.0, hitMod = 3.3, crit = 24.7, expertise = 3.1, ap = { 1000, 300, -48 }, damage = 1, dualWield = false }
ns.Profile.Invalidate()
l = lines()
check(ns.Lines.lines[1].key == "skill" and l.skill.text == "300 / 305" and l.skill.status == "bad", "Fury: skill first, to 305: " .. l.skill.text)
check(l.expertise.text == "3.1 / 6.5" and l.expertise.detail:find("the guide gives no number"), "Fury's expertise: the cap, marked")
WM.skillLines[55].modifier = 5
l = lines()
check(l.skill.text == "300 (+5) / 305" and l.skill.status == "good", "305 with a bonus: " .. l.skill.text)
WM.skillLines[55].modifier = 0

-- Protection: attacked from the front, so parries and blocks count.
WM.talents = { 5, 0, 31 }
l = lines()
check(ns.Lines.snapshot.front and l.expertise.text == "3.1 / 6.5" and l.expertise.detail:find("parries at 14.0"),
	"a tank's expertise: " .. l.expertise.detail)
-- 100 - 40 - 1.7 - 3.4 - (14 - 3.1) - 5 + 4.8 = 43.8
check(math.abs(ns.Lines.snapshot.combat.critCap - 43.8) < 1e-9, "the crit cap from the front: " .. ns.Lines.snapshot.combat.critCap)
setShow("table", true)
check(lines().table.text == "Miss 1.7  Dodge 3.4  Parry 10.9  Block 5.0  Glance 40", "the attack table from the front")
setShow("table", nil)
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("Profile: Protection %(from the talents: Arms 5, Fury 0, Protection 31%)"), "status says which profile and why")
check(WM.Printed("Guide: .*read 20%d%d%-%d%d%-%d%d"), "and its guide")
WM.talents = { 0, 0, 0 }

-- The other families ---------------------------------------------------------------------------

-- Spell miss by level, as WoWSims Forever's spellMissChance: 4% at the same level, a point a level
-- either side, never below 0, 17% against a boss.
for level, want in pairs({ [55] = 0, [56] = 0, [57] = 1, [59] = 3, [60] = 4, [61] = 5, [62] = 6, [63] = 17, [64] = 17 }) do
	check(ns.Combat.SpellMiss(60, ns.Combat.TargetLevel(60, level)) == want, ("spell miss vs %d: %s"):format(level, ns.Combat.SpellMiss(60, level)))
end

-- A boss attacking a tank: 440 Defense leaves it no crits; each level above takes 0.2 off dodge,
-- parry and block; crushing blows only from three levels up.
local function near1(a, b) return math.abs(a - b) < 1e-9 end
local dd = ns.Combat.Defender({ playerLevel = 60, attackerLevel = 63, defense = 440, dodge = 10, parry = 10, block = 20 })
check(near1(dd.crit, 0) and near1(dd.miss, 10) and near1(dd.dodge, 9.4) and near1(dd.parry, 9.4) and near1(dd.block, 19.4),
	"440 vs a boss: no crits, 10% miss, 0.6 off the rest")
check(near1(dd.avoidance, 48.2) and dd.crush == 15 and dd.noCrit == 440 and near1(dd.uncrushable, 100), "avoidance and crushing blows")
dd = ns.Combat.Defender({ playerLevel = 60, attackerLevel = 63, defense = 300, dodge = 5, parry = 0, block = 0 })
check(near1(dd.crit, 5.6) and near1(dd.miss, 4.4) and dd.parry == 0 and dd.block == 0 and near1(dd.uncrushable, 94.4),
	"300 Defense vs a boss: 5.6% crit; no parry or block stays none")
dd = ns.Combat.Defender({ playerLevel = 60, attackerLevel = 62, defense = 440, dodge = 10 })
check(dd.crush == 0 and dd.noCrit == 435 and near1(dd.dodge, 9.6), "vs 62: no crushing blows, 435 is enough")

-- A Beast Mastery hunter with a bow at 300 skill, 5% hit, 20% crit.
WM.class, WM.treeNames, WM.talents = "HUNTER", { "Beast Mastery", "Marksmanship", "Survival" }, { 31, 20, 0 }
WM.items[1010] = { 2, Enum.ItemWeaponSubclass.Bows }
WM.slots[18] = 1010
WM.skillLines[45] = { name = "Bows", rank = 300, modifier = 0, maxRank = 300 }
WM.ranged = { hitRating = 3, hitMod = 2, crit = 20, ap = { 1200, 300, 0 }, haste = 15, quiver = 15 }
l = lines()
local keys = {}
for i, line in ipairs(ns.Lines.lines) do keys[i] = line.key end
check(table.concat(keys, " ") == "rangedHit rangedCrit haste rangedAP rangedSkill", "a hunter's lines: " .. table.concat(keys, " "))
check(l.rangedHit.text == "5.0%  -3.0" and l.rangedHit.status == "bad" and l.rangedHit.short == "Hit 5.0", "ranged hit: " .. l.rangedHit.text)
check(l.rangedCrit.text == "20.0%" and l.rangedCrit.detail:find("15.2%% against this target, which takes 4.8 off"), "ranged crit: " .. l.rangedCrit.detail)
check(l.haste.text == "30.0%" and l.rangedAP.text == "1500" and l.rangedSkill.text == "300 / 300", "haste (ranged and quiver), RAP, skill")
local rows = ns.Lines.Levels(ns.Lines.snapshot, l.rangedHit, 60)
check(rows[1].text == "8.0  -3.0" and rows[2].text == "6.0  -1.0" and rows[3].status == "near" and rows[4].text == "5.0  ok",
	"ranged hit per level: " .. rows[3].text)
WM.skillLines[45].modifier = 5
l = lines()
check(l.rangedHit.text == "5.0%  -1.0", "305 bow skill: the target drops to 6: " .. l.rangedHit.text)
WM.skillLines[45].modifier = 0
WM.slots[18] = nil
WM.skillLines[162] = { name = "Unarmed", rank = 290, modifier = 0, maxRank = 300 }
l = lines()
check(l.rangedSkill.text == "-" and l.rangedHit.text == "5.0%  -3.0", "no ranged weapon: no skill (not Unarmed's), the cap at 300")
WM.skillLines[162] = nil

-- An Arcane mage: spell hit to 17, arcane damage, spell haste.
WM.class, WM.treeNames, WM.talents = "MAGE", { "Arcane", "Fire", "Frost" }, { 31, 0, 20 }
WM.spell = { hitRating = 6, hitMod = 3, crit = 12, damage = { 0, 400, 450, 410, 420, 430, 500 }, pen = 10, haste = 2,
	meleeHaste = 0, healing = 400, regen = { 10, 5 }, spirit = 150, intellect = 250, mana = 5000 }
l = lines()
keys = {}
for i, line in ipairs(ns.Lines.lines) do keys[i] = line.key end
check(table.concat(keys, " ") == "spellHit spellDamage spellCrit haste spellPen", "a mage's lines: " .. table.concat(keys, " "))
check(l.spellHit.text == "9.0%  -8.0" and l.spellHit.status == "bad", "spell hit: " .. l.spellHit.text)
check(l.spellHit.detail == "cap 17.0%, rating 6.0 + talents and buffs 3.0", "its parts, for the in-game check: " .. l.spellHit.detail)
check(l.spellDamage.text == "500" and l.spellCrit.text == "12.0%" and l.haste.text == "2.0%", "arcane damage, crit, spell haste")
check(l.haste.optional and l.spellPen.optional, "haste and penetration are off unless turned on")
rows = ns.Lines.Levels(ns.Lines.snapshot, l.spellHit, 60)
check(rows[1].text == "17.0  -8.0" and rows[2].text == "6.0  ok" and rows[4].text == "4.0  ok", "spell hit per level: " .. rows[2].text)
WM.target = { level = 62, hostile = true }
l = lines()
check(l.spellHit.text == "9.0%" and l.spellHit.status == "good", "against a level 62: 6% is enough")
WM.target = nil
WM.talents = { 0, 31, 20 }
check(lines().spellDamage.text == "450", "Fire: fire damage")
WM.spell.hitMod = WM.SECRET
l = lines()
check(ns.Lines.snapshot.stale and l.spellHit.text:find("^9.0%%"), "secret spell hit: the last value, stale")
WM.spell.hitMod = 3

-- A Holy priest: healing, mana, regen per 5 seconds, Spirit, crit.
WM.class, WM.treeNames, WM.talents = "PRIEST", { "Discipline", "Holy", "Shadow" }, { 20, 31, 0 }
l = lines()
keys = {}
for i, line in ipairs(ns.Lines.lines) do keys[i] = line.key end
check(table.concat(keys, " ") == "healing mana regen spirit spellCrit", "a healer's lines: " .. table.concat(keys, " "))
check(l.healing.text == "400" and l.mana.text == "5000" and l.mana.detail == "Intellect 250" and l.spirit.text == "150",
	"healing, mana and Intellect, Spirit")
check(l.regen.text == "25 / 50" and l.regen.short == "MP5 25", "regen per 5 s, casting first: " .. l.regen.text)
check(ns.Lines.Levels(ns.Lines.snapshot, l.healing, 60) == nil, "healing doesn't change with the level")

-- The Protection warrior: Defense and avoidance first, from the front.
WM.class, WM.treeNames, WM.talents = "WARRIOR", { "Arms", "Fury", "Protection" }, { 5, 0, 31 }
WM.slots[16] = 1001
WM.tank = { defense = { 300, 132 }, dodge = 10, parry = 8, block = 15, shield = true, blockValue = 90, armor = 2000, health = 4100 }
l = lines()
keys = {}
for i, line in ipairs(ns.Lines.lines) do keys[i] = line.key end
check(keys[1] == "defense" and keys[2] == "avoidance" and keys[3] == "expertise", "a tank's lines: " .. table.concat(keys, " "))
-- 432 Defense: a boss crits 5 + 0.04 * (315 - 432) = 0.32%; amber within 25 points.
check(l.defense.text == "432 / 440" and l.defense.status == "near" and l.defense.detail:find("crits you 0.3%%"), "Defense: " .. l.defense.text)
-- miss 5 + 0.04 * 117 = 9.68, dodge 9.4, parry 7.4, block 14.4
check(l.avoidance.text == "40.9%" and l.avoidance.status == "none" and l.avoidance.detail:find("miss 9.7, dodge 9.4, parry 7.4, block 14.4")
	and l.avoidance.detail:find("crushing blows %(15%%%) stop at 99.7"), "avoidance: " .. l.avoidance.detail)
rows = ns.Lines.Levels(ns.Lines.snapshot, l.defense, 60)
check(rows[1].text == "440  -8" and rows[2].text == "435  -3" and rows[3].text == "430  ok" and rows[3].status == "good",
	"Defense per level: " .. rows[2].text)
rows = ns.Lines.Levels(ns.Lines.snapshot, l.avoidance, 60)
check(rows[1].text:find("crush 15%%") and not rows[2].text:find("crush"), "crushing blows only from a boss")
check(l.health.optional and l.armor.optional and l.blockValue.optional, "health, armor and block value are off unless turned on")
check(l.blockValue.text == "90" and l.health.text == "4100", "block value with a shield, health")
-- 2000 / (2000 + 400 + 85 * 63)
check(l.armor.text == "2000  (25.8%)", "armor and what it takes off a boss's hits: " .. l.armor.text)
WM.tank.shield = false
check(lines().blockValue.text == "-", "no shield: no block value")
WM.tank.defense = { 300, 140 }
l = lines()
check(l.defense.text == "440 / 440" and l.defense.status == "good" and l.defense.detail:find("can't crit you"), "440: no crits")
WM.target = { level = 61, hostile = true }
check(lines().defense.text == "440 / 430", "against a level 61, 430 is enough")
WM.target = nil
local before = lines().avoidance.text
WM.tank.dodge = WM.SECRET
l = lines()
check(ns.Lines.snapshot.stale and l.avoidance.text == before, "a secret dodge keeps its last value: " .. l.avoidance.text)
WM.tank = { defense = { 300, 0 }, dodge = 5, parry = 5, block = 0, shield = false, blockValue = 0, armor = 2000, health = 4000 }
WM.talents = { 0, 0, 0 }
ns.Profile.Invalidate()

-- The readout --------------------------------------------------------------------------------------

local R = ns.Readout
local function hex(color) return ("%02X%02X%02X"):format(color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5) end
local function redraw()
	ns.Profile.Invalidate()
	ns.Soon()
	WM.RunTimers()
end
-- The drawn rows that are shown: { label, value, color, alpha, dot }.
local function drawn()
	local out = {}
	for _, row in ipairs(R.rows) do
		if row.label:IsShown() then
			out[#out + 1] = { label = row.label:GetText(), value = row.value:GetText(), color = hex(row.value.color),
				alpha = row.value:GetAlpha(), dot = row.dot:IsShown() and hex(row.dot.vertex) or nil }
		end
	end
	return out
end
-- The compact line's shown parts: { text, color, hover } in order, and all their text.
local function compact()
	local out, all = {}, {}
	for _, part in ipairs(R.parts) do
		if part.text:IsShown() then
			out[#out + 1] = { text = part.text:GetText(), color = hex(part.text.color), hover = part.hover }
			all[#all + 1] = part.text:GetText()
		end
	end
	return out, table.concat(all, "  ")
end

-- The warrior from above (2H sword, 300 skill), with 6.3% hit again.
WM.class = "WARRIOR"
WM.slots[16] = 1001
WM.stats = { hitRating = 3.0, hitMod = 3.3, crit = 24.7, expertise = 3.1, ap = { 1000, 300, -48 }, damage = 1, dualWield = false }
redraw()
local f = R.frame
check(f == leStatsFrame and f:IsShown(), "the readout shows for a warrior")
check(#compact() > 0 and not R.header:IsShown(), "compact by default")
ns.db.compact = false
redraw()
check(R.header:GetText() == "vs Boss (63)" and R.profile:GetText() == "Arms", "header: " .. tostring(R.header:GetText()))
local d = drawn()
check(#d == 6, "six lines; the attack table is off by default: " .. #d)
check(d[1].label == "Hit" and d[1].value == "6.3%  -1.7" and d[1].color == "E05A5A", "hit short is red: " .. d[1].color)
check(d[2].label == "Expertise" and d[2].color == "E05A5A", "expertise short is red")
check(d[3].label == "Crit" and d[3].color == "5BD16B", "crit under the cap is green")
check(d[4].label == "Weapon skill" and d[4].color == "5BD16B", "300 skill is green")
check(d[5].label == "Attack power" and d[5].color == "D8D8D8", "attack power is plain")
check(d[6].label == "Damage" and d[6].value == "100%" and d[6].color == "D8D8D8", "damage at 100% is plain")
check(not f:IsMouseEnabled(), "locked: clicks go through")
check(f.w >= 150, "at least 150 wide: " .. f.w)

-- Amber within 1% of the target.
WM.stats.hitMod = 4.5
redraw()
check(drawn()[1].color == "E6B84D", "hit within 1% is amber")
WM.stats.hitMod = 3.3

-- Fading: faded out of combat with no hostile target, full in combat or with one.
check(f:GetAlpha() == 0.4, "faded out of combat: " .. f:GetAlpha())
WM.Fire("PLAYER_REGEN_DISABLED")
WM.RunTimers()
check(f:GetAlpha() == 1, "full in combat")
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
check(f:GetAlpha() == 0.4, "faded again after combat")
WM.target = { level = 62, hostile = true }
redraw()
check(f:GetAlpha() == 1 and R.header:GetText() == "vs 62", "full with a hostile target, measured against it")
WM.target = nil
ns.db.fadeHide = true
redraw()
check(not f:IsShown(), "hidden out of combat when set to hide")
WM.Fire("PLAYER_REGEN_DISABLED")
WM.RunTimers()
check(f:IsShown() and f:GetAlpha() == 1, "back in combat")
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
ns.db.fadeHide = false
redraw()
local played = WM.played
redraw()
check(WM.played == played, "no new fade when nothing changed")

-- Unlocking, dragging, locking.
SlashCmdList.LESTATS("unlock")
check(f:IsMouseEnabled() and f:GetAlpha() == 1, "unlocked: it takes the mouse and shows fully")
f.scripts.OnDragStart(f)
check(f.dragging, "dragging")
f.scripts.OnDragStop(f)
-- Kept by its top centre in whole units: left 100.4 + half its (even) width, top 699.6.
check(f.w % 2 == 0, "its width is even, so a whole-unit centre leaves whole-unit edges: " .. f.w)
local centre = math.floor(100.4 + f.w / 2 + 0.5)
check(ns.db.position[1] == centre and ns.db.position[2] == 700 and ns.db.position[3] == "TOP",
	"the position is its top centre, in whole units: " .. tostring(ns.db.position[1]))
check(f.points[1][1] == "TOP" and f.points[1][4] == centre and f.points[1][5] == 700, "placed by its top centre")
SlashCmdList.LESTATS("lock")
check(not f:IsMouseEnabled() and ns.db.locked, "locked again")
-- It grows from the centre: a longer compact line keeps the same anchor, just wider.
ns.db.compact = true
redraw()
local narrow = f.w
check(narrow % 2 == 0, "the compact line's width is even too: " .. narrow)
WM.target = { level = 61, hostile = true }
redraw()
check(f.w > narrow and f.w % 2 == 0 and f.points[1][1] == "TOP" and f.points[1][4] == centre,
	"longer (the target's level shown): wider, from the same centre: " .. narrow .. " to " .. f.w)
WM.target = nil
ns.db.compact = false
redraw()
-- A position saved before 0.9.1 (its top left corner) becomes its top centre on the first draw,
-- without moving it.
ns.db.position = { 100, 700 }
R.Apply()
check(ns.db.position[3] == "TOP" and ns.db.position[1] == math.floor(100 + f.w / 2 + 0.5) and ns.db.position[2] == 700,
	"an old corner position converted: " .. ns.db.position[1])
check(f.points[1][1] == "TOP" and f.points[1][4] == ns.db.position[1], "and placed by its centre")
-- No saved place: its top centre a little right of and below the screen's centre.
R.ResetPosition()
check(f.points[1][1] == "TOP" and f.points[1][3] == "CENTER", "the starting place is by its top centre too")
ns.db.position = { centre, 700, "TOP" }
R.Apply()

-- In combat, unlocking waits; dragging doesn't start.
WM.Fire("PLAYER_REGEN_DISABLED")
WM.ClearPrinted()
SlashCmdList.LESTATS("unlock")
check(ns.db.locked and WM.Printed("when combat ends"), "unlock waits for the end of combat")
f.scripts.OnDragStart(f)
check(not f.dragging, "no dragging in combat")
WM.Fire("PLAYER_REGEN_ENABLED")
check(not ns.db.locked, "unlocked once combat ended")
f.scripts.OnDragStart(f)
WM.Fire("PLAYER_REGEN_DISABLED")
check(not f.dragging and not f.moving, "combat starting mid-drag drops it")
WM.Fire("PLAYER_REGEN_ENABLED")
SlashCmdList.LESTATS("lock")
WM.RunTimers()

-- Compact: one line, coloured parts; a non-boss target shows first.
SlashCmdList.LESTATS("compact")
WM.RunTimers()
local cparts, text = compact()
check(#cparts == 6 and not R.header:IsShown() and #drawn() == 0, "compact: one line only")
check(cparts[1].text == "Hit 6.3" and cparts[1].color == "E05A5A" and text:find("Crit 24.7/59.7", 1, true)
	and text:find("AP 1252", 1, true), "compact parts: " .. text)
check(not text:find("vs "), "no header against a boss")
local px = {}
for i, part in ipairs(R.parts) do px[i] = part.text.points[1][4] end
check(px[1] == 6 and px[2] > px[1] + 6 * #"Hit 6.3" and px[3] > px[2], "the parts sit side by side, in whole units")
check(R.frame.w == math.floor(R.frame.w) and R.frame.w > 6 * #text - 30, "the frame fits the line: " .. R.frame.w)
WM.target = { level = 61, hostile = true }
redraw()
cparts, text = compact()
check(cparts[1].text == "vs 61" and cparts[1].color == "7A7A7A" and not cparts[1].hover:IsShown(), "compact names a non-boss target, dim, no tooltip")
WM.target = nil
SlashCmdList.LESTATS("compact")
WM.RunTimers()
check(#compact() == 0 and #drawn() == 6, "back to the block")

-- Dots instead of coloured values; optional lines when turned on.
ns.db.dots = true
redraw()
d = drawn()
check(d[1].color == "D8D8D8" and d[1].dot == "E05A5A" and d[5].dot == nil, "dots: plain values, coloured dots, none for plain lines")
ns.db.dots = false
setShow("table", true)
redraw()
d = drawn()
check(#d == 7 and d[7].label == "Attack table", "the attack table when turned on")
setShow("table", nil)

-- Tooltips: a region over each stat takes the mouse's movement but not its clicks; hovering shows
-- the stat, how it stands against each level from a boss down to 60, and its detail.
local tip = function() return WM.tip end
local function enter(region)
	region.scripts.OnEnter(region)
	return WM.tip.lines
end
local hit = R.rows[1].hover
check(hit:IsShown() and hit.motion and not hit.mouse, "a stat's region: movement yes, clicks no (they go through)")
local t = enter(hit)
check(tip().owner == hit and tip().shown, "hovering Hit shows its tooltip")
check(t[1][1] == "Hit" and t[1][2] == "6.3%  -1.7" and hex(t[1][4]) == "E05A5A", "the stat and its value, coloured: " .. tostring(t[1][2]))
check(#t == 6, "a boss down to 60, then the detail: " .. #t)
check(t[2][1] == "vs 63 (boss)" and t[2][2] == "8.0  -1.7" and hex(t[2][4]) == "E05A5A", "vs 63: " .. t[2][2])
check(t[3][1] == "vs 62" and t[3][2] == "6.0  ok" and hex(t[3][4]) == "5BD16B", "vs 62: " .. t[3][2])
check(t[4][2] == "5.5  ok" and t[5][1] == "vs 60" and t[5][2] == "5.0  ok", "vs 61 and 60")
check(t[6][1] == "cap 8.0%" and t[6][2] == nil, "then the detail")
hit.scripts.OnLeave(hit)
check(not tip().shown, "leaving hides it")
t = enter(R.rows[2].hover)
check(t[2][2] == "6.5  -3.4" and t[3][2] == "6.0  -2.9" and t[5][2] == "5.0  -1.9", "expertise per level: " .. t[2][2])
-- 100 - glance - miss left - dodge left + suppression: 63: 59.7; 62: 100 - 30 - 0 - 2.9 + 2 = 69.1
t = enter(R.rows[3].hover)
check(t[2][2] == "cap 59.7" and t[3][2] == "cap 69.1" and hex(t[2][4]) == "5BD16B", "crit's cap per level: " .. t[2][2])
t = enter(R.rows[4].hover)
check(#t == 1 and t[1][1] == "Weapon skill", "weapon skill doesn't change with the level: just the stat")
-- Too much crit is red at the levels where it's over the cap.
WM.stats.crit = 65
redraw()
t = enter(R.rows[3].hover)
check(hex(t[2][4]) == "E05A5A" and t[2][2] == "cap 59.7  5.3 over" and hex(t[3][4]) == "5BD16B", "over at 63, not at 62: " .. t[2][2])
WM.stats.crit = 24.7
redraw()
-- A non-boss target is marked; the range is the player's.
WM.target = { level = 61, hostile = true }
redraw()
t = enter(hit)
check(t[4][1] == "vs 61 (target)", "the target's level is marked: " .. t[4][1])
WM.target = nil
ns.db.tooltipLowest = 62
t = enter(hit)
check(#t == 4 and t[3][1] == "vs 62", "the lowest level is the player's choice")
ns.db.tooltipLowest = 70
check(#enter(hit) == 3, "never above a boss")
ns.db.tooltipLowest = 60
-- An open tooltip follows the numbers.
t = enter(hit)
WM.stats.hitMod = 4.5
redraw()
check(tip().owner == hit and tip().shown and WM.tip.lines[1][2] == "7.5%  -0.5", "the open tooltip follows: " .. WM.tip.lines[1][2])
WM.stats.hitMod = 3.3
redraw()
-- Stale values say so; unlocked, the tooltip says how to move it.
WM.stats.crit = WM.SECRET
redraw()
check(enter(hit)[1][1] == "Hit (last seen)", "stale: (last seen)")
WM.stats.crit = 24.7
redraw()
SlashCmdList.LESTATS("unlock")
t = enter(hit)
check(f:IsMouseEnabled() and t[#t][1]:find("Drag to move it"), "unlocked: dragging still works, and the tooltip says so")
SlashCmdList.LESTATS("lock")
check(not f:IsMouseEnabled(), "locked: the readout itself takes no mouse at all")
-- Compact: each part has its own tooltip.
SlashCmdList.LESTATS("compact")
WM.RunTimers()
local cp = compact()
check(cp[1].hover:IsShown() and cp[1].hover.motion and not cp[1].hover.mouse, "compact parts have regions too")
t = enter(cp[1].hover)
check(t[1][1] == "Hit" and t[2][2] == "8.0  -1.7", "a compact part's tooltip")
t = enter(cp[3].hover)
check(t[1][1] == "Crit", "each part its own stat")
SlashCmdList.LESTATS("compact")
WM.RunTimers()
-- Tooltips off: no regions, and an open tooltip closes.
enter(hit)
ns.db.tooltips = false
redraw()
check(not hit:IsShown() and not tip().shown, "tooltips off: no regions, the open one closes")
ns.db.tooltips = true
redraw()
check(hit:IsShown(), "on again")
-- Test mode's samples have tooltips too.
SlashCmdList.LESTATS("test")
check(enter(hit)[2][2] == "8.0  -1.7", "test mode's tooltips")
SlashCmdList.LESTATS("test")

-- Stats the game hides: the last values, dimmed, and the header says so.
WM.stats.crit = WM.SECRET
redraw()
check(R.header:GetText():find("last seen") and drawn()[3].alpha == 0.6, "stale values are dimmed")
WM.stats.crit = 24.7
redraw()
check(not R.header:GetText():find("last seen") and drawn()[3].alpha == 1, "fresh again")

-- A class without lines yet: nothing shows, unless testing or unlocked to place it.
WM.class = "MONK"
redraw()
check(not f:IsShown(), "a class with no profile sees nothing")
SlashCmdList.LESTATS("test")
check(f:IsShown() and R.profile:GetText() == "Test" and #drawn() == 6 and f:GetAlpha() == 1, "test mode shows samples")
SlashCmdList.LESTATS("test")
check(not f:IsShown(), "test mode off")
SlashCmdList.LESTATS("unlock")
check(f:IsShown() and R.profile:GetText() == "Test", "unlocked, it shows samples to place it")
SlashCmdList.LESTATS("lock")
WM.class = "WARRIOR"
redraw()

-- Reset: the position at once, the settings after asking.
ns.db.compact, ns.db.fontSize = false, 13
WM.popup = nil
SlashCmdList.LESTATS("reset")
check(ns.db.position == nil and WM.popup == "LESTATS_RESET", "reset moves it back and asks about the settings")
StaticPopupDialogs.LESTATS_RESET.OnAccept()
check(ns.db == leStatsCharDB and ns.db.compact and ns.db.fontSize == 11 and ns.db.locked, "settings back to defaults")
WM.RunTimers()
check(#compact() == 6 and R.parts[1].text.font[2] == 11, "redrawn with the defaults")

-- The options window ----------------------------------------------------------------------------

local W = ns.Window
-- A row of the tab shown, by the start of its label.
local function row(label)
	for _, r in ipairs(W.CurrentPanel().stack.rows) do
		local text = r.label and r.label:GetText()
		if text and text:sub(1, #label) == label then return r end
	end
	error("no row '" .. label .. "'", 2)
end
local function click(b) b.scripts.OnClick(b, "LeftButton") end
local function tick(r)
	r.check:SetChecked(not r.check:GetChecked())
	click(r.check)
	WM.RunTimers()
end

-- At login: the minimap button and the Options > AddOns entry (version, no build).
check(leStatsMinimapButton and leStatsMinimapButton:IsShown(), "the minimap button")
check(WM.settingsPanel and WM.settingsPanel.name == "leStats" and WM.settingsPanel.title:GetText() == "leStats " .. ns.Version()
	and not WM.settingsPanel.title:GetText():find("build"), "the Options > AddOns entry, version only")
click(WM.settingsPanel.open)
check(W.IsShown(), "its button opens the window")
W.Hide()

-- Every tab builds; /lestats <tab> opens one.
SlashCmdList.LESTATS("readout")
check(W.IsShown() and ns.db.window.tab == "readout", "/lestats readout opens that tab")
for _, id in ipairs(W.PageIds()) do
	W.Select(id)
	check(W.CurrentPanel().built, "tab " .. id .. " builds")
end

-- General: turning leStats off for this character.
W.Select("general")
local enable = row("Enable leStats")
check(enable.check:GetChecked(), "on by default")
tick(enable)
redraw()
check(ns.db.enabled == false and not f:IsShown() and ns.Lines.lines == nil, "off: no readout, no lines")
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("off for this character"), "status says it's off")
SlashCmdList.LESTATS("on")
WM.RunTimers()
check(ns.db.enabled and f:IsShown(), "/lestats on: back")
-- In combat a change waits.
WM.Fire("PLAYER_REGEN_DISABLED")
WM.ClearPrinted()
tick(row("Show the minimap button"))
check(not ns.db.minimap.hide and WM.Printed("when combat ends"), "a change in combat waits")
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
check(ns.db.minimap.hide and not leStatsMinimapButton:IsShown(), "and happens when it ends")
SlashCmdList.LESTATS("minimap")
WM.RunTimers()
check(not ns.db.minimap.hide and leStatsMinimapButton:IsShown(), "/lestats minimap shows it again")
tick(row("Use my class colour"))
check(ns.db.classColour, "class colour")
WM.Fire("PLAYER_REGEN_DISABLED")
W.RunDefaults()
check(ns.db.classColour, "Defaults wait for the end of combat too")
WM.Fire("PLAYER_REGEN_ENABLED")
check(not ns.db.classColour and ns.db.enabled, "General's Defaults")

-- Readout: each control changes the setting and the readout.
W.Select("readout")
tick(row("One line"))
check(not ns.db.compact and R.header:IsShown(), "the block")
click(row("Scale").next)
WM.RunTimers()
check(ns.db.scale == 1.1 and f.scale == 1.1, "scale up a step: " .. ns.db.scale)
local fade = row("With no hostile target")
click(fade.prev)
WM.RunTimers()
check(ns.db.fadeAlpha == 0.2 and not ns.db.fadeHide, "fade to 20%")
click(fade.prev)
WM.RunTimers()
check(ns.db.fadeHide, "then hidden")
-- The amber band: off, 0.5% short of a target is red.
WM.stats.hitMod = 4.5
click(row("Amber when close").prev)
WM.RunTimers()
check(ns.db.amber == 0.5 and drawn()[1].color == "E6B84D", "within 0.5%: amber")
click(row("Amber when close").prev)
WM.RunTimers()
check(ns.db.amber == 0 and drawn()[1].color == "E05A5A", "off: red")
WM.stats.hitMod = 3.3
local lock = row("Move the readout")
click(lock.button)
WM.RunTimers()
check(not ns.db.locked and lock.button:GetText() == "Lock", "unlock from the window")
click(lock.button)
check(ns.db.locked, "and lock")
W.RunDefaults()
WM.RunTimers()
check(ns.db.compact and ns.db.scale == 1 and ns.db.amber == 1 and not ns.db.fadeHide and ns.db.fadeAlpha == 0.4, "Readout's Defaults")

-- Lines: the profile picker and a show box per line.
W.Select("lines")
check(row("Profile").box:GetText() == "From your talents", "the talents' choice by default")
click(row("Profile").next)
WM.RunTimers()
check(ns.db.profile == "warrior_arms" and ns.Profile.pinned, "pin Arms")
click(row("Profile").next)
WM.RunTimers()
check(ns.db.profile == "warrior_fury" and ns.Lines.lines[1].key == "skill", "then Fury")
W.Refresh()
local dmg = row("Damage")
tick(dmg)
check(shownChoice("damage") == false, "hide Damage")
local hidden = true
for _, d in ipairs(compact()) do if d.text:find("^Dmg") then hidden = false end end
check(hidden, "Damage is gone from the readout")
local tbl = row("Attack table")
check(tbl.label:GetText():find("off by default") and not tbl.check:GetChecked(), "the attack table: off by default")
tick(tbl)
check(shownChoice("table") == true, "turned on")
tick(row("Show a stat's tooltip"))
check(not ns.db.tooltips and not R.parts[1].hover:IsShown(), "tooltips off")
click(row("List each level").next)
WM.RunTimers()
check(ns.db.tooltipLowest == 59, "the lowest level one further down: " .. ns.db.tooltipLowest)
W.RunDefaults()
WM.RunTimers()
check(ns.db.profile == nil and next(ns.db.shown) == nil and next(ns.db.added) == nil and ns.db.tooltips and ns.db.tooltipLowest == 60,
	"Lines' Defaults: the talents, the lines, the tooltips")
-- The Lines tab follows a new profile on its own.
local function firstLine() return W.CurrentPanel().stack.rows[W.CurrentPanel().fixed + 1].label:GetText() end
check(firstLine() == "Hit", "back on Arms' lines: " .. firstLine())
WM.talents = { 0, 31, 0 }
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()
check(firstLine() == "Weapon skill", "after a respec the Lines tab lists Fury's lines: " .. firstLine())
WM.talents = { 0, 0, 0 }
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()

-- Reordering: up and down arrows per line on the Lines tab, saved per spec.
local function lineRow(label)
	local panel = W.CurrentPanel()
	for i = panel.fixed + 1, #panel.stack.rows do
		local r = panel.stack.rows[i]
		if r.label:GetText():sub(1, #label) == label then return r end
	end
	error("no line '" .. label .. "'", 2)
end
local function order()
	local keys = {}
	for i, l in ipairs(ns.Lines.lines) do keys[i] = l.key end
	return table.concat(keys, " ")
end
check(order() == "hit expertise crit skill ap damage table", "Arms in the guide's order: " .. order())
check(not lineRow("Hit").up:IsEnabled() and lineRow("Hit").down:IsEnabled() and not lineRow("Attack table").down:IsEnabled(),
	"no up for the first line, no down for the last")
click(lineRow("Expertise").up)
WM.RunTimers()
check(order() == "expertise hit crit skill ap damage table", "Expertise moved up: " .. order())
check(compact()[1].text:find("^Exp") and compact()[2].text:find("^Hit"), "the readout follows")
check(firstLine() == "Expertise" and not lineRow("Expertise").up:IsEnabled(), "and the Lines tab")
click(lineRow("Crit").down)
WM.RunTimers()
check(order() == "expertise hit skill crit ap damage table", "Crit down one: " .. order())
-- Per spec: Fury keeps its own order; back on Arms, Arms' is still there.
click(row("Profile").next)
click(row("Profile").next)
WM.RunTimers()
check(ns.Profile.key == "warrior_fury" and order():find("^skill hit"), "Fury's order is its own: " .. order())
W.RunDefaults()
WM.RunTimers()
check(order() == "hit expertise crit skill ap damage table", "Defaults: the guide's order again: " .. order())
-- A saved order missing a line (a guide update added one) puts it after, in the guide's order; a
-- line the guide no longer has is dropped.
ns.db.order.warrior_arms = { "damage", "bogus", "hit" }
redraw()
check(order() == "damage hit expertise crit skill ap table", "saved order, then the rest: " .. order())
ns.db.order.warrior_arms = nil
redraw()
-- In combat a move waits.
WM.Fire("PLAYER_REGEN_DISABLED")
WM.RunTimers()
W.Refresh()
click(lineRow("Expertise").up)
WM.RunTimers()
check(order():find("^hit") and not ns.db.order.warrior_arms, "a move in combat waits: " .. order())
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
check(order():find("^expertise"), "and happens when it ends")
ns.db.order = {}
redraw()

-- Advanced mode: the Targets tab, your own target per line per spec.
local function has(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end
check(not has(W.PageIds(), "targets"), "no Targets tab until advanced mode")
WM.ClearPrinted()
SlashCmdList.LESTATS("targets")
check(WM.Printed("for advanced mode"), "/lestats targets says how to get it")
W.Select("general")
tick(row("Advanced mode"))
check(ns.db.advanced and has(W.PageIds(), "targets"), "advanced mode: the Targets tab")
SlashCmdList.LESTATS("targets")
check(ns.db.window.tab == "targets", "/lestats targets opens it")
local function targetRow(label)
	local panel = W.CurrentPanel()
	for i = panel.fixed + 1, #panel.stack.rows do
		local r = panel.stack.rows[i]
		if r.box and r.label and r.label:GetText() == label then return r end
	end
	error("no target row '" .. label .. "'", 2)
end
local function enter(r, text)
	r.box:SetText(text)
	r.box.scripts.OnEnterPressed(r.box)
	WM.RunTimers()
end
check(W.TargetsSpec().key == "warrior_arms", "the spec in use to start")
check(targetRow("Hit").guide:GetText() == "guide 8.0" and targetRow("Expertise").guide:GetText() == "guide 6.5"
	and targetRow("Weapon skill").guide:GetText():find("none"), "each line's guide number")
check(not targetRow("Hit").reset:IsEnabled(), "nothing to reset yet")
local link
for _, r in ipairs(W.CurrentPanel().stack.rows) do if r.box and not r.label then link = r.box:GetText() end end
check(link == ns.Guides.profiles.warrior_arms.guide.url, "the guide's link to copy: " .. tostring(link))
-- Your own hit target: 7 against a boss.
enter(targetRow("Hit"), "7")
check(ns.db.tuned.warrior_arms.hit == 7 and targetRow("Hit").box:GetText() == "7.0" and targetRow("Hit").reset:IsEnabled(), "hit's target is 7")
l = lines()
check(l.hit.tuned and l.hit.text == "6.3%  -0.7" and l.hit.status == "near", "the readout measures against it: " .. l.hit.text)
check(l.hit.detail:find("your own target %(the guide's: 8.0%)"), "the detail says so: " .. l.hit.detail)
check(compact()[1].text == "Hit|cff7A7A7A*|r 6.3", "a dim * on the compact line: " .. compact()[1].text)
rows = ns.Lines.Levels(ns.Lines.snapshot, l.hit, 60)
check(rows[1].text == "7.0  -0.7" and rows[2].text == "5.0  ok", "the tooltip's levels move from it: " .. rows[2].text)
ns.db.compact = false
redraw()
check(drawn()[1].label == "Hit|cff7A7A7A *|r", "and in the block: " .. drawn()[1].label)
ns.db.compact = true
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("  Hit%*: 6.3%%"), "status marks it")
-- Not a number: refused; empty: the guide's again; Reset too.
WM.ClearPrinted()
enter(targetRow("Expertise"), "lots")
check(WM.Printed("isn't a target") and not ns.db.tuned.warrior_arms.expertise, "not a number: refused")
enter(targetRow("Expertise"), "5")
enter(targetRow("Expertise"), "")
check(ns.db.tuned.warrior_arms.expertise == nil, "an empty box: the guide's")
click(targetRow("Hit").reset)
WM.RunTimers()
check(ns.db.tuned.warrior_arms == nil and not lines().hit.tuned, "Reset: the guide's, and nothing kept for the spec")
-- Another spec: its own targets.
enter(targetRow("Hit"), "7")
click(row("Spec").next)
check(W.TargetsSpec().key == "warrior_fury" and targetRow("Weapon skill").guide:GetText() == "guide 305", "Fury's targets")
enter(targetRow("Expertise"), "5")
check(ns.db.tuned.warrior_fury.expertise == 5 and ns.db.tuned.warrior_arms.hit == 7, "Fury's own, Arms' kept")
check(not lines().expertise.tuned, "the readout (Arms) isn't touched by Fury's")
-- The resets ask first; this spec is the one shown.
click(row("Every target of this spec").button)
check(WM.popup == "LESTATS_RESET_SPEC", "Reset this spec asks")
StaticPopupDialogs.LESTATS_RESET_SPEC.OnAccept()
WM.RunTimers()
check(ns.db.tuned.warrior_fury == nil and ns.db.tuned.warrior_arms.hit == 7, "Fury's reset, Arms' kept")
-- Advanced off: the guides' targets rule, yours are kept; the tab goes.
W.Select("general")
tick(row("Advanced mode"))
check(not lines().hit.tuned and ns.db.tuned.warrior_arms.hit == 7 and not has(W.PageIds(), "targets"), "off: the guide's, yours kept")
tick(row("Advanced mode"))
check(lines().hit.tuned, "on again: yours")
SlashCmdList.LESTATS("targets")
W.Refresh()
-- In combat a target waits.
WM.Fire("PLAYER_REGEN_DISABLED")
click(row("Spec").prev)
enter(targetRow("Hit"), "6")
check(ns.db.tuned.warrior_arms.hit == 7, "a target in combat waits")
WM.Fire("PLAYER_REGEN_ENABLED")
WM.RunTimers()
check(ns.db.tuned.warrior_arms.hit == 6, "and is set when it ends")
click(row("Every target of every spec").button)
StaticPopupDialogs.LESTATS_RESET_ALL_SPECS.OnAccept()
WM.RunTimers()
check(next(ns.db.tuned) == nil, "Reset all specs")
-- Leaving advanced mode on the Targets tab takes the window back to General.
ns.db.advanced = false
W.Refresh()
check(ns.db.window.tab == "general", "the Targets tab gone: back to General")

-- The minimap button and the addon compartment: click for the window, right-click to lock.
W.Hide()
leStatsMinimapButton.scripts.OnClick(leStatsMinimapButton, "LeftButton")
check(W.IsShown(), "the minimap button opens the window")
leStatsMinimapButton.scripts.OnClick(leStatsMinimapButton, "RightButton")
check(not ns.db.locked, "right-click unlocks")
leStats_OnAddonCompartmentClick(nil, "RightButton")
check(ns.db.locked, "the compartment's right-click locks")
leStats_OnAddonCompartmentClick(nil, "LeftButton")
check(not W.IsShown(), "and its click closes the window")
-- The Options entry's Enable box.
WM.settingsPanel.enable:SetChecked(false)
click(WM.settingsPanel.enable)
WM.RunTimers()
check(ns.db.enabled == false, "the AddOns list's Enable box")
SlashCmdList.LESTATS("on")
WM.RunTimers()

-- Reset all settings, from the window: everything back, the window too.
W.Show("general")
click(row("Every setting").button)
check(WM.popup == "LESTATS_RESET", "asks first")
ns.db.window.tab, ns.db.classColour = "lines", true
StaticPopupDialogs.LESTATS_RESET.OnAccept()
check(ns.db.window.tab == "general" and not ns.db.classColour and ns.db.minimap.angle == 175, "every setting back")
W.Hide()

-- Adding and removing stats, per spec: a Discipline priest's guide has no spell hit; add it.
WM.class, WM.treeNames, WM.talents = "PRIEST", { "Discipline", "Holy", "Shadow" }, { 31, 5, 0 }
WM.spell.hitRating, WM.spell.hitMod = 3, 0
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()
local disc = ns.Profile.data
check(ns.Profile.key == "priest_discipline", "Discipline from the talents: " .. tostring(ns.Profile.key))
local function keys()
	local out = {}
	for i, line in ipairs(ns.Lines.lines) do out[i] = line.key end
	return table.concat(out, " ")
end
check(not keys():find("spellHit"), "no spell hit in Discipline's guide: " .. keys())
local function addable(key)
	for _, g in ipairs(ns.Lines.Addable(disc)) do
		for _, k in ipairs(g[2]) do if k == key then return g[1] end end
	end
end
check(addable("spellHit") == "Spell" and not addable("healing"), "spell hit can be added; healing is already there")
check(not ns.Lines.Add(disc, "healing") and not ns.Lines.Add(disc, "nonsense"), "no duplicates, no unknown stats")

-- From the Lines tab: Add a stat, Spell, Spell hit.
W.Show("lines")
click(row("A stat this spec's guide leaves out").button)
local spellGroup
for _, c in ipairs(WM.contextMenu.children) do if c.text == "Spell" then spellGroup = c end end
check(spellGroup, "the menu has a Spell group")
local spellHitItem
for _, c in ipairs(spellGroup.children) do if c.text == "Spell hit" then spellHitItem = c end end
spellHitItem.onClick()
WM.RunTimers()
check(keys():sub(-8) == "spellHit", "added at the bottom: " .. keys())
local sh
for _, line in ipairs(ns.Lines.lines) do if line.key == "spellHit" then sh = line end end
-- 3% hit against a boss's 17%: 14 short, red.
check(sh.added and ns.Lines.Shown(sh) and sh.text == "3.0%  -14.0" and sh.status == "bad", "spell hit judged against the spell cap: " .. sh.text)
check(ns.db.added.priest_discipline[1] == "spellHit", "saved for Discipline")
W.Refresh()
local shRow = lineRow("Spell hit")
check(shRow.label:GetText():find("added") and shRow.remove:IsShown() and not lineRow("Healing").remove:IsShown(),
	"the added line says so and has a cross; the guide's lines don't")
check(not addable("spellHit"), "no longer in the Add menu")
-- It moves like the rest.
click(shRow.up)
WM.RunTimers()
check(keys():find("spellHit regen$"), "moved up one: " .. keys())

-- Per spec: Holy has neither the added stat nor Discipline's show choices.
for _, line in ipairs(ns.Lines.lines) do if line.key == "healing" then ns.Lines.SetShown(line, false) end end
check(ns.db.shown.priest_discipline.healing == false, "Healing hidden on Discipline")
WM.talents = { 5, 31, 0 }
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()
check(ns.Profile.key == "priest_holy" and not keys():find("spellHit"), "Holy: no spell hit")
local holyHealing
for _, line in ipairs(ns.Lines.lines) do if line.key == "healing" then holyHealing = line end end
check(ns.Lines.Shown(holyHealing), "Holy still shows Healing")
WM.talents = { 31, 5, 0 }
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()
check(keys():find("spellHit"), "back on Discipline: spell hit again")

-- The cross takes it off again, with its choices.
W.Refresh()
click(lineRow("Spell hit").remove)
WM.RunTimers()
check(not keys():find("spellHit") and ns.db.added.priest_discipline == nil, "removed: " .. keys())
check(addable("spellHit") == "Spell", "back in the Add menu")
check(not ns.Lines.Remove(disc, "healing"), "the guide's own lines can't be removed, only hidden")

-- Lines' Defaults: only the guides' lines, their show boxes.
ns.Lines.Add(disc, "spellHit")
W.RunDefaults()
WM.RunTimers()
check(next(ns.db.added) == nil and next(ns.db.shown) == nil and not keys():find("spellHit"), "Defaults: the guide's lines again")
W.Hide()

-- Settings saved before 1.1.0 (layout 2): one show choice for every spec. Each of the class's specs
-- starts from them; the crit cap stays where it was.
local old = ns.CopyDefaults({ version = 2, show = { critCap = true, table = true, damage = false } }, ns.DEFAULTS)
ns.Migrate(old)
check(old.show.critCap == true and old.show.table == nil and old.show.damage == nil, "the line choices leave show")
check(old.shown.priest_shadow.table == true and old.shown.priest_holy.damage == false, "every priest spec has them")
check(old.shown.warrior_arms == nil and old.version == ns.DEFAULTS.version, "no other class's")
WM.class, WM.treeNames, WM.talents = "WARRIOR", { "Arms", "Fury", "Protection" }, { 0, 0, 0 }
WM.Fire("PLAYER_TALENT_UPDATE")
WM.RunTimers()

WM.done = true
