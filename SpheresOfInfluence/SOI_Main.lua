-- Spheres of Influence (v0.1): frontier borders
--
-- A frontier tile is a tile a player owns that belongs to no city. The engine
-- draws it inside the player's borders and applies normal border rules to it,
-- but no city can work it.
--
--   * A fort claims the unowned land within FRONTIER_RADIUS as frontier.
--     Finishing a fort on unclaimed land, or garrisoning an abandoned one, takes it.
--   * Frontier pays TRIBUTE_PERCENT of its tile yields as gold; each frontier
--     fort costs FORT_UPKEEP gold per turn.
--   * Frontier with no intact fort in range is lost.
--   * Cities absorb frontier: tiles next to a city at once, then one more tile
--     within 3 of each city every INCORPORATE_INTERVAL turns.
--
-- Multiplayer rules this file follows (keep to them when changing it):
--   * game state changes only inside GameEvents handlers, which run on every client
--   * no math.random, no Modding.OpenSaveData, no state kept in Lua between turns:
--     everything is derived from the map, which the game saves and syncs
--   * plots are always visited in plot-index order, so every client agrees
--   * Game.GetActivePlayer() is used only to decide whether to show UI

local FRONTIER_RADIUS      = 2
local TRIBUTE_PERCENT      = 25
local FORT_UPKEEP          = 1
local INCORPORATE_INTERVAL = 5
local CITY_WORK_RADIUS     = 3

local IMPROVEMENT_FORT = GameInfoTypes.IMPROVEMENT_FORT
local TRIBUTE_YIELDS   = { YieldTypes.YIELD_FOOD, YieldTypes.YIELD_PRODUCTION, YieldTypes.YIELD_GOLD }

local function IsFrontierPower(iPlayer)
	if iPlayer < 0 or iPlayer >= GameDefines.MAX_MAJOR_CIVS then return false end
	local pPlayer = Players[iPlayer]
	return pPlayer ~= nil and pPlayer:IsAlive() and not pPlayer:IsBarbarian()
end

local function IsFrontier(pPlot, iPlayer)
	return pPlot:GetOwner() == iPlayer and not pPlot:IsCity() and pPlot:GetCityPurchaseID() == -1
end

local function IsIntactFort(pPlot)
	return pPlot:GetImprovementType() == IMPROVEMENT_FORT and not pPlot:IsImprovementPillaged()
end

-- Plots within iRange of (iX, iY), sorted by plot index.
local function PlotsInRange(iX, iY, iRange)
	local plots = {}
	for dx = -iRange, iRange do
		for dy = -iRange, iRange do
			local pPlot = Map.PlotXYWithRangeCheck(iX, iY, dx, dy, iRange)
			if pPlot ~= nil then plots[#plots + 1] = pPlot end
		end
	end
	table.sort(plots, function(a, b) return a:GetPlotIndex() < b:GetPlotIndex() end)
	return plots
end

local function ClaimAround(iPlayer, pFortPlot)
	for _, pPlot in ipairs(PlotsInRange(pFortPlot:GetX(), pFortPlot:GetY(), FRONTIER_RADIUS)) do
		if pPlot:GetOwner() == -1 and not pPlot:IsWater() then
			pPlot:SetOwner(iPlayer, -1, true, true)
		end
	end
end

local function HasFortSupport(pPlot, iPlayer)
	for _, pNear in ipairs(PlotsInRange(pPlot:GetX(), pPlot:GetY(), FRONTIER_RADIUS)) do
		if pNear:GetOwner() == iPlayer and IsIntactFort(pNear) then return true end
	end
	return false
end

local function HasGarrison(pPlot, iPlayer)
	for i = 0, pPlot:GetNumUnits() - 1 do
		local pUnit = pPlot:GetUnit(i)
		if pUnit ~= nil and pUnit:GetOwner() == iPlayer and pUnit:IsCombatUnit() then return true end
	end
	return false
end

-- Hands a frontier tile to a city. The tile is released first because the
-- engine ignores an ownership change that keeps the same player.
local function Incorporate(pPlot, iPlayer, pCity)
	pPlot:SetOwner(-1, -1, false, false)
	pPlot:SetOwner(iPlayer, pCity:GetID(), false, true)
end

local function IncorporateAroundCity(iPlayer, pCity, bSlowStep)
	local pNearest, iNearest = nil, nil
	for _, pPlot in ipairs(PlotsInRange(pCity:GetX(), pCity:GetY(), CITY_WORK_RADIUS)) do
		if IsFrontier(pPlot, iPlayer) then
			local iDist = Map.PlotDistance(pCity:GetX(), pCity:GetY(), pPlot:GetX(), pPlot:GetY())
			if iDist <= 1 then
				Incorporate(pPlot, iPlayer, pCity)
			elseif iNearest == nil or iDist < iNearest then
				pNearest, iNearest = pPlot, iDist
			end
		end
	end
	if bSlowStep and pNearest ~= nil then
		Incorporate(pNearest, iPlayer, pCity)
	end
end

local g_LastShownNet = nil   -- UI only: avoids repeating the same notification every turn

local function OnPlayerDoTurn(iPlayer)
	if not IsFrontierPower(iPlayer) then return end
	local pPlayer = Players[iPlayer]
	local iNumPlots = Map.GetNumPlots()

	-- 1. Forts take and hold land.
	for idx = 0, iNumPlots - 1 do
		local pPlot = Map.GetPlotByIndex(idx)
		if IsIntactFort(pPlot) and not pPlot:IsWater() then
			if pPlot:GetOwner() == -1 and HasGarrison(pPlot, iPlayer) then
				pPlot:SetOwner(iPlayer, -1, true, true)
			end
			if pPlot:GetOwner() == iPlayer then
				ClaimAround(iPlayer, pPlot)
			end
		end
	end

	-- 2. Frontier with no fort left in range is lost.
	for idx = 0, iNumPlots - 1 do
		local pPlot = Map.GetPlotByIndex(idx)
		if IsFrontier(pPlot, iPlayer) and not HasFortSupport(pPlot, iPlayer) then
			pPlot:SetOwner(-1, -1, false, true)
		end
	end

	-- 3. Cities absorb the frontier next to them.
	local bSlowStep = (Game.GetGameTurn() % INCORPORATE_INTERVAL == 0)
	for pCity in pPlayer:Cities() do
		IncorporateAroundCity(iPlayer, pCity, bSlowStep)
	end

	-- 4. Tribute and upkeep from what is still frontier.
	local iYieldTotal, iTiles, iForts = 0, 0, 0
	for idx = 0, iNumPlots - 1 do
		local pPlot = Map.GetPlotByIndex(idx)
		if IsFrontier(pPlot, iPlayer) then
			iTiles = iTiles + 1
			if IsIntactFort(pPlot) then iForts = iForts + 1 end
			for _, eYield in ipairs(TRIBUTE_YIELDS) do
				iYieldTotal = iYieldTotal + pPlot:GetYield(eYield)
			end
		end
	end
	if iTiles == 0 then return end

	local iTribute = math.floor(iYieldTotal * TRIBUTE_PERCENT / 100)
	local iUpkeep  = iForts * FORT_UPKEEP
	local iNet     = iTribute - iUpkeep
	if iNet < 0 then
		iNet = -math.min(-iNet, pPlayer:GetGold())   -- never push the treasury below zero
	end
	if iNet ~= 0 then pPlayer:ChangeGold(iNet) end

	if iPlayer == Game.GetActivePlayer() and iNet ~= g_LastShownNet then
		g_LastShownNet = iNet
		pPlayer:AddNotification(NotificationTypes.NOTIFICATION_GENERIC,
			string.format("Your frontier covers %d tiles: %d [ICON_GOLD] tribute, %d [ICON_GOLD] fort upkeep.",
				iTiles, iTribute, iUpkeep),
			"Frontier", -1, -1)
	end
end
GameEvents.PlayerDoTurn.Add(OnPlayerDoTurn)

local function OnBuildFinished(iPlayer, iX, iY, eImprovement)
	if eImprovement ~= IMPROVEMENT_FORT or not IsFrontierPower(iPlayer) then return end
	local pPlot = Map.GetPlot(iX, iY)
	if pPlot == nil or pPlot:IsWater() then return end
	if pPlot:GetOwner() == -1 then
		pPlot:SetOwner(iPlayer, -1, true, true)
	end
	if pPlot:GetOwner() ~= iPlayer then return end
	ClaimAround(iPlayer, pPlot)

	if iPlayer == Game.GetActivePlayer() then
		Players[iPlayer]:AddNotification(NotificationTypes.NOTIFICATION_GENERIC,
			"Your fort has claimed the unowned land around it as frontier.",
			"Frontier Fort", iX, iY)
	end
end
GameEvents.BuildFinished.Add(OnBuildFinished)

-- A new city takes over the frontier tiles right next to it.
local function OnPlayerCityFounded(iPlayer, iX, iY)
	if not IsFrontierPower(iPlayer) then return end
	local pPlot = Map.GetPlot(iX, iY)
	local pCity = pPlot and pPlot:GetPlotCity()
	if pCity ~= nil then IncorporateAroundCity(iPlayer, pCity, false) end
end
GameEvents.PlayerCityFounded.Add(OnPlayerCityFounded)

print("Spheres of Influence loaded: frontier radius " .. FRONTIER_RADIUS .. ", tribute " .. TRIBUTE_PERCENT .. "%")
