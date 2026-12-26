# civ51

Mods for Civilization V: Brave New World that work in live multiplayer across Windows, Linux and Mac.

Everything here is Lua, XML or SQL. Nothing uses a custom game-core DLL, because those only load on Windows.

See [MAC_TESTING.md](MAC_TESTING.md) for the test procedure on a Mac.

## Status

| Piece | State |
| --- | --- |
| Spheres of Influence (frontier borders) | Works in single player on the Mac: wooden forts claim land, and frontier is tinted and outlined. The `test` command of the test console passes. The share of strategic resources is new and has only been tested outside the game. |
| Test console | A single-player console for testing mods, in [Console/](Console/). Built, not yet tried in the game. |
| Multiplayer scenarios | Scramble for Africa plays over LAN between Windows (host) and a native Mac: 3 turns with no sync mismatches (23 Dec 2026). Longer games not yet tried on the current version. See "Scenario packs". |
| Cross-platform play, Windows and Linux | Relies on [MPPatch](https://github.com/Lymia/MPPatch). Not yet tested by us. |
| Mods in multiplayer without MPPatch (DLC pack) | Works in single player on Windows and over LAN between Windows and a native Mac. Linux untested. See "DLC pack". |
| Cross-platform play, native Mac | Works over LAN with a one-line change on the Mac. See "The Mac version gate". |

## Install

```
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

On macOS and Linux run `./install.sh` instead.

This copies the mod into `Documents\My Games\Sid Meier's Civilization 5\MODS`. Enable it in the game's Mods menu. For multiplayer, every player needs the same mod files and either MPPatch or the DLC pack below.

## DLC pack

The game only loads mods from the Mods menu in single player. It loads everything in its DLC folder in every game, multiplayer included, on every platform. So the second way to install is to package the mods as a DLC folder. This needs no MPPatch and no patched binary, which is why it is the route for native Mac. It is also simpler for friends: one folder to copy, nothing to enable.

```
node tools/make-dlc.js              build dist/mp_civ51
node tools/make-dlc.js --install    build, then copy it into the game's DLC folder
node tools/make-dlc.js --uninstall  remove it again
```

`--game <game folder>` names the game if it is not found. `--only "Sync Probe"` packs one mod.

How it works:

- The pack's manifest (`mp_civ51.civ5pkg`) reuses Brave New World's Steam app ID and key and has a higher priority than the expansion. The existing [MP ModsPack](https://github.com/Gedemon/Civ5-MultiPlayer-ModsPack-Maker) packs do the same.
- The pack holds a copy of the expansion's `InGame.lua` with a few lines added that load our scripts. The copy is made from your own install when you build. It is not in this repo.
- A script that is also enabled in the Mods menu is loaded once, not twice.
- All file names are lower case, because the Linux build is case sensitive.

**Optional mods.** A mod folder may hold a `pack.json` naming a game option. The pack then adds that option to the setup screens (Advanced Setup in single player, the host's options in the multiplayer lobby), off by default, and loads the mod only in games where it is ticked. Spheres of Influence is packed this way, as "Spheres of Influence (demo)". A mod without `pack.json`, such as Sync Probe, runs in every game.

**Database changes** (new units, buildings, text) are packed too. They are appended to a copy of the expansion's game options file, which the pack overrides by name. That file is among the last the game loads, so the changes see the complete database. Optional mods rely on this as well. Two other routes were tried and dropped: a data file listed in the pack's own manifest is ignored by the game, and the Mongolia DLC's unit file loads before the expansion's own data.

The pack prints one line to `Lua.log` at the start of each game: `CIV51PACK id=... shared=... data=true on=... off=...`, giving the pack ID, the shared ID, whether its database rows loaded, and which scripts are on and off. `Database.log` shows any error in the packed XML.

**Version check.** The game lets players join with different packs. So a few seconds into each multiplayer game, every machine says in chat which pack it has (`civ51 pack 7fe23441, data 82-30-...`), and each player gets a notification: "Packs match", or "Packs do not match" with the reason. The reasons it can tell apart are another version, data that did not load, other game data (such as different DLC), and no answer at all. The ID in chat is the **shared ID**. The build prints it, and it is the same on Windows, Linux and Mac for the same version of the mods. Tested outside the game only.

Tested so far (Windows, single player): the game loads the pack, runs its scripts, and reads its database rows. Also tested over LAN between Windows and a native Mac, with the Scramble for Africa pack. Not yet tested: the game option, Spheres of Influence itself, Linux.

Limits:


- Every player needs an identical pack. The same repo commit and game version always build the same pack on the same platform, so each player can build their own, or one player can build it and send the folder privately. The build prints a pack ID and the game prints the same ID to `Lua.log` (`CIV51PACK id=...`); matching IDs mean matching packs. The built pack contains copies of game files, so it must not go in this repo or any public download.
- The pack is active in every game, single player too, until it is removed. Remove it before playing with people who do not have it.
- It replaces `InGame.lua`, so it conflicts with any other mod or pack that does (other MP ModsPacks, for example).
- Database changes must be XML files named in `<UpdateDatabase>` in the mod's `.modinfo.template`. SQL files are refused.
- Steam's "verify integrity of game files" should leave the folder alone (it normally ignores files it does not know), so use `--uninstall` to remove it.
- On the Mac the DLC folder is inside the app bundle, in `Civilization V.app/Contents/Assets/Assets/DLC` on the current Steam version. On native Linux it is `steamassets/assets/dlc` in the game's folder. An `Assets` folder next to that belongs to the Windows build, and the Linux game does not read it.
- Pack IDs only match between machines on the same platform. A Mac and a Windows install give different IDs from the same commit, because the stock files differ: Windows has text in 10 languages and the Mac in 5, and one lobby screen and the manifest differ slightly. To compare across platforms, use the shared ID. To find out which files differ, run the build with `--hashes` on both.

## Spheres of Influence

A frontier tile is land inside your borders that no city works. It is how the mod models marches, krais, military frontiers and unorganised territory: land a state claims and garrisons before it settles it.

Current rules, in [SpheresOfInfluence/SOI_Main.lua](SpheresOfInfluence/SOI_Main.lua):

- A fort claims the unowned land within 2 tiles as frontier. You can build a fort on unclaimed land, or garrison an abandoned one.
- A Wooden Fort claims the same land. Workers can build it from Bronze Working on, and it gives a 20% defence bonus.
- Frontier pays 25% of its tile yields as gold, or 10% where only Wooden Forts are in range. Each frontier fort costs 1 gold per turn.
- Frontier gives half of the strategic resources on it, rounded down. Luxuries count in full for now.
- Frontier is tinted in its owner's colour. Drawing is kept apart from the rules, in [SOI_Overlay.lua](SpheresOfInfluence/SOI_Overlay.lua).
- Frontier with no intact fort in range is lost.
- Cities absorb frontier: tiles next to a city at once, then one more tile within 3 of each city every 5 turns.

Known limits:

- Scenario maps that start with owned tiles belonging to no city will lose those tiles on turn one. Scramble for Africa does this, so do not combine the two yet.
- The AI does not know the system exists. It only gains frontier from forts it happens to build.

### Rules for multiplayer-safe Lua

Every client runs the same Lua and must reach the same result.

- Change game state only inside `GameEvents` handlers.
- Never use `math.random` or `Modding.OpenSaveData`. Keep no state in Lua between turns; derive it from the map.
- Visit plots in plot-index order.
- Never pass a fraction to a game function that takes a whole number. Use `math.floor` first. The 64-bit Mac build cuts the fraction off; the mismatches seen in Scramble for Africa indicate that 32-bit Windows rounds it.
- Use `Game.GetActivePlayer()` only to decide what to show on screen.
- A button cannot change game state directly. Route player choices through something the game already syncs, such as buying a unit or finishing a worker build.

## Sync Probe

[SyncProbe/SyncProbe.lua](SyncProbe/SyncProbe.lua) prints a fingerprint of the game state to `Lua.log` at the start of every player's turn. It changes nothing in the game.

To compare two machines:

1. Enable logging on both (`LoggingEnabled = 1` in `config.ini`).
2. Load the same save on both with Sync Probe enabled.
3. End the same number of turns on each, doing nothing else.
4. Compare the `SYNCPROBE` lines of the two `Lua.log` files. The first line that differs names the turn, the player and the kind of state that diverged.

Run it twice on one machine first. If those two logs differ, the game is not repeatable from a save and the comparison across machines means nothing.

This is how to test whether the 64-bit Mac build computes the same game as the 32-bit Windows build, without needing the two to connect.

### Float Probe

The same mod also loads [SyncProbe/FloatProbe.lua](SyncProbe/FloatProbe.lua), which prints `FPPROBE` lines:

| Lines | What they measure | Needs the same save? |
| --- | --- | --- |
| `mode` | How arithmetic is rounded, at load and inside a game turn | No |
| `lib` | `pow`, `log`, `sqrt` and the combat formula over the arguments the game uses | No |
| `near` | Results that sit next to a whole number, where truncation can flip | No |
| `engine` | The game's own compiled combat and gold-gift formulas | No |
| `derived` | Costs and thresholds of the current game | Yes |

Run it on the stock game without MPPatch, which replaces the Lua engine on Windows and Linux. Starting any game and ending one turn is enough for everything except `derived`.

### Tools

In [tools/](tools/), after `npm install` there:

- `node compare-logs.js <Lua.log A> <Lua.log B>` prints every probe line that differs between two machines.
- `node make-dlc.js` builds the DLC pack (see "DLC pack"). It needs no `npm install`.
- `node fpcensus.js <binary>` counts x87 and SSE floating-point instructions in a Windows, Linux or Mac game binary.

### Census results (Brave New World game core, 22 Dec 2026)

| Build | Bits | x87 arithmetic | SSE arithmetic | Kind |
| --- | --- | --- | --- | --- |
| Windows | 32 | 385 | 0 | x87 |
| Linux | 32 | 0 | 372 | SSE |
| Mac, current | 64 | 39 | 409 | SSE |
| Mac, legacy (pre-2019) | 32 | 375 | 0 | x87 |

Windows and Linux play together today, so an x87 build and an SSE build already stay in lockstep. The current Mac build is the same kind as Linux. Floating point is therefore unlikely to be what keeps the Mac out.

Other facts from the same binaries:

- The game core is a separate library on every platform (`.dll`, `.so`, `.dylib`), not compiled into the main binary on Linux and Mac.
- The Linux main binary keeps its symbol names (about 34,000 functions), including `SetActiveDLCandMods`, the function MPPatch hooks. The current Mac main binary is mostly stripped (385 symbols), so hook points there have to be found by matching against the Linux code.
- Every main binary contains the text `Version mismatch. My Version = `, which marks the code that rejects the Mac.
- The Linux and Mac game cores import `pow`, `log`, `log10` and `atan2` from the system maths library, so those can be replaced by a preloaded library.

The binaries came from Steam depots 282301 (Linux), 34482 and 235583 (Mac; the `local` branch holds the legacy build).

## Scenario packs

```
node tools/make-dlc.js --scenario scramble --install
```

This builds a DLC pack that turns the game into Scramble for Africa, so the scenario can be hosted from the multiplayer lobby. Nothing from the scenario is in this repo: the packer copies the files from your install and applies the changes listed in [tools/scenarios/scramble.js](tools/scenarios/scramble.js).

To play: go to Multiplayer, host a game (Local Network, or Hot Seat to play alone) and choose the map "Scramble for Africa (civ51)". There is nothing to tick. The stock game hides the Load Scenario box in multiplayer and switches scenario loading off unless a mod is active, so the pack carries patched copies of the two multiplayer setup scripts that load this map as a scenario whenever it is chosen. Single-player Advanced Setup is not patched; a game started there uses the map without the scenario's civs, cities and units.

**The scenario's rules apply to every game while this pack is installed.** Install it to play the scenario and run `node tools/make-dlc.js --uninstall` afterwards. To go back to the normal pack, run `node tools/make-dlc.js --install`.

What the packer does:

- Appends the scenario's three database files to the database override (see "DLC pack"). One failed insert makes the game discard the whole override file, so the packer changes one duplicate row into a replace and drops one table of updates that name a column that does not exist.
- Writes the scenario's text as replacement rows, in place of the one SQL statement its mod file runs.
- Packs its replacement screens and its game script, and loads the script in every game.
- Patches the game script for multiplayer: the one `math.random` call becomes `Game.Rand`, and the time victory goes to the player with the top score, not to "the player at this keyboard if player 0 is ahead".

What a joining player needed (found in LAN tests, 23 Dec 2026):

- The host does not tell others to load the map as a scenario, and the game never fills in its table of who sits where on a joining machine. The pack does both in the staging room, on every machine.
- The map replaces the lobby's game options and names no turn mode, which hung the game. The pack's copy of the map asks for simultaneous turns, so the lobby's turn mode has no effect.
- The map also resets the players' difficulty during the launch, and the two machines ended up with different values. The pack keeps the difficulty chosen in the lobby.
- Golden age costs could differ by 5 between Windows and the Mac, because the game multiplies by 0.01 and drops the fraction. The pack nudges that setting. City-state gold gifts round differently too, but not for the amounts the game offers (250, 500 and 1000) at this scenario's speed and length.
- Each of the 12 civs is used once. Picking one the computer has swaps the two.

Known gaps, none tested yet:

- The script keeps its state with `Modding.OpenSaveData`, which each machine stores for itself. It may not work without an active mod, and it will not follow a player who joins a game in progress.
- The scenario's own mod turns every other DLC off. With the pack, other DLC may be on.
- Spheres of Influence is left out of scenario packs, because the scenario starts with owned land that belongs to no city and the frontier rules would release it.

## Building MPPatch

MPPatch's native code is cross-compiled on Linux for both Linux and Windows; it does not build on Windows directly. Released installers exist for Windows and Linux, so a build is only needed to change MPPatch itself. Two routes from a Windows machine, neither tried yet:

- Fork it on GitHub and let its Actions workflow (`.github/workflows/build_dist.yml`) produce the binaries.
- Build inside WSL2 in a Fedora distro, following the same steps as that workflow.

## Roadmap

- [PLAN.md](PLAN.md): what is being built next.
- [DIRECTION.md](DIRECTION.md): where the project is heading, and open work on the mods.

## Open work

**Native Mac.** Two separate problems:

- The native Mac build has refused to join Windows and Linux games since it went 64-bit in 2019 ("version mismatch"). This happens with no mods at all. The cause is found and a fix works; see "The Mac version gate" below.
- MPPatch has no Mac port ([issue #85](https://github.com/Lymia/MPPatch/issues/85)). The DLC pack avoids the need for one, if it loads on the Mac as it is reported to.

With the version change and the DLC pack, a native Mac has joined and played a modded LAN game hosted on Windows. A Mac has also hosted an internet game that a Linux player joined, but the two started out of step; see the next section. Linux hosts are untested.

### Different maps on the Mac

Found on 25 Dec 2026, in an internet game between a Mac host and a Linux player. The two machines disagreed about where everyone started. The Linux player's orders went to units the Mac had elsewhere, and after the first turn the game copied the host's state across, which moved their units to another part of the map.

**Cause.** In multiplayer each machine makes the map for itself, from the same random seed, and expects the same answer. The stock map scripts pass fractions to engine functions that take whole numbers, for example `BuildRidges((numPlates * 2) / 3, ...)`. The 64-bit Mac build cuts the fraction off, and the 32-bit builds round it. One mountain ridge more or less uses up different random numbers, and everything after that differs. No mod is needed for this to happen.

**Fix.** Every pack now carries a copy of `MapmakerUtilities.lua`, which all stock map scripts load, with [map-rounding.lua](tools/lua/map-rounding.lua) in front. It rounds numbers before the engine sees them. Every player needs the pack.

**Checked** by running the real map scripts outside the game, once cutting and once rounding, with 4 seeds on each of 12 scripts. Without the fix 41 of 48 maps differed. With it, none did.

**Tried between a Mac and Linux** over the internet later the same day: map, units and random numbers matched for three turns. When the Linux player founded a city, two lists differed: the count of building classes, and free specialists per improvement. The pack adds rows to both tables. A second game reached turn 7 with the same mismatch.

The cause: the Linux game never had the pack. The version check got no answer from it, and its own output lists every DLC it found, without ours. The native Linux build keeps its files in `steamassets/assets`, where the installer did not look. It does now. In both games the Linux build then crashed, on turn 4 and turn 7. Whether that comes from the missing pack is not known yet.

To see that it is active, look for `CIV51MAP rounding on` in `Lua.log`.

### The Mac version gate

Found by disassembling the Linux and Mac binaries (22 Dec 2026). Confirmed on a Mac (23 Dec 2026): unchanged, it was refused with "version mismatch"; with the change below, it joined a Windows host.

When a player joins, each side sends a `NetRegister` message carrying a build ID string, and the receiver compares it with its own for exact equality. The build ID is the game's build number followed by ` FINAL_RELEASE`.

| Build | Where the build number comes from | Value |
| --- | --- | --- |
| Windows | Text in the first parentheses of the executable's FileVersion, `1, 0, 3, 279, (403694) (11/19/2014)` | 403694 |
| Linux | `FIRAXISBUILDSTRING` in `com.aspyr.civ5xp.version.json` | 403694 |
| Mac, current | Text in parentheses of `App.WinFileVersionStr` in `AspyrAssets/global/String/App.json`, which expands to `1.0.3.279 (180925)` | 180925 |

The Mac's `Info.plist` still carries `FiraxisBuildString = 403694`, but the 64-bit binary no longer reads it. The legacy 32-bit Mac binary did.

The fix, on the Mac, in `Civilization V.app/Contents/AspyrAssets/global/String/App.json`:

```
"App.WinFileVersionStr" : "{App.WinFileVersion} (403694)",
```

Keep a copy of the original file. Steam's "verify integrity" and game updates will restore it.

To check what each side really sends, enable logging and read `net_message_debug.log` for the line `NetRegister : Version=..., My Version=...`.

Nothing else has rejected the Mac so far. It stayed in sync with 32-bit Windows for 3 turns of Scramble for Africa; longer games are still to be tested.

### 64-bit data layout check

Static comparison of the 32-bit Linux and 64-bit Mac builds (22 Dec 2026). Everything checked is consistent with the 64-bit Mac keeping the 32-bit formats.

- **No raw struct dumps.** The serialiser (`FDataStream`) has its "write any type as raw memory" path disabled in the source. Every value goes through a typed write, so struct padding and pointer size never reach a save or the wire.
- **Same typed writes on both.** The Linux and Mac game cores import the identical set of 22 `FDataStream` read/write routines.
- **`unsigned long` stays 4 bytes.** On the 64-bit Mac, `FDataStream::Write(unsigned long)` writes the low 4 bytes and `Read` zero-extends them. `int`, `unsigned int` and `short` write 4, 4 and 2.
- **The random number generator is 32-bit.** The source declares the seed `unsigned long`; the 64-bit Mac code does the whole step on 32-bit values.
- **Checksums are 32-bit.** The Mac's `FCRC::Calc` takes `unsigned int` where Linux takes `unsigned long`.
- **Other interface differences are buffer sizes only** (`size_t` arguments to string and allocation helpers), which never leave the machine.

Not covered: the network message classes inside the main binary, which is stripped on the Mac. They use the same `FDataStream` routines, but their field lists were not compared one by one.

The rough scripts used for this are in [tools/re/](tools/re/).

**Persistent server.** Civ V has a Pitboss mode: a dedicated server holds the game, and players connect and take turns whenever they like. That is the base for a game that is live when people are online and correspondence-style when they are not. To find out: whether the dedicated server loads mods, and whether it runs headless under Wine on a Linux host.

**Correspondence play and snapshots.** Hotseat saves passed between players, as [Play Your Damn Turn](https://github.com/pydt/client) does. Open question: converting a live multiplayer save to a hotseat save and back, so one game can move between modes.
