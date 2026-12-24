-- Spheres of Influence: tints frontier tiles in their owner's colour.
--
-- This file only draws. Every player sees their own version of the map, so it
-- must never change the game.

include("FLuaVector")

-- Styles from the game's Overlays/Highlights.xml. Nothing in the stock game
-- uses these two, so clearing them does not remove its own highlights.
local FILL_STYLE    = "SampleFilledHex"
local OUTLINE_STYLE = "TempBorder"

local FILL_ALPHA    = 0.30   -- 0 is invisible, 1 is solid
local OUTLINE_ALPHA = 0.60
local LIGHTEN       = 0.35   -- how far to move the owner's colour towards white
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

	Events.ClearHexHighlightStyle(FILL_STYLE)
	Events.ClearHexHighlightStyle(OUTLINE_STYLE)
	for _, pPlot in ipairs(tiles) do
		local c = OwnerColour(pPlot:GetOwner())
		local hex = ToHexFromGrid(Vector2(pPlot:GetX(), pPlot:GetY()))
		Events.SerialEventHexHighlight(hex, true, Vector4(c[1], c[2], c[3], FILL_ALPHA), FILL_STYLE)
		Events.SerialEventHexHighlight(hex, true, Vector4(c[1], c[2], c[3], OUTLINE_ALPHA), OUTLINE_STYLE)
	end
	print("SOIOVERLAY tiles=" .. #tiles)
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
