-- leStats: the melee lines, one family of Lines.lua. Reads the player's melee stats the way
-- Forever's character sheet does (Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua), runs
-- them through Combat.Melee against the target, and makes the lines: hit, expertise, crit against
-- its cap, weapon skill, attack power, damage, the attack table. Every value is checked for
-- secrecy first (Lines.Keep).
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

-- The skill line's rank (+modifier) and the level's maximum, kept under a prefix: rank, modifier,
-- maxRank, or nil when it can't be read.
function Melee.Skill(line, prefix, playerLevel)
	local info = line and ns.Try(C_SkillInfo.GetSkillLineInfoByID, line)
	if type(info) ~= "table" then return nil end
	local L = ns.Lines
	local rank = L.Keep(prefix .. "Rank", info.rank)
	if not rank then return nil end
	return rank, L.Keep(prefix .. "Mod", info.modifier) or 0, L.Keep(prefix .. "Max", info.maxRank) or 5 * playerLevel
end

-- Reading -----------------------------------------------------------------------------------

local L = ns.Lines
local family = { make = {}, levels = {} }

-- The melee picture against a level, from a snapshot (the game's own glancing chance where it
-- gives one).
function Melee.AtLevel(s, level)
	local skill = s.skill or 5 * s.playerLevel
	local glance = ns.Num(ns.Try(GetGlancingBlowChance, skill, 5 * level))
	return ns.Combat.Melee({ playerLevel = s.playerLevel, targetLevel = level, skill = skill, hit = s.hit,
		expertise = s.expertise, crit = s.crit, dualWield = s.dualWield, front = s.front,
		glance = glance and glance * 100 })
end

function family.Read(s)
	local hitCR = rawget(_G, "CR_HIT_MELEE") or 6
	s.hit = L.Sum(L.Fetch("hitRating", GetCombatRatingBonus, hitCR), L.Fetch("hitMod", GetHitModifier))
	s.crit = L.Fetch("crit", GetCritChance)
	s.expertise = L.Fetch("expertise", GetExpertise)
	local base, pos, neg = ns.Try(UnitAttackPower, "player")
	s.ap = L.Sum(L.Keep("apBase", base), L.Keep("apPos", pos), L.Keep("apNeg", neg))
	local _, _, _, _, _, _, percent = ns.Try(UnitDamage, "player")
	s.damage = L.Keep("damage", percent)
	s.dualWield = L.Yes(ns.Try(IsDualWielding))
	local rank, mod, max = Melee.Skill(Melee.SkillLine(rawget(_G, "INVSLOT_MAINHAND") or 16), "skill", s.playerLevel)
	if rank then
		s.skillRank, s.skillMod, s.skillMax = rank, mod, max
		s.skill = rank + mod
	end
	s.combat = Melee.AtLevel(s, s.targetLevel)
	-- The caps the guides' numbers assume: a level 63 boss, and weapon skill at the level's maximum.
	s.base = ns.Combat.Melee({ playerLevel = s.playerLevel, targetLevel = ns.Combat.BOSS_LEVEL,
		skill = 5 * s.playerLevel, dualWield = s.dualWield, front = s.front })
end

-- Lines ---------------------------------------------------------------------------------------

L.SHORT.hit, L.SHORT.expertise, L.SHORT.crit, L.SHORT.skill, L.SHORT.ap, L.SHORT.damage =
	"Hit", "Exp", "Crit", "Skill", "AP", "Dmg"
local make, levels = family.make, family.levels

-- Hit: what's still needed for specials not to miss; white swings' cap too when dual-wielding.
function make.hit(s, e)
	if not s.hit then return L.Line("hit", "Hit") end
	local c = s.combat
	local goal = L.Goal(e.target, c.hitCap, s.base.hitCap)
	local cap = math.abs(goal - c.hitCap) > L.EPSILON and ("guide %.1f%%, cap %.1f%%"):format(goal, c.hitCap)
		or ("cap %.1f%%"):format(c.hitCap)
	return L.Line("hit", "Hit", L.Pct(s.hit) .. L.Short(s.hit, goal), L.Reach(s.hit, goal),
		L.Detail(e, cap, s.dualWield and ("white swings %.1f%%"):format(c.whiteCap),
			not e.target and "the guide gives no number"),
		("%.1f"):format(s.hit))
end

-- Expertise: to the guide's target (the dodge cap); from the front, parries go at the parry cap.
function make.expertise(s, e)
	if not s.expertise then return L.Line("expertise", "Expertise") end
	local c = s.combat
	local goal = L.Goal(e.target, c.dodgeCap, s.base.dodgeCap)
	return L.Line("expertise", "Expertise", ("%.1f / %.1f"):format(s.expertise, goal), L.Reach(s.expertise, goal),
		L.Detail(e, ("dodges gone at %.1f"):format(c.dodgeCap), s.front and ("parries at %.1f"):format(c.parryCap),
			not e.target and "the guide gives no number"),
		("%.1f"):format(s.expertise))
end

-- Crit against the cap: over it is wasted.
-- The cap itself shows only when the player turns it on; the colour says it either way.
function make.crit(s, e)
	if not s.crit then return L.Line("crit", "Crit") end
	local c = s.combat
	local showCap = ns.db and ns.db.show and ns.db.show.critCap
	local line = L.Line("crit", "Crit", showCap and ("%s / cap %.1f"):format(L.Pct(s.crit), c.critCap) or L.Pct(s.crit),
		s.crit <= c.critCap + L.EPSILON and "good" or "bad",
		L.Detail(e, c.critHeadroom >= 0 and ("%.1f below the cap"):format(c.critHeadroom)
			or ("%.1f over the cap: wasted"):format(-c.critHeadroom)),
		showCap and ("%.1f/%.1f"):format(s.crit, c.critCap) or ("%.1f"):format(s.crit))
	line.over = true -- bad means over the cap, not short of it
	return line
end

-- Weapon skill: rank (+modifier) / the guide's target, else the level's maximum.
function make.skill(s, e)
	if not s.skill then return L.Line("skill", "Weapon skill") end
	local goal = e.target or s.skillMax
	local text = s.skillMod ~= 0 and ("%d (%+d) / %d"):format(s.skillRank, s.skillMod, goal)
		or ("%d / %d"):format(s.skillRank, goal)
	return L.Line("skill", "Weapon skill", text, s.skill >= goal and "good" or "bad",
		L.Detail(e, e.target and ("the maximum at your level is %d"):format(s.skillMax)), tostring(s.skill))
end

function make.ap(s, e)
	return L.Line("ap", "Attack power", s.ap and ("%d"):format(s.ap), "none", L.Detail(e))
end

-- Damage modifier: white at 100, green above, red below.
function make.damage(s, e)
	if not s.damage then return L.Line("damage", "Damage") end
	local pct = math.floor(s.damage * 100 + 0.5)
	return L.Line("damage", "Damage", pct .. "%", pct > 100 and "good" or pct < 100 and "bad" or "none", L.Detail(e))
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

function make.table(s, e)
	return L.Line("table", "Attack table", TableText(s, s.combat), "none", L.Detail(e))
end

-- Tooltips: each level's target and how the player stands.

function levels.hit(s, e, level)
	if not s.hit then return nil end
	local goal = L.Goal(e.target, Melee.AtLevel(s, level).hitCap, s.base.hitCap)
	return ("%.1f  %s"):format(goal, goal - s.hit > L.EPSILON and ("-%.1f"):format(goal - s.hit) or "ok"), L.Reach(s.hit, goal)
end

function levels.expertise(s, e, level)
	if not s.expertise then return nil end
	local goal = L.Goal(e.target, Melee.AtLevel(s, level).dodgeCap, s.base.dodgeCap)
	return ("%.1f  %s"):format(goal, goal - s.expertise > L.EPSILON and ("-%.1f"):format(goal - s.expertise) or "ok"),
		L.Reach(s.expertise, goal)
end

function levels.crit(s, e, level)
	if not s.crit then return nil end
	local c = Melee.AtLevel(s, level)
	local over = s.crit - c.critCap
	return ("cap %.1f%s"):format(c.critCap, over > L.EPSILON and ("  %.1f over"):format(over) or ""),
		over > L.EPSILON and "bad" or "good"
end

function levels.table(s, e, level)
	return TableText(s, Melee.AtLevel(s, level)), "none"
end

L.Register(family)
