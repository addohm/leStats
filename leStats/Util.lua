-- leStats: small helpers shared by the other files: safe calls, secret values, and timing.
local _, ns = ...

-- Calls fn safely and returns everything it returns; nil if it's missing or errors.
local function Pass(ok, ...)
	if ok then return ... end
	return nil
end
function ns.Try(fn, ...)
	if not fn then return nil end
	return Pass(pcall(fn, ...))
end

-- Secret values ---------------------------------------------------------------------------------

-- Forever can hand addons "secret values" instead of numbers: nearly every stat the character
-- sheet shows, while the game restricts unit stats. Doing maths with one, comparing it, or even
-- testing it against nil is an error, so every value is asked about first.
function ns.IsSecret(v)
	local isSecret = rawget(_G, "issecretvalue")
	if type(isSecret) ~= "function" then return false end
	local ok, secret = pcall(isSecret, v)
	return not ok or secret == true
end

-- A number leStats may do maths with, or nil (missing, secret, or not a number).
function ns.Num(v)
	if ns.IsSecret(v) or type(v) ~= "number" then return nil end
	return v
end

-- Timing ----------------------------------------------------------------------------------------

-- How long each kind of leStats' work takes (an event, an update), for /lestats perf: the way to
-- find what's behind a hitch.
local perf = {}
function ns.Timed(name, fn, ...)
	local start = debugprofilestop()
	local a, b, c = fn(...)
	local ms = debugprofilestop() - start
	local p = perf[name]
	if not p then
		p = { n = 0, total = 0, worst = 0 }
		perf[name] = p
	end
	p.n, p.total = p.n + 1, p.total + ms
	if ms > p.worst then p.worst = ms end
	return a, b, c
end

-- The timings, slowest first: { { name, n, total, worst } }.
function ns.Timings()
	local list = {}
	for name, p in pairs(perf) do list[#list + 1] = { name = name, n = p.n, total = p.total, worst = p.worst } end
	table.sort(list, function(a, b) return a.worst > b.worst end)
	return list
end

function ns.ResetTimings()
	perf = {}
end
