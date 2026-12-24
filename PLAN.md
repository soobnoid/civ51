# Immediate plan

What to build next, in order. Longer-term ideas are in [DIRECTION.md](DIRECTION.md). How the project works today is in the [README](README.md).

The goal of this stretch: turn Spheres of Influence on with a checkbox, see the frontier on the map, and test it without playing every turn by hand. The mod loader gets cleaned up along the way.

| Step | Result | Depends on |
| --- | --- | --- |
| 1. Checkbox (**works**, 24 Dec 2026) | Spheres of Influence can be switched on in a normal game | |
| 2. Frontier colours (**second version built**, not yet seen in the game) | Frontier tiles are tinted in their owner's colour | 1 |
| 2b. Wooden fort (**works**, 24 Dec 2026) | Frontier can be claimed in the Ancient era | 1 |
| 3. Console | Typed commands set up a situation and run turns | 1 |
| 4. Frontier test pass | The rules are checked and fixed | 2, 3 |
| 5. Loader | One manifest per mod, a registry, dependencies | Best after 4 |

Steps 1 to 4 come first because they are small, and because they show what the loader has to offer mods. If a second real mod starts before step 4 is finished, move step 5 up.

## 1. Checkbox

**Why it was missing.** The Scramble for Africa pack was still installed, and scenario packs leave Spheres of Influence out on purpose. The normal pack adds the checkbox:

```
node tools/make-dlc.js --install
```

**Where to look.** Single Player → Set Up Game → Advanced Setup, in the list of game options: "Spheres of Influence (demo)". It is off by default. In multiplayer it is among the host's game options.

**Confirmed on the Mac (24 Dec 2026).** The box appears, the mod loads, and 4 turns ran with no script errors. No frontier was seen, because a fort needs Engineering.

**Done when**

- [x] The box appears in Advanced Setup.
- [x] With it ticked, `Lua.log` has `soi_main` after `on=` in the `CIV51PACK` line, and "Spheres of Influence loaded".
- [ ] With it unticked, `soi_main` is after `off=`.

If the box does not appear, look in `Database.log` first. One bad entry makes the game discard the whole override file.

**Small follow-up:** have `make-dlc.js` say plainly which mods it left out, and why. That would have explained this at once.

## 2. Frontier colours

Tint each frontier tile with its owner's colour, light and see-through, so it reads differently from land a city holds.

**How.** The game ships the parts:

- `Events.SerialEventHexHighlight(hex, true, colour, style)` draws on a tile. The colour includes transparency.
- `Assets/Overlays/Highlights.xml` has a filled style, `SampleFilledHex`, set to half transparent.
- `pPlayer:GetPlayerColors()` gives the owner's colours.

**Rules for the overlay**

- It only draws. It must never change game state, because each player sees their own map.
- Only tint tiles the local player has revealed, or it leaks information.
- Redraw after a turn, a finished fort, a new or captured city, and loading a save.
- Use our own style name if the game accepts one, so that clearing the overlay does not remove the game's own highlights.

**First version (24 Dec 2026):** nothing visible in the game, although the log shows it drew 13 tiles. The game takes a colour from a script only for `HexContour` styles. `SampleFilledHex` ignores it, and the outline was too faint.

**Second version:** the pack now carries its own copy of `Highlights.xml`, with styles listed in [pack.json](SpheresOfInfluence/pack.json):

- a solid tint over the tile, in the owner's colour
- a gold line around the whole frontier, so it is outlined separately from city land

The game's own border still runs around everything the player owns, because the game only knows one owner per tile.

**Fog of war:** claimed land should be in sight by the published rules, but a player reported that it was not. Claiming now reveals the land, and the overlay logs how many of the player's frontier tiles are in sight (`mine=` and `insight=` in the `SOIOVERLAY` line). If `insight` is lower, the game is not giving sight. If they match, it is a drawing problem.

**To find out:** whether the game uses the pack's styles. If it does not, the tint shows as a ring inside each tile and the gold line is missing.

**Done when** frontier can be told apart from city land at a glance, on both light and dark terrain, and the tint goes away when the land is lost.

## 2b. Wooden fort

A weaker early fort, so the frontier matters from the Ancient era and can be tested without playing to Engineering.

| | Wooden fort | Fort (stock) |
| --- | --- | --- |
| Technology | Bronze Working | Engineering |
| Defence bonus | 20% | 50% |
| Claims frontier | Yes, within 2 tiles | Yes, within 2 tiles |
| Tribute | 10% of yields | 25% of yields |
| Upkeep | 1 gold per turn | 1 gold per turn |

Bronze Working is in the second column of the technology tree, about midway through the era, and suits a military building. Masonry comes at the same point, but suggests stone.

**Why the tribute is lower.** At 25%, 19 tiles would pay about 7 to 9 gold a turn, which is far too much this early. At 10% it is about 2 or 3.

**How.** Add an improvement and a worker build in XML, reusing the stock fort's model for now. Then have the mod treat both as forts. Building over a wooden fort with a stone one must keep the frontier.

**Watch for**

- Database changes apply to every game while the pack is installed, even with the box unticked, and the game gives scripts no way to forbid a worker build. One way round it: make the build need a hidden technology that nobody can research. When the mod is on, its script grants that technology to each team that knows Bronze Working. When it is off, the build cannot be used, but it probably still shows as a greyed-out button whose tooltip explains why. Later mods can use the same trick.
- **Known gap:** a game that starts in the Classical era or later hands every team all earlier technologies, the hidden one included. So with the box unticked, a later start still allows the wooden fort. It gives its defence bonus but claims nothing.
- Claiming up to 19 tiles this early is strong. If it proves too much, try a claim radius of 1, a higher upkeep, or losing the land when the fort has no garrison.
- The stock AI will not know why to build one.

**Quick way to test it:** set the starting era to Classical in Advanced Setup. You begin with a Worker and the wooden fort already unlocked.

**Done when** a worker can build one after Bronze Working, it claims frontier, and it cannot be built in a game with the box unticked.

## 3. Console

**What the game has**

| Tool | State |
| --- | --- |
| FireTuner, the official Lua console | A separate Windows program. The Mac build has the `EnableTuner` setting and code for it, but we have not tested connecting. |
| Debug menu | Ships with the game, including "Reveal All". It opens with `~`, but only when an internal debug flag is on. |
| `Game.SetAIAutoPlay(turns)` | The AI plays for you. **Careful:** the published source shows that without a free observer slot it deletes the active player's units and cities. |
| `Autorun` in `config.ini` | Plays by itself for a set number of turns. Untested. |

**Plan.** Build a small console as its own mod: a text box in the game that runs our commands, and Lua. The game's Lua includes `loadstring`, which is what running typed Lua needs. The pack already replaces `InGame.lua`, so it can add a key to open the console, and one for the debug menu.

First commands:

| Command | Does |
| --- | --- |
| `run 20` | Ends 20 turns by itself, stopping if a script fails |
| `reveal` | Shows the whole map |
| `fort` | Puts a fort on the selected tile |
| `unit <type>` | Adds a unit on the selected tile |
| `city` | Founds a city on the selected tile |
| `frontier` | Lists frontier tiles, forts and income per player |
| `lua <code>` | Runs a line of Lua |

For `run`, try ending the player's turn repeatedly before trying autoplay. It keeps the player in the game and avoids the observer slot problem.

**Single player only.** A command runs on one machine, so in multiplayer it would put the players out of sync. The console must refuse to run there.

**Later:** a file of commands that runs when a game starts, so a test needs no typing at all.

**Done when** a test position can be set up and 20 turns run in under a minute.

## 4. Frontier test pass

Build the small Borderland map from [DIRECTION.md](DIRECTION.md#scenarios): two civs with empty land between them. Then run each case with the console and fix what breaks. The expected results are what [SOI_Main.lua](SpheresOfInfluence/SOI_Main.lua) is written to do.

- [ ] A fort finished on unclaimed land claims it, and the unowned land within 2 tiles.
- [ ] A wooden fort does the same, and upgrading it to a fort keeps the frontier.
- [ ] A fort does not take water, or land another player owns.
- [ ] Pillaging the only fort in range releases the frontier on the owner's next turn.
- [ ] Garrisoning an abandoned fort takes it over.
- [ ] A city takes adjacent frontier at once, then one tile within 3 every 5 turns.
- [ ] Frontier pays 25% of its yields as gold, less 1 gold per fort, and never pushes the treasury below zero.
- [ ] Saving and loading changes nothing.
- [ ] 100 automatic turns run with no script errors.
- [ ] The rules feel worth having. Note what is dull or too strong.

Then repeat a short game over LAN with Sync Probe running, and compare the logs.

## 5. Loader

### What exists today

- **No registry.** The packer scans the top-level folders for a `.modinfo.template` and picks a few values out of it.
- **Two files describe one mod.** The template holds the name and files, and the optional `pack.json` holds the checkbox.
- **No dependencies.** Mods load in folder-name order. The one check is that two mods do not contain files with the same name.
- **No shared Lua code.** Each script attaches itself to the game's events directly.
- **`install.sh` and `install.ps1`** read the template separately from the packer.

### Two halves

A mod is declared in **JSON** and written in **Lua**. JSON is needed because the packer and the setup screen must know about a mod before any Lua runs. Lua is the better place for behaviour.

**`mod.json`**, replacing `pack.json` and the hand-written template:

```json
{
  "id": "soi",
  "name": "Spheres of Influence",
  "version": 1,
  "guid": "7c1f6c0e-5b0a-4d55-9d0b-3f6a2c8e51a1",
  "option": { "label": "Spheres of Influence (demo)", "default": false },
  "scripts": ["SOI_Main.lua"],
  "data": [],
  "requires": ["overlay"],
  "after": [],
  "conflicts": ["scenario:scramble"]
}
```

| Field | Meaning |
| --- | --- |
| `requires` | Must be in the pack and switched on |
| `after` | Load later than this mod, if it is there |
| `conflicts` | Refuse to build a pack with both |

**The Lua side:**

```lua
include("civ51")
local soi = Civ51.mod("soi")

soi.on("PlayerDoTurn", function(iPlayer) ... end)
soi.command("fort", "Put a fort on the selected tile", function(plot) ... end)
soi.export("IsFrontier", IsFrontier)

local overlay = Civ51.use("overlay")
```

`on` attaches to a game event and names the mod in any error. `command` adds a console command. `export` and `use` let one mod call another, and `use` fails if the mod is not listed in `requires`.

### How it fits together

1. The packer reads every `mod.json` and checks it.
2. It builds the dependency graph and sorts it. A missing mod, a loop or a conflict stops the build with a clear message. Ties are broken by `id`, so every machine gets the same order.
3. It writes a small generated registry file into the pack: each mod's id, version, checkbox and requirements, in load order.
4. In the game, the loader reads the registry and loads each mod that is ticked and whose requirements are on. It logs why it skipped the others.
5. The `.modinfo` for the Mods menu is generated from the same `mod.json`.

If a ticked mod needs one that is not ticked, the first version leaves it off and says so on screen. Ticking requirements automatically can come later.

### Steps

- [ ] Write `mod.json` for the two existing mods, and have the packer read it. The packed scripts should not change.
- [ ] Add the graph, with tests for a missing mod, a loop, a conflict and a tie. This is plain Node and needs no game.
- [ ] Generate the registry, and load from it.
- [ ] Add `civ51.lua` with `mod`, `on`, `export` and `use`. Move Spheres of Influence to it.
- [ ] Generate `.modinfo`, and point the install scripts at it.
- [ ] Split the frontier overlay and the console into their own mods, as the first real dependencies.

**To find out first:** whether `include` finds a file in our pack, and how two mod scripts can share a table. The game gives each script its own set of globals. If sharing does not work, `export` and `use` can go through `LuaEvents` instead.

**Keep it small.** No version ranges and no downloading. Add a field when a mod needs it.
