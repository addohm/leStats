-- A small fake WoW client for leStats' tests: frames that accept any method call, events (only the
-- ones Forever's API documentation lists, as the real client refuses others), unit events filtered
-- by unit, timers, chat, and secret values. Tests fire events with WM.Fire and run the next frame's
-- work with WM.RunTimers.
local M = { printed = {}, frames = {}, timers = {}, version = "0.0.0", class = "WARRIOR", level = 60 }

-- A secret value: a userdata that errors on tostring, concatenation, comparison, arithmetic and
-- indexing, so code that touches one without asking issecretvalue fails a test.
local SECRET = newproxy(true)
do
	local mt = getmetatable(SECRET)
	local function refuse() error("used a secret value", 2) end
	for _, k in ipairs({ "__tostring", "__concat", "__eq", "__lt", "__le", "__add", "__sub", "__mul", "__div",
		"__unm", "__index", "__newindex", "__call", "__len" }) do
		mt[k] = refuse
	end
end
M.SECRET = SECRET
function issecretvalue(v) return rawequal(v, SECRET) end

-- The events leStats may register: each is in Forever's generated API documentation
-- (Gethe/wow-ui-source, branch forever, 1.60.1 build 71139).
local KNOWN_EVENTS = {}
for _, e in ipairs({
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UNIT_STATS", "UNIT_ATTACK_POWER",
	"UNIT_RANGED_ATTACK_POWER", "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK_SPEED", "UNIT_SPELL_HASTE",
	"UNIT_ATTACK", "UNIT_RESISTANCES", "UNIT_INVENTORY_CHANGED", "UNIT_AURA", "UNIT_LEVEL",
	"COMBAT_RATING_UPDATE", "SPELL_POWER_CHANGED", "PLAYER_DAMAGE_DONE_MODS", "PLAYER_EQUIPMENT_CHANGED",
	"SKILL_LINES_CHANGED", "PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "ADDON_RESTRICTION_STATE_CHANGED",
	"PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED",
	"PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "MASTERY_UPDATE",
}) do KNOWN_EVENTS[e] = true end

local function Permissive(t)
	return setmetatable(t, { __index = function(_, k)
		if type(k) == "string" and k:match("^%u") then return function() return nil end end
	end })
end

local function NewFrame(kind, name, parent)
	local f = { kind = kind, name = name, parent = parent, shown = true, scripts = {}, events = {} }
	function f:SetScript(event, fn) self.scripts[event] = fn end
	function f:GetScript(event) return self.scripts[event] end
	function f:RegisterEvent(e)
		if not KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. tostring(e) .. "\"") end
		self.events[e] = true
	end
	-- Unit events: only for the units given.
	function f:RegisterUnitEvent(e, ...)
		if not KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. tostring(e) .. "\"") end
		local units = {}
		for i = 1, select("#", ...) do units[select(i, ...)] = true end
		self.events[e] = units
	end
	function f:UnregisterEvent(e) self.events[e] = nil end
	function f:Show() self.shown = true end
	function f:Hide() self.shown = false end
	function f:IsShown() return self.shown end
	table.insert(M.frames, f)
	if name then _G[name] = f end
	return Permissive(f)
end
M.NewFrame = NewFrame

function CreateFrame(kind, name, parent) return NewFrame(kind, name, parent) end
UIParent = NewFrame("Frame", "UIParent")
SlashCmdList = {}

-- Fires an event at every frame that registered it. A unit event reaches a frame only when its
-- first argument is one of the units the frame asked for.
function M.Fire(event, ...)
	local unit = ...
	for _, f in ipairs(M.frames) do
		local reg = f.events[event]
		if reg and f.scripts.OnEvent and (reg == true or reg[unit]) then f.scripts.OnEvent(f, event, ...) end
	end
end

-- Timers run when the test calls WM.RunTimers (C_Timer.After(0), the next frame, and longer alike).
C_Timer = { After = function(_, fn) table.insert(M.timers, fn) end }
function M.RunTimers()
	for _ = 1, 1000 do
		local list = M.timers
		M.timers = {}
		if #list == 0 then return end
		for _, fn in ipairs(list) do fn() end
	end
end

print = function(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
	table.insert(M.printed, table.concat(parts, " "))
end
-- True if a line printed since the last WM.ClearPrinted matches the Lua pattern.
function M.Printed(pattern)
	for _, line in ipairs(M.printed) do
		if line:find(pattern) then return true end
	end
	return false
end
function M.ClearPrinted() M.printed = {} end

function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function debugprofilestop() return os.clock() * 1000 end
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
function UnitClass(unit) if unit == "player" then return M.class:sub(1, 1) .. M.class:sub(2):lower(), M.class end end

-- The target: nil for none, else { level, hostile }.
M.target = nil
function UnitExists(unit) return unit == "player" or (unit == "target" and M.target ~= nil) end
function UnitCanAttack(_, unit) return unit == "target" and M.target ~= nil and M.target.hostile == true end
function UnitLevel(unit)
	if unit == "player" then return M.level end
	if unit == "target" and M.target then return M.target.level end
	return 0
end

-- The player's melee stats, as the character sheet reads them. Tests change WM.stats; any value
-- may be WM.SECRET.
M.stats = { hitRating = 0, hitMod = 0, crit = 5, expertise = 0, ap = { 1000, 0, 0 }, damage = 1, dualWield = false }
M.slots = {}      -- inventory slot -> itemID
M.items = {}      -- itemID -> { classID, subclassID }
M.skillLines = {} -- skill line ID -> { name, rank, modifier, maxRank }
M.form = 0        -- GetShapeshiftForm
M.glance = nil    -- what GetGlancingBlowChance returns (a fraction); nil: the game gave nothing
CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL = 6, 7, 8
INVSLOT_MAINHAND, INVSLOT_OFFHAND, INVSLOT_RANGED = 16, 17, 18
Enum = {
	ItemClass = { Weapon = 2, Armor = 4 },
	ItemWeaponSubclass = { Axe1H = 0, Axe2H = 1, Bows = 2, Guns = 3, Mace1H = 4, Mace2H = 5, Polearm = 6,
		Sword1H = 7, Sword2H = 8, Warglaive = 9, Staff = 10, Unarmed = 13, Generic = 14, Dagger = 15,
		Thrown = 16, Crossbow = 18, Wand = 19, Fishingpole = 20 },
}
function GetCombatRatingBonus(cr) if cr == CR_HIT_MELEE then return M.stats.hitRating end return 0 end
function GetHitModifier() return M.stats.hitMod end
function GetCritChance() return M.stats.crit end
function GetExpertise() return M.stats.expertise, M.stats.expertise, 0 end
function UnitAttackPower() return M.stats.ap[1], M.stats.ap[2], M.stats.ap[3] end
function UnitDamage() return 100, 150, 0, 0, 0, 0, M.stats.damage end
function IsDualWielding() return M.stats.dualWield end
function GetInventoryItemID(_, slot) return M.slots[slot] end
function GetShapeshiftForm() return M.form end
function GetGlancingBlowChance() return M.glance end
C_Item = {
	GetItemInfoInstant = function(id)
		local it = M.items[id]
		if it then return id, "Weapon", "", "INVTYPE_WEAPON", 0, it[1], it[2] end
	end,
}
C_SkillInfo = { GetSkillLineInfoByID = function(id) return M.skillLines[id] end }
function GetBuildInfo() return "1.60.1", "71139", "Nov 25 2026", 16001 end
C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and M.version or nil end }

return M
