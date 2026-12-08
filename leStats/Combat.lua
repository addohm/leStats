-- leStats: the combat maths. Pure functions, no game calls: given the player's level, weapon skill
-- and stats and the target's level, what's left of the attack table and where the caps are.
-- The formulas are the WoWSims Forever engine's (github.com/wowsims/forever, sim/core/target.go
-- newAttackTableHand, spell_outcome.go, spell_result.go, character_sheet.go meleeCritCapProto),
-- which differ from original Classic: no hit suppression (8% hit vs a level 63 boss, not 9%),
-- expertise, and skill above the maximum not lowering parry, glancing or crit suppression.
-- All percentages are in percent (8 means 8%).
local _, ns = ...

local Combat = {}
ns.Combat = Combat

local function Clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- How many levels above the player the target counts as: at most 3, so a skull or anything above
-- level 63 counts as a level 63 boss. Below the player it goes negative.
function Combat.LevelDiff(playerLevel, targetLevel)
	return math.min(targetLevel - playerLevel, 3)
end

-- A raid boss's level: what the readout measures against when there's no hostile target.
Combat.BOSS_LEVEL = 63

-- The target's level for the sums: its own if it's a hostile unit with a plain level, else a raid
-- boss. Skulls (-1) and anything above 63 count as a raid boss.
function Combat.TargetLevel(_, targetLevel)
	if type(targetLevel) ~= "number" or targetLevel <= 0 then return Combat.BOSS_LEVEL end
	return math.min(targetLevel, Combat.BOSS_LEVEL)
end

-- One hand's attack table against a target, before the player's hit and expertise.
--   playerLevel, targetLevel: levels; skill: the hand's weapon skill (rank + modifier).
-- Returns base miss, dodge, parry, block, glance chance, the glancing damage range (min, max as
-- fractions of a normal hit) and the skill part of crit suppression.
function Combat.Hand(playerLevel, targetLevel, skill)
	local d = Combat.LevelDiff(playerLevel, targetLevel)
	local bonus = skill - 5 * playerLevel           -- skill above the level's maximum (negative if under)
	local sd = 5 * d - bonus                        -- the target's defense less the skill
	local bsd = 5 * d - math.min(bonus, 0)          -- the same, counting skill only up to the maximum
	local t = {
		dodge = 5 + 0.1 * sd,
		block = math.min(5, 5 + 0.1 * sd),
		glance = Clamp(10 + 2 * bsd, 0, 100),
		glanceMin = Clamp(1.3 - 0.05 * sd, 0.01, 0.91),
		glanceMax = Clamp(1.2 - 0.03 * sd, 0.2, 0.99),
	}
	t.miss = sd > 10 and (5 + 0.2 * sd) or (5 + 0.1 * sd)
	t.parry = bsd > 10 and (5 + 0.6 * bsd) or (5 + 0.1 * bsd)
	t.suppression = bsd > 0 and (0.2 * bsd) or (0.04 * bsd)
	return t
end

-- Crit lost to a level 63+ boss's aura, on top of the skill part. WoWSims counts it only as far as
-- the player has crit beyond class base and Agility; leStats assumes the full 1.8 (any raider has
-- that much from gear and buffs).
function Combat.AuraSuppression(playerLevel, targetLevel)
	return Combat.LevelDiff(playerLevel, targetLevel) >= 3 and 1.8 or 0
end

-- The melee picture for the main hand against the target.
--   o = { playerLevel, targetLevel, skill, hit, expertise, crit, dualWield, front, glance }
--   glance: the game's own glancing chance (percent) when it gave one, else the formula's.
-- Returns a table with:
--   hitCap: hit that removes misses on specials; whiteCap: the same for white swings (dual-wield);
--   missLeft, whiteMissLeft, dodgeLeft, parryLeft (front only, else 0), block (front only, else 0),
--   glance, suppression (skill + aura), critCap, critHeadroom (cap - crit, negative = wasted),
--   dodgeCap (expertise that removes dodges), parryCap (removes parries, front only), and the
--   glancing damage range.
function Combat.Melee(o)
	local hand = Combat.Hand(o.playerLevel, o.targetLevel, o.skill)
	local hit, expertise = o.hit or 0, o.expertise or 0
	local r = {
		hitCap = math.max(0, hand.miss),
		whiteCap = math.max(0, hand.miss) + (o.dualWield and 19 or 0),
		dodgeCap = math.max(0, hand.dodge),
		parryCap = math.max(0, hand.parry),
		glance = o.glance or hand.glance,
		glanceMin = hand.glanceMin, glanceMax = hand.glanceMax,
		suppression = hand.suppression + Combat.AuraSuppression(o.playerLevel, o.targetLevel),
	}
	r.missLeft = math.max(0, hand.miss - hit)
	r.whiteMissLeft = math.max(0, hand.miss - hit + (o.dualWield and 19 or 0))
	r.dodgeLeft = math.max(0, hand.dodge - expertise)
	r.parryLeft = o.front and math.max(0, hand.parry - expertise) or 0
	r.block = o.front and math.max(0, hand.block) or 0
	r.critCap = 100 - r.glance - r.whiteMissLeft - r.dodgeLeft - r.parryLeft - r.block + r.suppression
	if o.crit then r.critHeadroom = r.critCap - o.crit end
	return r
end

-- Spell miss against a target, before the player's spell hit: 4% at the same level, a point per
-- level either side (never below 0), and 17% against a level 63 boss: no 1% that can't be removed
-- (WoWSims target.go spellMissChance).
function Combat.SpellMiss(playerLevel, targetLevel)
	local d = Combat.LevelDiff(playerLevel, targetLevel)
	if d >= 3 then return 17 end
	return math.max(0, 4 + d)
end

-- A target attacking the player from the front (a tank's view).
--   o = { playerLevel, attackerLevel, defense (rank + modifier), dodge, parry, block }, with dodge,
--   parry and block as the character sheet gives them (0 when the player can't parry or block).
-- As Forever's sheet (PaperDollFrameStats.lua, GetEnemyCritChance and the rest) and WoWSims
-- (target.go, unit.go): the attacker's weapon skill is 5 per level; each point of it over the
-- player's Defense is 0.04% more crit and 0.04% less miss; each level above the player takes 0.2
-- off dodge, parry and block; a boss three levels up crushes 15% of the time.
-- Returns crit, miss, dodge, parry, block, avoidance (miss + dodge + parry + block), crush,
-- noCrit (the Defense at which it can't crit) and uncrushable (the avoidance at which crits and
-- crushing blows are off the table: they come after it, in that order).
function Combat.Defender(o)
	local d = Combat.LevelDiff(o.playerLevel, o.attackerLevel)
	local attackerSkill = 5 * (o.playerLevel + d)
	local function Less(v) return (v and v > 0) and math.max(0, v - 0.2 * d) or 0 end
	local r = {
		crit = Clamp(5 + 0.04 * (attackerSkill - o.defense), 0, 100),
		miss = Clamp(5 - 0.04 * (attackerSkill - o.defense), 0, 100),
		dodge = Less(o.dodge), parry = Less(o.parry), block = Less(o.block),
		crush = d >= 3 and 15 or 0,
		noCrit = attackerSkill + 125, -- 5% / 0.04 per point
	}
	r.avoidance = r.miss + r.dodge + r.parry + r.block
	r.uncrushable = 100 - r.crit
	return r
end
