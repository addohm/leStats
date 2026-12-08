-- leStats: the spell and healing lines, one family of Lines.lua. Spell hit against the spell cap
-- (17% against a level 63 boss), spell crit, spell damage for the profile's school, spell
-- penetration, haste (the profile's kind: melee, ranged or spell), healing, mana regen, Spirit and
-- mana. Read the way Forever's character sheet does; every value checked for secrecy (Lines.Keep).
local _, ns = ...

local L = ns.Lines
local family = { make = {}, levels = {} }
local make, levels = family.make, family.levels

-- GetSpellBonusDamage's schools (the sheet reads 2-7: holy to arcane).
local SCHOOLS = { holy = 2, fire = 3, nature = 4, frost = 5, shadow = 6, arcane = 7 }

local function Has(profile, key)
	for _, e in ipairs(profile.lines) do
		if e.key == key then return true end
	end
	return false
end

function family.Read(s, profile)
	local hitCR = rawget(_G, "CR_HIT_SPELL") or 8
	s.spellHitRating = L.Fetch("spellHitRating", GetCombatRatingBonus, hitCR)
	s.spellHitMod = L.Fetch("spellHitMod", GetSpellHitModifier)
	s.spellHit = L.Sum(s.spellHitRating, s.spellHitMod)
	s.spellCrit = L.Fetch("spellCrit", GetSpellCritChance)
	-- The profile's school, else the lowest of them, as the sheet shows it.
	local school = SCHOOLS[profile.school or ""]
	if school then
		s.spellDamage = L.Fetch("spellDamage", GetSpellBonusDamage, school)
	else
		local lowest
		for i = 2, 7 do
			local v = ns.Num(ns.Try(GetSpellBonusDamage, i))
			if v and (not lowest or v < lowest) then lowest = v end
		end
		s.spellDamage = L.Keep("spellDamage", lowest)
	end
	s.spellPen = L.Fetch("spellPen", GetSpellPenetration)
	-- Haste of the profile's kind: ranged for hunters, melee for melee specs, else spell.
	if Has(profile, "rangedHit") then
		local base, quiver = ns.Try(GetRangedHaste)
		s.haste = L.Sum(L.Keep("rangedHaste", base), L.Keep("quiverHaste", quiver))
	elseif Has(profile, "hit") then
		s.haste = L.Fetch("meleeHaste", GetMeleeHaste)
	else
		s.haste = L.Fetch("spellHaste", UnitSpellHaste, "player")
	end
	s.healing = L.Fetch("healing", GetSpellBonusHealing)
	local base, casting = ns.Try(GetManaRegen)
	s.regen, s.regenCasting = L.Keep("regen", base), L.Keep("regenCasting", casting)
	local _, spirit = ns.Try(UnitStat, "player", 5)
	s.spirit = L.Keep("spirit", spirit)
	local _, intellect = ns.Try(UnitStat, "player", 4)
	s.intellect = L.Keep("intellect", intellect)
	s.mana = L.Fetch("mana", UnitPowerMax, "player", 0)
	s.spellMiss = ns.Combat.SpellMiss(s.playerLevel, s.targetLevel)
	s.spellBase = ns.Combat.SpellMiss(s.playerLevel, ns.Combat.BOSS_LEVEL)
end

L.SHORT.spellHit, L.SHORT.spellCrit, L.SHORT.spellDamage, L.SHORT.spellPen, L.SHORT.haste =
	"Hit", "Crit", "SP", "Pen", "Haste"
L.SHORT.healing, L.SHORT.regen, L.SHORT.spirit, L.SHORT.mana = "Heal", "MP5", "Spi", "Mana"

-- Spell hit: what's still needed for spells not to miss. The detail splits it into rating and the
-- rest (talents, buffs): whether the sheet's number counts school talents (Shadow Focus,
-- Suppression...) is for the in-game check.
function make.spellHit(s, e)
	if not s.spellHit then return L.Line("spellHit", "Spell hit") end
	local goal = L.Goal(e.target, s.spellMiss, s.spellBase)
	return L.Line("spellHit", "Spell hit", L.Pct(s.spellHit) .. L.Short(s.spellHit, goal), L.Reach(s.spellHit, goal),
		L.Detail(e, ("cap %.1f%%"):format(s.spellMiss),
			("rating %.1f + talents and buffs %.1f"):format(s.spellHitRating or 0, s.spellHitMod or 0),
			not e.target and "the guide gives no number"),
		("%.1f"):format(s.spellHit))
end

function make.spellCrit(s, e)
	return L.Line("spellCrit", "Spell crit", s.spellCrit and L.Pct(s.spellCrit), "none", L.Detail(e),
		s.spellCrit and ("%.1f"):format(s.spellCrit))
end

function make.spellDamage(s, e)
	return L.Line("spellDamage", "Spell damage", s.spellDamage and ("%d"):format(s.spellDamage), "none", L.Detail(e))
end

function make.spellPen(s, e)
	return L.Line("spellPen", "Spell penetration", s.spellPen and ("%d"):format(s.spellPen), "none", L.Detail(e))
end

function make.haste(s, e)
	return L.Line("haste", "Haste", s.haste and L.Pct(s.haste), "none", L.Detail(e), s.haste and ("%.1f"):format(s.haste))
end

function make.healing(s, e)
	return L.Line("healing", "Healing", s.healing and ("%d"):format(s.healing), "none", L.Detail(e))
end

-- Mana regen per 5 seconds: while casting, and outside the five-second rule.
function make.regen(s, e)
	if not s.regen then return L.Line("regen", "Mana regen") end
	local casting = (s.regenCasting or 0) * 5
	return L.Line("regen", "Mana regen", ("%d / %d"):format(casting, s.regen * 5), "none",
		L.Detail(e, "per 5 seconds: while casting / outside the five-second rule"), ("%d"):format(casting))
end

function make.spirit(s, e)
	return L.Line("spirit", "Spirit", s.spirit and ("%d"):format(s.spirit), "none", L.Detail(e))
end

function make.mana(s, e)
	return L.Line("mana", "Mana", s.mana and ("%d"):format(s.mana), "none",
		L.Detail(e, s.intellect and ("Intellect %d"):format(s.intellect)))
end

function levels.spellHit(s, e, level)
	if not s.spellHit then return nil end
	local goal = L.Goal(e.target, ns.Combat.SpellMiss(s.playerLevel, level), s.spellBase)
	return ("%.1f  %s"):format(goal, goal - s.spellHit > L.EPSILON and ("-%.1f"):format(goal - s.spellHit) or "ok"),
		L.Reach(s.spellHit, goal)
end

L.Register(family)
