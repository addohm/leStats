-- leStats: the melee lines. Reads the player's melee stats the way Forever's character sheet does
-- (Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua), runs them through Combat.Melee against
-- the target, and turns them into lines: a label, the value as the readout shows it, and how it
-- stands (good, near, bad, or none for lines with no target). The profile (Profiles.lua) says
-- which lines show, in what order, and the guide's targets.
-- Every value is checked for secrecy first. While the game keeps stats secret, the last readable
-- value of each stays in use and the snapshot is marked stale.
local _, ns = ...

local Melee = {}
ns.Melee = Melee

-- Weapon type -> weapon skill line, as Forever's character sheet maps them
-- (PaperDollFrame_GetEquippedWeaponSkillID). Built from the game's own enum, by name.
local SKILL_LINES = {
	Sword1H = 43, Axe1H = 44, Bows = 45, Guns = 46, Mace1H = 54, Sword2H = 55, Staff = 136, Mace2H = 160,
	Axe2H = 172, Dagger = 173, Thrown = 176, Crossbow = 226, Wand = 228, Polearm = 229, Unarmed = 162,
}
local UNARMED, FERAL_COMBAT = 162, 3014
local bySubclass = {}
do
	local subclasses = Enum and Enum.ItemWeaponSubclass
	if subclasses then
		for name, line in pairs(SKILL_LINES) do
			if subclasses[name] then bySubclass[subclasses[name]] = line end
		end
	end
end

-- The weapon skill line for the item in a slot: unarmed when empty, Feral Combat in any druid form,
-- none for a shield or anything that isn't a weapon.
function Melee.SkillLine(slot)
	local _, class = UnitClass("player")
	if class == "DRUID" and (ns.Num(ns.Try(GetShapeshiftForm)) or 0) ~= 0 then return FERAL_COMBAT end
	local itemID = ns.Num(ns.Try(GetInventoryItemID, "player", slot))
	if not itemID then return UNARMED end
	local _, _, _, _, _, classID, subclassID = ns.Try(C_Item.GetItemInfoInstant, itemID)
	classID, subclassID = ns.Num(classID), ns.Num(subclassID)
	local weapon = Enum and Enum.ItemClass and Enum.ItemClass.Weapon
	if not classID or classID ~= weapon or not subclassID then return nil end
	return bySubclass[subclassID]
end

-- Reading -----------------------------------------------------------------------------------

-- The last readable value of each stat, for when the game makes them secret.
local last = {}
local stale = false
local function Keep(key, v)
	local n = ns.Num(v)
	if n ~= nil then
		last[key] = n
		return n
	end
	stale = true
	return last[key]
end

-- The first value a function returns, kept as above.
local function Read(key, fn, ...)
	return Keep(key, (ns.Try(fn, ...)))
end

-- A yes/no answer from the game, false when it's secret.
local function Yes(v)
	if ns.IsSecret(v) then return false end
	return v == true or v == 1
end

local function Sum(a, b, c)
	if a == nil then return nil end
	return a + (b or 0) + (c or 0)
end

-- What the target counts as: a hostile unit's level, or a boss when there's none (or its level
-- can't be read).
local function Target(playerLevel)
	local level
	local hostile = Yes(ns.Try(UnitExists, "target")) and Yes(ns.Try(UnitCanAttack, "player", "target"))
	if hostile then level = ns.Num(ns.Try(UnitLevel, "target")) end
	local effective = ns.Combat.TargetLevel(playerLevel, level)
	local isBoss = effective == ns.Combat.BOSS_LEVEL
	return effective, isBoss, hostile
end

-- A snapshot of everything the melee lines need, read now, for a profile (tanks are attacked from
-- the front).
function Melee.Read(profile)
	stale = false
	local s = {}
	s.playerLevel = Keep("level", ns.Try(UnitLevel, "player")) or 60
	s.targetLevel, s.isBoss, s.hostile = Target(s.playerLevel)
	local hitCR = rawget(_G, "CR_HIT_MELEE") or 6
	s.hit = Sum(Read("hitRating", GetCombatRatingBonus, hitCR), Read("hitMod", GetHitModifier))
	s.crit = Read("crit", GetCritChance)
	s.expertise = Read("expertise", GetExpertise)
	local base, pos, neg = ns.Try(UnitAttackPower, "player")
	s.ap = Sum(Keep("apBase", base), Keep("apPos", pos), Keep("apNeg", neg))
	local _, _, _, _, _, _, percent = ns.Try(UnitDamage, "player")
	s.damage = Keep("damage", percent)
	s.dualWield = Yes(ns.Try(IsDualWielding))
	s.front = profile ~= nil and profile.role == "tank"

	local line = Melee.SkillLine(rawget(_G, "INVSLOT_MAINHAND") or 16)
	local info = line and ns.Try(C_SkillInfo.GetSkillLineInfoByID, line)
	if type(info) == "table" then
		local rank, modifier, maxRank = Keep("skillRank", info.rank), Keep("skillMod", info.modifier), Keep("skillMax", info.maxRank)
		if rank then
			s.skillRank, s.skillMod, s.skillMax = rank, modifier or 0, maxRank or 5 * s.playerLevel
			s.skill = rank + s.skillMod
		end
	end
	-- Without a readable skill, the sums use the level's maximum.
	local skill = s.skill or 5 * s.playerLevel
	local glance = ns.Num(ns.Try(GetGlancingBlowChance, skill, 5 * s.targetLevel))
	s.combat = ns.Combat.Melee({
		playerLevel = s.playerLevel, targetLevel = s.targetLevel, skill = skill, hit = s.hit,
		expertise = s.expertise, crit = s.crit, dualWield = s.dualWield, front = s.front,
		glance = glance and glance * 100,
	})
	-- The caps the guides' numbers assume: a level 63 boss, and weapon skill at the level's maximum.
	s.base = ns.Combat.Melee({ playerLevel = s.playerLevel, targetLevel = ns.Combat.BOSS_LEVEL,
		skill = 5 * s.playerLevel, dualWield = s.dualWield, front = s.front })
	s.stale = stale
	return s
end

-- Lines ---------------------------------------------------------------------------------------

-- How a value stands against a target it should reach: good at it, near within the amber band
-- (1%), bad below.
local NEAR = 1
local EPSILON = 0.005
local function Reach(value, target)
	if value + EPSILON >= target then return "good" end
	if value + NEAR >= target then return "near" end
	return "bad"
end

local function Pct(v) return ("%.1f%%"):format(v) end

-- A guide's target assumes a level 63 boss and weapon skill at the level's maximum. It moves as far
-- as the cap does for the real target and skill: 8% hit is 5.5% against a level 61, and 6% with
-- 305 skill (the owner, 2026-12-08). With no guide target, the cap.
local function Goal(target, here, base)
	if not target then return here end
	return math.max(0, target - (base - here))
end

-- The detail text: the parts given, then the profile's note.
local function Detail(entry, ...)
	local parts = {}
	for i = 1, select("#", ...) do
		local part = select(i, ...)
		if part then parts[#parts + 1] = part end
	end
	if entry.note then parts[#parts + 1] = entry.note end
	return #parts > 0 and table.concat(parts, ", ") or nil
end

-- The header: what the numbers are measured against.
function Melee.Header(s)
	if s.isBoss then return ("vs Boss (%d)"):format(s.targetLevel) end
	return ("vs %d"):format(s.targetLevel)
end

-- Each melee line, made from a snapshot and the profile's entry for it ({ key, target, note }).
-- A line: key, label, text (the value as the readout shows it), short (the compact readout's few
-- characters), status ("good", "near", "bad" or "none"), detail (more words, for chat and
-- tooltips), optional (shown only when the player turns it on).
local SHORT = { hit = "Hit", expertise = "Exp", crit = "Crit", skill = "Skill", ap = "AP", damage = "Dmg" }
local function Line(key, label, text, status, detail, short)
	return { key = key, label = label, text = text or "-", status = text and status or "none", detail = detail,
		short = SHORT[key] and (SHORT[key] .. " " .. (text and short or "-")) or nil }
end

local MAKE = {}

-- Hit: what's still needed for specials not to miss; white swings' cap too when dual-wielding.
function MAKE.hit(s, e)
	if not s.hit then return Line("hit", "Hit") end
	local c = s.combat
	local goal = Goal(e.target, c.hitCap, s.base.hitCap)
	local short = goal - s.hit
	local text = Pct(s.hit) .. (short > EPSILON and ("  -%.1f"):format(short) or "")
	local cap = math.abs(goal - c.hitCap) > EPSILON and ("guide %.1f%%, cap %.1f%%"):format(goal, c.hitCap)
		or ("cap %.1f%%"):format(c.hitCap)
	return Line("hit", "Hit", text, Reach(s.hit, goal),
		Detail(e, cap, s.dualWield and ("white swings %.1f%%"):format(c.whiteCap), not e.target and "the guide gives no number"),
		("%.1f"):format(s.hit))
end

-- Expertise: to the guide's target (the dodge cap); from the front, parries go at the parry cap.
function MAKE.expertise(s, e)
	if not s.expertise then return Line("expertise", "Expertise") end
	local c = s.combat
	local goal = Goal(e.target, c.dodgeCap, s.base.dodgeCap)
	return Line("expertise", "Expertise", ("%.1f / %.1f"):format(s.expertise, goal), Reach(s.expertise, goal),
		Detail(e, ("dodges gone at %.1f"):format(c.dodgeCap), s.front and ("parries at %.1f"):format(c.parryCap),
			not e.target and "the guide gives no number"),
		("%.1f"):format(s.expertise))
end

-- Crit against the cap: over it is wasted.
-- The cap itself shows only when the player turns it on; the colour says it either way.
function MAKE.crit(s, e)
	if not s.crit then return Line("crit", "Crit") end
	local c = s.combat
	local showCap = ns.db and ns.db.show and ns.db.show.critCap
	return Line("crit", "Crit", showCap and ("%s / cap %.1f"):format(Pct(s.crit), c.critCap) or Pct(s.crit),
		s.crit <= c.critCap + EPSILON and "good" or "bad",
		Detail(e, c.critHeadroom >= 0 and ("%.1f below the cap"):format(c.critHeadroom)
			or ("%.1f over the cap: wasted"):format(-c.critHeadroom)),
		showCap and ("%.1f/%.1f"):format(s.crit, c.critCap) or ("%.1f"):format(s.crit))
end

-- Weapon skill: rank (+modifier) / the guide's target, else the level's maximum.
function MAKE.skill(s, e)
	if not s.skill then return Line("skill", "Weapon skill") end
	local goal = e.target or s.skillMax
	local text = s.skillMod ~= 0 and ("%d (%+d) / %d"):format(s.skillRank, s.skillMod, goal)
		or ("%d / %d"):format(s.skillRank, goal)
	return Line("skill", "Weapon skill", text, s.skill >= goal and "good" or "bad",
		Detail(e, e.target and ("the maximum at your level is %d"):format(s.skillMax)), tostring(s.skill))
end

function MAKE.ap(s, e)
	return Line("ap", "Attack power", s.ap and ("%d"):format(s.ap), "none", Detail(e), s.ap and ("%d"):format(s.ap))
end

-- Damage modifier: white at 100, green above, red below.
function MAKE.damage(s, e)
	if not s.damage then return Line("damage", "Damage") end
	local pct = math.floor(s.damage * 100 + 0.5)
	return Line("damage", "Damage", pct .. "%", pct > 100 and "good" or pct < 100 and "bad" or "none", Detail(e), pct .. "%")
end

-- What's left of the target's table for white swings.
local function TableText(s, c)
	local parts = { ("Miss %.1f"):format(c.whiteMissLeft), ("Dodge %.1f"):format(c.dodgeLeft) }
	if s.front then
		parts[#parts + 1] = ("Parry %.1f"):format(c.parryLeft)
		parts[#parts + 1] = ("Block %.1f"):format(c.block)
	end
	parts[#parts + 1] = ("Glance %.0f"):format(c.glance)
	return table.concat(parts, "  ")
end

function MAKE.table(s, e)
	return Line("table", "Attack table", TableText(s, s.combat), "none", Detail(e))
end

-- Whether a profile shows any melee line.
function Melee.For(profile)
	for _, e in ipairs(profile and profile.lines or {}) do
		if MAKE[e.key] then return true end
	end
	return false
end

-- The profile's melee lines for a snapshot, in the profile's order. Its lines from other families
-- are left out here.
function Melee.Lines(s, profile)
	local out = {}
	for _, e in ipairs(profile.lines) do
		local make = MAKE[e.key]
		if make then
			local line = make(s, e)
			line.optional = e.shown == false
			line.entry = e
			out[#out + 1] = line
		end
	end
	return out
end

-- Tooltips -----------------------------------------------------------------------------------

-- The melee picture against another level, from a snapshot: the same player and stats, the
-- target's level changed (with the game's own glancing chance where it gives one).
function Melee.AtLevel(s, level)
	local skill = s.skill or 5 * s.playerLevel
	local glance = ns.Num(ns.Try(GetGlancingBlowChance, skill, 5 * level))
	return ns.Combat.Melee({ playerLevel = s.playerLevel, targetLevel = level, skill = skill, hit = s.hit,
		expertise = s.expertise, crit = s.crit, dualWield = s.dualWield, front = s.front,
		glance = glance and glance * 100 })
end

-- Per level, for the lines whose target moves with the target's level: the text and how the
-- player stands. c is the picture against that level.
local LEVEL = {}

function LEVEL.hit(s, e, c)
	local goal = Goal(e.target, c.hitCap, s.base.hitCap)
	local short = goal - s.hit
	return ("%.1f  %s"):format(goal, short > EPSILON and ("-%.1f"):format(short) or "ok"), Reach(s.hit, goal)
end

function LEVEL.expertise(s, e, c)
	local goal = Goal(e.target, c.dodgeCap, s.base.dodgeCap)
	local short = goal - s.expertise
	return ("%.1f  %s"):format(goal, short > EPSILON and ("-%.1f"):format(short) or "ok"), Reach(s.expertise, goal)
end

function LEVEL.crit(s, e, c)
	local over = s.crit - c.critCap
	return ("cap %.1f%s"):format(c.critCap, over > EPSILON and ("  %.1f over"):format(over) or ""),
		over > EPSILON and "bad" or "good"
end

function LEVEL.table(s, e, c)
	return TableText(s, c), "none"
end

-- A line's rows for its tooltip, from a level 63 boss down to lowest: { level, label, text,
-- status }; nil for lines that don't change with the level, or with no value to judge. Worked out
-- when the player hovers, not on every update.
function Melee.Levels(s, line, lowest)
	local make = LEVEL[line.key]
	if not make or (line.key ~= "table" and s[line.key] == nil) then return nil end
	local boss = ns.Combat.BOSS_LEVEL
	lowest = math.max(1, math.min(lowest or 60, boss))
	local rows = {}
	for level = boss, lowest, -1 do
		local text, status = make(s, line.entry or {}, Melee.AtLevel(s, level))
		local label = ("vs %d"):format(level)
		if level == boss then
			label = label .. " (boss)"
		elseif level == s.targetLevel and not s.isBoss then
			label = label .. " (target)"
		end
		rows[#rows + 1] = { level = level, label = label, text = text, status = status }
	end
	return rows
end

-- Updating -----------------------------------------------------------------------------------

-- The latest snapshot and lines (nil when the profile has no melee lines).
function Melee.Update()
	local profile = ns.Profile.data
	if not Melee.For(profile) then
		Melee.snapshot, Melee.lines = nil, nil
		return
	end
	Melee.snapshot = Melee.Read(profile)
	Melee.lines = Melee.Lines(Melee.snapshot, profile)
end
ns.OnUpdate("melee lines", Melee.Update)

-- The lines as chat text, for /lestats status.
local WORDS = { good = "ok", near = "close", bad = "short", none = "" }
function Melee.Report()
	ns.Profile.Update()
	Melee.Update()
	if not Melee.lines then
		local p = ns.Profile.data
		return { p and (p.name .. ": no lines yet; ranged, spell, healing and tank lines come next.")
			or "No lines for this class." }
	end
	local s = Melee.snapshot
	local out = { Melee.Header(s) .. (s.stale and " (the game is hiding stats: last readable values)" or "") }
	for _, l in ipairs(Melee.lines) do
		local status = l.key == "crit" and l.status == "bad" and "over" or WORDS[l.status]
		out[#out + 1] = ("  %s: %s%s%s%s"):format(l.label, l.text, status ~= "" and (" [" .. status .. "]") or "",
			l.detail and (" - " .. l.detail) or "", l.optional and " (off unless turned on)" or "")
	end
	return out
end
