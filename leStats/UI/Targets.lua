-- leStats: the Targets tab, there only in advanced mode. Pick a spec (the one in use to start), see
-- its guide (title, dates, and its link in a box to copy: addons can't open a browser), and set
-- your own target for any line that has one, with the guide's number beside it and a Reset per
-- line; then Reset this spec and Reset all specs, each asking first. A target is against a level 63
-- boss with weapon skill at your level's maximum, like the guides', and moves with the target and
-- your skill the same way (Lines.Goal).
local _, ns = ...
local UI = ns.UI
local L = ns.Lines

local picked -- the spec shown; nil: the one in use

local function Spec()
	local key = picked or ns.Profile.key
	return key and ns.Guides.profiles[key]
end

local function SpecChoices()
	local out = {}
	local _, class = UnitClass("player")
	for _, key in ipairs(ns.Profile.ForClass(class)) do
		out[#out + 1] = { key, ns.Guides.profiles[key].name .. (key == ns.Profile.key and " (in use)" or "") }
	end
	return out
end

-- The resets, asked first. The spec is the one shown when the button was clicked.
local resetting
StaticPopupDialogs.LESTATS_RESET_SPEC = {
	text = "Put every target of this spec back to its guide's?",
	button1 = rawget(_G, "YES") or "Yes",
	button2 = rawget(_G, "NO") or "No",
	OnAccept = function()
		local key = resetting
		ns.Set(function() if key then ns.db.tuned[key] = nil end end)
	end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs.LESTATS_RESET_ALL_SPECS = {
	text = "Put every target of every spec back to its guide's?",
	button1 = rawget(_G, "YES") or "Yes",
	button2 = rawget(_G, "NO") or "No",
	OnAccept = function() ns.Set(function() ns.db.tuned = {} end) end,
	timeout = 0, whileDead = true, hideOnEscape = true,
}

-- One line's row: its label, a box for your target (empty: the guide's), the guide's number, Reset.
local function TargetRow(parent, key)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(32)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.label:SetPoint("LEFT", 16, 0)
	row.label:SetWidth(200)
	row.label:SetJustifyH("LEFT")
	local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	box:SetSize(64, 22)
	box:SetPoint("LEFT", 236, 0)
	box:SetAutoFocus(false)
	row.box = box
	row.guide = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.guide:SetPoint("LEFT", 312, 0)
	row.reset = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.reset:SetSize(64, 22)
	row.reset:SetPoint("LEFT", 410, 0)
	row.reset:SetText("Reset")

	local function Saved()
		local spec = Spec()
		local t = spec and ns.db.tuned[spec.key]
		return t and t[key]
	end
	row.Sync = function()
		local spec = Spec()
		local entry
		for _, e in ipairs(spec and spec.lines or {}) do
			if e.key == key then entry = e end
		end
		row.label:SetText(L.Label(key))
		row.guide:SetText(entry and entry.target and ("guide " .. L.FormatTarget(key, entry.target)) or "guide: none (the cap)")
		local saved = Saved()
		if not box:HasFocus() then box:SetText(saved and L.FormatTarget(key, saved) or "") end
		row.reset:SetEnabled(saved ~= nil)
	end
	-- Enter: a number sets your target, an empty box puts the guide's back; anything else is refused.
	box:SetScript("OnEnterPressed", function(self)
		local text = strtrim(self:GetText() or "")
		local value = tonumber(text)
		self:ClearFocus()
		local spec = Spec()
		if not spec then return end
		if text == "" then
			ns.Set(function() L.SetTuned(spec, key, nil) end)
		elseif value and value >= 0 and value <= 1000 then
			ns.Set(function() L.SetTuned(spec, key, value) end)
		else
			ns.Print(("'%s' isn't a target: a number, like 8 or 440."):format(text))
		end
		row.Sync()
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		row.Sync()
	end)
	row.reset:SetScript("OnClick", function()
		local spec = Spec()
		if spec then ns.Set(function() L.SetTuned(spec, key, nil) end) end
	end)
	return row
end

-- The guide's link, in a box to copy from (it puts the link back if it's typed over).
local function LinkRow(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(32)
	local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	box:SetPoint("LEFT", 22, 0)
	box:SetPoint("RIGHT", -16, 0)
	box:SetHeight(22)
	box:SetAutoFocus(false)
	row.box = box
	local function Link()
		local spec = Spec()
		return spec and spec.guide.url or ""
	end
	box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(Link()) self:HighlightText() end end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	row.Sync = function() box:SetText(Link()) end
	return row
end

ns.Window.Page({
	id = "targets",
	label = "Targets",
	order = 4,
	shown = function() return ns.db.advanced end,
	fill = function(stack, panel)
		stack:Add(UI.OptionText(stack.inner,
			"Your own targets, per spec. Like the guides' numbers, each is against a level 63 boss with weapon "
			.. "skill at your level's maximum, and moves with your target's level and your skill. Leave a box "
			.. "empty for the guide's. A line with your own target has a dim * on the readout.", 52))
		stack:Add(UI.OptionSelect(stack.inner, "Spec", SpecChoices,
			function() return Spec() and Spec().key end,
			function(v)
				picked = v ~= ns.Profile.key and v or nil
				ns.Window.Refresh()
			end, { boxWidth = 170 }))
		stack:Add(UI.OptionText(stack.inner, function()
			local spec = Spec()
			if not spec then return "No spec for this class." end
			local g = spec.guide
			return ("Its guide: %s%s, read %s. The link:"):format(g.title, g.updated and (", updated " .. g.updated) or "", g.read)
		end, 32))
		stack:Add(LinkRow(stack.inner))
		stack:Add(UI.OptionHeading(stack.inner, "Targets"))
		panel.fixed = #stack.rows
		panel.targetRows = {}
		panel.resets = {
			UI.OptionHeading(stack.inner, "Resetting"),
			UI.OptionButton(stack.inner, "Every target of this spec", "Reset this spec", function()
				local spec = Spec()
				resetting = spec and spec.key
				StaticPopup_Show("LESTATS_RESET_SPEC")
			end),
			UI.OptionButton(stack.inner, "Every target of every spec", "Reset all specs", function()
				StaticPopup_Show("LESTATS_RESET_ALL_SPECS")
			end),
		}
	end,
	-- The spec's lines with a target, rebuilt on each refresh (the spec can change).
	refresh = function(panel)
		local stack = panel.stack
		stack:Reset()
		for i = 1, panel.fixed do stack:Add(stack.old[i]) end
		local spec = Spec()
		for _, e in ipairs(spec and L.Entries(spec) or {}) do
			if L.TARGETS[e.key] then
				panel.targetRows[e.key] = panel.targetRows[e.key] or TargetRow(stack.inner, e.key)
				stack:Add(panel.targetRows[e.key])
			end
		end
		for _, r in ipairs(panel.resets) do stack:Add(r) end
		stack:Done()
		stack:Sync()
	end,
})

-- For the tests: the spec shown.
function ns.Window.TargetsSpec()
	return Spec()
end
