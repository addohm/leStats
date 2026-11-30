-- leStats: settings, events and slash commands. Settings are per character (leStatsCharDB, ns.db).
-- Everything that changes a stat arrives as an event; they're gathered into one update on the
-- next frame, however many arrive at once, so a gear swap or a buff never costs more than one.
local ADDON, ns = ...

-- The saved settings' layout. Bump it when a later version moves or renames a setting, and carry
-- the old one over in Migrate.
local SCHEMA = 1

local DEFAULTS = {
	version = SCHEMA,
	loginMessage = true, -- the one line in chat at login: the version and build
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
	-- Nothing has moved yet. Each change goes here as: if db.version < N then ... end
	db.version = SCHEMA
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
	"UNIT_AURA",
}
local EVENTS = {
	"COMBAT_RATING_UPDATE", "SPELL_POWER_CHANGED", "PLAYER_DAMAGE_DONE_MODS", "PLAYER_EQUIPMENT_CHANGED",
	"SKILL_LINES_CHANGED", "PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD",
	"ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
	-- Talents and dual spec: which spec's profile applies.
	"TRAIT_CONFIG_UPDATED", "ACTIVE_COMBAT_CONFIG_CHANGED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED",
	"ACTIVE_TALENT_GROUP_CHANGED",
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
		if ns.db.loginMessage then ns.Print(ns.Version(true) .. " loaded. /lestats help lists the commands.") end
		ns.Soon()
	else
		ns.Soon()
	end
end

-- Slash commands -------------------------------------------------------------------------------

local function Help()
	ns.Print(ns.Version(true))
	ns.Print("/lestats help - this list")
	ns.Print("/lestats status - what leStats sees")
	ns.Print("/lestats perf - what leStats' work has cost since login (or /lestats perf reset)")
end

local function Status()
	ns.Print(ns.Version(true))
	local _, class = UnitClass("player")
	ns.Print("Class: " .. tostring(class) .. ", level " .. tostring(ns.Num(UnitLevel("player")) or "?"))
	for i, line in ipairs(ns.Melee.Report()) do
		if i == 1 then ns.Print(line) else print(line) end
	end
	if #ns.missingEvents > 0 then
		ns.Print("Events the client refused: " .. table.concat(ns.missingEvents, ", "))
	end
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
	if cmd == "" or cmd == "help" then
		Help()
	elseif cmd == "status" then
		Status()
	elseif cmd == "perf" then
		Perf(rest)
	else
		ns.Print("unknown command '" .. cmd .. "'. /lestats help lists the commands.")
	end
end
