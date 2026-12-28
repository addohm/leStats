-- leStats: settings, events and slash commands. Settings are per character (leStatsCharDB, ns.db).
-- Everything that changes a stat arrives as an event; they're gathered into one update on the
-- next frame, however many arrive at once, so a gear swap or a buff never costs more than one.
local ADDON, ns = ...

-- The icon for the window, the minimap button and the AddOns list (art/make_logo.py draws it).
ns.ICON = "Interface\\AddOns\\leStats\\Media\\Icon"

-- The saved settings' layout. Bump it when a later version moves or renames a setting, and carry
-- the old one over in Migrate.
local SCHEMA = 3

local DEFAULTS = {
	version = SCHEMA,
	enabled = true,      -- off: no readout and nothing updated, for this character
	loginMessage = true, -- the one line in chat at login: the version and build
	-- The readout (UI/Readout.lua)
	locked = true,       -- click-through; unlock to drag it
	position = nil,      -- { x, y, "TOP" }: its top centre, from the screen's bottom left (before 0.9.1: { x, y }, its
	                     -- top left corner, converted on the first draw: UI/Readout.lua)
	scale = 1,           -- 0.6 to 1.6
	fontSize = 11,
	outline = true,      -- a thin outline on the text; false: a shadow
	background = true,   -- a subtle dark panel behind it
	dots = false,        -- a small status dot before each value instead of coloured values
	amber = 1,           -- a stat this close to its target (in %) is amber, not red; 0: never
	compact = true,      -- one line; false: the block
	fadeAlpha = 0.4,     -- its opacity out of combat with no hostile target
	fadeHide = false,    -- hide it then instead
	show = { critCap = false }, -- the crit cap beside crit (the Readout tab)
	shown = {},          -- per profile key, per line key: true turns on a line that's off by default (the attack
	                     -- table), false hides one that's on (the Lines tab's show boxes)
	added = {},          -- per profile key: the line keys the player added to it, beyond its guide's
	profile = nil,       -- a profile pinned with /lestats profile; nil: the talents choose (Profiles.lua)
	order = {},          -- per profile key: its line keys in the player's order (the Lines tab); none: the guide's
	advanced = false,    -- advanced mode: the Targets tab, and the player's own targets in use
	tuned = {},          -- per profile key, per line key: the player's own target, vs a level 63 boss
	tooltips = true,     -- hovering a stat shows its tooltip (clicks still go through)
	tooltipLowest = 60,  -- the tooltips list each level from 63 down to this one
	-- The options window (UI/Window.lua, UI/Pages.lua) and the minimap button (UI/Minimap.lua)
	classColour = false, -- the window's edge and selection in the class colour instead of gold
	minimap = { angle = 175, hide = false }, -- where the button sits round the minimap
	window = { tab = "general" },            -- the window's tab, and its size and place once moved
}
ns.DEFAULTS = DEFAULTS

local function CopyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			dst[k] = type(v) == "table" and CopyDefaults({}, v) or v
		elseif type(v) == "table" and type(dst[k]) == "table" then
			CopyDefaults(dst[k], v)
		end
	end
	return dst
end
ns.CopyDefaults = CopyDefaults

-- Settings saved by an older version: move them to where this one keeps them.
local function Migrate(db)
	if type(db.version) ~= "number" then db.version = 0 end
	-- Each change goes here as: if db.version < N then ... end
	if db.version < 2 then
		-- 0.3.1: compact became the default (the block was before).
		db.compact = true
	end
	if db.version < 3 then
		-- 1.1.0: which lines show is chosen per spec; before, one choice (db.show[line key]) served
		-- every spec. Each of the class's specs starts from the old choices.
		local moved = {}
		for key, v in pairs(db.show or {}) do
			if key ~= "critCap" then moved[key] = v end
		end
		if next(moved) then
			local _, class = UnitClass("player")
			for key, p in pairs(ns.Guides.profiles) do
				if not class or p.class == class then
					local t = db.shown[key] or {}
					for k, v in pairs(moved) do
						if t[k] == nil then t[k] = v end
					end
					db.shown[key] = t
				end
			end
		end
		for key in pairs(moved) do db.show[key] = nil end
	end
	db.version = SCHEMA
end
ns.Migrate = Migrate

-- Combat ------------------------------------------------------------------------------------------

-- Whether the player is in combat. InCombatLockdown is still false while PLAYER_REGEN_DISABLED is
-- being handled, so the event's own flag and UnitAffectingCombat count too.
ns.inCombat = false
function ns.InCombat()
	if ns.inCombat or InCombatLockdown() then return true end
	local v = UnitAffectingCombat("player")
	return not ns.IsSecret(v) and v == true
end

-- Moving the readout and changing settings wait until combat ends. Runs fn now out of combat;
-- in combat, says so and runs it when combat ends.
local afterCombat = {}
function ns.AfterCombat(what, fn)
	if not ns.InCombat() then
		fn()
		return
	end
	afterCombat[#afterCombat + 1] = fn
	ns.Print(what .. " when combat ends.")
end

-- Whether leStats is on for this character.
function ns.Enabled()
	return ns.db ~= nil and ns.db.enabled ~= false
end

-- Applies the settings everywhere: the readout, the minimap button, the window, then a new update.
function ns.Refresh()
	ns.Profile.Invalidate()
	ns.Readout.Apply()
	ns.Minimap.Apply()
	ns.Theme.Apply()
	ns.Window.Refresh()
	ns.Soon()
end

-- A change of settings (from the options window): made now out of combat, else when combat ends,
-- then applied everywhere.
function ns.Set(fn)
	ns.AfterCombat("leStats will make that change", function()
		fn()
		ns.Refresh()
	end)
end

-- The Options > AddOns entry's Enable box.
function ns.SetEnabled(on)
	ns.Set(function() ns.db.enabled = on and true or false end)
end

-- Locks or unlocks the readout (after combat), saying so.
function ns.SetLocked(locked)
	ns.AfterCombat("leStats will " .. (locked and "lock" or "unlock") .. " the readout", function()
		ns.Readout.SetLocked(locked)
		ns.Window.Refresh()
		ns.Print(locked and "the readout is locked: clicks go through it." or "drag the readout where you want it, then /lestats lock.")
	end)
end

function ns.ToggleLock()
	ns.SetLocked(not ns.db.locked)
end

function ns.Print(msg)
	print("|cffffd100leStats|r: " .. msg)
end

-- The version, and with withBuild the build too. The build is for chat only (the login line and
-- /lestats help); any window shows the version alone.
function ns.Version(withBuild)
	local v = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"
	return "v" .. v .. (withBuild and ns.build and (" build " .. ns.build) or "")
end

-- Updating ------------------------------------------------------------------------------------

-- What runs on each update: the stat readers and the readout register here as they're built.
local updaters = {}
function ns.OnUpdate(name, fn)
	updaters[#updaters + 1] = { name = name, fn = fn }
end

local queued = false
local function RunUpdate()
	queued = false
	for _, u in ipairs(updaters) do ns.Timed(u.name, u.fn) end
end

-- Asks for an update on the next frame. Many events arrive together (a gear swap fires several):
-- they all share that one update.
function ns.Soon()
	if queued then return end
	queued = true
	C_Timer.After(0, RunUpdate)
end

-- Events ----------------------------------------------------------------------------------------

-- The player's own stats and the target: any of these can change what the readout shows.
local PLAYER_EVENTS = {
	"UNIT_STATS", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER", "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE",
	"UNIT_ATTACK_SPEED", "UNIT_SPELL_HASTE", "UNIT_ATTACK", "UNIT_RESISTANCES", "UNIT_INVENTORY_CHANGED",
	"UNIT_AURA", "UNIT_MAXHEALTH", "UNIT_MAXPOWER",
}
local EVENTS = {
	"COMBAT_RATING_UPDATE", "SPELL_POWER_CHANGED", "PLAYER_DAMAGE_DONE_MODS", "PLAYER_EQUIPMENT_CHANGED",
	"SKILL_LINES_CHANGED", "PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD",
	"ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	-- Talents and dual spec: which spec's profile applies.
	"TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED",
	"ACTIVE_TALENT_GROUP_CHANGED",
}

-- Events after which the profile is worked out again: talents, dual spec, druid forms.
local PROFILE_EVENTS = {
	TRAIT_CONFIG_UPDATED = true, ACTIVE_COMBAT_CONFIG_CHANGED = true, PLAYER_TALENT_UPDATE = true,
	CHARACTER_POINTS_CHANGED = true, ACTIVE_TALENT_GROUP_CHANGED = true, UPDATE_SHAPESHIFT_FORM = true,
	PLAYER_ENTERING_WORLD = true,
}

-- Events the client refused to register (none expected: each is in Forever's API documentation),
-- listed by /lestats status rather than stopping the addon.
ns.missingEvents = {}

local events = CreateFrame("Frame")
local function Register(event, ...)
	local ok
	if select("#", ...) > 0 then
		ok = pcall(events.RegisterUnitEvent, events, event, ...)
	else
		ok = pcall(events.RegisterEvent, events, event)
	end
	if not ok then ns.missingEvents[#ns.missingEvents + 1] = event end
end
Register("ADDON_LOADED")
Register("PLAYER_LOGIN")
for _, e in ipairs(PLAYER_EVENTS) do Register(e, "player") end
Register("UNIT_LEVEL", "player", "target")
for _, e in ipairs(EVENTS) do Register(e) end

local OnEvent
events:SetScript("OnEvent", function(_, event, arg) ns.Timed(event, OnEvent, event, arg) end)
function OnEvent(event, arg)
	if event == "ADDON_LOADED" then
		if arg ~= ADDON then return end
		leStatsCharDB = CopyDefaults(type(leStatsCharDB) == "table" and leStatsCharDB or {}, DEFAULTS)
		Migrate(leStatsCharDB)
		ns.db = leStatsCharDB
	elseif event == "PLAYER_LOGIN" then
		ns.inCombat = ns.InCombat()
		if ns.db.loginMessage then ns.Print(ns.Version(true) .. " loaded. /lestats for the options, /lestats help for the commands.") end
		ns.Readout.Init()
		ns.Minimap.Init()
		ns.Window.Register()
		ns.Soon()
	elseif event == "PLAYER_REGEN_DISABLED" then
		ns.inCombat = true
		ns.Readout.CombatStarted()
		ns.Soon()
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.inCombat = false
		local list = afterCombat
		afterCombat = {}
		for _, fn in ipairs(list) do fn() end
		ns.Soon()
	else
		if PROFILE_EVENTS[event] then ns.Profile.Invalidate() end
		ns.Soon()
	end
end

-- Slash commands -------------------------------------------------------------------------------

local function Help()
	ns.Print(ns.Version(true))
	ns.Print("/lestats - open or close the options window (/lestats general, readout, lines or targets opens a tab)")
	ns.Print("/lestats help - this list")
	ns.Print("/lestats on, off - turn leStats on or off for this character")
	ns.Print("/lestats minimap - show or hide the minimap button")
	ns.Print("/lestats unlock - drag the readout where you want it; /lestats lock when done")
	ns.Print("/lestats compact - switch between one line and the full block")
	ns.Print("/lestats test - sample values on the readout, to place and judge it (again: off)")
	ns.Print("/lestats profile - which spec's profile is in use; /lestats profile <name> pins one, auto follows the talents")
	ns.Print("/lestats reset - put the readout back in its place, and choose whether to reset the settings")
	ns.Print("/lestats status - what leStats sees")
	ns.Print("/lestats perf - what leStats' work has cost since login (or /lestats perf reset)")
end

-- Every setting back to its default, after asking.
StaticPopupDialogs.LESTATS_RESET = {
	text = "Reset every leStats setting for this character to its default?",
	button1 = rawget(_G, "YES") or "Yes",
	button2 = rawget(_G, "NO") or "No",
	OnAccept = function()
		ns.AfterCombat("leStats will reset its settings", function()
			leStatsCharDB = CopyDefaults({}, DEFAULTS)
			ns.db = leStatsCharDB
			ns.Window.Apply()
			ns.Refresh()
			ns.Print("settings reset.")
		end)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local function Reset()
	ns.AfterCombat("leStats will move the readout back", function()
		ns.Readout.ResetPosition()
		ns.Print("the readout is back in its place.")
		StaticPopup_Show("LESTATS_RESET")
	end)
end

local function Status()
	ns.Print(ns.Version(true))
	local _, class = UnitClass("player")
	ns.Print("Class: " .. tostring(class) .. ", level " .. tostring(ns.Num(UnitLevel("player")) or "?"))
	for _, report in ipairs({ ns.Profile.Report(), ns.Lines.Report() }) do
		for i, line in ipairs(report) do
			if i == 1 then ns.Print(line) else print(line) end
		end
	end
	if #ns.missingEvents > 0 then
		ns.Print("Events the client refused: " .. table.concat(ns.missingEvents, ", "))
	end
end

-- /lestats profile [name | auto]: which profile is in use, or pin one.
local function ProfileCommand(rest)
	if rest == "" then
		ns.Profile.Update()
		local names = {}
		for _, key in ipairs(ns.Profile.ForClass(select(2, UnitClass("player")))) do
			names[#names + 1] = ns.Guides.profiles[key].name
		end
		local p = ns.Profile.data
		ns.Print(p and ("profile: %s%s. Pin another with /lestats profile <name>: %s."):format(p.name,
			ns.Profile.pinned and " (pinned; /lestats profile auto follows the talents)" or " (from the talents)",
			table.concat(names, ", ")) or "no profiles for this class.")
		return
	end
	ns.AfterCombat("leStats will change the profile", function()
		local key, names = ns.Profile.Pin(rest)
		if key == "auto" then
			ns.Print("the profile follows the talents again.")
		elseif key then
			ns.Print("profile pinned: " .. ns.Guides.profiles[key].name .. ".")
		else
			ns.Print(("no single profile matches '%s'. This class has: %s."):format(rest, table.concat(names, ", ")))
			return
		end
		ns.Soon()
	end)
end

-- /lestats perf: each kind of work, slowest first: how many times, the worst and the average.
local function Perf(rest)
	if rest == "reset" then
		ns.ResetTimings()
		ns.Print("timings cleared.")
		return
	end
	local list = ns.Timings()
	if #list == 0 then
		ns.Print("nothing timed yet.")
		return
	end
	ns.Print("the slowest of leStats' work since login (or the last /lestats perf reset):")
	for i = 1, math.min(8, #list) do
		local t = list[i]
		ns.Print(("  %s: worst %.2f ms, %d times, %.3f ms on average"):format(t.name, t.worst, t.n, t.total / t.n))
	end
end

SLASH_LESTATS1 = "/lestats"
SlashCmdList.LESTATS = function(msg)
	local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
	cmd = cmd:lower()
	if cmd == "" then
		ns.Window.Toggle()
	elseif cmd == "general" or cmd == "readout" or cmd == "lines" then
		ns.Window.Show(cmd)
	elseif cmd == "targets" then
		if ns.db.advanced then
			ns.Window.Show("targets")
		else
			ns.Print("the Targets tab is for advanced mode: turn it on in the General tab.")
		end
	elseif cmd == "help" then
		Help()
	elseif cmd == "on" or cmd == "off" then
		ns.SetEnabled(cmd == "on")
		ns.Print(cmd == "on" and "on for this character." or "off for this character: /lestats on to turn it back on.")
	elseif cmd == "minimap" then
		ns.Set(function() ns.db.minimap.hide = not ns.db.minimap.hide end)
	elseif cmd == "lock" or cmd == "unlock" then
		ns.SetLocked(cmd == "lock")
	elseif cmd == "compact" then
		ns.Set(function()
			ns.db.compact = not ns.db.compact
			ns.Print(ns.db.compact and "compact: one line." or "the full block.")
		end)
	elseif cmd == "profile" then
		ProfileCommand(rest)
	elseif cmd == "test" then
		ns.Readout.SetTest(not ns.Readout.test)
		ns.Print(ns.Readout.test and "sample values on the readout; /lestats test again to end." or "sample values off.")
	elseif cmd == "reset" then
		Reset()
	elseif cmd == "status" then
		Status()
	elseif cmd == "perf" then
		Perf(rest)
	else
		ns.Print("unknown command '" .. cmd .. "'. /lestats help lists the commands.")
	end
end
