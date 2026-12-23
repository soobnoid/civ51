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
          replace: 'PreGame.ResetSlots();\n\tif (PreGame.GetLoadWBScenario()) then UI.ResetScenarioPlayerSlots(true); print("CIV51PACK hosting as scenario"); end -- civ51',
        },
      ],
    },
    {
      // Every player passes through the staging room, the host included.
      from: 'ui/frontend/multiplayer/stagingroom.lua',
      patches: [
        {
          // The host does not send the "load as scenario" setting, so without
          // this a joining player gets the bare map: no cities, stock units.
          //
          // The map decides which civ each slot plays, but the lobby leaves
          // the slots on random, so the launch picks unrelated leaders that
          // then stay. Show and use the map's civ for each slot. Each player
          // sets their own slot; the host also sets those with no human.
          find: 'function UpdateDisplay()',
          replace: `-- civ51: play this pack's map as a scenario on every machine.
local g_civ51Roster = { "BRAZIL", "ENGLAND", "FRANCE", "GERMANY", "ROME", "PORTUGAL", "EGYPT", "MOROCCO", "OTTOMAN", "AMERICA", "ETHIOPIA", "ZULU" };
local g_civ51Busy = false; -- the setters below refresh this screen, which calls back here
function Civ51ScenarioSetup()
	if (g_civ51Busy or ContextPtr:IsHidden() or PreGame.GameStarted() or PreGame.GetLoadFileName() ~= "") then return; end
	g_civ51Busy = true;
	local bHost = Matchmaking.IsHost();
	local bOurs = string.find(string.lower(PreGame.GetMapScript() or ""), "scramble for africa (civ51)", 1, true) ~= nil;
	if (PreGame.GetLoadWBScenario() ~= bOurs and (bOurs or not bHost)) then
		PreGame.SetLoadWBScenario(bOurs);
		print("CIV51PACK staging room: scenario=" .. tostring(bOurs) .. " host=" .. tostring(bHost));
	end
	if (not bOurs) then g_civ51Busy = false; return; end
	local bChanged = false;
	for i, name in ipairs(g_civ51Roster) do
		local playerID = i - 1;
		local civ = GameInfo.Civilizations["CIVILIZATION_" .. name];
		local bMine = playerID == Matchmaking.GetLocalID() or (bHost and (PreGame.IsHotSeatGame() or not Network.IsPlayerConnected(playerID)));
		if (civ and bMine and PreGame.GetCivilization(playerID) ~= civ.ID) then
			PreGame.SetCivilization(playerID, civ.ID);
			bChanged = true;
		end
	end
	if (bChanged) then Network.BroadcastPlayerInfo(); end
	g_civ51Busy = false;
end

function UpdateDisplay()
	Civ51ScenarioSetup();`,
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
    'TurnsRemaining.lua': [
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
