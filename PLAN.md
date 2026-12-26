# Immediate plan

What to build next, in order. Longer-term ideas are in [DIRECTION.md](DIRECTION.md). How the project works today is in the [README](README.md).

The goal of this stretch: turn Spheres of Influence on with a checkbox, see the frontier on the map, and test it without playing every turn by hand. The mod loader gets cleaned up along the way.

| Step | Result | Depends on |
| --- | --- | --- |
| 1. Checkbox (**works**, 24 Dec 2026) | Spheres of Influence can be switched on in a normal game | |
| 2. Frontier colours (**works**, 24 Dec 2026) | Frontier tiles are tinted in their owner's colour | 1 |
| 2b. Wooden fort (**works**, 24 Dec 2026) | Frontier can be claimed in the Ancient era | 1 |
| 3. Console (**works**, 25 Dec 2026) | Typed commands set up a situation and run turns | 1 |
| 4. Frontier test pass (**rules pass**, 25 Dec 2026) | The rules are checked and fixed | 2, 3 |
| 4b. Frontier resources | Strategic and luxury resources on frontier are worth something | 4 |
| 4c. Texture test | We know whether the pack can replace terrain textures | |
| 5. Loader | One manifest per mod, a registry, dependencies | Best after 4 |
| 6. First event mod | Small random events, as a first user of the loader | 5 |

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

**Second version (works, 24 Dec 2026):** the pack now carries its own copy of `Highlights.xml`, with styles listed in [pack.json](SpheresOfInfluence/pack.json):

- a solid tint over the tile, in the owner's colour
- a gold line around the whole frontier, so it is outlined separately from city land

The game's own border still runs around everything the player owns, because the game only knows one owner per tile.

**Fog of war** lifts over claimed land. The log shows every frontier tile in sight.

**Known flaw:** the gold line and the game's own border cross each other in places, because each is smoothed into its own curve. The gold line is now half as thick. If that is not enough, the next thing to try is the pack's own copy of `CultureBorders.xml`, which holds the width and randomness of the game's borders.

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

**Built** in [Console/](Console/), as its own mod with its own checkbox, "Test console (civ51)". It works in the real game: `run 10` played 10 opening turns in 37 seconds.

Open it with the Console button at the bottom of the screen, or the `` ` `` key. Commands act on the tile under the mouse, which is outlined in white.

| Command | Does |
| --- | --- |
| `help` | Lists the commands |
| `run 20` | Plays 20 turns by itself, and reports the seconds per turn |
| `wood`, `fort`, `raze` | Builds or removes a fort on the tile |
| `unit pikeman 2`, `city` | Adds units or a city |
| `gold 500`, `tech gunpowder` | Gives gold or a technology |
| `reveal` | Shows the whole map |
| `test` | Checks the frontier rules, and says what passed and failed |
| `frontier` | Lists each player's frontier, forts and gold |
| `at 23 14`, `here`, `mouse` | Fixes the tile, or lets it follow the mouse again |
| `lua <code>` | Runs a line of Lua |

`run` picks the cheapest research, lets cities choose their own production, takes the first policy and promotion on offer, and skips units without orders. It stops and says why if the game wants any other decision.

It is off in multiplayer, because a command changes only one machine.

**Not used:** the official console (FireTuner) is a separate Windows program. The game's own `SetAIAutoPlay` can delete the player's units and cities.

**To do**

- [x] Try it in the game.
- [ ] Check that `raze` releases the frontier at once. It used to wait for the owner's next turn, which looked like a fault.
- [ ] A file of commands that runs when a game starts, so a test needs no typing.

## 4. Frontier test pass

**The `test` command (25 Dec 2026).** It finds empty land, sets up each situation below, plays about 10 real turns and prints `ok` or `FAIL` for each rule. It founds a city and raises forts, so use a game you can throw away. **All 17 checks passed in the real game (25 Dec 2026).** In a simulated game it also noticed each of 12 deliberate mistakes in the rules.

It cannot cover saving and loading, 100 turns, LAN, or whether the rules are fun.

For longer play, build the small Borderland map from [DIRECTION.md](DIRECTION.md#scenarios): two civs with empty land between them. Fix what breaks. The expected results are what [SOI_Main.lua](SpheresOfInfluence/SOI_Main.lua) is written to do.

- [x] A fort finished on unclaimed land claims it, and the unowned land within 2 tiles.
- [x] A wooden fort does the same, and upgrading it to a fort keeps the frontier.
- [x] A fort does not take water, or land another player owns.
- [x] Pillaging the only fort in range releases the frontier on the owner's next turn.
- [x] Garrisoning an abandoned fort takes it over.
- [x] A city takes adjacent frontier at once, then one tile within 3 every 5 turns.
- [x] Frontier pays 25% of its yields as gold, less 1 gold per fort, and never pushes the treasury below zero.
- [ ] Saving and loading changes nothing.
- [ ] 100 automatic turns run with no script errors.
- [ ] The rules feel worth having. Note what is dull or too strong.

Then repeat a short game over LAN with Sync Probe running, and compare the logs.

## 4b. Frontier resources

**Correction (25 Dec 2026).** This section used to say that frontier resources are worth nothing. The opposite is true. The game counts an improved resource on any land you own, in full, whether or not a city is near. So the rules have to hold something back.

**Strategic resources: built (25 Dec 2026), not yet tried in the game.** Hidden buildings in the capital each take one away, and the script sets how many from the map. All frontier tiles with the same resource are added up first, then halved and rounded down. `test` checks this too.

**Luxuries still count in full, for free.** That stays so until imports are built, which will hold back every luxury that is not paid for.

| Kind | Proposal | Starting value |
| --- | --- | --- |
| Strategic | You get a share of the amount, if the tile has the right improvement | Half, rounded down |
| Luxury | You choose to import it from a city, for gold each turn | 2 gold a turn close to home, more further out |

**Decided (25 Dec 2026):** the player chooses each import from a city menu. An import pauses when the owner cannot pay for it.

**Price.** It depends on the effort of moving the goods from the resource to the nearest city you own, counted in movement points. Roads cut the effort, so building one lowers the price.

Starting formula: `1 + effort / 4`, rounded, never below 2 or above 6. A luxury usually trades for about 7 gold between friendly civs, so an import always beats buying one, but is never free.

| Situation | Effort | Gold a turn |
| --- | --- | --- |
| Frontier near your border, 4 open tiles | 4 | 2 |
| 10 tiles, half of them rough, no road | 15 | 5 |
| The same with a road all the way | 5 | 2 |
| Overseas, 20 sea tiles at half a point each | 10 | 4 |

The fort's upkeep, a warrior to guard it and a worker to improve the tile come on top, so an early import is a real investment. Railroads and later trade technologies can lower the effort per tile. That gives an overseas trade network and a modern country with roads everywhere their own price ranges, under one rule.

**How**

- Buying and selling a building in a city are orders the game already sends to every machine. So an import can be a **contract building**: buy it to start, sell it to stop. It is saved with the city, and needs no message of our own. Not yet tried.
- The game asks scripts whether a city may build something (`CityCanConstruct`), so a contract is only offered for a resource you can reach.
- Each turn the script works out the price, takes the gold, and stops holding the resource back. If the gold is not there, the contract stays and the resource is withheld.
- Scripts cannot ask the game for a path, so we need our own small path search. Run it once per turn for each contract, using whole numbers only.

**Decided (25 Dec 2026):** a wooden fort is enough to import.

**Open questions**

- Does an import held only by a wooden fort cost 1 gold more?
- What happens to the contract if its city is captured?

**Watch for:** Venice and Portugal, whose abilities already reward trade and distant luxuries. Test both in the scenario.

## 4c. Texture test

Before drawing anything, find out whether the pack can replace a texture that ships inside the game's archives.

**Built, not yet tried in the game:**

```
node tools/make-dlc.js --texture-test --install
```

This recolours the game's own forest textures when the pack is built, and keeps the tree shapes. Forest is pink, jungle is cyan, and the matching overlay textures are yellow. Run the installer again without `--texture-test` to undo it.

**First try (25 Dec 2026):** the pack loaded, but the colours stayed normal. It had recoloured `forest_europe.dds` and its set, while the game program asks for `forest_europe_2.dds` and its set, from another archive. The test now recolours both.

**Second try (25 Dec 2026):** still normal, with the right files in the pack and the pack loaded. So loose textures do not replace archived ones by default.

**Third try (25 Dec 2026):** still normal with `LooseFilesOverridePAK = 1` in `config.ini`. The setting is back at 0.

**How the game does it.** From the game program and its files:

- Each stock DLC lists archives in its manifest, under `<Paks>`. The game loads them by name from `Resource/DX9` and `Resource/Common`, with priority 4. Its own archives have priority 0. When two archives hold a file of the same name, the higher priority should win.
- The files bear this out. The second expansion ships 455 interface textures under names the base game already uses, with different contents.
- The forests were not patched that way. A free update added new files ending in `_2`, and the game program was changed to ask for them.
- The game also registers a folder called `Resource/Overrides`, with the same priority 4. It takes loose files, and archives too. The folder is not there in a normal install.

**Fourth try:** the test now puts its textures in `Resource/Overrides`. The installer removes them again on the next `--install` or `--uninstall`.

**Result:** still normal. Parked for now (25 Dec 2026).

**Likely side effect.** The game ran once with the folder in place. The next day it quit while loading, with `Failed to Load database` in `Database.log`. It started again once the textures were removed. The game has about 213 files open at that point, and the Mac's default limit is 256, so 34 more loose files may be too many. That is not proven. Do not use `--texture-test` again, and keep the number of files in the pack low.

- [ ] Next idea: build an archive of our own and list it under `<Paks>`, as the stock DLC does. The packer can already read the format.
- [ ] If so, try a sharper forest and jungle first. See [DIRECTION.md](DIRECTION.md#graphics).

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

## 6. First event mod

Start with events that need no decision, so they work in multiplayer straight away. Each has a condition, a chance per turn, and an effect. Ideas and limits are in [DIRECTION.md](DIRECTION.md#events).

- [ ] A windfall or a loss of gold
- [ ] A luxury shipment for 30 turns, using hidden buildings like those in step 4b, but with a positive amount
- [ ] Barbarians at the border
- [ ] A console command to fire an event by name
- [ ] Log how often each possible trigger is met during `run`, over several games. Crises need this before their triggers can be chosen
