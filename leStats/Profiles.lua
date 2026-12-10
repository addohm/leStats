-- leStats: which spec's profile applies. The talent tree with the most points spent, read the way
-- Forever's talent frame reads it (Blizzard_PlayerSpells/Camelot/ClassTalents: the config's tree,
-- its groups in order, the points spent in each), since Forever has one spec ID per class. A druid
-- in Bear form uses the bear profile. The player can pin a profile instead (ns.db.profile).
-- The profiles themselves are the guides' (Data/Guides.lua).
local _, ns = ...

local Profile = {}
ns.Profile = Profile

-- Each profile knows its own key (the player's line order is saved by it).
for key, p in pairs(ns.Guides.profiles) do p.key = key end

-- GetShapeshiftFormID in Bear and Dire Bear Form (DRUID_BEAR_FORM is 8 on Forever, 5 elsewhere).
local BEAR_FORMS = { [5] = true, [8] = true }

local function Class()
	local _, class = ns.Try(UnitClass, "player")
	if ns.IsSecret(class) then return nil end
	return class
end

-- Points spent in each of the player's talent trees, in the talent frame's order:
-- { { name, spent } }, or nil if the game can't say yet.
function Profile.Trees()
	local talents, traits = rawget(_G, "C_ClassTalents"), rawget(_G, "C_Traits")
	if not talents or not traits then return nil end
	local configID = ns.Num(ns.Try(talents.GetActiveConfigID))
	if not configID then
		local spec = rawget(_G, "C_SpecializationInfo")
		local group = spec and ns.Num(ns.Try(spec.GetActiveSpecGroup))
		configID = group and ns.Num(ns.Try(spec.GetCombatConfigIDForSpecGroup, group))
	end
	local config = configID and ns.Try(traits.GetConfigInfo, configID)
	local treeID = type(config) == "table" and type(config.treeIDs) == "table" and ns.Num(config.treeIDs[1])
	local groups = treeID and ns.Try(traits.GetGroupDisplayInfoByTreeID, treeID)
	if type(groups) ~= "table" or #groups == 0 then return nil end
	groups = { unpack(groups) }
	table.sort(groups, function(a, b) return (ns.Num(a.orderIndex) or 0) < (ns.Num(b.orderIndex) or 0) end)
	local ids = {}
	for i, g in ipairs(groups) do ids[i] = g.groupID end
	local spentBy = {}
	for _, info in ipairs(ns.Try(traits.GetGroupCurrencyInfo, configID, ids) or {}) do
		local currency = type(info.currencyInfos) == "table" and info.currencyInfos[1]
		spentBy[info.traitNodeGroupID] = currency and ns.Num(currency.spent) or 0
	end
	local trees = {}
	for i, g in ipairs(groups) do
		local name = g.displayName
		trees[i] = { name = type(name) == "string" and not ns.IsSecret(name) and name or ("tree " .. i),
			spent = spentBy[g.groupID] or 0 }
	end
	return trees
end

-- The profile the talents point to: the tree with the most points (the first of equals), the
-- class's first DPS profile with none spent, the bear profile in Bear form.
function Profile.Detect(class, trees)
	local c = ns.Guides.classes[class]
	if not c then return nil end
	local key, most = c.first, 0
	for i, t in ipairs(trees or {}) do
		if t.spent > most and c.trees[i] then key, most = c.trees[i], t.spent end
	end
	if c.bear and BEAR_FORMS[ns.Num(ns.Try(GetShapeshiftFormID)) or 0] then key = c.bear end
	return key
end

-- The class's profiles, in the talent frame's order (the bear one after Feral).
function Profile.ForClass(class)
	local c = ns.Guides.classes[class]
	if not c then return {} end
	local list = {}
	for i, key in ipairs(c.trees) do
		list[#list + 1] = key
		if i == 2 and c.bear then list[#list + 1] = c.bear end
	end
	return list
end

-- What applies now: Profile.key and Profile.data (nil for a class with no profiles), whether it's
-- pinned, and the talent trees it was worked out from. Worked out again after a talent, dual spec
-- or form change (Invalidate), not on every update.
local dirty = true
function Profile.Invalidate()
	dirty = true
end

function Profile.Update()
	if not dirty then return end
	dirty = false
	local class = Class()
	Profile.trees = Profile.Trees()
	Profile.detected = class and Profile.Detect(class, Profile.trees)
	local pinned = ns.db and ns.db.profile
	local p = pinned and ns.Guides.profiles[pinned]
	Profile.pinned = p ~= nil and p.class == class
	Profile.key = Profile.pinned and pinned or Profile.detected
	Profile.data = Profile.key and ns.Guides.profiles[Profile.key]
	if not Profile.trees and class then dirty = true end -- the talents aren't loaded yet: ask again next time
end
ns.OnUpdate("profile", Profile.Update)

-- Pins a profile by name ("fury", "feral bear"), or "auto" for the talents' choice. Returns the
-- profile key, "auto", or nil and the names to choose from.
function Profile.Pin(name)
	local class = Class()
	local wanted = (name or ""):lower():gsub("[^%a]", "")
	if wanted == "auto" then
		ns.db.profile = nil
		Profile.Invalidate()
		return "auto"
	end
	local found, names = {}, {}
	for _, key in ipairs(Profile.ForClass(class)) do
		local p = ns.Guides.profiles[key]
		local plain = p.name:lower():gsub("[^%a]", "")
		names[#names + 1] = p.name
		if wanted ~= "" and (plain == wanted or plain:find(wanted, 1, true)) then found[#found + 1] = key end
	end
	if #found ~= 1 then return nil, names end
	ns.db.profile = found[1]
	Profile.Invalidate()
	return found[1]
end

-- Pins a profile by key, or "auto" (or nil) for the talents' choice (the options window).
function Profile.PinKey(key)
	local p = key and ns.Guides.profiles[key]
	ns.db.profile = p and key or nil
	Profile.Invalidate()
end

-- For /lestats status: which profile, and why.
function Profile.Report()
	Profile.Update()
	if not Profile.data then return { "Profile: none for this class." } end
	local trees = {}
	for _, t in ipairs(Profile.trees or {}) do trees[#trees + 1] = ("%s %d"):format(t.name, t.spent) end
	local why = Profile.pinned and "pinned with /lestats profile; /lestats profile auto to follow the talents"
		or (#trees > 0 and ("from the talents: " .. table.concat(trees, ", ")) or "the talents can't be read yet")
	local out = { ("Profile: %s (%s)"):format(Profile.data.name, why) }
	local g = Profile.data.guide
	out[#out + 1] = ("  Guide: %s, read %s"):format(g.title, g.read)
	out[#out + 1] = "  Priority: " .. Profile.data.priority
	return out
end
