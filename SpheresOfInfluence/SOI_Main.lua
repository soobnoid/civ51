-- Spheres of Influence (v0.3): frontier borders
--
-- A frontier tile is a tile a player owns that belongs to no city. The engine
-- draws it inside the player's borders and applies normal border rules to it,
-- but no city can work it.
--
--   * A fort claims the unowned land within FRONTIER_RADIUS as frontier.
--     Finishing a fort on unclaimed land, or garrisoning an abandoned one, takes it.
--   * A wooden fort (SOI_Data.xml) claims the same land from Bronze Working on.
--   * Frontier pays TRIBUTE_PERCENT of its tile yields as gold, or
--     WOODEN_TRIBUTE_PERCENT where only wooden forts are in range; each
--     frontier fort of either kind costs FORT_UPKEEP gold per turn.
--   * Frontier gives STRATEGIC_PERCENT of the strategic resources on it. The
--     game counts them in full, so the capital gets hidden buildings
--     (SOI_Data.xml) that take the rest away. Luxuries still count in full.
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
local WOODEN_TRIBUTE_PERCENT = 10
local FORT_UPKEEP          = 1
local STRATEGIC_PERCENT    = 50
local INCORPORATE_INTERVAL = 5
local CITY_WORK_RADIUS     = 3

local IMPROVEMENT_FORT = GameInfoTypes.IMPROVEMENT_FORT
-- nil if the game data was not loaded; stone forts still work then.
local IMPROVEMENT_WOODEN_FORT = GameInfoTypes.IMPROVEMENT_CIV51_WOODEN_FORT
local TECH_WOODEN_FORT = GameInfoTypes.TECH_CIV51_SOI
local TECH_BRONZE_WORKING = GameInfoTypes.TECH_BRONZE_WORKING
local TRIBUTE_YIELDS   = { YieldTypes.YIELD_FOOD, YieldTypes.YIELD_PRODUCTION, YieldTypes.YIELD_GOLD }

local function IsFrontierPower(iPlayer)
	if iPlayer < 0 or iPlayer >= GameDefines.MAX_MAJOR_CIVS then return false end
	local pPlayer = Players[iPlayer]
	return pPlayer ~= nil and pPlayer:IsAlive() and not pPlayer:IsBarbarian()
end

local function IsFrontier(pPlot, iPlayer)
	return pPlot:GetOwner() == iPlayer and not pPlot:IsCity() and pPlot:GetCityPurchaseID() == -1
end

local function IsFortType(eImprovement)
	return eImprovement == IMPROVEMENT_FORT
		or (IMPROVEMENT_WOODEN_FORT ~= nil and eImprovement == IMPROVEMENT_WOODEN_FORT)
end

local function IsIntactFort(pPlot)
	return IsFortType(pPlot:GetImprovementType()) and not pPlot:IsImprovementPillaged()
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
			local iTeam = Players[iPlayer]:GetTeam()
			if not pPlot:IsRevealed(iTeam, false) then pPlot:SetRevealed(iTeam, true) end
		end
	end
end

local function HasFortSupport(pPlot, iPlayer, bStoneOnly)
	for _, pNear in ipairs(PlotsInRange(pPlot:GetX(), pPlot:GetY(), FRONTIER_RADIUS)) do
		if pNear:GetOwner() == iPlayer and IsIntactFort(pNear)
			and (not bStoneOnly or pNear:GetImprovementType() == IMPROVEMENT_FORT) then
			return true
		end
	end
	return false
end

-- Lets go of a frontier tile if no intact fort of its owner is in range any more.
local function ReleaseIfUnsupported(pPlot, iPlayer)
	if IsFrontier(pPlot, iPlayer) and not HasFortSupport(pPlot, iPlayer) then
		pPlot:SetOwner(-1, -1, false, true)
	end
end

-- The wooden fort needs a technology nobody can research, so that it cannot be
-- built in games where this script does not run. Hand it out here.
local function GrantWoodenFort(pPlayer)
	if TECH_WOODEN_FORT == nil then return end
	local pTeamTechs = Teams[pPlayer:GetTeam()]:GetTeamTechs()
	if pTeamTechs:HasTech(TECH_BRONZE_WORKING) and not pTeamTechs:HasTech(TECH_WOODEN_FORT) then
		pTeamTechs:SetHasTech(TECH_WOODEN_FORT, true)
	end
end

-- Strategic resources: the hidden building that takes one away, by resource.
local WITHHOLD = {}
for row in GameInfo.Building_ResourceQuantity() do
	if string.find(row.BuildingType, "BUILDING_CIV51_WITHHOLD_", 1, true) == 1 then
		WITHHOLD[#WITHHOLD + 1] = { resource = GameInfoTypes[row.ResourceType], building = GameInfoTypes[row.BuildingType], type = row.ResourceType }
	end
end
table.sort(WITHHOLD, function(a, b) return a.resource < b.resource end)

-- CONNECTS[improvement][resource]: the improvement makes the resource usable.
local CONNECTS = {}
for row in GameInfo.Improvement_ResourceTypes() do
	if row.ResourceTrade then
		local eImprovement = GameInfoTypes[row.ImprovementType]
		CONNECTS[eImprovement] = CONNECTS[eImprovement] or {}
		CONNECTS[eImprovement][GameInfoTypes[row.ResourceType]] = true
	end
end

-- TRADE_TECH[resource]: the technology that makes it usable.
local TRADE_TECH = {}
for _, w in ipairs(WITHHOLD) do
	TRADE_TECH[w.resource] = GameInfoTypes[GameInfo.Resources[w.resource].TechCityTrade]
end

-- Some leaders find more of a resource, such as Russia. Returns the extra percent.
local function ResourceBonus(pPlayer, sResource)
	local iBonus = 0
	local leader = GameInfo.Leaders[pPlayer:GetLeaderType()]
	for trait in GameInfo.Leader_Traits() do
		if leader and trait.LeaderType == leader.Type then
			for row in GameInfo.Trait_ResourceQuantityModifiers() do
				if row.TraitType == trait.TraitType and row.ResourceType == sResource then
					iBonus = iBonus + row.ResourceQuantityModifier
				end
			end
		end
	end
	return iBonus
end

-- Sets the hidden buildings to match the map. Safe to call at any time and any
-- number of times, because it always works out the whole answer again.
local function UpdateStrategic(iPlayer)
	local pPlayer = Players[iPlayer]
	local pCapital = pPlayer:GetCapitalCity()
	if pCapital == nil then return end
	local pTeamTechs = Teams[pPlayer:GetTeam()]:GetTeamTechs()

	local found = {}   -- resource -> amount on each frontier tile
	for idx = 0, Map.GetNumPlots() - 1 do
		local pPlot = Map.GetPlotByIndex(idx)
		if pPlot:GetOwner() == iPlayer and IsFrontier(pPlot, iPlayer) and not pPlot:IsImprovementPillaged() then
			local eResource = pPlot:GetResourceType(-1)
			local connects = CONNECTS[pPlot:GetImprovementType()]
			if TRADE_TECH[eResource] and connects and connects[eResource] and pTeamTechs:HasTech(TRADE_TECH[eResource]) then
				found[eResource] = found[eResource] or {}
				table.insert(found[eResource], pPlot:GetNumResource())
			end
		end
	end

	for _, w in ipairs(WITHHOLD) do
		local iTotal = 0
		if found[w.resource] then
			local iBonus = ResourceBonus(pPlayer, w.type)
			for _, iAmount in ipairs(found[w.resource]) do
				iTotal = iTotal + math.floor(iAmount * (100 + iBonus) / 100)
			end
		end
		local iWithhold = iTotal - math.floor(iTotal * STRATEGIC_PERCENT / 100)
		for pCity in pPlayer:Cities() do
			local iWant = pCity:GetID() == pCapital:GetID() and iWithhold or 0
			if pCity:GetNumRealBuilding(w.building) ~= iWant then pCity:SetNumRealBuilding(w.building, iWant) end
		end
	end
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
	GrantWoodenFort(pPlayer)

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
		ReleaseIfUnsupported(Map.GetPlotByIndex(idx), iPlayer)
	end

	-- 3. Cities absorb the frontier next to them.
	local bSlowStep = (Game.GetGameTurn() % INCORPORATE_INTERVAL == 0)
	for pCity in pPlayer:Cities() do
		IncorporateAroundCity(iPlayer, pCity, bSlowStep)
	end

	UpdateStrategic(iPlayer)

	-- 4. Tribute and upkeep from what is still frontier.
	local iTributeTimes100, iTiles, iForts = 0, 0, 0
	for idx = 0, iNumPlots - 1 do
		local pPlot = Map.GetPlotByIndex(idx)
		if IsFrontier(pPlot, iPlayer) then
			iTiles = iTiles + 1
			if IsIntactFort(pPlot) then iForts = iForts + 1 end
			local iPercent = HasFortSupport(pPlot, iPlayer, true) and TRIBUTE_PERCENT or WOODEN_TRIBUTE_PERCENT
			for _, eYield in ipairs(TRIBUTE_YIELDS) do
				iTributeTimes100 = iTributeTimes100 + pPlot:GetYield(eYield) * iPercent
			end
		end
	end
	if iTiles == 0 then return end

	local iTribute = math.floor(iTributeTimes100 / 100)
	local iUpkeep  = iForts * FORT_UPKEEP
	local iNet     = iTribute - iUpkeep
	if iNet < 0 then
		iNet = -math.min(-iNet, pPlayer:GetGold())   -- never push the treasury below zero
	end
	local iGoldBefore = pPlayer:GetGold()
	if iNet ~= 0 then pPlayer:ChangeGold(iNet) end
	-- For the test console. Listeners must only read.
	LuaEvents.Civ51FrontierPaid(iPlayer, iTiles, iTribute, iUpkeep, iGoldBefore, pPlayer:GetGold())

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
	if not IsFrontierPower(iPlayer) then return end
	local pPlot = Map.GetPlot(iX, iY)
	if pPlot == nil then return end
	if not IsFortType(eImprovement) then   -- a mine or pasture on frontier may connect a resource
		if IsFrontier(pPlot, iPlayer) then UpdateStrategic(iPlayer) end
		return
	end
	if pPlot:IsWater() then return end
	if pPlot:GetOwner() == -1 then
		pPlot:SetOwner(iPlayer, -1, true, true)
	end
	if pPlot:GetOwner() ~= iPlayer then return end
	ClaimAround(iPlayer, pPlot)
	UpdateStrategic(iPlayer)

	if iPlayer == Game.GetActivePlayer() then
		Players[iPlayer]:AddNotification(NotificationTypes.NOTIFICATION_GENERIC,
			"Your fort has claimed the unowned land around it as frontier.",
			"Frontier Fort", iX, iY)
	end
end
GameEvents.BuildFinished.Add(OnBuildFinished)
LuaEvents.Civ51BuildFinished.Add(OnBuildFinished)   -- sent by the test console, single player only

-- Sent by the test console when it removes a fort, single player only. In normal
-- play the land goes on the owner's next turn, in OnPlayerDoTurn.
local function OnFortRemoved(iX, iY)
	local pFortPlot = Map.GetPlot(iX, iY)
	if pFortPlot == nil then return end
	local iPlayer = pFortPlot:GetOwner()
	if not IsFrontierPower(iPlayer) then return end
	for _, pPlot in ipairs(PlotsInRange(iX, iY, FRONTIER_RADIUS)) do
		ReleaseIfUnsupported(pPlot, iPlayer)
	end
	UpdateStrategic(iPlayer)
end
LuaEvents.Civ51FortRemoved.Add(OnFortRemoved)

-- A new city takes over the frontier tiles right next to it.
local function OnPlayerCityFounded(iPlayer, iX, iY)
	if not IsFrontierPower(iPlayer) then return end
	local pPlot = Map.GetPlot(iX, iY)
	local pCity = pPlot and pPlot:GetPlotCity()
	if pCity ~= nil then
		IncorporateAroundCity(iPlayer, pCity, false)
		UpdateStrategic(iPlayer)
	end
end
GameEvents.PlayerCityFounded.Add(OnPlayerCityFounded)

print("Spheres of Influence loaded: frontier radius " .. FRONTIER_RADIUS .. ", tribute " .. TRIBUTE_PERCENT .. "%, wooden fort " .. (IMPROVEMENT_WOODEN_FORT and "ready" or "MISSING") .. ", strategic resources " .. (#WITHHOLD > 0 and (STRATEGIC_PERCENT .. "%") or "MISSING"))
