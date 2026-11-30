-- leStats: the melee lines. Reads the player's melee stats the way Forever's character sheet does
-- (Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua), runs them through Combat.Melee against
-- the target, and turns them into lines: a label, the value as the readout shows it, and how it
-- stands (good, near, bad, or none for lines with no target).
-- Every value is checked for secrecy first. While the game keeps stats secret, the last readable
-- value of each stays in use and the snapshot is marked stale.
local _, ns = ...

local Melee = {}
ns.Melee = Melee

-- The classes the melee lines are for until per-spec profiles arrive: the WeakAura's.
local CLASSES = { WARRIOR = true, ROGUE = true }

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

-- A snapshot of everything the melee lines need, read now.
function Melee.Read()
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
	s.front = false -- tank profiles turn this on (step 4)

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

-- The header: what the numbers are measured against.
function Melee.Header(s)
	if s.isBoss then return ("vs Boss (%d)"):format(s.targetLevel) end
	return ("vs %d"):format(s.targetLevel)
end

-- The lines for a snapshot, in order. Each: key, label, text (the value as the readout shows it),
-- short (the compact readout's few characters), status ("good", "near", "bad" or "none"), detail
-- (more words, for chat and tooltips), and optional (shown only when the player turns it on).
local SHORT = { hit = "Hit", expertise = "Exp", crit = "Crit", skill = "Skill", ap = "AP", damage = "Dmg" }
function Melee.Lines(s)
	local c, out = s.combat, {}
	local function Add(key, label, text, status, detail, optional, short)
		out[#out + 1] = { key = key, label = label, text = text or "-", status = text and status or "none",
			detail = detail, optional = optional,
			short = SHORT[key] and (SHORT[key] .. " " .. (text and short or "-")) or nil }
	end

	-- Hit: what's still needed for specials not to miss; white swings' cap too when dual-wielding.
	if s.hit then
		local short = c.hitCap - s.hit
		local text = Pct(s.hit) .. (short > EPSILON and ("  -%.1f"):format(short) or "")
		local detail = ("cap %.1f%%"):format(c.hitCap)
		if s.dualWield then detail = detail .. (", white swings %.1f%%"):format(c.whiteCap) end
		Add("hit", "Hit", text, Reach(s.hit, c.hitCap), detail, nil, ("%.1f"):format(s.hit))
	else
		Add("hit", "Hit")
	end

	-- Expertise: to the dodge cap, and the parry cap from the front.
	if s.expertise then
		local cap = s.front and c.parryCap or c.dodgeCap
		Add("expertise", "Expertise", ("%.1f / %.1f"):format(s.expertise, cap), Reach(s.expertise, cap),
			s.front and ("dodges gone at %.1f, parries at %.1f"):format(c.dodgeCap, c.parryCap)
				or ("dodges gone at %.1f"):format(c.dodgeCap), nil, ("%.1f"):format(s.expertise))
	else
		Add("expertise", "Expertise")
	end

	-- Crit against the cap: over it is wasted.
	-- The cap itself shows only when the player turns it on; the colour says it either way.
	if s.crit then
		local showCap = ns.db and ns.db.show and ns.db.show.critCap
		Add("crit", "Crit", showCap and ("%s / cap %.1f"):format(Pct(s.crit), c.critCap) or Pct(s.crit),
			s.crit <= c.critCap + EPSILON and "good" or "bad",
			c.critHeadroom >= 0 and ("%.1f below the cap"):format(c.critHeadroom)
				or ("%.1f over the cap: wasted"):format(-c.critHeadroom), nil,
			showCap and ("%.1f/%.1f"):format(s.crit, c.critCap) or ("%.1f"):format(s.crit))
	else
		Add("crit", "Crit")
	end

	-- Weapon skill: rank (+modifier) / the level's maximum.
	if s.skill then
		local text = s.skillMod ~= 0 and ("%d (%+d) / %d"):format(s.skillRank, s.skillMod, s.skillMax)
			or ("%d / %d"):format(s.skillRank, s.skillMax)
		Add("skill", "Weapon skill", text, s.skill >= s.skillMax and "good" or "bad", nil, nil, tostring(s.skill))
	else
		Add("skill", "Weapon skill")
	end

	Add("ap", "Attack power", s.ap and ("%d"):format(s.ap), "none", nil, nil, s.ap and ("%d"):format(s.ap))

	-- Damage modifier: white at 100, green above, red below.
	if s.damage then
		local pct = math.floor(s.damage * 100 + 0.5)
		Add("damage", "Damage", pct .. "%", pct > 100 and "good" or pct < 100 and "bad" or "none", nil, nil, pct .. "%")
	else
		Add("damage", "Damage")
	end

	-- What's left of the boss's table for white swings (off unless turned on).
	local parts = { ("Miss %.1f"):format(c.whiteMissLeft), ("Dodge %.1f"):format(c.dodgeLeft) }
	if s.front then
		parts[#parts + 1] = ("Parry %.1f"):format(c.parryLeft)
		parts[#parts + 1] = ("Block %.1f"):format(c.block)
	end
	parts[#parts + 1] = ("Glance %.0f"):format(c.glance)
	Add("table", "Attack table", table.concat(parts, "  "), "none", nil, true)
	return out
end

-- Updating -----------------------------------------------------------------------------------

function Melee.Applies()
	local _, class = UnitClass("player")
	return CLASSES[class] == true
end

-- The latest snapshot and lines (nil for classes the melee lines aren't for yet).
function Melee.Update()
	if not Melee.Applies() then
		Melee.snapshot, Melee.lines = nil, nil
		return
	end
	Melee.snapshot = Melee.Read()
	Melee.lines = Melee.Lines(Melee.snapshot)
end
ns.OnUpdate("melee lines", Melee.Update)

-- The lines as chat text, for /lestats status.
local WORDS = { good = "ok", near = "close", bad = "short", none = "" }
function Melee.Report()
	Melee.Update()
	if not Melee.lines then return { "Melee lines: Warrior and Rogue for now; other specs come with the profiles." } end
	local s = Melee.snapshot
	local out = { Melee.Header(s) .. (s.stale and " (the game is hiding stats: last readable values)" or "") }
	for _, l in ipairs(Melee.lines) do
		local status = l.key == "crit" and l.status == "bad" and "over" or WORDS[l.status]
		out[#out + 1] = ("  %s: %s%s%s"):format(l.label, l.text, status ~= "" and (" [" .. status .. "]") or "",
			l.detail and (" - " .. l.detail) or "")
	end
	return out
end
