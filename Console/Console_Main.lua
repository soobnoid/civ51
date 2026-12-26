-- Test console: typed commands for testing mods.
--
-- Commands change this machine's game directly. In multiplayer that would put
-- the players out of sync, so the console switches itself off there.

include("FLuaVector")

local TARGET_STYLE  = "EditorHexStyle1"   -- a tile highlight the stock game does not use
local STEP_SECONDS  = 0.25                -- pause between two steps of "run"
local STUCK_SECONDS = 120                 -- give up on a turn after this long
local MAX_LINES     = 200

---------------------------------------------------------------- output
local g_iLines = 0

local function Say(text)
	text = tostring(text)
	print("CONSOLE " .. text)
	if g_iLines >= MAX_LINES then
		Controls.Output:DestroyAllChildren()
		g_iLines = 0
	end
	g_iLines = g_iLines + 1
	local line = {}
	ContextPtr:BuildInstanceForControl("Line", line, Controls.Output)
	line.Text:SetText(text)
	line.Box:SetSizeY(math.max(20, line.Text:GetSizeY() + 4))
	Controls.Output:CalculateSize()
	Controls.Scroll:CalculateInternalSize()
	Controls.Scroll:SetScrollValue(1)
end

---------------------------------------------------------------- the tile commands act on
-- Follows the mouse until "at" or "here" fixes it. The last tile under the
-- mouse is kept while the mouse is over the console itself.
local g_Tile, g_bFixed = nil, false
local g_sShown = nil

local function PlotName(pPlot)
	local terrain = GameInfo.Terrains[pPlot:GetTerrainType()]
	return pPlot:GetX() .. "," .. pPlot:GetY() .. (terrain and (" " .. Locale.ConvertTextKey(terrain.Description)) or "")
end

local function MouseOverPanel()
	local x, y = UIManager:GetMousePos()
	local w = UIManager:GetScreenSizeVal()
	return math.abs(x - w / 2) <= 320 and y >= 60 and y <= 390
end

local function UpdateTile()
	if not g_bFixed then
		local ok, bOver = pcall(MouseOverPanel)
		if not (ok and bOver) then
			local pPlot = Map.GetPlot(UI.GetMouseOverHex())
			if pPlot ~= nil then g_Tile = pPlot end
		end
	end
	local sTile = g_Tile and PlotName(g_Tile) or "none"
	if sTile ~= g_sShown then
		g_sShown = sTile
		Controls.TileLabel:SetText("Tile: " .. sTile .. (g_bFixed and " (fixed)" or " (follows the mouse)"))
		Events.ClearHexHighlightStyle(TARGET_STYLE)
		if g_Tile then
			Events.SerialEventHexHighlight(ToHexFromGrid(Vector2(g_Tile:GetX(), g_Tile:GetY())), true, Vector4(1, 1, 1, 1), TARGET_STYLE)
		end
	end
end

local function NeedTile()
	if g_Tile == nil then error("Point at a tile on the map first.", 0) end
	return g_Tile
end

local function Me() return Players[Game.GetActivePlayer()] end

-- Finds a row by a short name: "pikeman" finds UNIT_PIKEMAN.
local function Find(sTable, sPrefix, sName)
	if sName == nil then error("Say which one, for example: " .. string.lower(string.sub(sPrefix, 1, -2)) .. " ...", 0) end
	local want = string.upper(sName)
	local row = GameInfo[sTable][want] or GameInfo[sTable][sPrefix .. want]
	if row then return row end
	local close = {}
	for r in GameInfo[sTable]() do
		if string.find(r.Type, want, 1, true) then close[#close + 1] = string.lower(string.sub(r.Type, #sPrefix + 1)) end
	end
	if #close == 1 then return GameInfo[sTable][sPrefix .. string.upper(close[1])] end
	error("No match for '" .. sName .. "'." .. (#close > 0 and (" Did you mean: " .. table.concat(close, ", ", 1, math.min(#close, 8)) .. "?") or ""), 0)
end

---------------------------------------------------------------- running turns
local g_Run = nil   -- { goal, start, turn, waited, total, tries, pause, automated, done }

local function StartRun(iTurns, done)
	local iTurn = Game.GetGameTurn()
	g_Run = { goal = iTurn + iTurns, start = iTurn, turn = iTurn, waited = 0, total = 0, tries = 0, pause = 0, automated = {}, done = done }
	Controls.Panel:SetHide(true)   -- the game will not end a turn while the text box has the keyboard
end

-- bReached: whether all the turns were played. A test that asked for the turns
-- carries on from here; otherwise the console comes back.
local function StopRun(sWhy, bReached)
	for _, id in ipairs(g_Run.automated) do
		local pCity = Me():GetCityByID(id)
		if pCity then pCity:SetProductionAutomated(false) end
	end
	local iPlayed, fTotal, done = Game.GetGameTurn() - g_Run.start, g_Run.total, g_Run.done
	g_Run = nil
	if done then return done(bReached, sWhy) end
	Controls.OpenButton:SetText("Console")
	Controls.Panel:SetHide(false)
	Say(sWhy)
	if iPlayed > 0 then Say(string.format("%d turns in %.0f seconds, %.1f seconds each.", iPlayed, fTotal, fTotal / iPlayed)) end
	Controls.Entry:TakeFocus()
end

local function PickResearch(pPlayer)
	local best
	for tech in GameInfo.Technologies() do
		if pPlayer:CanResearch(tech.ID) and (best == nil or tech.Cost < best.Cost) then best = tech end
	end
	if best then Network.SendResearch(best.ID, pPlayer:GetNumFreeTechs(), -1, false) end
	return best ~= nil
end

local function PickPolicy(pPlayer)
	for policy in GameInfo.Policies() do
		if pPlayer:CanAdoptPolicy(policy.ID) then Network.SendUpdatePolicies(policy.ID, true, true) return true end
	end
	for branch in GameInfo.PolicyBranchTypes() do
		if pPlayer:CanUnlockPolicyBranch(branch.ID) and not pPlayer:IsPolicyBranchUnlocked(branch.ID) then
			Network.SendUpdatePolicies(branch.ID, false, true) return true
		end
	end
	return false
end

local function PickProduction(pPlayer)
	for pCity in pPlayer:Cities() do
		if not pCity:IsProduction() and not pCity:IsPuppet() and not pCity:IsProductionAutomated() then
			pCity:SetProductionAutomated(true)
			g_Run.automated[#g_Run.automated + 1] = pCity:GetID()
		end
	end
	return true
end

local function PickPromotions(pPlayer)
	for pUnit in pPlayer:Units() do
		if pUnit:IsPromotionReady() then
			for promotion in GameInfo.UnitPromotions() do
				if pUnit:CanPromote(promotion.ID, -1) then pUnit:Promote(promotion.ID, -1) break end
			end
		end
	end
	return true
end

local function SkipUnits(pPlayer)
	for _ = 1, 300 do
		local pUnit = pPlayer:GetFirstReadyUnit()
		if pUnit == nil then break end
		pUnit:FinishMoves()
	end
	return true
end

local function Unstack(pPlayer)
	local pUnit = pPlayer:GetFirstReadyUnit()
	if pUnit then pUnit:JumpToNearestValidPlot() end
	return pUnit ~= nil
end

local Blocks = EndTurnBlockingTypes
local g_Answers = {
	[Blocks.ENDTURN_BLOCKING_RESEARCH]          = PickResearch,
	[Blocks.ENDTURN_BLOCKING_FREE_TECH]         = PickResearch,
	[Blocks.ENDTURN_BLOCKING_POLICY]            = PickPolicy,
	[Blocks.ENDTURN_BLOCKING_FREE_POLICY]       = PickPolicy,
	[Blocks.ENDTURN_BLOCKING_PRODUCTION]        = PickProduction,
	[Blocks.ENDTURN_BLOCKING_UNIT_PROMOTION]    = PickPromotions,
	[Blocks.ENDTURN_BLOCKING_UNIT_NEEDS_ORDERS] = SkipUnits,
	[Blocks.ENDTURN_BLOCKING_STACKED_UNITS]     = Unstack,
}

local function BlockName(eBlock)
	for name, value in pairs(Blocks) do
		if value == eBlock then return string.lower((string.gsub(string.gsub(name, "ENDTURN_BLOCKING_", ""), "_", " "))) end
	end
	return tostring(eBlock)
end

local function StepRun(fDTime)
	local r = g_Run
	r.waited, r.total = r.waited + fDTime, r.total + fDTime
	r.pause = r.pause - fDTime
	if r.pause > 0 then return end
	r.pause = STEP_SECONDS

	local iTurn = Game.GetGameTurn()
	if iTurn ~= r.turn then r.turn, r.waited, r.tries = iTurn, 0, 0 end
	Controls.OpenButton:SetText("Stop (" .. math.max(0, r.goal - iTurn) .. " turns left)")

	local pPlayer = Me()
	if not pPlayer:IsAlive() then return StopRun("Stopped on turn " .. iTurn .. ": you have been defeated.") end
	if r.waited > STUCK_SECONDS then return StopRun("Stopped: turn " .. iTurn .. " has not ended after " .. STUCK_SECONDS .. " seconds.") end
	if UI.GetLeaderHeadRootUp() then   -- another leader wants to talk; decline
		UI.SetLeaderHeadRootUp(false)
		UI.RequestLeaveLeader()
		return
	end
	if not pPlayer:IsTurnActive() or Game.IsProcessingMessages() then return end
	if iTurn >= r.goal then return StopRun("Done. It is turn " .. iTurn .. ".", true) end

	local eBlock = pPlayer:GetEndTurnBlockingType()
	if eBlock == Blocks.NO_ENDTURN_BLOCKING_TYPE or eBlock == -1 or eBlock == Blocks.ENDTURN_BLOCKING_UNITS then
		Game.DoControl(GameInfoTypes.CONTROL_FORCEENDTURN)
		return
	end
	r.tries = r.tries + 1
	local answer = g_Answers[eBlock]
	if answer == nil or r.tries > 40 or not answer(pPlayer) then
		StopRun("Stopped on turn " .. iTurn .. ": the game is waiting for you (" .. BlockName(eBlock) .. "). Deal with it, then run again.")
	end
end

---------------------------------------------------------------- commands
local g_Commands, g_Order = {}, {}
local function Command(name, usage, help, fn)
	g_Commands[name] = { usage = usage, help = help, fn = fn }
	g_Order[#g_Order + 1] = name
end

Command("help", "help", "Lists the commands.", function()
	for _, name in ipairs(g_Order) do Say(g_Commands[name].usage .. "  -  " .. g_Commands[name].help) end
end)

Command("run", "run 20", "Plays turns by themselves. Makes simple choices for you; units without orders wait.", function(n)
	local iTurns = math.floor(tonumber(n) or 1)
	if iTurns < 1 then error("Give a number of turns, for example: run 20", 0) end
	Say("Running " .. iTurns .. " turns. Click the Stop button to stop.")
	StartRun(iTurns)
end)

-- Puts a fort on a tile for a player, and announces it the way the game does
-- when a worker finishes one, so that mods react to it.
local function PlaceFort(pPlot, id, iPlayer)
	pPlot:SetImprovementType(id)
	LuaEvents.Civ51BuildFinished(iPlayer, pPlot:GetX(), pPlot:GetY(), id)
end

-- Removes the improvement, and lets Spheres of Influence release land that
-- depended on a fort here.
local function RazeTile(pPlot)
	pPlot:SetImprovementType(-1)
	LuaEvents.Civ51FortRemoved(pPlot:GetX(), pPlot:GetY())
end

local function PutFort(sType)
	local pPlot, id = NeedTile(), GameInfoTypes[sType]
	if id == nil then error("This game does not have " .. sType .. ". Is Spheres of Influence in the pack?", 0) end
	if pPlot:IsWater() or pPlot:IsCity() or pPlot:IsMountain() then error("A fort cannot stand there.", 0) end
	PlaceFort(pPlot, id, Game.GetActivePlayer())
	Say("Built at " .. PlotName(pPlot) .. ".")
end
Command("wood", "wood", "Puts a wooden fort on the tile.", function() PutFort("IMPROVEMENT_CIV51_WOODEN_FORT") end)
Command("fort", "fort", "Puts a stone fort on the tile.", function() PutFort("IMPROVEMENT_FORT") end)
Command("raze", "raze", "Removes the improvement on the tile.", function()
	local pPlot = NeedTile()
	if pPlot:GetImprovementType() == -1 then
		Say("There is nothing to remove at " .. PlotName(pPlot) .. ".")
		return
	end
	RazeTile(pPlot)
	Say("Removed the improvement at " .. PlotName(pPlot) .. ".")
end)

Command("unit", "unit pikeman 2", "Adds units of yours on the tile.", function(sName, n)
	local pPlot, row = NeedTile(), Find("Units", "UNIT_", sName)
	local iCount = math.max(1, math.min(20, math.floor(tonumber(n) or 1)))
	for _ = 1, iCount do
		local pUnit = Me():InitUnit(row.ID, pPlot:GetX(), pPlot:GetY())
		if pUnit then pUnit:JumpToNearestValidPlot() end
	end
	Say("Added " .. iCount .. " x " .. Locale.ConvertTextKey(row.Description) .. ".")
end)

Command("city", "city", "Founds a city of yours on the tile.", function()
	local pPlot = NeedTile()
	if pPlot:IsWater() or pPlot:IsCity() or pPlot:IsMountain() then error("A city cannot stand there.", 0) end
	Me():InitCity(pPlot:GetX(), pPlot:GetY())
	Say("Founded at " .. PlotName(pPlot) .. ".")
end)

Command("gold", "gold 500", "Gives you gold.", function(n)
	Me():ChangeGold(math.floor(tonumber(n) or 500))
	Say("You have " .. Me():GetGold() .. " gold.")
end)

Command("tech", "tech gunpowder", "Gives you a technology.", function(sName)
	local row = Find("Technologies", "TECH_", sName)
	Teams[Me():GetTeam()]:SetHasTech(row.ID, true, Game.GetActivePlayer(), false, false)
	Say("You know " .. Locale.ConvertTextKey(row.Description) .. ".")
end)

Command("reveal", "reveal", "Shows the whole map.", function()
	local iTeam = Game.GetActiveTeam()
	for i = 0, Map.GetNumPlots() - 1 do
		local pPlot = Map.GetPlotByIndex(i)
		if not pPlot:IsRevealed(iTeam, false) then pPlot:SetRevealed(iTeam, true) end
	end
	Say("Map revealed.")
end)

Command("frontier", "frontier", "Lists each player's frontier and forts.", function()
	local rows = {}
	for i = 0, Map.GetNumPlots() - 1 do
		local pPlot = Map.GetPlotByIndex(i)
		local iOwner = pPlot:GetOwner()
		if iOwner ~= -1 and not pPlot:IsCity() and pPlot:GetCityPurchaseID() == -1 then
			local r = rows[iOwner] or { tiles = 0, wood = 0, stone = 0 }
			rows[iOwner] = r
			r.tiles = r.tiles + 1
			local eImprovement = pPlot:GetImprovementType()
			if eImprovement == GameInfoTypes.IMPROVEMENT_FORT then r.stone = r.stone + 1 end
			if eImprovement == GameInfoTypes.IMPROVEMENT_CIV51_WOODEN_FORT then r.wood = r.wood + 1 end
		end
	end
	local bAny = false
	for iPlayer = 0, GameDefines.MAX_CIV_PLAYERS - 1 do
		local r = rows[iPlayer]
		if r then
			bAny = true
			Say(Players[iPlayer]:GetName() .. ": " .. r.tiles .. " frontier tiles, " .. r.wood .. " wooden forts, " .. r.stone .. " forts, " .. Players[iPlayer]:GetGold() .. " gold")
		end
	end
	if not bAny then Say("Nobody has any frontier.") end
end)

Command("at", "at 23 14", "Fixes the tile that commands act on.", function(x, y)
	local pPlot = Map.GetPlot(tonumber(x) or -1, tonumber(y) or -1)
	if pPlot == nil then error("There is no such tile.", 0) end
	g_Tile, g_bFixed, g_sShown = pPlot, true, nil
	UI.LookAt(pPlot, 0)
end)
Command("here", "here", "Fixes the tile to the selected unit's.", function()
	local pUnit = UI.GetHeadSelectedUnit()
	if pUnit == nil then error("No unit is selected.", 0) end
	g_Tile, g_bFixed, g_sShown = pUnit:GetPlot(), true, nil
end)
Command("mouse", "mouse", "Lets the tile follow the mouse again.", function() g_bFixed, g_sShown = false, nil end)

---------------------------------------------------------------- test
-- Checks the frontier rules in the running game. The expected numbers are
-- written out here on purpose, and not read from SOI_Main.lua, so that a change
-- there by mistake shows up as a failure.
local WOOD, STONE = GameInfoTypes.IMPROVEMENT_CIV51_WOODEN_FORT, GameInfoTypes.IMPROVEMENT_FORT
local CLAIM_RANGE, WOOD_PERCENT, STONE_PERCENT, UPKEEP = 2, 10, 25, 1

local g_Test = nil   -- { ok, bad, skipped, forts, paid }

local function Around(pPlot, iRange)
	local plots = {}
	for dx = -iRange, iRange do
		for dy = -iRange, iRange do
			local p = Map.PlotXYWithRangeCheck(pPlot:GetX(), pPlot:GetY(), dx, dy, iRange)
			if p then plots[#plots + 1] = p end
		end
	end
	return plots
end

local function Distance(a, b) return Map.PlotDistance(a:GetX(), a:GetY(), b:GetX(), b:GetY()) end
local function IsFrontierOf(p, iPlayer) return p:GetOwner() == iPlayer and not p:IsCity() and p:GetCityPurchaseID() == -1 end
local function CanBuildOn(p) return not p:IsWater() and not p:IsMountain() and not p:IsCity() end

local function CountFrontier(plots, iPlayer)
	local n = 0
	for _, p in ipairs(plots) do if IsFrontierOf(p, iPlayer) then n = n + 1 end end
	return n
end

-- What the frontier should pay, worked out separately from the mod.
local function ExpectedPay(iPlayer)
	local frontier, forts = {}, {}
	for i = 0, Map.GetNumPlots() - 1 do
		local p = Map.GetPlotByIndex(i)
		if IsFrontierOf(p, iPlayer) then frontier[#frontier + 1] = p end
		if p:GetOwner() == iPlayer and p:GetImprovementType() == STONE and not p:IsImprovementPillaged() then forts[#forts + 1] = p end
	end
	local iSum, iForts = 0, 0
	for _, p in ipairs(frontier) do
		local iPercent = WOOD_PERCENT
		for _, f in ipairs(forts) do if Distance(p, f) <= CLAIM_RANGE then iPercent = STONE_PERCENT end end
		iSum = iSum + (p:GetYield(YieldTypes.YIELD_FOOD) + p:GetYield(YieldTypes.YIELD_PRODUCTION) + p:GetYield(YieldTypes.YIELD_GOLD)) * iPercent
		local e = p:GetImprovementType()
		if (e == WOOD or e == STONE) and not p:IsImprovementPillaged() then iForts = iForts + 1 end
	end
	return #frontier, math.floor(iSum / 100), iForts * UPKEEP
end

LuaEvents.Civ51FrontierPaid.Add(function(iPlayer, iTiles, iTribute, iUpkeep, iBefore, iAfter)
	if g_Test == nil or iPlayer ~= Game.GetActivePlayer() then return end
	local iWantTiles, iWantTribute, iWantUpkeep = ExpectedPay(iPlayer)
	g_Test.paid = {
		got = iTiles .. " tiles, " .. iTribute .. " tribute, " .. iUpkeep .. " upkeep",
		want = iWantTiles .. " tiles, " .. iWantTribute .. " tribute, " .. iWantUpkeep .. " upkeep",
		net = iTribute - iUpkeep, before = iBefore, after = iAfter,
	}
end)

local function Check(sName, got, want)
	if got == want then
		g_Test.ok = g_Test.ok + 1
		Say("ok   " .. sName)
	else
		g_Test.bad = g_Test.bad + 1
		Say("FAIL " .. sName .. ": got " .. tostring(got) .. ", wanted " .. tostring(want))
	end
end

local function Skip(sName, sWhy)
	g_Test.skipped = g_Test.skipped + 1
	Say("skip " .. sName .. ": " .. sWhy)
end

-- Land with nothing on it, far enough from everyone. Returns the middle tile,
-- a place for a rival's fort 4 tiles away, and one for a city 3 tiles away.
local function FindSite()
	local best
	for i = 0, Map.GetNumPlots() - 1 do
		local c = Map.GetPlotByIndex(i)
		if CanBuildOn(c) and c:GetOwner() == -1 and c:GetNumUnits() == 0 then
			local iLand, iWater = 0, 0
			for _, p in ipairs(Around(c, CLAIM_RANGE)) do
				if p:IsWater() then iWater = iWater + 1 else iLand = iLand + 1 end
			end
			-- Some water nearby is better: it shows that forts leave it alone.
			local iScore = iLand + (iWater > 0 and 10 or 0)
			if iLand >= 12 and (best == nil or iScore > best.score) then
				local bClear, pRival, pCity = true, nil, nil
				for _, p in ipairs(Around(c, 6)) do
					local d = Distance(c, p)
					if p:GetOwner() ~= -1 or p:IsCity() or p:GetImprovementType() ~= -1 or (d <= 4 and p:GetNumUnits() > 0) then bClear = false break end
					if CanBuildOn(p) then
						if d == 4 then pRival = pRival or p end
						if d == 3 then pCity = pCity or p end
					end
				end
				if bClear and pRival and pCity then best = { score = iScore, centre = c, rival = pRival, city = pCity } end
			end
		end
	end
	return best
end

local function FindRival()
	for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
		if i ~= Game.GetActivePlayer() and Players[i] and Players[i]:IsAlive() then return i end
	end
end

local function TestFort(pPlot, id, iPlayer)
	g_Test.forts[#g_Test.forts + 1] = pPlot
	PlaceFort(pPlot, id, iPlayer)
end

local function RazeTestForts()
	for _, p in ipairs(g_Test.forts) do
		local e = p:GetImprovementType()
		if e == WOOD or e == STONE then RazeTile(p) end
	end
	g_Test.forts = {}
end

local function Turns(n)
	g_Test.paid = nil
	coroutine.yield(n)
end

local function CheckPay(sName)
	local paid = g_Test.paid
	Check(sName, paid and paid.got or "no payment", paid and paid.want or "a payment")
end

-- Puts 5 iron on a tile and mines it, then checks how much of it counts.
local function TestStrategic(iMe, pMe, c, land)
	local IRON, MINE = GameInfoTypes.RESOURCE_IRON, GameInfoTypes.IMPROVEMENT_MINE
	local function Iron() return pMe:GetNumResourceTotal(IRON, false) end
	local function FindTile(fnWanted)
		for _, p in ipairs(land) do
			if p ~= c and CanBuildOn(p) and p:GetResourceType(-1) == -1 and p:GetImprovementType() == -1 and fnWanted(p) then return p end
		end
	end
	local pFrontier = FindTile(function(p) return IsFrontierOf(p, iMe) end)
	local pCityLand = FindTile(function(p) return p:GetOwner() == iMe and p:GetCityPurchaseID() ~= -1 end)
	if pFrontier == nil then return Skip("strategic resources", "no free frontier tile") end
	Teams[pMe:GetTeam()]:SetHasTech(GameInfoTypes.TECH_BRONZE_WORKING, true, iMe, false, false)
	local iWhole = 5
	local leader = GameInfo.Leaders[pMe:GetLeaderType()]
	if leader and leader.Type == "LEADER_CATHERINE" then iWhole = 10 end   -- Russia finds twice as much

	-- Both mines stay for the turn, to show that only the frontier one is halved.
	local iBefore, iCity, iHalf = Iron(), 0, math.floor(iWhole / 2)
	if pCityLand then
		pCityLand:SetResourceType(IRON, 5)
		PlaceFort(pCityLand, MINE, iMe)
		iCity = iWhole
		Check("iron on city land counts in full", Iron() - iBefore, iCity)
	else
		Skip("iron on city land counts in full", "no free city tile")
	end
	pFrontier:SetResourceType(IRON, 5)
	PlaceFort(pFrontier, MINE, iMe)
	Check("iron on frontier counts half, rounded down", Iron() - iBefore, iCity + iHalf)
	Turns(1)
	if IsFrontierOf(pFrontier, iMe) then
		Check("both are the same a turn later", Iron() - iBefore, iCity + iHalf)
	else
		iCity = iCity + iWhole
		Skip("both are the same a turn later", "the city took the frontier tile")
	end
	RazeTestForts()
	Check("losing the frontier takes only its share", Iron() - iBefore, iCity)
	for _, p in ipairs({ pFrontier, pCityLand }) do
		RazeTile(p)
		p:SetResourceType(-1, 0)
	end
	Check("no iron is left over", Iron(), iBefore)
end

local function FrontierTest()
	local iMe, pMe = Game.GetActivePlayer(), Me()
	local site = FindSite()
	if site == nil then error("There is no empty land for the test. Start a new game with a larger map or fewer civs.", 0) end
	local c = site.centre
	UI.LookAt(c, 0)
	Say("Testing at " .. PlotName(c) .. ".")
	local near, land, water = Around(c, CLAIM_RANGE), {}, {}
	for _, p in ipairs(near) do table.insert(p:IsWater() and water or land, p) end

	TestFort(c, WOOD, iMe)
	if c:GetOwner() == -1 then error("The fort claimed nothing. Was Spheres of Influence ticked when this game was set up?", 0) end
	Check("wooden fort claims the land within 2 tiles", CountFrontier(land, iMe), #land)
	if #water > 0 then Check("water is not claimed", CountFrontier(water, iMe), 0) else Skip("water is not claimed", "no water here") end

	local iRival = FindRival()
	if iRival then
		TestFort(site.rival, WOOD, iRival)
		Check("a rival's fort claims land of its own", site.rival:GetOwner(), iRival)
		Check("a rival's fort does not take your land", CountFrontier(land, iMe), #land)
		RazeTile(site.rival)
		Check("losing it does not touch your land", CountFrontier(land, iMe), #land)
	else
		Skip("a rival's fort", "no other civ is alive")
	end

	Turns(1)
	Check("land is kept over a turn", CountFrontier(land, iMe), #land)
	CheckPay("wooden fort pays 10%, less upkeep")

	TestFort(c, STONE, iMe)
	Check("upgrading to stone keeps the land", CountFrontier(land, iMe), #land)
	Turns(1)
	CheckPay("stone fort pays 25%, less upkeep")

	c:SetImprovementPillaged(true)
	Check("a pillaged fort holds the land until your turn", CountFrontier(land, iMe), #land)
	Turns(1)
	Check("then the land is lost", CountFrontier(land, iMe), 0)
	c:SetImprovementPillaged(false)
	RazeTestForts()

	-- An abandoned fort: nobody owns it, and no one announced it.
	g_Test.forts = { c }
	c:SetImprovementType(WOOD)
	local pUnit = pMe:InitUnit(GameInfoTypes.UNIT_WARRIOR, c:GetX(), c:GetY())
	Turns(1)
	Check("a garrison takes over an abandoned fort", CountFrontier(land, iMe), #land)
	RazeTestForts()
	Check("razing the fort releases the land at once", CountFrontier(land, iMe), 0)
	if pUnit then pUnit:Kill(false, -1) end

	-- More forts than the land can pay for.
	for _, p in ipairs(land) do if CanBuildOn(p) then TestFort(p, WOOD, iMe) end end
	local iGold = pMe:GetGold()
	pMe:SetGold(0)
	Turns(1)
	CheckPay("many forts: tribute and upkeep")
	local paid = g_Test.paid
	if paid and paid.net < 0 and paid.before < -paid.net then
		Check("upkeep never takes gold below zero", paid.after, 0)
	else
		Skip("upkeep never takes gold below zero", "you could afford it this time")
	end
	pMe:SetGold(math.max(iGold, pMe:GetGold()))
	RazeTestForts()

	TestFort(c, WOOD, iMe)
	pMe:InitCity(site.city:GetX(), site.city:GetY())
	Turns(1)
	Check("a city takes the frontier next to it", CountFrontier(Around(site.city, 1), iMe), 0)
	local nearCity = Around(site.city, 3)
	local iBefore = CountFrontier(nearCity, iMe)
	if iBefore > 0 then
		Turns(5)
		Check("then one tile within 3 every 5 turns", iBefore - CountFrontier(nearCity, iMe), 1)
	else
		Skip("then one tile within 3 every 5 turns", "no frontier left near the city")
	end
	TestStrategic(iMe, pMe, c, land)
end

local function EndTest(sWhy)
	RazeTestForts()
	local t = g_Test
	g_Test = nil
	Controls.OpenButton:SetText("Console")
	Controls.Panel:SetHide(false)
	if sWhy then Say(sWhy) end
	Say(string.format("%s: %d ok, %d failed, %d skipped.", sWhy and "Test not finished" or (t.bad == 0 and "Test passed" or "Test FAILED"), t.ok, t.bad, t.skipped))
	Controls.Entry:TakeFocus()
end

-- The test runs as a coroutine, which pauses while the game plays turns.
local function ResumeTest()
	local ok, result = coroutine.resume(g_Test.body)
	if not ok then EndTest(result)
	elseif coroutine.status(g_Test.body) == "dead" then EndTest()
	else
		StartRun(result, function(bReached, sWhy)
			if bReached then ResumeTest() else EndTest(sWhy) end
		end)
	end
end

Command("test", "test", "Checks the frontier rules. Plays about 11 turns and founds a city, so use a game you can throw away.", function()
	g_Test = { ok = 0, bad = 0, skipped = 0, forts = {}, body = coroutine.create(FrontierTest) }
	ResumeTest()
end)

Command("lua", "lua Game.GetGameTurn()", "Runs a line of Lua and shows the result.", nil)
local function RunLua(code)
	if loadstring == nil then error("This build of the game does not allow typed Lua.", 0) end
	local chunk, err = loadstring("return " .. code)
	if chunk == nil then chunk, err = loadstring(code) end
	if chunk == nil then error(err, 0) end
	setfenv(chunk, getfenv(1))
	local results = { chunk() }
	for i = 1, #results do results[i] = tostring(results[i]) end
	Say(#results > 0 and table.concat(results, "  ") or "ok")
end

local function Execute(text)
	local name, rest = string.match(text, "^%s*(%S+)%s*(.-)%s*$")
	if name == nil then return end
	Say("> " .. text)
	name = string.lower(name)
	local command = g_Commands[name]
	if command == nil then Say("Unknown command. Type help for the list.") return end
	local ok, err
	if name == "lua" then
		ok, err = pcall(RunLua, rest)
	else
		local args = {}
		for word in string.gmatch(rest, "%S+") do args[#args + 1] = word end
		ok, err = pcall(command.fn, args[1], args[2])
	end
	if not ok then Say(err) end
end

---------------------------------------------------------------- window
local function Show(bShow)
	Controls.Panel:SetHide(not bShow)
	if bShow then
		if g_iLines == 0 then Say("Point at a tile and type a command. Type help for the list.") end
		g_sShown = nil
		Controls.Entry:TakeFocus()
	else
		Events.ClearHexHighlightStyle(TARGET_STYLE)
	end
end

local function Toggle()
	if g_Run then StopRun("Stopped on turn " .. Game.GetGameTurn() .. ".") else Show(Controls.Panel:IsHidden()) end
end

if PreGame.IsMultiplayerGame() or PreGame.IsHotSeatGame() then
	Controls.OpenButton:SetHide(true)
	print("Test console is off: it only works in single player")
else
	Controls.OpenButton:RegisterCallback(Mouse.eLClick, Toggle)
	Controls.CloseButton:RegisterCallback(Mouse.eLClick, function() Show(false) end)
	Controls.Entry:RegisterCallback(function(text)
		Controls.Entry:ClearString()
		Execute(text)
		if not Controls.Panel:IsHidden() then Controls.Entry:TakeFocus() end
	end)
	ContextPtr:SetInputHandler(function(uiMsg, wParam)
		if uiMsg == KeyEvents.KeyUp and wParam == Keys.VK_OEM_3 then Toggle() return true end   -- the ` key
		if uiMsg == KeyEvents.KeyDown and wParam == Keys.VK_ESCAPE and not Controls.Panel:IsHidden() then Show(false) return true end
		return false
	end)
	ContextPtr:SetUpdate(function(fDTime)
		if g_Run then StepRun(fDTime)
		elseif not Controls.Panel:IsHidden() then UpdateTile() end
	end)
	print("Test console ready")
end
