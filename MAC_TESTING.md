# Testing on the Mac

What to run on a Mac with the native Steam version of Civilization V, and what to send back. Background for each step is in the [README](README.md).

Tests 1, 2 and 6 were run on 23 Dec 2026 (macOS 26, Apple silicon, Windows host). The version change works, and Test 6 ran 3 turns with no sync mismatches. The long play in Test 2 and Tests 3 to 5 have not been run. Results are in [results/](results/): `mac-test6` to `mac-test6f` are earlier attempts with bugs that are now fixed, and `mac-test6g` is the clean one.

## Setup

1. Clone the repo and enter it:

   ```
   git clone https://github.com/soobnoid/civ51.git
   cd civ51
   ```

2. Run the game once so its user folder exists, then quit.

3. Turn on logging. Open `config.ini` in the Civ V user folder and set:

   ```
   LoggingEnabled = 1
   ```

   The user folder is one of these, depending on the build:

   - `~/Documents/Aspyr/Sid Meier's Civilization 5/`
   - `~/Library/Application Support/Sid Meier's Civilization 5/`

4. Install the mods:

   ```
   ./install.sh
   ```

   If it cannot find the user folder, pass it: `CIV5_USER_DIR="/path/to/folder" ./install.sh`

## Test 1: confirm the cause (needs a Windows or Linux friend)

Nothing is changed in this test.

1. Check what the game will report:

   ```
   tools/mac-build-id.sh status
   ```

   Expected: `App.Build` is `180925` and the status is `original`.

2. Start the game with no mods. Try to join an unmodded game hosted by the friend. Note whether their game appears in the list and what the game says when the join fails.

3. Quit, then collect the result:

   ```
   tools/collect.sh mac-test1
   ```

   Expected in `results/mac-test1.net.txt`: one side reports `180925 FINAL_RELEASE` and the other `403694 FINAL_RELEASE`.

## Test 2: try the fix (needs the same friend)

1. Apply the change. The script keeps a copy of the original file next to it.

   ```
   tools/mac-build-id.sh patch
   ```

2. Start the game. If macOS refuses to open it, write down the exact message, run `tools/mac-build-id.sh restore`, and stop here.

3. Join the friend's unmodded game again. Note:

   - whether their game appears in the list
   - whether you reach the staging room
   - whether the game starts

4. If the game starts, play about 20 turns. Fight at least one battle and found a city. Note any "resynchronising" message or disconnect, and the turn it happened on.

5. Quit, then collect:

   ```
   tools/collect.sh mac-test2
   ```

To undo the change at any time: `tools/mac-build-id.sh restore`. Steam's "verify integrity of game files" also undoes it.

## Test 3: floating-point probe (no friend needed)

1. Start the game, open Mods, enable **Sync Probe**, and start any single-player game from the Mods menu.
2. End one turn, then quit.
3. Collect:

   ```
   tools/collect.sh mac-test3
   ```

4. Do the same on the Windows PC with the label `win-test3`. Run it in Git Bash from the repo folder.
5. Compare the two:

   ```
   node tools/compare-logs.js results/win-test3.probe.txt results/mac-test3.probe.txt
   ```

   Lines beginning `FPPROBE mode`, `FPPROBE lib` and `FPPROBE engine` should match. `derived` and `SYNCPROBE` lines will differ here, because the two machines are playing different games.

## Test 4: same save on both machines (no friend needed)

1. On the Windows PC, start a single-player game with Sync Probe enabled, play a few turns, and save.
2. Copy the save file to the Mac's `ModdedSaves/single` folder in the Civ V user folder.
3. On each machine: load the save from the Mods menu, end 10 turns without doing anything else, and quit.
4. Collect on each with the labels `win-test4` and `mac-test4`, then compare as in Test 3.

   Every line should match. The first line that differs names the turn, the player and the kind of state that diverged.

Run it twice on the Windows PC first. If those two runs differ from each other, the game does not replay identically from a save and this test proves nothing.

## Test 5: DLC pack (no friend needed)

This checks whether the Mac build loads our scripts from a DLC folder, which is how mods would reach a multiplayer game without MPPatch. It needs Node.js. It adds one folder inside the app bundle and changes no existing file.

1. Disable Sync Probe in the Mods menu if it is still enabled, and quit.
2. Build and install a pack with only the probe:

   ```
   node tools/make-dlc.js --only "Sync Probe" --install
   ```

   If it cannot find the game, pass the Assets folder inside the app bundle: `--game "/path/to/Civilization V.app/Contents/Assets"`. Write down the path that worked.

3. Start the game. If macOS refuses to open it or the main menu looks wrong, write down what you see, run the uninstall command in step 6, and stop here.
4. Start an ordinary single-player game from the main menu, not from the Mods menu. End one turn, then quit.
5. Collect:

   ```
   tools/collect.sh mac-test5
   ```

   The pack works if `results/mac-test5.probe.txt` has a `CIV51PACK` line and probe lines in it. An empty file means the game did not load the pack. The `CIV51PACK` line also shows the pack ID, which should match the one the build printed on the Mac.

6. Remove the pack:

   ```
   node tools/make-dlc.js --uninstall
   ```

## Test 6: Scramble for Africa over LAN (needs the Windows PC)

Do this after Test 2 has shown that the Mac can join the Windows PC at all, and leave the Test 2 change applied.

1. On both machines, at the same commit of this repo:

   ```
   node tools/make-dlc.js --scenario scramble --install
   ```

   The `ID:` lines will differ between a Mac and a Windows PC, because the stock files differ. To check the packs, add `--hashes` on both: the map and the files under `ui/` should match.

2. On the Windows PC: Multiplayer → Standard → Local Network → Host Game, choose the map "Scramble for Africa (civ51)", and host.
3. On the Mac: Multiplayer → Standard → Local Network, and join the game. Note what the lobby shows for each player slot, and whether you can take a slot.
4. Launch. If the game starts, play about 10 turns. Note any resync message or disconnect and the turn it happened on.
5. Quit on both, then collect on each machine with the labels `win-test6` and `mac-test6`, and compare as in Test 3.
6. Afterwards, on both machines: `node tools/make-dlc.js --uninstall`. Until then every game uses the scenario's rules.

## What to send back

Commit the `results/` folder and push:

```
git add results
git commit -m "Mac test results"
git push
```

The files in `results/` contain only probe lines and version strings. Player names are removed. Do not commit the raw log files.

Also write down, for each test, what you saw on screen: error messages, whether the join worked, and any resync or disconnect.
