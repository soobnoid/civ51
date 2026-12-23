-- Sync Probe
--
-- Prints a fingerprint of the game state to Lua.log at the start of every
-- player's turn. It reads the game and changes nothing.
--
-- Use: load the same save on two machines, end the same number of turns on
-- each without doing anything else, then compare the SYNCPROBE lines of the
-- two Lua.log files. The first line that differs names the turn, the player
-- and the kind of state (units, cities, treasury, map) that diverged.

local MOD = 2147483647   -- hashes stay below 2^31, so every step is exact in a Lua double

local function Mix(h, v)
	return (h * 31 + (math.floor(v) % MOD)) % MOD
end

local function HashUnits(pPlayer)
	local units = {}
	for pUnit in pPlayer:Units() do units[#units + 1] = pUnit end
	table.sort(units, function(a, b) return a:GetID() < b:GetID() end)
	local h = 7
	for _, u in ipairs(units) do
		h = Mix(h, u:GetID()); h = Mix(h, u:GetUnitType())
		h = Mix(h, u:GetX() + 1); h = Mix(h, u:GetY() + 1)
		h = Mix(h, u:GetDamage()); h = Mix(h, u:GetExperience()); h = Mix(h, u:GetLevel())
	end
	return #units, h
end

local function HashCities(pPlayer)
	local cities = {}
	for pCity in pPlayer:Cities() do cities[#cities + 1] = pCity end
	table.sort(cities, function(a, b) return a:GetID() < b:GetID() end)
	local h = 7
	for _, c in ipairs(cities) do
		h = Mix(h, c:GetID()); h = Mix(h, c:GetX()); h = Mix(h, c:GetY())
		h = Mix(h, c:GetPopulation()); h = Mix(h, c:GetFoodTimes100())
		h = Mix(h, c:GetProductionTimes100()); h = Mix(h, c:GetDamage())
		h = Mix(h, c:GetJONSCultureStored()); h = Mix(h, c:GetNumBuildings())
	end
	return #cities, h
end

local function HashTreasury(pPlayer)
	local h = 7
	h = Mix(h, pPlayer:GetGold()); h = Mix(h, pPlayer:GetJONSCulture())
	h = Mix(h, pPlayer:GetFaith()); h = Mix(h, pPlayer:GetNumPolicies())
	h = Mix(h, pPlayer:GetGoldenAgeProgressMeter()); h = Mix(h, pPlayer:GetScore())
	h = Mix(h, Teams[pPlayer:GetTeam()]:GetTeamTechs():GetNumTechsKnown())
	return h
end

local function HashMap()
	local h = 7
	for i = 0, Map.GetNumPlots() - 1 do
		local p = Map.GetPlotByIndex(i)
		h = Mix(h, p:GetOwner() + 2); h = Mix(h, p:GetImprovementType() + 2)
		h = Mix(h, p:GetRouteType() + 2); h = Mix(h, p:GetFeatureType() + 2)
	end
	return h
end

GameEvents.PlayerDoTurn.Add(function(iPlayer)
	local pPlayer = Players[iPlayer]
	if pPlayer == nil or not pPlayer:IsAlive() then return end
	local nUnits, hUnits   = HashUnits(pPlayer)
	local nCities, hCities = HashCities(pPlayer)
	local line = string.format("SYNCPROBE turn=%d player=%d units=%d:%d cities=%d:%d treasury=%d",
		Game.GetGameTurn(), iPlayer, nUnits, hUnits, nCities, hCities, HashTreasury(pPlayer))
	-- The barbarian player is always alive, so the map is fingerprinted once per turn.
	if pPlayer:IsBarbarian() then
		line = line .. string.format(" map=%d", HashMap())
	end
	print(line)
end)

print("Sync Probe loaded")
