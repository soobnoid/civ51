-- Spheres of Influence: tints frontier tiles in their owner's colour.
--
-- This file only draws. Every player sees their own version of the map, so it
-- must never change the game.

include("FLuaVector")

-- Two tile highlight styles, defined in pack.json.
--
-- TINT_STYLE is a stock name nothing uses. The pack widens it to fill the tile.
-- Without the pack's version it is a ring just inside each tile. It has to be
-- of type HexContour, the only type that takes its colour from this script.
--
-- LINE_STYLE draws one line around the whole frontier, including the side that
-- faces the owner's cities. Its colour is fixed in pack.json.
local TINT_STYLE = "TempBorder"
local LINE_STYLE = "CIV51_FRONTIER_LINE"

local TINT_ALPHA = 0.45   -- 0 is invisible, 1 is solid
local LIGHTEN    = 0.35   -- how far to move the owner's colour towards white
local MIN_SECONDS   = 0.25   -- shortest time between two redraws

local function IsFrontier(pPlot)
	return pPlot:GetOwner() ~= -1 and not pPlot:IsCity() and pPlot:GetCityPurchaseID() == -1
end

local g_Colours = {}
local function OwnerColour(iPlayer)
	if g_Colours[iPlayer] == nil then
		local _, colour = Players[iPlayer]:GetPlayerColors()   -- the background colour of the player's icons
		local function light(v) return v + (1 - v) * LIGHTEN end
		g_Colours[iPlayer] = { light(colour.x), light(colour.y), light(colour.z) }
	end
	return g_Colours[iPlayer]
end

local g_Drawn = ""

local function Redraw()
	local iTeam = Game.GetActiveTeam()
	local bDebug = Game.IsDebugMode()
	local tiles, key = {}, {}
	for i = 0, Map.GetNumPlots() - 1 do
		local pPlot = Map.GetPlotByIndex(i)
		-- Only land this player has seen, or the tint would give away the map.
		if IsFrontier(pPlot) and pPlot:IsRevealed(iTeam, bDebug) then
			tiles[#tiles + 1] = pPlot
			key[#key + 1] = i .. ":" .. pPlot:GetOwner()
		end
	end

	local sKey = table.concat(key, " ")
	if sKey == g_Drawn then return end
	g_Drawn = sKey

	Events.ClearHexHighlightStyle(TINT_STYLE)
	Events.ClearHexHighlightStyle(LINE_STYLE)
	local iMine, iInSight = 0, 0
	for _, pPlot in ipairs(tiles) do
		local c = OwnerColour(pPlot:GetOwner())
		local hex = ToHexFromGrid(Vector2(pPlot:GetX(), pPlot:GetY()))
		local colour = Vector4(c[1], c[2], c[3], TINT_ALPHA)
		Events.SerialEventHexHighlight(hex, true, colour, TINT_STYLE)
		Events.SerialEventHexHighlight(hex, true, colour, LINE_STYLE)
		if pPlot:GetOwner() == Game.GetActivePlayer() then
			iMine = iMine + 1
			if pPlot:IsVisible(iTeam, false) then iInSight = iInSight + 1 end
		end
	end
	print("SOIOVERLAY tiles=" .. #tiles .. " mine=" .. iMine .. " insight=" .. iInSight)
end

-- Changes only mark the overlay as out of date. The redraw waits for the next
-- frame, when every rule has finished changing who owns what.
local g_bDirty, g_fWait = true, 0
local function MarkDirty() g_bDirty = true end

-- After a load or a change of player, the highlights may be gone, so draw even
-- if nothing changed.
local function MarkAllDirty()
	g_Drawn = nil
	g_bDirty = true
end

ContextPtr:SetUpdate(function(fDTime)
	g_fWait = g_fWait - fDTime
	if g_bDirty and g_fWait <= 0 then
		g_bDirty, g_fWait = false, MIN_SECONDS
		Redraw()
	end
end)

GameEvents.PlayerDoTurn.Add(MarkDirty)
GameEvents.BuildFinished.Add(MarkDirty)
LuaEvents.Civ51BuildFinished.Add(MarkDirty)
LuaEvents.Civ51FortRemoved.Add(MarkDirty)
GameEvents.PlayerCityFounded.Add(MarkDirty)
GameEvents.CityCaptureComplete.Add(MarkDirty)
Events.ActivePlayerTurnStart.Add(MarkDirty)
Events.HexFOWStateChanged.Add(MarkDirty)
Events.SerialEventCityCreated.Add(MarkDirty)
Events.SerialEventCityDestroyed.Add(MarkDirty)
Events.LoadScreenClose.Add(MarkAllDirty)
Events.GameplaySetActivePlayer.Add(MarkAllDirty)
Events.StrategicViewStateChanged.Add(MarkAllDirty)

print("Spheres of Influence overlay loaded")
