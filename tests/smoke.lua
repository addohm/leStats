-- leStats' scenarios, run by run_tests.py after the addon has loaded and ADDON_LOADED and
-- PLAYER_LOGIN have fired. ns is the addon's namespace, WM the fake client (wowmock.lua).
local function check(cond, msg) if not cond then error(msg, 2) end end

-- Settings: per character, with every default filled in and the layout version set.
check(ns.db == leStatsCharDB, "ns.db is leStatsCharDB")
check(ns.db.loginMessage == true, "the login line is on by default")
check(ns.db.version == ns.DEFAULTS.version, "the settings carry the layout version")
local kept = ns.CopyDefaults({ loginMessage = false }, ns.DEFAULTS)
check(kept.loginMessage == false and kept.version, "filling in defaults keeps what the player set")

-- The login line: the version and, in chat only, the build.
check(WM.Printed("leStats.*v" .. WM.version:gsub("%-", "%%-") .. " loaded"), "the login line shows the version")
check(#ns.missingEvents == 0, "every event registered: " .. table.concat(ns.missingEvents, ", "))
ns.build = "abc1234"
check(ns.Version(true):find("build abc1234"), "the version for chat carries the build")
check(not ns.Version():find("build"), "the version for a window doesn't")

-- The first update runs on the frame after login.
local runs = 0
ns.OnUpdate("count", function() runs = runs + 1 end)
WM.RunTimers()
runs = 0

-- Many events at once share one update, on the next frame.
for _ = 1, 5 do WM.Fire("UNIT_STATS", "player") end
WM.Fire("COMBAT_RATING_UPDATE")
WM.Fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
WM.Fire("UNIT_AURA", "player")
check(runs == 0, "nothing runs before the next frame")
WM.RunTimers()
check(runs == 1, "a burst of events makes one update, not " .. runs)

-- Unit events: the player's own, and the target's level; nobody else's.
runs = 0
WM.Fire("UNIT_STATS", "target")
WM.Fire("UNIT_AURA", "party1")
WM.RunTimers()
check(runs == 0, "another unit's stats or auras don't update")
WM.Fire("UNIT_LEVEL", "target")
WM.RunTimers()
check(runs == 1, "the target's level does")
WM.Fire("PLAYER_TARGET_CHANGED")
WM.RunTimers()
check(runs == 2, "a new target does")

-- Secret values are never used: ns.Num only passes plain numbers.
check(ns.IsSecret(WM.SECRET), "a secret value is recognised")
check(ns.Num(WM.SECRET) == nil, "a secret value isn't a number leStats uses")
check(ns.Num(5.5) == 5.5 and ns.Num("5") == nil and ns.Num(nil) == nil, "plain numbers pass, others don't")

-- Slash commands.
WM.ClearPrinted()
SlashCmdList.LESTATS("help")
check(WM.Printed("build abc1234") and WM.Printed("/lestats status"), "help shows the build and the commands")
WM.ClearPrinted()
SlashCmdList.LESTATS("")
check(WM.Printed("/lestats help"), "/lestats alone shows the commands for now")
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("Class: WARRIOR, level 60"), "status shows the class and level")
WM.level = WM.SECRET
WM.ClearPrinted()
SlashCmdList.LESTATS("status")
check(WM.Printed("level %?"), "a secret level shows as ?")
WM.level = 60
WM.ClearPrinted()
SlashCmdList.LESTATS("perf")
check(WM.Printed("UNIT_STATS") and WM.Printed("count"), "perf lists the events and the update")
SlashCmdList.LESTATS("perf reset")
WM.ClearPrinted()
SlashCmdList.LESTATS("perf")
check(WM.Printed("nothing timed yet"), "perf reset clears the timings")
WM.ClearPrinted()
SlashCmdList.LESTATS("Bogus")
check(WM.Printed("unknown command 'bogus'"), "an unknown command says so")

WM.done = true
