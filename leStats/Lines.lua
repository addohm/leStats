-- leStats: the lines. Each family of stats (Melee.lua, Ranged.lua, Spell.lua, Tank.lua) registers
-- how to read its stats and make its lines; this reads what the profile needs into one snapshot and
-- puts the profile's lines together in its order. Shared here: keeping the last readable value of
-- each stat while the game hides them, and how a value stands against its target.
local _, ns = ...

local Lines = {}
ns.Lines = Lines

-- Keeping values ------------------------------------------------------------------------------

-- The last readable value of each stat, for when the game makes them secret.
local last = {}
local stale = false
function Lines.Keep(key, v)
	local n = ns.Num(v)
	if n ~= nil then
		last[key] = n
		return n
	end
	stale = true
	return last[key]
end

-- The first value a function returns, kept as above.
function Lines.Fetch(key, fn, ...)
	return Lines.Keep(key, (ns.Try(fn, ...)))
end

-- A yes/no answer from the game, false when it's secret.
function Lines.Yes(v)
	if ns.IsSecret(v) then return false end
	return v == true or v == 1
end

function Lines.Sum(a, b, c)
	if a == nil then return nil end
	return a + (b or 0) + (c or 0)
end

-- Judging -------------------------------------------------------------------------------------

Lines.EPSILON = 0.005

-- How a value stands against a target it should reach: good at it, near within the amber band
-- (the player's, 1% by default; per is the line's units in 1%: 25 Defense points), bad below.
function Lines.Reach(value, target, per)
	if value + Lines.EPSILON >= target then return "good" end
	local band = (ns.db and ns.db.amber or 1) * (per or 1)
	if band > 0 and value + band >= target then return "near" end
	return "bad"
end

-- A guide's target assumes a level 63 boss (and weapon skill at the level's maximum). It moves as
-- far as the maths' cap does for the real target: 8% hit is 5.5% against a level 61, and 6% with
-- 305 skill (the owner, 2026-12-08). With no guide target, the cap.
function Lines.Goal(target, here, base)
	if not target then return here end
	return math.max(0, target - (base - here))
end

-- What's still missing to a goal, as the readout writes it ("  -1.7"), or nothing.
function Lines.Short(value, goal, fmt)
	local short = goal - value
	if short <= Lines.EPSILON then return "" end
	return ("  -" .. (fmt or "%.1f")):format(short)
end

function Lines.Pct(v) return ("%.1f%%"):format(v) end

-- The detail text: the parts given, then the profile's note.
function Lines.Detail(entry, ...)
	local parts = {}
	for i = 1, select("#", ...) do
		local part = select(i, ...)
		if part then parts[#parts + 1] = part end
	end
	if entry.note then parts[#parts + 1] = entry.note end
	return #parts > 0 and table.concat(parts, ", ") or nil
end

-- A line: key, label, text (the value as the readout shows it), short (the compact readout's few
-- characters: Lines.SHORT's prefix and the short text), status ("good", "near", "bad" or "none"),
-- detail (more words, for chat and tooltips). With no text, "-" and no status.
Lines.SHORT = {}
function Lines.Line(key, label, text, status, detail, short)
	local prefix = Lines.SHORT[key]
	return { key = key, label = label, text = text or "-", status = text and status or "none", detail = detail,
		short = prefix and (prefix .. " " .. (text and (short or text) or "-")) or nil }
end

-- Families ------------------------------------------------------------------------------------

-- Each family: Read(s, profile) adds its stats to the snapshot; make[key](s, entry) makes a line;
-- levels[key](s, entry, level) gives a tooltip row's text and status against another level.
local families = {}
local byKey = {}
function Lines.Register(family)
	families[#families + 1] = family
	for key in pairs(family.make) do byKey[key] = family end
end

-- Every stat a player can add to a spec, by group, in the order the Lines tab's Add menu lists
-- them.
Lines.GROUPS = {
	{ "Melee", { "hit", "expertise", "crit", "skill", "ap", "damage", "table" } },
	{ "Ranged", { "rangedHit", "rangedCrit", "rangedAP", "rangedSkill" } },
	{ "Spell", { "spellHit", "spellCrit", "spellDamage", "spellPen", "haste" } },
	{ "Healing", { "healing", "regen", "spirit", "mana" } },
	{ "Tank", { "defense", "avoidance", "blockValue", "armor", "health" } },
}

-- The profile's lines: its guide's, then the ones the player added to this spec
-- (ns.db.added[profile key], in the order they were added), marked added.
function Lines.ProfileLines(profile)
	local added = ns.db and ns.db.added and ns.db.added[profile.key]
	if not added or #added == 0 then return profile.lines end
	local out, have = {}, {}
	for i, e in ipairs(profile.lines) do
		out[i] = e
		have[e.key] = true
	end
	for _, key in ipairs(added) do
		if byKey[key] and not have[key] then
			out[#out + 1] = { key = key, added = true }
			have[key] = true
		end
	end
	return out
end

local function Uses(profile, family)
	for _, e in ipairs(Lines.ProfileLines(profile)) do
		if family.make[e.key] then return true end
	end
	return false
end

-- Whether a profile shows any line leStats can make yet.
function Lines.For(profile)
	if not profile then return false end
	for _, e in ipairs(Lines.ProfileLines(profile)) do
		if byKey[e.key] then return true end
	end
	return false
end

-- The stats the player can still add to a profile, by group: { { group name, { keys } } }, groups
-- with nothing left out.
function Lines.Addable(profile)
	local have = {}
	for _, e in ipairs(Lines.ProfileLines(profile)) do have[e.key] = true end
	local out = {}
	for _, g in ipairs(Lines.GROUPS) do
		local keys = {}
		for _, key in ipairs(g[2]) do
			if byKey[key] and not have[key] then keys[#keys + 1] = key end
		end
		if #keys > 0 then out[#out + 1] = { g[1], keys } end
	end
	return out
end

-- Adds a stat to a profile (at the end, shown). False if it can't be added (unknown, or already
-- there).
function Lines.Add(profile, key)
	if not byKey[key] then return false end
	for _, e in ipairs(Lines.ProfileLines(profile)) do
		if e.key == key then return false end
	end
	local added = ns.db.added[profile.key] or {}
	added[#added + 1] = key
	ns.db.added[profile.key] = added
	return true
end

-- Removes a stat the player added to a profile, with its show choice, its own target and its place
-- in the order. False for one that isn't an added one (the guide's lines are hidden, not removed).
function Lines.Remove(profile, key)
	local added = ns.db.added[profile.key]
	local at
	for i, k in ipairs(added or {}) do
		if k == key then at = i end
	end
	if not at then return false end
	table.remove(added, at)
	ns.db.added[profile.key] = #added > 0 and added or nil
	local shown = ns.db.shown[profile.key]
	if shown then
		shown[key] = nil
		ns.db.shown[profile.key] = next(shown) and shown or nil
	end
	Lines.SetTuned(profile, key, nil)
	local order = ns.db.order[profile.key]
	for i = #(order or {}), 1, -1 do
		if order[i] == key then table.remove(order, i) end
	end
	return true
end

-- What the target counts as: a hostile unit's level, or a boss when there's none (or its level
-- can't be read).
local function Target(playerLevel)
	local level
	local hostile = Lines.Yes(ns.Try(UnitExists, "target")) and Lines.Yes(ns.Try(UnitCanAttack, "player", "target"))
	if hostile then level = ns.Num(ns.Try(UnitLevel, "target")) end
	local effective = ns.Combat.TargetLevel(playerLevel, level)
	return effective, effective == ns.Combat.BOSS_LEVEL, hostile
end

-- A snapshot of everything the profile's lines need, read now. Tanks are attacked from the front.
function Lines.Snapshot(profile)
	stale = false
	local s = {}
	s.playerLevel = Lines.Keep("level", ns.Try(UnitLevel, "player")) or 60
	s.targetLevel, s.isBoss, s.hostile = Target(s.playerLevel)
	s.front = profile.role == "tank"
	for _, family in ipairs(families) do
		if Uses(profile, family) then family.Read(s, profile) end
	end
	s.stale = stale
	return s
end

-- The profile's entries (its guide's lines and the player's added ones) in the player's order
-- (ns.db.order[profile key], set on the Lines tab): the saved keys first, in their order, then any
-- line the saved order doesn't have (a guide update, a line just added), in the profile's order.
-- With no saved order, the profile's.
function Lines.Entries(profile)
	local lines = Lines.ProfileLines(profile)
	local saved = ns.db and ns.db.order and ns.db.order[profile.key]
	if not saved then return lines end
	local byKey, used, out = {}, {}, {}
	for _, e in ipairs(lines) do byKey[e.key] = e end
	for _, key in ipairs(saved) do
		if byKey[key] and not used[key] then
			out[#out + 1] = byKey[key]
			used[key] = true
		end
	end
	for _, e in ipairs(lines) do
		if not used[e.key] then out[#out + 1] = e end
	end
	return out
end

-- Moves a line one place up (dir -1) or down (1) in the profile's order, saving the whole order.
-- Returns false at either end.
function Lines.Move(profile, key, dir)
	local keys, at = {}, nil
	for i, e in ipairs(Lines.Entries(profile)) do
		keys[i] = e.key
		if e.key == key then at = i end
	end
	local to = at and at + dir
	if not to or to < 1 or to > #keys then return false end
	keys[at], keys[to] = keys[to], keys[at]
	ns.db.order[profile.key] = keys
	return true
end

-- Targets the player tunes (advanced mode) ----------------------------------------------------

-- The lines that have a target to tune, and how their numbers are written.
Lines.TARGETS = { hit = "%.1f", expertise = "%.1f", skill = "%d", rangedHit = "%.1f", rangedSkill = "%d",
	spellHit = "%.1f", defense = "%d", avoidance = "%.1f" }

-- A target as the window writes it ("8.0", "440").
function Lines.FormatTarget(key, v)
	return (Lines.TARGETS[key] or "%s"):format(v)
end

-- The player's target for a line of a profile (ns.db.tuned[profile key][line key], against a level
-- 63 boss like the guide's), or nil. Only while advanced mode is on: off, the guides' numbers
-- rule, and the tuned ones wait for it to come back on.
function Lines.Tuned(profile, key)
	if not (ns.db and ns.db.advanced) then return nil end
	local t = ns.db.tuned[profile.key]
	return t and t[key]
end

-- Sets (or with nil, clears) the player's target for a line.
function Lines.SetTuned(profile, key, value)
	local t = ns.db.tuned[profile.key] or {}
	t[key] = value
	ns.db.tuned[profile.key] = next(t) and t or nil
end

-- A line's label without a snapshot (for a spec that isn't in use): its maker, given nothing.
function Lines.Label(key)
	local family = byKey[key]
	local ok, line = pcall(family and family.make[key] or error, {}, {})
	return ok and line.label or key
end

local STAR = "|cff7A7A7A*|r"

-- The profile's lines for a snapshot, in the player's order (Lines.Entries); lines whose family
-- isn't built are left out. A line with the player's own target says so: a dim * after its label
-- (Readout.lua) and short text, and the guide's number in its detail.
-- Each line also carries its profile entry (entry) and whether it shows only when turned on
-- (optional).
function Lines.Make(s, profile)
	local out = {}
	for _, e in ipairs(Lines.Entries(profile)) do
		local family = byKey[e.key]
		if family then
			local tuned = Lines.Tuned(profile, e.key)
			local entry = e
			if tuned then
				entry = { key = e.key, target = tuned, shown = e.shown, note = e.note, tuned = true }
			end
			local line = family.make[e.key](s, entry)
			line.optional = e.shown == false
			line.entry = entry
			line.profile = profile.key
			line.added = e.added
			if tuned then
				line.tuned = true
				local guide = e.target and Lines.FormatTarget(e.key, e.target) or "none"
				line.detail = (line.detail and (line.detail .. ", ") or "") .. "your own target (the guide's: " .. guide .. ")"
				local prefix = Lines.SHORT[e.key]
				if prefix and line.short then line.short = prefix .. STAR .. line.short:sub(#prefix + 1) end
			end
			out[#out + 1] = line
		end
	end
	return out
end

-- A line's rows for its tooltip, from a level 63 boss down to lowest: { level, label, text,
-- status }; nil for lines that don't change with the level, or with no value to judge. Worked out
-- when the player hovers, not on every update.
function Lines.Levels(s, line, lowest)
	local family = byKey[line.key]
	local fn = family and family.levels and family.levels[line.key]
	if not fn then return nil end
	local boss = ns.Combat.BOSS_LEVEL
	lowest = math.max(1, math.min(lowest or 60, boss))
	local rows = {}
	for level = boss, lowest, -1 do
		local text, status = fn(s, line.entry or {}, level)
		if not text then return nil end
		local label = ("vs %d"):format(level)
		if level == boss then
			label = label .. " (boss)"
		elseif level == s.targetLevel and not s.isBoss then
			label = label .. " (target)"
		end
		rows[#rows + 1] = { level = level, label = label, text = text, status = status }
	end
	return rows
end

-- The header: what the numbers are measured against.
function Lines.Header(s)
	if s.isBoss then return ("vs Boss (%d)"):format(s.targetLevel) end
	return ("vs %d"):format(s.targetLevel)
end

-- Whether a line shows: one that's on by default unless the player hid it, one that's off by
-- default (optional) only when the player turned it on. The choice is per spec
-- (ns.db.shown[profile key][line key]).
function Lines.Shown(line)
	local t = ns.db and ns.db.shown and line.profile and ns.db.shown[line.profile]
	local choice = t and t[line.key]
	if line.optional then return choice == true end
	return choice ~= false
end

function Lines.SetShown(line, on)
	if not line.profile then return end
	local t = ns.db.shown[line.profile] or {}
	if line.optional then
		t[line.key] = on and true or nil
	elseif on then
		t[line.key] = nil
	else
		t[line.key] = false
	end
	ns.db.shown[line.profile] = next(t) and t or nil
end

-- Updating ------------------------------------------------------------------------------------

-- The latest snapshot and lines (nil when leStats is off or the profile has no line it can make).
function Lines.Update()
	local profile = ns.Profile.data
	if not ns.Enabled() or not Lines.For(profile) then
		Lines.snapshot, Lines.lines = nil, nil
		return
	end
	Lines.snapshot = Lines.Snapshot(profile)
	Lines.lines = Lines.Make(Lines.snapshot, profile)
end
ns.OnUpdate("lines", Lines.Update)

-- The lines as chat text, for /lestats status.
local WORDS = { good = "ok", near = "close", bad = "short", none = "" }
function Lines.Report()
	ns.Profile.Update()
	Lines.Update()
	if not Lines.lines then
		local p = ns.Profile.data
		return { not ns.Enabled() and "leStats is off for this character: /lestats on."
			or (p and (p.name .. ": no lines yet.") or "No lines for this class.") }
	end
	local s = Lines.snapshot
	local out = { Lines.Header(s) .. (s.stale and " (the game is hiding stats: last readable values)" or "") }
	for _, l in ipairs(Lines.lines) do
		local status = l.over and l.status == "bad" and "over" or WORDS[l.status]
		out[#out + 1] = ("  %s%s: %s%s%s%s"):format(l.label, l.tuned and "*" or "", l.text, status ~= "" and (" [" .. status .. "]") or "",
			l.detail and (" - " .. l.detail) or "", Lines.Shown(l) and "" or " (not shown)")
	end
	return out
end
