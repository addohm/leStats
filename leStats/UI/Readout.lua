-- leStats: the readout. One small block: a header (what the numbers are measured against), then a
-- line per stat, label left and value right, each value coloured by how it stands (green at its
-- target, amber close, red short, plain with no target). Or, in compact mode, one line.
-- It fades out of the way out of combat with no hostile target, and lets clicks through unless
-- it's unlocked for dragging. Hovering a stat shows its tooltip (how it stands against each level
-- from a boss down) while clicks still go through. It only redraws when ns.Soon runs an update.
local _, ns = ...

local R = {}
ns.Readout = R

local function Hex(s) return tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255, tonumber(s:sub(5, 6), 16) / 255 end
-- Muted, not neon.
local COLORS = { good = "5BD16B", near = "E6B84D", bad = "E05A5A", none = "D8D8D8" }
local LABEL = "9A9A9A"   -- labels a little dimmer than values
local DIM = "7A7A7A"     -- the header's right side, and "last seen"
local PAD, GAP, MIN_WIDTH, DOT = 6, 12, 150, 6
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local FADE_TIME = 0.2

local frame, header, profile
local rows = {}  -- the block: { label, value, dot, hover } per line
local parts = {} -- the compact line: { text, hover } per part
local texts = {} -- every font string, restyled when the font settings change
local drawn      -- the snapshot on screen, for the tooltips
local hovered    -- the stat region under the mouse
R.test = false

local function SetColor(fs, hex) fs:SetTextColor(Hex(hex)) end

local function StyleFont(fs)
	local size = ns.db.fontSize
	local font = rawget(_G, "STANDARD_TEXT_FONT") or "Fonts\\FRIZQT__.TTF"
	fs:SetFont(font, size, ns.db.outline and "OUTLINE" or "")
	if ns.db.outline then
		fs:SetShadowOffset(0, 0)
	else
		fs:SetShadowColor(0, 0, 0, 1)
		fs:SetShadowOffset(1, -1)
	end
end

-- A font string in the readout's font (the game refuses text on one without a font).
local function NewText(justify)
	local fs = frame:CreateFontString(nil, "OVERLAY")
	StyleFont(fs)
	fs:SetJustifyH(justify)
	fs:SetWordWrap(false)
	texts[#texts + 1] = fs
	return fs
end

-- Tooltips -------------------------------------------------------------------------------------

-- A stat's tooltip: its value, then how it stands against each level from a boss down to the
-- lowest the player chose (for stats whose target moves with the level), then the detail.
local function ShowTooltip(region)
	hovered = region
	local l, s = region.line, drawn
	if not l or not s then return end
	GameTooltip:SetOwner(region, "ANCHOR_TOP")
	local lr, lg, lb = Hex(COLORS.none)
	local vr, vg, vb = Hex(COLORS[l.status])
	GameTooltip:AddDoubleLine(l.label .. (l.tuned and " *" or "") .. (s.stale and " (last seen)" or ""), l.text, lr, lg, lb, vr, vg, vb)
	local ar, ag, ab = Hex(LABEL)
	for _, row in ipairs(ns.Lines.Levels(s, l, ns.db.tooltipLowest) or {}) do
		local r, g, b = Hex(COLORS[row.status])
		GameTooltip:AddDoubleLine(row.label, row.text, ar, ag, ab, r, g, b)
	end
	if l.detail then GameTooltip:AddLine(l.detail, ar, ag, ab, true) end
	if not ns.db.locked then GameTooltip:AddLine("Drag to move it. /lestats lock when it's where you want it.", 1, 1, 1, true) end
	GameTooltip:Show()
end

local function HideTooltip(region)
	if hovered == region then hovered = nil end
	if GameTooltip:IsOwned(region) then GameTooltip:Hide() end
end

-- A region over one stat that shows its tooltip. It takes the mouse's movement but not its clicks,
-- so clicks still go through to the world (as Blizzard's Cooldown Manager does for its tooltips).
local function NewHover()
	local h = CreateFrame("Frame", nil, frame)
	h:SetMouseClickEnabled(false)
	h:SetMouseMotionEnabled(true)
	h:SetScript("OnEnter", ShowTooltip)
	h:SetScript("OnLeave", HideTooltip)
	h:Hide()
	return h
end

-- Shows a stat's region (when tooltips are on) for a line, or hides it.
local function SetHover(h, line)
	h.line = line
	local show = line ~= nil and ns.db.tooltips
	if not show and hovered == h then HideTooltip(h) end
	h:SetShown(show)
end

local function Row(i)
	local row = rows[i]
	if row then return row end
	row = { label = NewText("LEFT"), value = NewText("RIGHT"), dot = frame:CreateTexture(nil, "OVERLAY"), hover = NewHover() }
	SetColor(row.label, LABEL)
	row.dot:SetTexture(CIRCLE)
	row.dot:SetSize(DOT, DOT)
	row.dot:SetPoint("RIGHT", row.value, "LEFT", -3, 0)
	row.hover:SetPoint("TOPLEFT", row.label, "TOPLEFT", -PAD, 2)
	row.hover:SetPoint("BOTTOMRIGHT", row.value, "BOTTOMRIGHT", PAD, -2)
	rows[i] = row
	return row
end

-- One part of the compact line, and the region over it.
local function Part(i)
	local part = parts[i]
	if part then return part end
	part = { text = NewText("LEFT"), hover = NewHover() }
	part.hover:SetPoint("TOPLEFT", part.text, "TOPLEFT", -3, 3)
	part.hover:SetPoint("BOTTOMRIGHT", part.text, "BOTTOMRIGHT", 3, -3)
	parts[i] = part
	return part
end

-- Position -------------------------------------------------------------------------------------

-- Its top centre, in whole units from the screen's bottom left: as the line gets longer or shorter
-- it grows and shrinks evenly on both sides (the block grows down). Its width is always even
-- (Even), so with a whole-unit centre its edges are whole units too and the text stays crisp.
-- Positions saved before 0.9.1 were its top left corner ({ x, y }); FromCorner converts one once
-- the readout's width is known, keeping it where it was.
local function Even(w)
	w = math.ceil(w)
	return w + w % 2
end

local function Place()
	frame:ClearAllPoints()
	local pos = ns.db.position
	if not pos then
		frame:SetPoint("TOP", UIParent, "CENTER", 300, -48)
		return
	end
	local point = pos[3] == "TOP" and "TOP" or "TOPLEFT"
	local pixel = rawget(_G, "PixelUtil")
	if pixel and pixel.SetPoint then
		pixel.SetPoint(frame, point, UIParent, "BOTTOMLEFT", pos[1], pos[2])
	else
		frame:SetPoint(point, UIParent, "BOTTOMLEFT", pos[1], pos[2])
	end
end

local function FromCorner()
	local pos = ns.db.position
	local width = ns.Num(frame:GetWidth())
	if not pos or pos[3] == "TOP" or not width then return end
	ns.db.position = { math.floor(pos[1] + width / 2 + 0.5), pos[2], "TOP" }
	Place()
end

local function SavePosition()
	local left, top, width = ns.Num(frame:GetLeft()), ns.Num(frame:GetTop()), ns.Num(frame:GetWidth())
	if not left or not top or not width then return end
	ns.db.position = { math.floor(left + width / 2 + 0.5), math.floor(top + 0.5), "TOP" }
	Place()
end

function R.ResetPosition()
	ns.db.position = nil
	Place()
end

-- Fading ---------------------------------------------------------------------------------------

local fade, fadeAnim, targetAlpha

-- Fades smoothly to alpha (hidden at 0). Nothing happens if it's already on its way there.
local function FadeTo(alpha)
	if targetAlpha == alpha then return end
	targetAlpha = alpha
	fade:Stop()
	if alpha > 0 then frame:Show() end
	fadeAnim:SetFromAlpha(frame:GetAlpha())
	fadeAnim:SetToAlpha(alpha)
	fade:Play()
end

-- How visible it should be: fully while unlocked, testing, in combat or with a hostile target;
-- otherwise faded (or hidden).
local function WantedAlpha(hostile)
	if not ns.db.locked or R.test or ns.InCombat() or hostile then return 1 end
	return ns.db.fadeHide and 0 or ns.db.fadeAlpha
end

-- Drawing ------------------------------------------------------------------------------------

-- Sample lines for test mode, and for placing the readout on a class without lines yet: an Arms
-- warrior with 6.3% hit, 3.1% expertise and 24.7% crit against a boss.
local function Sample()
	local s = {
		playerLevel = 60, targetLevel = 63, isBoss = true, hit = 6.3, crit = 24.7, expertise = 3.1,
		ap = 1252, damage = 1.05, skill = 300, skillRank = 300, skillMod = 0, skillMax = 300,
	}
	s.combat = ns.Combat.Melee({ playerLevel = 60, targetLevel = 63, skill = 300, hit = s.hit,
		expertise = s.expertise, crit = s.crit })
	s.base = s.combat
	return s, ns.Lines.Make(s, ns.Guides.profiles.warrior_arms)
end

-- The lines to draw, after the player's choices (Lines.Shown).
local function Visible(lines)
	local out = {}
	for _, l in ipairs(lines) do
		if ns.Lines.Shown(l) then out[#out + 1] = l end
	end
	return out
end

local function HideRows(from)
	for i = from, #rows do
		rows[i].label:Hide()
		rows[i].value:Hide()
		rows[i].dot:Hide()
		SetHover(rows[i].hover, nil)
	end
end

local function HideParts(from)
	for i = from, #parts do
		parts[i].text:Hide()
		SetHover(parts[i].hover, nil)
	end
end

-- One line of parts side by side, each its own text so each has its own tooltip: a non-boss
-- target's level first, then each stat's few characters.
local function DrawCompact(s, lines)
	HideRows(1)
	header:Hide()
	profile:Hide()
	local gap = math.floor(ns.db.fontSize * 0.6 + 0.5)
	local x, n = PAD, 0
	local function Add(text, hex, line)
		n = n + 1
		local part = Part(n)
		part.text:ClearAllPoints()
		part.text:SetPoint("LEFT", frame, "LEFT", x, 0)
		part.text:SetText(text)
		SetColor(part.text, hex)
		part.text:SetAlpha(s.stale and 0.6 or 1)
		part.text:Show()
		SetHover(part.hover, line)
		x = x + math.floor((ns.Num(part.text:GetStringWidth()) or 40) + 0.5) + gap
	end
	if not s.isBoss then Add(("vs %d"):format(s.targetLevel), DIM) end
	for _, l in ipairs(lines) do
		if l.short then Add(l.short, COLORS[l.status], l) end
	end
	HideParts(n + 1)
	frame:SetSize(Even(math.max(2 * PAD, x - gap + PAD)), ns.db.fontSize + 2 * PAD)
end

local function DrawBlock(s, lines, profileName)
	HideParts(1)
	local rowHeight = ns.db.fontSize + 4
	header:SetText(ns.Lines.Header(s) .. (s.stale and ("|cff%s (last seen)|r"):format(DIM) or ""))
	profile:SetText(profileName or "")
	header:Show()
	profile:Show()
	local width = (ns.Num(header:GetStringWidth()) or 80) + GAP + (ns.Num(profile:GetStringWidth()) or 0)
	for i, l in ipairs(lines) do
		local row = Row(i)
		local y = -(PAD + i * rowHeight)
		row.label:ClearAllPoints()
		row.label:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y)
		row.value:ClearAllPoints()
		row.value:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y)
		row.label:SetText(l.label .. (l.tuned and ("|cff%s *|r"):format(DIM) or "")) -- * : the player's own target
		row.value:SetText(l.text)
		if ns.db.dots then
			SetColor(row.value, COLORS.none)
			row.dot:SetVertexColor(Hex(COLORS[l.status]))
			row.dot:SetShown(l.status ~= "none")
		else
			SetColor(row.value, COLORS[l.status])
			row.dot:Hide()
		end
		row.value:SetAlpha(s.stale and 0.6 or 1)
		row.label:Show()
		row.value:Show()
		SetHover(row.hover, l)
		local w = (ns.Num(row.label:GetStringWidth()) or 60) + GAP + (ns.Num(row.value:GetStringWidth()) or 60)
			+ (ns.db.dots and (DOT + 3) or 0)
		if w > width then width = w end
	end
	HideRows(#lines + 1)
	frame:SetSize(Even(math.max(MIN_WIDTH, width + 2 * PAD)), (#lines + 1) * rowHeight + 2 * PAD - 4)
end

-- Redraws from the latest lines, with the profile's name. Hidden when there's nothing to show
-- (leStats off, a class without a profile), unless it's being placed or tested.
function R.Refresh()
	if not frame then return end
	local s, lines = ns.Lines.snapshot, ns.Lines.lines
	local profileName = ns.Profile.data and ns.Profile.data.name
	if R.test or (not lines and not ns.db.locked and ns.Enabled()) then
		s, lines = Sample()
		profileName = "Test"
	end
	if not lines then
		targetAlpha = nil
		fade:Stop()
		if hovered then HideTooltip(hovered) end
		frame:Hide()
		return
	end
	lines = Visible(lines)
	drawn = s
	if ns.db.compact then DrawCompact(s, lines) else DrawBlock(s, lines, profileName) end
	FromCorner()
	-- A tooltip open over a stat follows the new numbers.
	if hovered and GameTooltip:IsOwned(hovered) then ShowTooltip(hovered) end
	FadeTo(WantedAlpha(s.hostile))
end

-- Settings ---------------------------------------------------------------------------------------

-- Applies the look and the lock (after a reset, or a change in settings), then redraws.
function R.Apply()
	if not frame then return end
	frame:SetScale(math.max(0.6, math.min(1.6, ns.db.scale or 1)))
	for _, fs in ipairs(texts) do StyleFont(fs) end
	frame.bg:SetShown(ns.db.background)
	frame:EnableMouse(not ns.db.locked)
	frame.unlocked:SetShown(not ns.db.locked)
	Place()
	targetAlpha = nil
	R.Refresh()
end

function R.SetLocked(locked)
	ns.db.locked = locked
	R.Apply()
end

function R.SetTest(on)
	R.test = on
	targetAlpha = nil
	R.Refresh()
end

-- Combat started mid-drag: drop it where it is.
function R.CombatStarted()
	if frame and frame.moving then
		frame:StopMovingOrSizing()
		frame.moving = false
		SavePosition()
	end
end

function R.Init()
	if frame then return end
	frame = CreateFrame("Frame", "leStatsFrame", UIParent)
	frame:SetSize(MIN_WIDTH, 20)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	-- leStats keeps the position itself; the game's own layout cache would override it.
	frame:SetDontSavePosition(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if ns.InCombat() then return end
		self.moving = true
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		if not self.moving then return end
		self.moving = false
		self:StopMovingOrSizing()
		SavePosition()
	end)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("leStats " .. ns.Version())
		GameTooltip:AddLine("Drag to move it. /lestats lock when it's where you want it.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)

	frame.bg = frame:CreateTexture(nil, "BACKGROUND")
	frame.bg:SetAllPoints()
	frame.bg:SetColorTexture(0, 0, 0, 0.35)
	-- While unlocked: a soft blue wash, so it's clear it can be dragged.
	frame.unlocked = frame:CreateTexture(nil, "BORDER")
	frame.unlocked:SetAllPoints()
	frame.unlocked:SetColorTexture(0.3, 0.75, 0.95, 0.25)

	header = NewText("LEFT")
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD)
	profile = NewText("RIGHT")
	profile:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -PAD)
	SetColor(header, COLORS.none)
	SetColor(profile, DIM)

	fade = frame:CreateAnimationGroup()
	fadeAnim = fade:CreateAnimation("Alpha")
	fadeAnim:SetDuration(FADE_TIME)
	fade:SetToFinalAlpha(true)
	fade:SetScript("OnFinished", function()
		frame:SetAlpha(targetAlpha or 1)
		if targetAlpha == 0 then
			if hovered then HideTooltip(hovered) end
			frame:Hide()
		end
	end)
	frame:SetAlpha(1)
	-- For the tests and /lestats debugging: what's drawn.
	R.frame, R.rows, R.parts, R.header, R.profile = frame, rows, parts, header, profile
	R.Apply()
end

ns.OnUpdate("readout", function() R.Refresh() end)
