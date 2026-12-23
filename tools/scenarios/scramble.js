// Scramble for Africa (Brave New World scenario), packed for multiplayer.
//
// Nothing from the scenario is stored in this repo. The packer copies the
// files from your own install and applies the changes listed here.
//
// A pack built with this scenario changes the game rules for every game
// played while it is installed. Install it to play the scenario, and
// uninstall it afterwards.

module.exports = {
  name: 'Scramble for Africa',
  // Relative to the game's Assets folder.
  source: 'dlc/expansion2/scenarios/scrambleafricascenario',

  // Database files, in the order the scenario's own mod file applies them.
  data: ['ChangeTurnIncrement.xml', 'NewCivilizations.xml', 'TechTreeUpdate.xml'],

  // The game works out golden age costs from this setting, 0.01 per extra city,
  // and drops the fraction. Windows gets 29.9999 where the Mac gets 30, so the
  // cost could differ by 5. This nudge puts both on the same side. It changes no
  // cost at up to 60 cities and 10 golden ages.
  extraData: '<Defines><Update><Where Name="GOLDEN_AGE_THRESHOLD_CITY_MULTIPLIER"/><Set><Value>0.010001</Value></Set></Update></Defines>',

  // The scenario's mod runs one SQL statement that copies every text entry
  // named TXT_KEY_SCRAMBLE_AFRICA_X over the stock entry TXT_KEY_X. The pack
  // cannot run SQL, so the packer writes the same replacements out as rows.
  textPrefix: 'TXT_KEY_SCRAMBLE_AFRICA_',
  textDir: 'dlc/expansion2/gameplay/xml/text',

  // Screens that replace stock ones by name, and the scenario's own script.
  ui: ['SocialPolicyPopup.lua', 'SocialPolicyPopup.xml', 'TextPopup.lua', 'TextPopup.xml',
       'TextPopup_small.xml', 'TurnsRemaining.lua', 'TurnsRemaining.xml'],
  // Scripts loaded in every game.
  contexts: ['TurnsRemaining'],
  // The map names this script to finish map generation.
  gameplay: ['PostProcessAfrica.lua'],

  map: 'RandomAfrica.Civ5Map',
  mapName: 'Scramble for Africa (civ51).Civ5Map',
  // Loading a scenario replaces the lobby's game options with the map's list,
  // which names no turn mode. The game then passes the turn along by team
  // number, starting from the host's team, and hangs waiting for any person on
  // a lower one. Ask for simultaneous turns instead. The option given up only
  // affects randomly placed starts, and has a name of the same length.
  mapPatches: [
    { find: 'GAMEOPTION_DISABLE_START_BIAS', replace: 'GAMEOPTION_SIMULTANEOUS_TURNS' },
  ],

  // Stock setup screens, copied from the install and patched. The game hides
  // the Load Scenario box in the multiplayer setup and switches scenario
  // loading off unless a mod is active. With these changes, choosing this
  // pack's map always loads it as a scenario. Paths are relative to Assets.
  frontend: [
    {
      from: 'ui/frontend/multiplayer/gamesetup/mpgameoptions.lua',
      patches: [
        {
          find: 'PreGame.SetMapScript(mapScriptFileName);',
          replace: 'PreGame.SetMapScript(mapScriptFileName);\n\t\t\tif (string.find(string.lower(mapScriptFileName), "scramble for africa (civ51)", 1, true)) then PreGame.SetLoadWBScenario(true); end -- civ51',
        },
      ],
    },
    {
      from: 'ui/frontend/multiplayer/gamesetup/mpgamesetupscreen.lua',
      patches: [
        {
          find: 'if( bIsModding and IsWBMap(PreGame.GetMapScript()) ) then',
          replace: 'if( (bIsModding or string.find(string.lower(PreGame.GetMapScript()), "scramble for africa (civ51)", 1, true)) and IsWBMap(PreGame.GetMapScript()) ) then -- civ51',
        },
        {
          // Fill the slots with the scenario's players after the stock code clears them.
          find: 'PreGame.ResetSlots();',
          replace: 'PreGame.ResetSlots();\n\tif (PreGame.GetLoadWBScenario()) then UI.ResetScenarioPlayerSlots(true); PreGame.SetGameOption("GAMEOPTION_SIMULTANEOUS_TURNS", true); PreGame.SetGameOption("GAMEOPTION_DYNAMIC_TURNS", false); print("CIV51PACK hosting as scenario"); end -- civ51',
        },
      ],
    },
    {
      // Every player passes through the staging room, the host included.
      from: 'ui/frontend/multiplayer/stagingroom.lua',
      patches: [
        {
          // Four things the host does not send, or the lobby does not do:
          //
          // 1. The "load as scenario" setting. Without it a joining player
          //    gets the bare map: no cities, stock units.
          // 2. The table saying which of the map's players sits in which lobby
          //    slot. The game never fills it in on a joining machine, and all
          //    zeros is not "unchanged": it shifts every civ by one, so the
          //    machines disagree about who owns what.
          // 3. Civs for slots left on random. The launch would pick unrelated
          //    leaders, which then stay.
          //
          // 4. Whether to keep the difficulty chosen in the lobby. If not, the map
          //    changes it during the launch, the host and a joining player pick up
          //    different values for the whole game, and it resyncs after turn 1.
          //
          // So every machine works out the same seating from the civs shown
          // in the lobby. Each of the map's civs is used exactly once: picking
          // one the computer has swaps the two, and one another person has is
          // refused. Each player sets their own slot; the host sets the rest.
          find: 'function UpdateDisplay()',
          replace: `-- civ51: play this pack's map as a scenario, seated the same way on every machine.
local g_civ51Roster = { "BRAZIL", "ENGLAND", "FRANCE", "GERMANY", "ROME", "PORTUGAL", "EGYPT", "MOROCCO", "OTTOMAN", "AMERICA", "ETHIOPIA", "ZULU" }; -- the map's order
local g_civ51Seats = {}; -- slot -> roster index, as last worked out
local g_civ51Busy = false; -- the setters below refresh this screen, which calls back here

-- Gives each slot one roster entry. Who keeps a civ claimed twice: people before
-- the computer; among people the lowest slot, so that every machine agrees;
-- among computers the new choice.
function Civ51Seating()
	local civToIndex, civs = {}, {};
	for i, name in ipairs(g_civ51Roster) do
		local civ = GameInfo.Civilizations["CIVILIZATION_" .. name];
		if (civ == nil) then return nil; end
		civs[i] = civ.ID;
		civToIndex[civ.ID] = i;
	end
	local seats, taken = {}, {};
	local function claim(bHuman, bChanged)
		for i = 1, #civs do
			local slot = i - 1;
			local want = civToIndex[PreGame.GetCivilization(slot)];
			local human = slot == Matchmaking.GetLocalID() or Network.IsPlayerConnected(slot) == true;
			local changed = g_civ51Seats[i] ~= nil and g_civ51Seats[i] ~= want;
			if (want and human == bHuman and (human or changed == bChanged) and not taken[want]) then
				seats[i] = want;
				taken[want] = true;
			end
		end
	end
	claim(true); claim(false, true); claim(false, false);
	for i = 1, #civs do
		if (not seats[i] and not taken[i]) then seats[i] = i; taken[i] = true; end
	end
	for i = 1, #civs do
		for want = 1, #civs do
			if (not seats[i] and not taken[want]) then seats[i] = want; taken[want] = true; end
		end
	end
	return seats, civs;
end

-- True if another person already has this civ.
function Civ51IsTaken(playerID, civID)
	if (civID < 0 or string.find(string.lower(PreGame.GetMapScript() or ""), "scramble for africa (civ51)", 1, true) == nil) then return false; end
	for slot = 0, #g_civ51Roster - 1 do
		if (slot ~= playerID and Network.IsPlayerConnected(slot) and PreGame.GetCivilization(slot) == civID) then return true; end
	end
	return false;
end

function Civ51ScenarioSetup()
	if (g_civ51Busy or ContextPtr:IsHidden() or PreGame.GameStarted() or PreGame.GetLoadFileName() ~= "") then return; end
	g_civ51Busy = true;
	local bHost = Matchmaking.IsHost();
	local bOurs = string.find(string.lower(PreGame.GetMapScript() or ""), "scramble for africa (civ51)", 1, true) ~= nil;
	if (PreGame.GetLoadWBScenario() ~= bOurs and (bOurs or not bHost)) then
		PreGame.SetLoadWBScenario(bOurs);
	end
	if (bOurs or not bHost) then PreGame.SetOverrideScenarioHandicap(bOurs); end
	local seats, civs;
	if (bOurs) then seats, civs = Civ51Seating(); end
	if (seats) then
		local bChanged = false;
		UI.ResetScenarioPlayerSlots();
		for i, index in ipairs(seats) do
			local slot = i - 1;
			UI.MoveScenarioPlayerToSlot(index - 1, slot);
			local bMine = slot == Matchmaking.GetLocalID() or (bHost and (PreGame.IsHotSeatGame() or not Network.IsPlayerConnected(slot)));
			if (bMine and PreGame.GetCivilization(slot) ~= civs[index]) then
				PreGame.SetCivilization(slot, civs[index]);
				bChanged = true;
			end
		end
		if (table.concat(seats, ",") ~= table.concat(g_civ51Seats, ",")) then
			print("CIV51PACK seats " .. table.concat(seats, ",") .. " scenario=" .. tostring(PreGame.GetLoadWBScenario()) .. " host=" .. tostring(bHost));
		end
		g_civ51Seats = seats;
		if (bChanged) then Network.BroadcastPlayerInfo(); end
	end
	g_civ51Busy = false;
end

function UpdateDisplay()
	Civ51ScenarioSetup();`,
        },
        {
          // Refuse a civ another person has, before it is sent to anyone.
          find: 'function CivSelected( selectionIndex, civID )',
          replace: 'function CivSelected( selectionIndex, civID )\n\tif (Civ51IsTaken(GetPlayerIDBySelectionIndex(selectionIndex), civID)) then UpdateDisplay(); return; end -- civ51',
        },
      ],
    },
  ],

  // Changes to the scenario's files. Each "find" must occur exactly once.
  patches: {
    'NewCivilizations.xml': [
      {
        // Every update in this table names a column the table does not have,
        // so none of them has ever applied. Dropped so that the errors cannot
        // make the game discard the rest of the file.
        find: /<Leader_MinorCivApproachBiases>[\s\S]*?<\/Leader_MinorCivApproachBiases>/,
        replace: '',
      },
    ],
    'TechTreeUpdate.xml': [
      {
        // This row already exists by the time the pack's data loads. As a plain
        // insert it fails, and one failed insert makes the game discard the
        // whole file. As a replace it is harmless.
        find: /<Row (UnitType="UNIT_COMPOSITE_BOWMAN">\s*<SelectionSound>AS2D_SELECT_ARCHER<\/SelectionSound>\s*<FirstSelectionSound>AS2D_BIRTH_ARCHER<\/FirstSelectionSound>\s*)<\/Row>/,
        replace: '<Replace $1</Replace>',
      },
    ],
    // When a script hands the game a fraction where it wants a whole number, the
    // 32-bit builds round it and the 64-bit Mac build cuts it off. These patches
    // make the scripts choose the whole number themselves.
    'PostProcessAfrica.lua': [
      // Placed two natural wonders differently, so the maps did not match.
      { find: 'local iVictoriaX = iW * (fLakeVictoriaLong - fFarWestLong) / fEastWestExtent;',
        replace: 'local iVictoriaX = math.floor(iW * (fLakeVictoriaLong - fFarWestLong) / fEastWestExtent + 0.5);' },
      { find: 'local iVictoriaY = iH * (fLakeVictoriaLat - fFarSouthLat) / fNorthSouthExtent;',
        replace: 'local iVictoriaY = math.floor(iH * (fLakeVictoriaLat - fFarSouthLat) / fNorthSouthExtent + 0.5);' },
      { find: 'local iKilimanjaroX = iW * (fKilimanjaroLong - fFarWestLong) / fEastWestExtent;',
        replace: 'local iKilimanjaroX = math.floor(iW * (fKilimanjaroLong - fFarWestLong) / fEastWestExtent + 0.5);' },
      { find: 'local iKilimanjaroY = iH * (fKilimanjaroLat - fFarSouthLat) / fNorthSouthExtent;',
        replace: 'local iKilimanjaroY = math.floor(iH * (fKilimanjaroLat - fFarSouthLat) / fNorthSouthExtent + 0.5);' },
    ],
    'TurnsRemaining.lua': [
      { find: 'pPlayer:GetLifetimeGrossGold() / iLifetimeGoldPerVP;', replace: 'math.floor(pPlayer:GetLifetimeGrossGold() / iLifetimeGoldPerVP);' },
      { find: 'pPlayer:GetLastTurnLifetimeCulture() / iLifetimeCulturePerVP;', replace: 'math.floor(pPlayer:GetLastTurnLifetimeCulture() / iLifetimeCulturePerVP);' },
      {
        // math.random gives each machine a different number. Game.Rand is the synchronised generator.
        find: 'math.random() > (1 - .05 * iNaturalWonders)',
        replace: '(Game.Rand(1000, "Scramble explorer starts digging") / 1000) > (1 - .05 * iNaturalWonders)',
      },
      {
        // The original assumes the only human is player 0 and awards the win to
        // whoever is at the keyboard. Award it to the player with the top score.
        find: 'if (iHighestPlayer == 0) then',
        replace: 'if (iHighestPlayer >= 0) then',
      },
      {
        find: 'Game.SetWinner(Players[Game.GetActivePlayer()]:GetTeam()',
        replace: 'Game.SetWinner(Players[iHighestPlayer]:GetTeam()',
      },
    ],
  },
};
