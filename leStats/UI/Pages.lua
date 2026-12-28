-- leStats: the options window's tabs. General (turning leStats on or off, the minimap button, the
-- window's colour, resetting, the commands), Readout (how it looks, fades and where it sits) and
-- Lines (the profile in use or pinned, which lines show, the tooltips). Every change goes through
-- ns.Set, so it waits for the end of combat like the commands do.
local _, ns = ...
local UI = ns.UI

local GOLD = "|cffffd100"

-- A setting's change: store it, then apply it everywhere (after combat).
local function Setter(fn)
	return function(v) ns.Set(function() fn(v) end) end
end

-- General ---------------------------------------------------------------------------------------

ns.Window.Page({
	id = "general",
	label = "General",
	order = 1,
	fill = function(stack)
		stack:Add(UI.OptionText(stack.inner,
			"A clean and simple visual aid that reports your raid readiness by showing the stats and "
			.. "highlighting anything lacking. Each spec's stats and targets come from its Wowhead "
			.. "Forever guide, picked from your talents. Hover over a stat for its target against each level.", 52))

		stack:Add(UI.OptionHeading(stack.inner, "General"))
		stack:Add(UI.OptionCheck(stack.inner, "Enable leStats for this character",
			function() return ns.Enabled() end, Setter(function(v) ns.db.enabled = v end),
			{ "Enable leStats", "Off, the readout is gone and leStats does nothing until you turn it back on. The minimap button greys out." }))
		stack:Add(UI.OptionCheck(stack.inner, "Show the minimap button",
			function() return not ns.db.minimap.hide end, Setter(function(v) ns.db.minimap.hide = not v end)))
		stack:Add(UI.OptionCheck(stack.inner, "Say the version in chat when you log in",
			function() return ns.db.loginMessage end, Setter(function(v) ns.db.loginMessage = v end)))
		stack:Add(UI.OptionCheck(stack.inner, "Use my class colour for this window",
			function() return ns.db.classColour end, Setter(function(v) ns.db.classColour = v end),
			{ "Class colour", "The window's edge, its rules and the selected tab take your class colour instead of gold." }))
		stack:Add(UI.OptionCheck(stack.inner, "Advanced mode: set your own targets",
			function() return ns.db.advanced end, Setter(function(v) ns.db.advanced = v end),
			{ "Advanced mode", "Adds the Targets tab, where you set your own target for any stat, per spec, instead of the guide's. Off, the guides' targets are used again; yours are kept for when you turn it back on." }))

		stack:Add(UI.OptionHeading(stack.inner, "Troubleshooting"))
		stack:Add(UI.OptionButton(stack.inner, "Every setting, for this character", "Reset all settings",
			function() StaticPopup_Show("LESTATS_RESET") end,
			{ "Reset all settings", "Puts every leStats setting for this character back to its default. You're asked first." }))

		stack:Add(UI.OptionHeading(stack.inner, "Chat commands"))
		stack:Add(UI.OptionText(stack.inner,
			GOLD .. "/lestats|r opens or closes this window; " .. GOLD .. "/lestats general|r, " .. GOLD .. "readout|r, "
			.. GOLD .. "lines|r, " .. GOLD .. "targets|r open a tab.\n"
			.. GOLD .. "/lestats lock|r, " .. GOLD .. "unlock|r, " .. GOLD .. "compact|r, " .. GOLD .. "test|r, "
			.. GOLD .. "reset|r: the readout. " .. GOLD .. "/lestats profile <name>|r pins a spec, "
			.. GOLD .. "auto|r follows your talents.\n"
			.. GOLD .. "/lestats status|r says what leStats sees; " .. GOLD .. "/lestats help|r lists them all.", 64))

		stack:Add(UI.OptionHeading(stack.inner, "About"))
		stack:Add(UI.OptionText(stack.inner, function()
			return "leStats " .. ns.Version() .. ". By addohm, for WoW: Forever."
		end, 28))
	end,
	defaults = function()
		local d = ns.DEFAULTS
		ns.db.enabled, ns.db.loginMessage, ns.db.classColour, ns.db.advanced = d.enabled, d.loginMessage, d.classColour, d.advanced
		ns.db.minimap.hide = d.minimap.hide
	end,
})

-- Readout ---------------------------------------------------------------------------------------

local function Steps(from, to, step, fmt)
	local out = {}
	for i = 0, math.floor((to - from) / step + 0.5) do
		local v = math.floor((from + i * step) * 100 + 0.5) / 100
		out[#out + 1] = { v, fmt:format(v) }
	end
	return out
end

local SCALES = Steps(0.6, 1.6, 0.1, "%.1f")
local FONT_SIZES = Steps(8, 16, 1, "%d pt")
local AMBER = { { 0, "Off" }, { 0.5, "Within 0.5%" }, { 1, "Within 1%" }, { 2, "Within 2%" } }
local FADES = { { "hide", "Hidden" }, { 0.2, "20%" }, { 0.4, "40%" }, { 0.6, "60%" }, { 0.8, "80%" }, { 1, "Full" } }

ns.Window.Page({
	id = "readout",
	label = "Readout",
	order = 2,
	fill = function(stack)
		stack:Add(UI.OptionHeading(stack.inner, "Layout"))
		stack:Add(UI.OptionCheck(stack.inner, "One line (compact)",
			function() return ns.db.compact end, Setter(function(v) ns.db.compact = v end),
			{ "Compact", "One line, each stat coloured. Off: a block, one stat a row, with what it's measured against on top." }))
		stack:Add(UI.OptionSelect(stack.inner, "Scale", SCALES,
			function() return ns.db.scale end, Setter(function(v) ns.db.scale = v end)))
		stack:Add(UI.OptionSelect(stack.inner, "Font size", FONT_SIZES,
			function() return ns.db.fontSize end, Setter(function(v) ns.db.fontSize = v end)))
		stack:Add(UI.OptionCheck(stack.inner, "Thin outline on the text (off: a shadow)",
			function() return ns.db.outline end, Setter(function(v) ns.db.outline = v end)))
		stack:Add(UI.OptionCheck(stack.inner, "A dark panel behind it",
			function() return ns.db.background end, Setter(function(v) ns.db.background = v end)))

		stack:Add(UI.OptionHeading(stack.inner, "Colours"))
		stack:Add(UI.OptionCheck(stack.inner, "Status dots instead of coloured values (the block)",
			function() return ns.db.dots end, Setter(function(v) ns.db.dots = v end)))
		stack:Add(UI.OptionSelect(stack.inner, "Amber when close to a target", AMBER,
			function() return ns.db.amber end, Setter(function(v) ns.db.amber = v end),
			{ tooltip = { "Amber", "A stat this close to its target is amber, not red. Defense counts in points: 25 for each 1%." } }))
		stack:Add(UI.OptionCheck(stack.inner, "Show the crit cap beside crit",
			function() return ns.db.show.critCap end, Setter(function(v) ns.db.show.critCap = v end),
			{ "The crit cap", "Crit turns red over its cap either way; this shows the cap's number too." }))

		stack:Add(UI.OptionHeading(stack.inner, "Out of combat"))
		stack:Add(UI.OptionSelect(stack.inner, "With no hostile target, out of combat", FADES,
			function() return ns.db.fadeHide and "hide" or ns.db.fadeAlpha end,
			Setter(function(v)
				ns.db.fadeHide = v == "hide"
				if v ~= "hide" then ns.db.fadeAlpha = v end
			end),
			{ tooltip = { "Fading", "How strong the readout is when you're out of combat with no hostile target. In combat or with one, it's always full." } }))

		stack:Add(UI.OptionHeading(stack.inner, "Placing it"))
		stack:Add(UI.OptionButton(stack.inner, "Move the readout",
			function() return ns.db.locked and "Unlock" or "Lock" end, function() ns.ToggleLock() end,
			{ "Unlock", "Unlocked, it takes a blue wash and you can drag it. Locked, clicks go through it." }))
		stack:Add(UI.OptionButton(stack.inner, "Sample values, to place and judge it",
			function() return ns.Readout.test and "Hide samples" or "Show samples" end,
			function() ns.Readout.SetTest(not ns.Readout.test) end))
		stack:Add(UI.OptionButton(stack.inner, "Its starting place", "Put it back",
			function() ns.AfterCombat("leStats will move the readout back", ns.Readout.ResetPosition) end))
	end,
	defaults = function()
		local d = ns.DEFAULTS
		for _, k in ipairs({ "compact", "scale", "fontSize", "outline", "background", "dots", "amber", "fadeAlpha", "fadeHide" }) do
			ns.db[k] = d[k]
		end
		ns.db.show.critCap = d.show.critCap
	end,
})

-- Lines -----------------------------------------------------------------------------------------

-- An up or down arrow beside a line's show box: moves the line one place in this spec's order.
local ARROW_X = 340
local function Arrow(row, dir, key)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(24, 24)
	b:SetPoint("LEFT", ARROW_X + (dir > 0 and 26 or 0), 0)
	local base = "Interface\\MainMenuBar\\UI-MainMenu-Scroll" .. (dir > 0 and "Down" or "Up") .. "Button-"
	b:SetNormalTexture(base .. "Up")
	b:SetPushedTexture(base .. "Down")
	b:SetDisabledTexture(base .. "Disabled")
	b:SetHighlightTexture(base .. "Highlight", "ADD")
	b:SetScript("OnClick", function()
		ns.Set(function()
			local profile = ns.Profile.data
			if profile then ns.Lines.Move(profile, key, dir) end
		end)
	end)
	return b
end

-- A small cross beside a line the player added: takes it off this spec again.
local function RemoveButton(row, key)
	local b = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	b:SetSize(24, 24)
	b:SetPoint("LEFT", ARROW_X + 54, 0)
	b:SetScript("OnClick", function()
		ns.Set(function()
			local profile = ns.Profile.data
			if profile then ns.Lines.Remove(profile, key) end
		end)
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Remove")
		GameTooltip:AddLine("Takes this stat off this spec's readout. You can add it again.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- The Add a stat menu: every stat leStats knows that this spec's list doesn't have, by group.
local function AddMenu(_, root)
	local profile = ns.Profile.data
	if not profile then return end
	local groups = ns.Lines.Addable(profile)
	if #groups == 0 then
		root:CreateTitle("Every stat is already on this spec's list")
		return
	end
	for _, g in ipairs(groups) do
		local sub = root:CreateButton(g[1])
		for _, key in ipairs(g[2]) do
			sub:CreateButton(ns.Lines.Label(key), function()
				ns.Set(function()
					local p = ns.Profile.data
					if p then ns.Lines.Add(p, key) end
				end)
			end)
		end
	end
end

local LOWEST = {}
for level = 63, 55, -1 do LOWEST[#LOWEST + 1] = { level, level == 63 and "63 (the boss only)" or tostring(level) } end

-- The profile picker's choices: the talents' choice, then each of the class's profiles.
local function ProfileChoices()
	local out = { { "auto", "From your talents" } }
	local _, class = UnitClass("player")
	for _, key in ipairs(ns.Profile.ForClass(class)) do
		out[#out + 1] = { key, ns.Guides.profiles[key].name }
	end
	return out
end

ns.Window.Page({
	id = "lines",
	label = "Lines",
	order = 3,
	fill = function(stack, panel)
		stack:Add(UI.OptionHeading(stack.inner, "Profile"))
		stack:Add(UI.OptionText(stack.inner, function()
			local p = ns.Profile.data
			if not p then return "No profile for this class." end
			local trees = {}
			for _, t in ipairs(ns.Profile.trees or {}) do trees[#trees + 1] = ("%s %d"):format(t.name, t.spent) end
			return ("In use: %s%s.\nIts guide: %s (read %s)."):format(p.name,
				ns.Profile.pinned and " (pinned)" or (#trees > 0 and (" (your talents: " .. table.concat(trees, ", ") .. ")") or ""),
				p.guide.title, p.guide.read)
		end, 44))
		stack:Add(UI.OptionSelect(stack.inner, "Profile", ProfileChoices,
			function() return ns.db.profile or "auto" end,
			Setter(function(v) ns.Profile.PinKey(v) end),
			{ boxWidth = 170, tooltip = { "Profile", "Which spec's lines and targets the readout uses. From your talents, it follows respecs, dual spec and Bear form." } }))

		stack:Add(UI.OptionHeading(stack.inner, "Tooltips"))
		stack:Add(UI.OptionCheck(stack.inner, "Show a stat's tooltip when you hover over it",
			function() return ns.db.tooltips end, Setter(function(v) ns.db.tooltips = v end),
			{ "Tooltips", "Clicks still go through the readout either way." }))
		stack:Add(UI.OptionSelect(stack.inner, "List each level from 63 down to", LOWEST,
			function() return ns.db.tooltipLowest end, Setter(function(v) ns.db.tooltipLowest = v end)))

		-- The profile's lines, with a show box and up and down arrows each (the order is this spec's),
		-- and a cross on the ones the player added; then Add a stat: rebuilt on each refresh (the
		-- profile, its lines and the order can change), from rows kept by line key.
		stack:Add(UI.OptionHeading(stack.inner, "Lines"))
		panel.fixed = #stack.rows
		panel.lineRows = {}
		local add = UI.OptionButton(stack.inner, "A stat this spec's guide leaves out", "Add a stat",
			function() end, { "Add a stat", "Adds any stat leStats knows to this spec's readout, at the bottom (the arrows move it). Only this spec: each spec keeps its own list." })
		add.button:SetScript("OnClick", function(self) MenuUtil.CreateContextMenu(self, AddMenu) end)
		panel.addRow = add
	end,
	refresh = function(panel)
		local stack = panel.stack
		stack:Reset()
		-- The fixed rows first, as they were.
		for i = 1, panel.fixed do stack:Add(stack.old[i]) end
		local lines = ns.Lines.lines or {}
		if #lines == 0 then
			panel.none = panel.none or UI.OptionText(stack.inner, "leStats is off, or this profile has no lines.", 28)
			stack:Add(panel.none)
		end
		for i, l in ipairs(lines) do
			local row = panel.lineRows[l.key]
			if not row then
				local key = l.key
				row = UI.OptionCheck(stack.inner, l.label,
					function()
						for _, line in ipairs(ns.Lines.lines or {}) do
							if line.key == key then return ns.Lines.Shown(line) end
						end
						return false
					end,
					Setter(function(v)
						for _, line in ipairs(ns.Lines.lines or {}) do
							if line.key == key then ns.Lines.SetShown(line, v) end
						end
					end))
				row.up, row.down = Arrow(row, -1, key), Arrow(row, 1, key)
				row.remove = RemoveButton(row, key)
				panel.lineRows[key] = row
			end
			row.label:SetText(l.label .. (l.added and " |cff999999(added)|r" or l.optional and " |cff999999(off by default)|r" or ""))
			row.up:SetEnabled(i > 1)
			row.down:SetEnabled(i < #lines)
			row.remove:SetShown(l.added == true)
			stack:Add(row)
		end
		if ns.Profile.data and ns.Enabled() then stack:Add(panel.addRow) end
		stack:Done()
		stack:Sync()
	end,
	defaults = function()
		local d = ns.DEFAULTS
		ns.db.tooltips, ns.db.tooltipLowest = d.tooltips, d.tooltipLowest
		ns.db.shown = {}           -- every spec's show boxes as their guides have them
		ns.db.added = {}           -- and only the guides' lines
		ns.db.order = {}           -- every spec's lines in the guide's order again
		ns.Profile.PinKey(nil)
	end,
})

-- The window follows what an update changed (a new profile after a respec, a new order, leStats
-- turned off): the Lines tab is rebuilt when the profile or its lines change, not on every update.
local shownFor
ns.OnUpdate("options window", function()
	if not ns.Window.IsShown() then return end
	local keys = {}
	for i, l in ipairs(ns.Lines.lines or {}) do keys[i] = l.key end
	local now = tostring(ns.Profile.key) .. ":" .. table.concat(keys, ",")
	if now ~= shownFor then
		shownFor = now
		ns.Window.Refresh()
	end
end)
