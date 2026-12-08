-- leStats: the ranged lines, one family of Lines.lua (hunters). Ranged hit against the cap for the
-- ranged weapon's skill (as melee specials: ranged attacks can't be dodged, parried or glance),
-- ranged crit and what the target takes off it, ranged attack power, and the ranged weapon's skill.
-- Read the way Forever's character sheet does; every value checked for secrecy (Lines.Keep).
local _, ns = ...

local L = ns.Lines
local family = { make = {}, levels = {} }
local make, levels = family.make, family.levels

-- The ranged slot's skill line; none when it's empty.
local function SkillLine()
	local slot = rawget(_G, "INVSLOT_RANGED") or 18
	if not ns.Num(ns.Try(GetInventoryItemID, "player", slot)) then return nil end
	return ns.Melee.SkillLine(slot)
end

-- The ranged picture against a level: the same table as a melee hand, for the ranged skill.
local function AtLevel(s, level)
	local hand = ns.Combat.Hand(s.playerLevel, level, s.rangedSkill or 5 * s.playerLevel)
	return { hitCap = math.max(0, hand.miss),
		suppression = hand.suppression + ns.Combat.AuraSuppression(s.playerLevel, level) }
end

function family.Read(s)
	local hitCR = rawget(_G, "CR_HIT_RANGED") or 7
	s.rangedHit = L.Sum(L.Fetch("rangedHitRating", GetCombatRatingBonus, hitCR), L.Fetch("rangedHitMod", GetRangedHitModifier))
	s.rangedCrit = L.Fetch("rangedCrit", GetRangedCritChance)
	local base, pos, neg = ns.Try(UnitRangedAttackPower, "player")
	s.rangedAP = L.Sum(L.Keep("rapBase", base), L.Keep("rapPos", pos), L.Keep("rapNeg", neg))
	local rank, mod, max = ns.Melee.Skill(SkillLine(), "rangedSkill", s.playerLevel)
	if rank then
		s.rangedSkillRank, s.rangedSkillMod, s.rangedSkillMax = rank, mod, max
		s.rangedSkill = rank + mod
	end
	s.ranged = AtLevel(s, s.targetLevel)
	-- What the guides' numbers assume: a level 63 boss, skill at the level's maximum.
	s.rangedBase = ns.Combat.Hand(s.playerLevel, ns.Combat.BOSS_LEVEL, 5 * s.playerLevel)
end

L.SHORT.rangedHit, L.SHORT.rangedCrit, L.SHORT.rangedAP, L.SHORT.rangedSkill = "Hit", "Crit", "RAP", "Skill"

-- Ranged hit: what's still needed for shots not to miss.
function make.rangedHit(s, e)
	if not s.rangedHit then return L.Line("rangedHit", "Ranged hit") end
	local cap = s.ranged.hitCap
	local goal = L.Goal(e.target, cap, s.rangedBase.miss)
	return L.Line("rangedHit", "Ranged hit", L.Pct(s.rangedHit) .. L.Short(s.rangedHit, goal), L.Reach(s.rangedHit, goal),
		L.Detail(e, ("cap %.1f%%"):format(cap), not e.target and "the guide gives no number"), ("%.1f"):format(s.rangedHit))
end

-- Ranged crit: no target; the detail says what the target takes off it.
function make.rangedCrit(s, e)
	if not s.rangedCrit then return L.Line("rangedCrit", "Ranged crit") end
	local sup = s.ranged.suppression
	return L.Line("rangedCrit", "Ranged crit", L.Pct(s.rangedCrit), "none",
		L.Detail(e, sup > 0 and ("%.1f%% against this target, which takes %.1f off"):format(math.max(0, s.rangedCrit - sup), sup)),
		("%.1f"):format(s.rangedCrit))
end

function make.rangedAP(s, e)
	return L.Line("rangedAP", "Ranged attack power", s.rangedAP and ("%d"):format(s.rangedAP), "none", L.Detail(e))
end

-- The ranged weapon's skill: rank (+modifier) / the guide's target, else the level's maximum.
function make.rangedSkill(s, e)
	if not s.rangedSkill then return L.Line("rangedSkill", "Ranged skill") end
	local goal = e.target or s.rangedSkillMax
	local text = s.rangedSkillMod ~= 0 and ("%d (%+d) / %d"):format(s.rangedSkillRank, s.rangedSkillMod, goal)
		or ("%d / %d"):format(s.rangedSkillRank, goal)
	return L.Line("rangedSkill", "Ranged skill", text, s.rangedSkill >= goal and "good" or "bad", L.Detail(e),
		tostring(s.rangedSkill))
end

function levels.rangedHit(s, e, level)
	if not s.rangedHit then return nil end
	local goal = L.Goal(e.target, AtLevel(s, level).hitCap, s.rangedBase.miss)
	return ("%.1f  %s"):format(goal, goal - s.rangedHit > L.EPSILON and ("-%.1f"):format(goal - s.rangedHit) or "ok"),
		L.Reach(s.rangedHit, goal)
end

-- Ranged crit against each level, after what that level takes off.
function levels.rangedCrit(s, e, level)
	if not s.rangedCrit then return nil end
	return ("%.1f%%"):format(math.max(0, s.rangedCrit - AtLevel(s, level).suppression)), "none"
end

L.Register(family)
