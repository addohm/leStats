-- leStats: the tank lines, one family of Lines.lua: the target attacking the player from the front.
-- Defense against the point where it can't crit (440 against a level 63 boss), avoidance (miss,
-- dodge, parry and block against the target, with where crushing blows stop), block value, armor
-- and what it takes off the target's hits, and health. Read the way Forever's character sheet
-- does; every value checked for secrecy (Lines.Keep).
local _, ns = ...

local L = ns.Lines
local family = { make = {}, levels = {} }
local make, levels = family.make, family.levels

-- The defence picture against a level (Combat.Defender).
local function AtLevel(s, level)
	return ns.Combat.Defender({ playerLevel = s.playerLevel, attackerLevel = level, defense = s.defense or 5 * s.playerLevel,
		dodge = s.dodge, parry = s.parry, block = s.block })
end

-- What armor takes off an attacker's hits at a level, in percent (the sheet's own sum).
local function ArmorCut(armor, level)
	local info = rawget(_G, "C_PaperDollInfo")
	local v = info and ns.Num(ns.Try(info.GetArmorEffectiveness, armor, level))
	return v and v * 100
end

function family.Read(s)
	local base, modifier = ns.Try(UnitDefenseSkill, "player")
	base, modifier = L.Keep("defenseBase", base), L.Keep("defenseMod", modifier)
	if base then s.defense = math.max(0, base + (modifier or 0)) end
	s.dodge = L.Fetch("dodge", GetDodgeChance)
	s.parry = L.Fetch("parry", GetParryChance)
	s.block = L.Fetch("block", GetBlockChance)
	local info = rawget(_G, "C_PaperDollInfo")
	s.shield = info ~= nil and L.Yes(ns.Try(info.OffhandHasShield))
	s.blockValue = s.shield and L.Fetch("blockValue", GetShieldBlock) or nil
	local _, effective = ns.Try(UnitArmor, "player")
	s.armor = L.Keep("armor", effective)
	s.health = L.Fetch("health", UnitHealthMax, "player")
	s.defender = AtLevel(s, s.targetLevel)
	-- What the guides' numbers assume: a level 63 boss.
	s.defenderBase = AtLevel(s, ns.Combat.BOSS_LEVEL)
end

L.SHORT.defense, L.SHORT.avoidance, L.SHORT.blockValue, L.SHORT.armor, L.SHORT.health =
	"Def", "Avoid", "BV", "Armor", "HP"

-- Defense: to the guide's 440 (no crits from a boss), moving with the target's level. The amber band
-- is 25 points: 1% of crit.
function make.defense(s, e)
	if not s.defense then return L.Line("defense", "Defense") end
	local d = s.defender
	local goal = L.Goal(e.target, d.noCrit, s.defenderBase.noCrit)
	return L.Line("defense", "Defense", ("%d / %d"):format(s.defense, goal), L.Reach(s.defense, goal, 25),
		L.Detail(e, d.crit > 0 and ("this target crits you %.1f%% of the time"):format(d.crit) or "this target can't crit you",
			not e.target and "the guide gives no number"),
		tostring(s.defense))
end

-- Avoidance against the target: no guide gives it a number, so it's information; the detail says
-- where crits and crushing blows stop.
function make.avoidance(s, e)
	if not s.dodge then return L.Line("avoidance", "Avoidance") end
	local d = s.defender
	local goal = e.target and L.Goal(e.target, d.uncrushable, s.defenderBase.uncrushable)
	return L.Line("avoidance", "Avoidance", L.Pct(d.avoidance), goal and L.Reach(d.avoidance, goal) or "none",
		L.Detail(e, ("miss %.1f, dodge %.1f, parry %.1f, block %.1f"):format(d.miss, d.dodge, d.parry, d.block),
			d.crush > 0 and ("crushing blows (%d%%) stop at %.1f"):format(d.crush, d.uncrushable)),
		("%.1f"):format(d.avoidance))
end

function make.blockValue(s, e)
	return L.Line("blockValue", "Block value", s.blockValue and ("%d"):format(s.blockValue), "none",
		L.Detail(e, not s.shield and "no shield"))
end

-- Armor, and what it takes off the target's hits.
function make.armor(s, e)
	if not s.armor then return L.Line("armor", "Armor") end
	local cut = ArmorCut(s.armor, s.targetLevel)
	return L.Line("armor", "Armor", ("%d"):format(s.armor) .. (cut and ("  (%.1f%%)"):format(cut) or ""), "none",
		L.Detail(e, cut and ("takes %.1f%% off this target's hits"):format(cut)), ("%d"):format(s.armor))
end

function make.health(s, e)
	return L.Line("health", "Health", s.health and ("%d"):format(s.health), "none", L.Detail(e))
end

function levels.defense(s, e, level)
	if not s.defense then return nil end
	local goal = L.Goal(e.target, AtLevel(s, level).noCrit, s.defenderBase.noCrit)
	return ("%d  %s"):format(goal, goal - s.defense > 0 and ("-%d"):format(goal - s.defense) or "ok"),
		L.Reach(s.defense, goal, 25)
end

-- Avoidance against each level, and that level's crit and crushing blows.
function levels.avoidance(s, e, level)
	if not s.dodge then return nil end
	local d = AtLevel(s, level)
	local extra = d.crush > 0 and ("  crush %d%%"):format(d.crush) or (d.crit > 0 and ("  crit %.1f%%"):format(d.crit) or "")
	return ("%.1f%s"):format(d.avoidance, extra), "none"
end

function levels.armor(s, e, level)
	local cut = s.armor and ArmorCut(s.armor, level)
	if not cut then return nil end
	return ("%.1f%%"):format(cut), "none"
end

L.Register(family)
