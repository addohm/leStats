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
	"UNIT_MAXHEALTH", "UNIT_MAXPOWER",
}) do KNOWN_EVENTS[e] = true end

local function Permissive(t)
	return setmetatable(t, { __index = function(_, k)
		if type(k) == "string" and k:match("^%u") then return function() return nil end end
	end })
end

-- Font strings and textures: they keep what they're given, so tests can look.
local function Region(kind)
	local r = Permissive({ kind = kind, shown = true, points = {}, alpha = 1 })
	function r:Show() self.shown = true end
	function r:Hide() self.shown = false end
	function r:SetShown(v) self.shown = v and true or false end
	function r:IsShown() return self.shown end
	function r:SetText(t) self.text = t end
	function r:GetText() return self.text end
	function r:SetTextColor(red, green, blue) self.color = { red, green, blue } end
	function r:SetVertexColor(red, green, blue) self.vertex = { red, green, blue } end
	function r:SetAlpha(a) self.alpha = a end
	function r:GetAlpha() return self.alpha end
	function r:SetPoint(...) table.insert(self.points, { ... }) end
	function r:ClearAllPoints() self.points = {} end
	function r:SetFont(font, size, flags) self.font = { font, size, flags } end
	-- About 6 pixels a character, colour codes left out.
	function r:GetStringWidth() return #((self.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6 end
	return r
end

-- An animation group plays at once: OnFinished runs as soon as Play is called.
local function AnimationGroup()
	local g = Permissive({ scripts = {} })
	function g:CreateAnimation()
		local a = Permissive({})
		function a:SetFromAlpha(v) self.from = v end
		function a:SetToAlpha(v) self.to = v end
		self.anim = a
		return a
	end
	function g:SetScript(event, fn) self.scripts[event] = fn end
	function g:Play()
		M.played = (M.played or 0) + 1
		if self.scripts.OnFinished then self.scripts.OnFinished(self) end
	end
	return g
end

M.left, M.top = 100.4, 699.6 -- where a dragged frame ends up (GetLeft, GetTop)

local function NewFrame(kind, name, parent)
	local f = { kind = kind, name = name, parent = parent, shown = true, scripts = {}, events = {}, points = {},
		alpha = 1, scale = 1, w = 0, h = 0, mouse = false }
	function f:SetAlpha(a) self.alpha = a end
	function f:GetAlpha() return self.alpha end
	function f:SetScale(v) self.scale = v end
	function f:GetScale() return self.scale end
	function f:SetSize(w, h) self.w, self.h = w, h end
	function f:GetWidth() return self.w end
	function f:GetHeight() return self.h end
	function f:SetPoint(...) table.insert(self.points, { ... }) end
	function f:ClearAllPoints() self.points = {} end
	function f:GetPoint(i) local p = self.points[i or 1] or {} return p[1], p[2], p[3], p[4], p[5] end
	-- EnableMouse turns both on or off; a frame can also take the mouse's movement without its
	-- clicks (clicks then go through to whatever is under it).
	function f:EnableMouse(v) self.mouse, self.motion = v and true or false, v and true or false end
	function f:IsMouseEnabled() return self.mouse end
	function f:SetMouseClickEnabled(v) self.mouse = v and true or false end
	function f:SetMouseMotionEnabled(v) self.motion = v and true or false end
	function f:IsMouseMotionEnabled() return self.motion end
	function f:StartMoving() self.dragging = true end
	function f:StopMovingOrSizing() self.dragging = false end
	function f:GetLeft() return M.left end
	function f:GetTop() return M.top end
	function f:SetShown(v) if v then self:Show() else self:Hide() end end
	-- Check buttons and buttons keep what they're given.
	function f:SetChecked(v) self.checked = v and true or false end
	function f:GetChecked() return self.checked end
	function f:SetEnabled(v) self.disabled = not v end
	function f:IsEnabled() return not self.disabled end
	function f:SetText(t) self.text = t end
	function f:GetText() return self.text end
	function f:GetParent() return self.parent end
	function f:SetParent(p) self.parent = p end
	function f:CreateFontString() return Region("FontString") end
	function f:CreateTexture() return Region("Texture") end
	function f:CreateAnimationGroup() return AnimationGroup() end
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
-- What the options window and the minimap button use.
Minimap = NewFrame("Frame", "Minimap")
Minimap:SetSize(140, 140)
SettingsPanel = NewFrame("Frame", "SettingsPanel")
GameMenuFrame = NewFrame("Frame", "GameMenuFrame")
UISpecialFrames = {}
tinsert = table.insert
function GetCursorPosition() return 0, 0 end
function GetMinimapShape() return "ROUND" end
function HideUIPanel(f) f:Hide() end
function GameTooltip_Hide() GameTooltip:Hide() end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
C_ClassColor = { GetClassColor = function(class) return RAID_CLASS_COLORS[class] end }
-- The Options > AddOns list: WM.settingsPanel is the panel leStats registers.
Settings = {
	RegisterCanvasLayoutCategory = function(panel, name) M.settingsPanel = panel return { name = name } end,
	RegisterAddOnCategory = function(category) M.settingsCategory = category end,
}
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
-- The tooltip keeps what it's given: WM.tip.owner, and WM.tip.lines = { { left, right, leftRGB, rightRGB } }.
M.tip = { lines = {} }
function GameTooltip:SetOwner(owner) M.tip = { owner = owner, lines = {}, shown = false } end
function GameTooltip:AddLine(text, r, g, b) table.insert(M.tip.lines, { text, nil, { r, g, b } }) end
function GameTooltip:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
	table.insert(M.tip.lines, { left, right, { lr, lg, lb }, { rr, rg, rb } })
end
function GameTooltip:Show() M.tip.shown = true end
function GameTooltip:Hide() M.tip.shown = false end
function GameTooltip:IsOwned(f) return M.tip.owner == f and M.tip.shown end
SlashCmdList = {}
StaticPopupDialogs = {}
function StaticPopup_Show(name) M.popup = name end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
M.combat = false -- UnitAffectingCombat("player")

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
function UnitAffectingCombat() return M.combat end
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
function GetCombatRatingBonus(cr)
	if cr == CR_HIT_MELEE then return M.stats.hitRating end
	if cr == CR_HIT_RANGED then return M.ranged.hitRating end
	if cr == CR_HIT_SPELL then return M.spell.hitRating end
	return 0
end
-- Ranged, spell and tank stats, as the character sheet reads them; any value may be WM.SECRET.
M.ranged = { hitRating = 0, hitMod = 0, crit = 5, ap = { 1000, 0, 0 }, haste = 0, quiver = 0 }
M.spell = { hitRating = 0, hitMod = 0, crit = 5, damage = { 0, 0, 0, 0, 0, 0, 0 }, pen = 0, haste = 0, meleeHaste = 0,
	healing = 0, regen = { 1, 0.5 }, spirit = 100, intellect = 100, mana = 3000 }
M.tank = { defense = { 300, 0 }, dodge = 5, parry = 5, block = 0, shield = false, blockValue = 0, armor = 2000, health = 4000 }
function GetRangedHitModifier() return M.ranged.hitMod end
function GetRangedCritChance() return M.ranged.crit end
function UnitRangedAttackPower() return M.ranged.ap[1], M.ranged.ap[2], M.ranged.ap[3] end
function GetRangedHaste() return M.ranged.haste, M.ranged.quiver end
function GetSpellHitModifier() return M.spell.hitMod end
function GetSpellCritChance() return M.spell.crit end
function GetSpellBonusDamage(school) return M.spell.damage[school] end
function GetSpellPenetration() return M.spell.pen end
function UnitSpellHaste() return M.spell.haste end
function GetMeleeHaste() return M.spell.meleeHaste end
function GetSpellBonusHealing() return M.spell.healing end
function GetManaRegen() return M.spell.regen[1], M.spell.regen[2] end
function UnitStat(_, i)
	local v = (i == 5 and M.spell.spirit) or (i == 4 and M.spell.intellect) or 50
	return v, v, 0, 0
end
function UnitPowerMax(_, power) if power == 0 then return M.spell.mana end return 100 end
function UnitDefenseSkill() return M.tank.defense[1], M.tank.defense[2] end
function GetDodgeChance() return M.tank.dodge end
function GetParryChance() return M.tank.parry end
function GetBlockChance() return M.tank.block end
function GetShieldBlock() return M.tank.blockValue end
function UnitArmor() return M.tank.armor, M.tank.armor, M.tank.armor, 0 end
function UnitHealthMax() return M.tank.health end
-- The classic armor sum, so tests can see which attacker level was asked about.
C_PaperDollInfo = {
	OffhandHasShield = function() return M.tank.shield end,
	GetArmorEffectiveness = function(armor, level) return armor / (armor + 400 + 85 * level) end,
}
function GetHitModifier() return M.stats.hitMod end
function GetCritChance() return M.stats.crit end
function GetExpertise() return M.stats.expertise, M.stats.expertise, 0 end
function UnitAttackPower() return M.stats.ap[1], M.stats.ap[2], M.stats.ap[3] end
function UnitDamage() return 100, 150, 0, 0, 0, 0, M.stats.damage end
function IsDualWielding() return M.stats.dualWield end
function GetInventoryItemID(_, slot) return M.slots[slot] end
function GetShapeshiftForm() return M.form end
function GetShapeshiftFormID() return M.formID end
function GetGlancingBlowChance() return M.glance end
C_Item = {
	GetItemInfoInstant = function(id)
		local it = M.items[id]
		if it then return id, "Weapon", "", "INVTYPE_WEAPON", 0, it[1], it[2] end
	end,
}
C_SkillInfo = { GetSkillLineInfoByID = function(id) return M.skillLines[id] end }
-- Talents, as Forever's talent frame reads them: one config with one tree, whose three groups are
-- the class's trees. WM.talents: points spent in each, in the frame's order; WM.configID nil: the
-- talents aren't loaded yet. The groups come back out of order: their orderIndex sorts them.
M.talents = { 0, 0, 0 }
M.treeNames = { "Arms", "Fury", "Protection" }
M.configID = 7
M.formID = nil -- GetShapeshiftFormID: nil with no form, 8 in Dire Bear Form
local GROUPS = { 101, 102, 103 }
C_ClassTalents = { GetActiveConfigID = function() return M.configID end }
C_SpecializationInfo = {
	GetActiveSpecGroup = function() return 1 end,
	GetCombatConfigIDForSpecGroup = function() return M.configID end,
}
C_Traits = {
	GetConfigInfo = function(id) if id == M.configID then return { ID = id, treeIDs = { 900 } } end end,
	GetGroupDisplayInfoByTreeID = function(treeID)
		if treeID ~= 900 then return {} end
		local out = {}
		for _, i in ipairs({ 3, 1, 2 }) do
			out[#out + 1] = { groupID = GROUPS[i], treeID = 900, orderIndex = i - 1, displayName = M.treeNames[i], icon = 0 }
		end
		return out
	end,
	GetGroupCurrencyInfo = function(configID, ids)
		local out = {}
		for _, id in ipairs(ids) do
			for i, g in ipairs(GROUPS) do
				if g == id then
					out[#out + 1] = { traitNodeGroupID = id, currencyInfos = { { traitCurrencyID = 1, quantity = 0, spent = M.talents[i] } } }
				end
			end
		end
		return out
	end,
}
function GetBuildInfo() return "1.60.1", "71139", "Nov 25 2026", 16001 end
C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and M.version or nil end }


-- A menu as Blizzard's MenuUtil hands a generator: titles, buttons (and their submenus).
function M.Menu()
	local function Node(text)
		local n = { text = text, children = {}, titles = {} }
		function n:CreateButton(t, onClick)
			local c = Node(t)
			c.onClick = onClick
			table.insert(self.children, c)
			return c
		end
		function n:CreateTitle(t) table.insert(self.titles, t) end
		function n:CreateDivider() end
		return n
	end
	return Node("root")
end

-- MenuUtil's context menu: built at once into WM.contextMenu.
MenuUtil = {
	CreateContextMenu = function(owner, generator)
		M.contextMenu = M.Menu()
		generator(owner, M.contextMenu)
	end,
}

return M
