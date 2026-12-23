-- Float Probe
--
-- Measures how this machine does floating-point maths and prints the results
-- to Lua.log as FPPROBE lines. Compare the lines from two machines; any line
-- that differs is a place the two could fall out of lockstep.
--
-- It reads the game and changes nothing. Run it on the stock game: MPPatch
-- replaces the Lua engine on Windows and Linux, which changes sections 1 and 2.
--
--   1. mode    how arithmetic is rounded, at load and inside a game turn
--   2. lib     the maths library: pow/log/sqrt over the arguments the game uses
--   3. engine  the game's own compiled formulas, called through its Lua API
--   4. derived float-fed values of the current game (compare from the same save)

local MOD = 2147483647

local function Mix(h, v)
	return (h * 31 + (math.floor(v) % MOD)) % MOD
end

-- Folds the exact bits of a double into a hash without printing it as decimal,
-- because C libraries disagree on how to print doubles.
local function MixBits(h, x)
	if x ~= x then return Mix(h, 1) end                    -- NaN
	if x == math.huge or x == -math.huge then return Mix(h, 2) end
	local m, e = math.frexp(x)
	local big = math.abs(m) * 9007199254740992             -- 53-bit integer mantissa
	local hi = math.floor(big / 67108864)
	h = Mix(h, hi); h = Mix(h, big - hi * 67108864); h = Mix(h, e + 2000)
	return Mix(h, x < 0 and 1 or 0)
end

local function ExactString(x)
	local m, e = math.frexp(x)
	return string.format("%.0f*2^%d", m * 9007199254740992, e - 53)
end

---------------------------------------------------------------- 1. mode
local function ReportMode(sWhere)
	-- 1 if arithmetic keeps more than 24 bits (0 means single precision)
	local p24 = (16777216 + 1) - 16777216
	-- 0 if arithmetic keeps exactly 53 bits
	local p53 = (9007199254740992 + 1) - 9007199254740992
	-- 1 if each operation is rounded once to double (SSE style);
	-- 0 if it is rounded to extended precision first (x87 style)
	local y = math.ldexp(1, -53) + math.ldexp(1, -78)
	local once = ((1 + y) - 1) * 4503599627370496
	print(string.format("FPPROBE mode where=%s p24=%d p53=%d roundedOnce=%d", sWhere, p24, p53, once))
end

---------------------------------------------------------------- 2. lib
-- Each family reports: how many values, a hash of the exact results, a hash of
-- the results truncated to integers (what the game keeps), and how many
-- results sit within 1e-9 of a whole number (where truncation can flip).
local function Family(sName, fn, iFrom, iTo)
	local hBits, hInt, nNear = 7, 7, 0
	for n = iFrom, iTo do
		local x = fn(n)
		hBits = MixBits(hBits, x)
		hInt = Mix(hInt, x)
		local frac = x - math.floor(x)
		if n > 1 and (frac < 1e-9 or frac > 1 - 1e-9) then
			nNear = nNear + 1
			if nNear <= 40 then
				print(string.format("FPPROBE near lib=%s n=%d value=%s int=%d", sName, n, ExactString(x), math.floor(x)))
			end
		end
	end
	print(string.format("FPPROBE lib=%s count=%d bits=%d ints=%d nearWhole=%d",
		sName, iTo - iFrom + 1, hBits, hInt, nNear))
end

local function ReportLib()
	-- Exponents are the game's float constants widened to double, as the game uses them.
	Family("pow_0.75_hurry",       function(n) return n ^ 0.75 end, 1, 20000)
	Family("pow_1.5_power",        function(n) return n ^ 1.5 end, 1, 2000)
	Family("pow_1.45_ranged",      function(n) return n ^ 1.45 end, 1, 2000)
	Family("pow_2.8_citypower",    function(n) return n ^ 2.8 end, 1, 80)
	Family("pow_1.8f_growth",      function(n) return n ^ 1.7999999523162842 end, 1, 200)
	Family("pow_1.7f_policy",      function(n) return n ^ 1.7000000476837158 end, 1, 5000)
	Family("pow_1.1f_buyout",      function(n) return n ^ 1.1000000238418579 end, 1, 20000)
	Family("pow_1.01f_gift",       function(n) return n ^ 1.0099999904632568 end, 1, 5000)
	Family("pow_0.3_moves",        function(n) return (n / 100) ^ 0.3 end, 1, 100)
	Family("sqrt",                 function(n) return math.sqrt(n) end, 1, 50000)
	Family("log",                  function(n) return math.log(n / 2) end, 1, 200)
	Family("log10",                function(n) return math.log10(n / 4) end, 1, 8000)
	Family("atan2",                function(n) return math.atan2((n % 37) - 18, (n % 41) - 20.5) end, 1, 1500)

	-- The combat damage formula, in Lua, for every strength pair.
	local hBits, hInt = 7, 7
	for a = 1, 160 do
		for b = 1, a do
			local r = ((a / b) + 3) / 4
			r = r ^ 4
			r = (r + 1) / 2
			hBits = MixBits(hBits, r)
			hInt = Mix(hInt, math.floor(3000 * r)); hInt = Mix(hInt, math.floor(3000 * (1 / r)))
		end
	end
	print(string.format("FPPROBE lib=combat_chain count=%d bits=%d ints=%d", 160 * 161 / 2, hBits, hInt))
end

---------------------------------------------------------------- 3. engine
local function Try(fn, ...)
	local ok, v = pcall(fn, ...)
	if ok and type(v) == "number" then return v end
	return -999999
end

local function AnyUnit()
	for iPlayer = 0, GameDefines.MAX_PLAYERS - 1 do
		local pPlayer = Players[iPlayer]
		if pPlayer ~= nil and pPlayer:IsAlive() then
			for pUnit in pPlayer:Units() do return pUnit end
		end
	end
end

local function ReportEngine()
	local pUnit = AnyUnit()
	if pUnit == nil then print("FPPROBE engine=skipped (no unit on the map)"); return end
	-- CvUnit::getCombatDamage: strength ratio, pow(x, 4.0), truncate. No random part.
	local variants = { {false, false}, {true, false}, {false, true} }
	for iVariant, v in ipairs(variants) do
		local h, n = 7, 0
		for a = 100, 6000, 50 do
			for b = 100, 6000, 50 do
				h = Mix(h, Try(pUnit.GetCombatDamage, pUnit, a, b, 0, false, v[1], v[2]) + 1000000)
				n = n + 1
			end
		end
		print(string.format("FPPROBE engine=combat_damage variant=%d count=%d hash=%d", iVariant, n, h))
	end
	for iPlayer = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
		local pPlayer = Players[iPlayer]
		if pPlayer ~= nil and pPlayer:IsAlive() and pPlayer:IsMinorCiv() == false then
			local h = 7
			for iGold = 50, 5000, 25 do
				for iMinor = GameDefines.MAX_MAJOR_CIVS, GameDefines.MAX_CIV_PLAYERS - 1 do
					local pMinor = Players[iMinor]
					if pMinor ~= nil and pMinor:IsAlive() then
						h = Mix(h, Try(pMinor.GetFriendshipFromGoldGift, pMinor, iPlayer, iGold) + 1000000)
					end
				end
			end
			print(string.format("FPPROBE engine=gold_gift player=%d hash=%d", iPlayer, h))
			break
		end
	end
end

---------------------------------------------------------------- 4. derived
local function ReportDerived(iPlayer)
	local pPlayer = Players[iPlayer]
	local h = 7
	h = Mix(h, Try(pPlayer.GetNextPolicyCost, pPlayer) + 1000000)
	h = Mix(h, Try(pPlayer.CalculateUnitCost, pPlayer) + 1000000)
	h = Mix(h, Try(pPlayer.CalculateUnitSupply, pPlayer) + 1000000)
	h = Mix(h, Try(pPlayer.GetGoldenAgeProgressThreshold, pPlayer) + 1000000)
	local hCity = 7
	for pCity in pPlayer:Cities() do
		hCity = Mix(hCity, Try(pCity.GrowthThreshold, pCity) + 1000000)
		hCity = Mix(hCity, Try(pCity.GetJONSCultureThreshold, pCity) + 1000000)
		hCity = Mix(hCity, Try(pCity.GetStrengthValue, pCity) + 1000000)
	end
	local hUnit = 7
	for pUnit in pPlayer:Units() do
		hUnit = Mix(hUnit, Try(pUnit.ExperienceNeeded, pUnit) + 1000000)
		hUnit = Mix(hUnit, Try(pUnit.UpgradePrice, pUnit, pUnit:GetUpgradeUnitType()) + 1000000)
	end
	print(string.format("FPPROBE derived turn=%d player=%d costs=%d cities=%d units=%d",
		Game.GetGameTurn(), iPlayer, h, hCity, hUnit))
end

----------------------------------------------------------------
ReportMode("load")
ReportLib()

local g_bRanOnce = false   -- read-only bookkeeping; nothing in the game depends on it
GameEvents.PlayerDoTurn.Add(function(iPlayer)
	if not g_bRanOnce then
		g_bRanOnce = true
		ReportMode("turn")
		ReportEngine()
	end
	local pPlayer = Players[iPlayer]
	if pPlayer ~= nil and pPlayer:IsAlive() and iPlayer < GameDefines.MAX_MAJOR_CIVS then
		ReportDerived(iPlayer)
	end
end)

print("Float Probe loaded")
