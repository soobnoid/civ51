-- civ51: checks at the start of a multiplayer game that everyone has the same
-- pack. The game itself does not: it only compares its own version number.
--
-- Each machine says in chat which pack it has and how much data it loaded. The
-- others compare that with their own and tell their player in a notification.
-- It only reads the game and shows messages, so it cannot put players out of
-- step. tools/make-dlc.js adds it to every pack and fills in SHARED_ID, which
-- is the same on Windows, Linux and Mac for the same version of the mods.

local SHARED_ID = "@@SHARED@@"
local SAY_AFTER   = 3    -- seconds after the game appears
local REPEAT_AFTER = 20  -- say it again if someone has not been heard by then
local GIVE_UP_AFTER = 45

-- Tables the mods add to, or whose size would show that other content differs.
-- Rows missing here is what a pack whose data did not load looks like.
local TABLES = { "Technologies", "Improvements", "BuildingClasses", "Buildings", "Units", "Policies" }

local function CountRows()
	local counts = {}
	for i, name in ipairs(TABLES) do
		local n = 0
		for _ in DB.Query("SELECT ID FROM " .. name) do n = n + 1 end
		counts[i] = n
	end
	return table.concat(counts, "-")
end

local function DataLoaded()
	for _ in DB.Query("SELECT Name FROM Defines WHERE Name = 'CIV51_PACK'") do return true end
	return false
end

local g_sRows = CountRows()
local g_bData = DataLoaded()
local g_Heard = {}      -- player -> "same", or what is wrong
local g_fTime, g_fSaidAt, g_iSaid, g_bDone = 0, 0, 0, false

local function Name(iPlayer)
	local name = Players[iPlayer]:GetNickName()
	if name == nil or name == "" then name = Players[iPlayer]:GetName() end
	return name
end

local function Notify(sSummary, sText)
	print("CIV51CHECK " .. sSummary .. ": " .. sText)
	Players[Game.GetActivePlayer()]:AddNotification(NotificationTypes.NOTIFICATION_GENERIC, sText, sSummary, -1, -1)
end

local function Say()
	g_iSaid = g_iSaid + 1
	g_fSaidAt = g_fTime
	Network.SendChat("civ51 pack " .. SHARED_ID .. ", data " .. g_sRows .. (g_bData and "" or " (did not load)"), -1, -1)
end

-- The other people in the game right now.
local function Others()
	local list = {}
	for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
		if i ~= Game.GetActivePlayer() and Players[i]:IsHuman() and Network.IsPlayerConnected(i) then list[#list + 1] = i end
	end
	return list
end

local function OnChat(iFrom, _, text)
	if iFrom == Game.GetActivePlayer() or type(text) ~= "string" then return end
	local sId, sRows = string.match(text, "^civ51 pack (%w+), data ([%d%-]+)")
	if sId == nil then return end
	local sNow = "same"
	if string.find(text, "did not load", 1, true) then
		sNow = Name(iFrom) .. " has the civ51 pack, but its data did not load. Do not play on: the game will go out of step."
	elseif sId ~= SHARED_ID then
		sNow = Name(iFrom) .. " has a different version of the civ51 pack (" .. sId .. ", yours is " .. SHARED_ID .. "). Everyone should update and install it again before playing."
	elseif sRows ~= g_sRows then
		sNow = Name(iFrom) .. " has the same civ51 pack, but different game data (" .. sRows .. ", yours is " .. g_sRows .. "). Check that everyone has the same DLC switched on."
	end
	if g_Heard[iFrom] == sNow then return end   -- said twice
	-- First word from someone, a while after ours: they were still loading and missed it.
	if g_Heard[iFrom] == nil and g_iSaid > 0 and g_fTime - g_fSaidAt > 2 then Say() end
	g_Heard[iFrom] = sNow
	if sNow ~= "same" then Notify("Packs do not match", sNow) end
end

local function OnUpdate(fDTime)
	if g_bDone then return end
	g_fTime = g_fTime + fDTime
	if g_iSaid == 0 and g_fTime >= SAY_AFTER then
		Say()
		if not g_bData then
			Notify("Packs do not match", "The civ51 pack's data did not load on this computer. Do not play on: the game will go out of step.")
		end
	end
	if g_iSaid == 0 then return end

	local missing, bAllSame, others = {}, g_bData, Others()
	for _, i in ipairs(others) do
		if g_Heard[i] == nil then missing[#missing + 1] = Name(i) end
		if g_Heard[i] ~= "same" then bAllSame = false end
	end
	if #missing == 0 then
		-- Wait for the repeat time before finishing alone, in case someone is still loading.
		if #others > 0 or g_fTime >= GIVE_UP_AFTER then
			g_bDone = true
			if bAllSame and #others > 0 then Notify("Packs match", "Everyone has the same civ51 pack (" .. SHARED_ID .. ").") end
		end
	elseif g_iSaid == 1 and g_fTime >= REPEAT_AFTER then
		Say()   -- they may have been loading the first time
	elseif g_fTime >= GIVE_UP_AFTER then
		g_bDone = true
		Notify("Packs do not match", "No answer from " .. table.concat(missing, ", ") .. " about the civ51 pack. They may not have it, or have an old version. Everyone should install the same one before playing.")
	end
end

if Game:IsNetworkMultiPlayer() then
	Events.GameMessageChat.Add(OnChat)
	-- Time counts from when the map appears, not while it loads.
	Events.LoadScreenClose.Add(function() ContextPtr:SetUpdate(OnUpdate) end)
	print("CIV51CHECK ready, pack " .. SHARED_ID .. ", data " .. g_sRows)
end
