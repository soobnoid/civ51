# Direction and open work

Where the project is heading, and what is still undecided. The next concrete steps are in [PLAN.md](PLAN.md).

## The idea

Civ V is at its best in the early modern "pike and shot" era, and stays interesting until about the first tier 2 ideology tenet. This project deepens that stretch of the game.

- **Focus:** the early modern era.
- **Scope:** the game up to about the first tier 2 tenet. What comes after is left as it is.
- **Theme:** territory. In this period states claimed, garrisoned and ruled land in many ways short of settling it. Civ V has only two states: yours or not.

The mod loader exists to carry these mods, so they can be separate, optional and playable together in multiplayer.

## Kinds of territory

Spheres of Influence is the first step. It adds land that a state holds but no city works. Other kinds can build on it:

| Kind | Idea | What makes it different to play |
| --- | --- | --- |
| **Frontier** (first version written) | Land claimed by a fort | Cheap to take, pays little, lost with its fort |
| **March** | A fort grown into a small military town | Strong defence and little unhappiness, but poor income and limited growth |
| **Colony** | A distant settlement tied to home | Sends goods home, depends on sea routes, may break away |
| **Protectorate** | A city-state or weak civ under protection | Keeps its own rule, gives up its foreign policy |

### From wooden fort to march

One fort can grow in place, so that holding a border is a choice about how much to invest:

| Stage | Available from | What it adds |
| --- | --- | --- |
| **Wooden fort** | Ancient era | Claims frontier. Small defence bonus |
| **Fort** | Engineering | The stock defence bonus |
| **Holdfast** | Medieval era (to decide) | Stronger still, perhaps with a permanent garrison or better frontier income |
| **March** | Renaissance (to decide) | Becomes a town: works land and trains troops |

**What a march trades away.** Compared with a city it has less unhappiness and more defence, but gets less from its land. Growth slows sharply past a certain size, with 6 as a starting guess.

**How it could be built.** A march would be a real city holding a special building that ordinary cities cannot have. The game's building data already covers defence, extra hit points and unhappiness. Slower growth past size 6 needs a script that removes some stored food each turn. The upgrade should be a worker build, because the game already keeps those in step in multiplayer.

**Open questions**

- A march is a city, so it would absorb the frontier around it. Should a march instead keep its frontier, and extend it?
- Must it follow the minimum distance between cities, which is 3 tiles?

**Keeping marches in balance**

- **Marches cost less than cities, up to a point.** In the stock game each extra city raises policy costs by 10% and technology costs by 5% on most map sizes. The first few marches should add only a little. After that the cost climbs quickly, until a march costs more than a city would. That leaves room for playing wide with many small towns, without making it free.
- **A march has to be on a border.** One surrounded by its owner's land on all sides guards nothing, so it always carries an extra cost, even if it is the player's only march. The cost lasts until the march is decommissioned, which gives the player a reason to act.
- **A march can be decommissioned into a full city.** The option opens about 30 turns after the march is founded, roughly the length of a trade route. It costs gold and gives back some production, as soldiers become civilians.
- **So conquest and settlers stay different.** A march that ends up deep inside your land is not a mistake: it did its job, and then becomes a city. In war that is a good way to expand. In peace it is slower and more awkward than sending settlers.

The game already records the turn each city was founded, so the 30 turn wait needs no extra saved data.

The numbers need play testing. Buildings can already raise policy costs, so a march's own building can do that part. Nothing equivalent exists for technology costs, so that may have to be a small loss of science instead.

These are sketches, not designs. For each one, the test is whether it gives the player a new decision, and not just another bonus.

## Scenarios

**Decided (24 Dec 2026): build a scenario that starts around 1500 first**, before reworking the full game. It starts in the era we care about, so ideas can be tried quickly, and the parts that work can move into the full game later.

### Holy League against the Ottomans

**Leading idea (24 Dec 2026):** the war for the Mediterranean, about 1530 to 1571. It runs from the rise of the Ottoman fleet, through the siege of Malta in 1565, to Cyprus and the battle of Lepanto. The stock game has nothing on this war. The closest is "Into the Renaissance", which covers medieval Europe and is worth studying first.

**Why it suits the project:** galleys, island fortresses, sieges and contested borders are pike and shot and frontier in one map. Hungary, Dalmatia and North Africa are natural frontiers, and the Knights of Malta or Ragusa are natural protectorates.

**What the game already has**

| Side | Civs | City-states |
| --- | --- | --- |
| Holy League | Spain (Tercio), Venice (Great Galleass), perhaps Austria | Genoa, Vatican City, Valletta (Malta), Florence, Milan |
| Ottomans | Ottomans (Janissary, Sipahi) | |
| Between them | France or Morocco | Ragusa |

**What it needs**

- A Mediterranean map. No stock map is named for it. Check first how much of the sea the "Into the Renaissance" map covers. Otherwise it has to be drawn.
- Galley warfare that matters: boarding, rowing in calm water, raiding for captives. This is the largest new piece.
- North African corsairs as an Ottoman ally. Tunis and Algiers are not city-states in the stock game.
- A way to win. For example, points for holding key fortresses, with a fixed last turn.

**Venice holds one city, on purpose.** In the stock game Venice cannot found or annex cities. Here that is the point of playing it: a power whose influence reaches far beyond its proper borders. It would live off frontier, island fortresses, protectorates and trade, which makes it the best test of whether those systems can carry a whole civ. The open question is whether its fortresses, such as Cyprus and Crete, are frontier forts, marches or protectorates.

**A small first version:** Spain, Venice and the Ottomans, with the city-states above, a hand-drawn map and stock units. Add the rest once that is fun.

Smaller scenarios for testing, each built to exercise one thing:

| Scenario | Setup | Tests |
| --- | --- | --- |
| **Borderland** | Two civs on a small map with empty land between them | Frontier, forts, marches |
| **Siege** | One army outside a fortified city | Pike and shot, sieges |
| **Two shores** | A home coast and a distant one | Colonies, trade companies |
| **Small neighbour** | One strong civ, one weak civ and city-states | Protectorates |

Borderland comes first, because the frontier test pass can use it. The others can wait for the mods they test.

## Pike and shot

Directions to explore:

- **Slower era.** In the stock game the Renaissance is 10 technologies and goes by quickly. Stretching it may matter more than adding to it.
- **Combined arms.** Pikes protect shot, shot breaks pikes, and cavalry punishes either alone. Today a newer unit mostly just replaces an older one.
- **Fortresses and sieges.** Forts that hold ground and take time to reduce. This ties directly into frontier.
- **Paying for armies.** Mercenaries, upkeep and debt as the limit on war, rather than production.
- **Trade companies.** A way to hold colonies and trade posts without settling them.

## How the mods might fit together

Arrows point to what a mod needs. Every name is provisional.

```
console          overlay
                    ↑
                frontier (Spheres of Influence)
                 ↑      ↑
             marches  colonies ← trade companies

era pacing ← pike and shot units ← sieges → frontier

protectorates (stands alone)
```

## Coalitions

Several powers joining against a strong one, or for mutual defence, as in Paradox games. The Holy League was exactly this, so the scenario is the natural place to try it.

**First version**

- A coalition has a target. A civ can join if it feels threatened: the target is much stronger, has taken cities nearby, or is at war with a friend.
- Members go to war together, and cannot make a separate peace for a set number of turns.
- It ends when the target is no longer a threat, or when the members fall out.

**When does the AI join?** Simple rules should be enough, and the game already works out most of what they need:

| Reason | What a script can read |
| --- | --- |
| Too far ahead | Score of each player |
| Aggressive expansion | How much of a warmonger each AI thinks a player is, and whether it sees them as a reckless expander |
| Taking too many wonders of an era | Wonders per player, and how much an AI resents losing them |
| Crowding | How much an AI disputes a player's land |

Add these into one threat score per target. An AI joins above one threshold and leaves below a lower one, so it does not flicker in and out.

The game also asks scripts before a war is declared (`CanDeclareWar`), so members can be stopped from attacking each other. What is left is tuning, and a screen that shows who is in and why.

## Events

Short stories that fire on a condition or at the start of a turn, and can lead to more.

| Event | Feasible? |
| --- | --- |
| Gold gained or lost, once or per turn | Easy |
| A luxury shipment for 30 turns from successful merchants | Easy, with the same trick as frontier resources |
| Barbarians appear at your border | Easy |
| A flood, or a new luxury resource | Likely. Terrain and resources can be changed by script |
| A river moves | Unclear. The rules can change, but the map may not redraw it |
| A great prince appears when you are badly losing a defensive war | Likely, as a new unit. It is a stronger great general, and nearby cities get science, culture and production |
| A new civ appears mid-game | Looks possible, with seats reserved at the start. See [Crises](#crises) |

The great prince is *Y Mab Darogan*, the "son of prophecy" of Welsh tradition: a deliverer who comes in the darkest hour. It suits a comeback mechanic.

**Choices are the difficult part.** An event that asks a question has to send one player's answer to every machine, and scripts have no direct way to do that. A likely way round it is to let the answer travel as an order the game already sends, such as buying or selling a hidden building in the capital. Frontier imports would be the first use of this. Until it is proven, start with events that have no choices.

**Events suit the loader well.** Each can be a small entry with a condition, a chance and an effect, so one mod can add events to another's list.

## Crises

Large mid-game events that change the balance of the world, like the crises in Stellaris. A mod of its own, built on events.

| Kind | Example |
| --- | --- |
| **Khanate** | Barbarian camps on a large stretch of empty land unite into a new civ, such as the Mongols |
| **Breakaway** | Distant cities of a large, unhappy empire leave and form a new civ, such as the United States |
| **Collapse** | An empire splits in two after losing its capital |

**Reserved seats.** The list of players is fixed when the game starts, so seats are filled then and kept empty:

1. Setup adds one or more extra AI civs, chosen at random or by the scenario.
2. On the first turn the script removes their starting units. The game then counts them as dead.
3. When a crisis fires, the script gives that seat units, or takes over cities for it. The game brings a seat back to life by itself once it owns something.
4. The script also gives it technologies and gold to suit the era.

The published source of the game core confirms steps 2 and 3, and that no "civ destroyed" message is sent. None of it has been tried in the game.

**To check**

- Does the AI play well when it starts this late?
- Does an empty seat show up in the lobby, the diplomacy list or the victory screen?
- An empty seat still uses up a start position, so the map has a gap there.
- There are 22 seats for full civs, which limits how many can be held back.
- Does it stay in sync in multiplayer?

**Breakaway first, then the Khanate.** A breakaway needs no empty land, and its trigger (large, unhappy, far from the capital) comes from how the player plays.

### The Khanate

Land that everyone leaves to the barbarians becomes a danger. That gives players a reason to clear camps, or to claim the land with forts, so it ties into frontier.

**Trigger, as a first guess**

- The world has reached the Medieval era, and it is before the modern age.
- One stretch of land has at least 3 barbarian camps close together, with room around them that nobody owns.
- That land has enough to live on: some food, and horses or iron.
- Then a small chance each turn, with a warning a few turns before.

**What happens**

- The camps become cities of the new civ, and nearby barbarian units join it. The game keeps full cities at least 3 tiles apart, so camps that are too close become units instead.
- It gets an army ahead of its time, such as the Mongol Keshik and Khan. Hand these out as units rather than technologies, so the lead fades as others catch up.
- It gets gold, population and some happiness to start with, because several new cities at once would otherwise make it unhappy straight away.
- For variety, other steppe and raider civs can take the role, such as the Huns.

**Watch for**

- Camps disappear as land is settled, so small or crowded maps may never trigger it. That is fine, but it needs measuring.
- It cannot happen in a game with barbarians switched off.
- The army must threaten a strong neighbour without simply deleting a weak one.

**Triggers need measuring, not guessing.** Stellaris works because its crises come reliably, but not always. First log how often each condition is met in automatic games. Then pick thresholds that fire in perhaps a third to a half of games, with a small chance each turn once met, and never two crises at once.

## Speed

**The goal:** shorter late game turns.

A data-oriented rewrite of the game core, with its state laid out for the processor cache, is a sound technique, but it is not open to us from Lua. The units, cities and tiles live in compiled code, and a script can only ask for them one value at a time. Changing how they are stored means replacing the core library, which this project rules out because that only loads on Windows.

What is open to us:

1. **Measure first.** The console's `run` reports seconds per turn. Compare early and late game, with and without our mods.
2. **Keep our own scripts fast.** This is where the technique does apply: scan the map once per turn into plain arrays, one per property, and share them between mods. Spheres of Influence scans the map several times per player per turn today, so it is the first candidate.
3. **Read the core's source** to learn where turns go. If it is AI pathfinding or something like it, data changes may help, such as fewer units or simpler AI settings.
4. **Try the game's own settings.** `config.ini` has some for how the core uses threads. Their effect is unknown.

If a rewrite of the core ever looks worth it, it should be a separate project with its own rules.

## Graphics

**Settings first.** On the Mac we test on, anti-aliasing and reflections are off, water is at its lowest, and leader textures load at a quarter of their size. Shadows are on and terrain textures are already at the high setting. The game also runs at 1512 x 982 on a screen with more pixels than that.

| Idea | Can a mod do it? |
| --- | --- |
| Sharper textures, better icons | Not settled. The pack can replace other files by name, but by default not the terrain textures in the game's archives. See step 4c of the [plan](PLAN.md) |
| Terrain and border styling | Partly. The pack already adds tile styles, and other settings files look open |
| DLSS, MetalFX temporal upscaling, modern anti-aliasing | No. They have to be built into the game's renderer, and need motion data that this one does not provide |
| Simple upscaling or sharpening of the finished picture | Outside the game only. Tools for that exist on Windows and Linux |

**Where textures would help.** Sizes in the game's own archives, at the high setting:

| Texture | Size | Worth it? |
| --- | --- | --- |
| Forest and jungle, one per continent style | 256 x 256 | **Yes, first.** They cover much of the map, and there are only 8 tree files, the ones ending in `_2`, plus 8 overlays |
| Rivers | 256 x 64 | Yes |
| Coastline waves | 256 x 128 | Yes |
| Ocean floor | 128 x 128 | Perhaps. Water mostly hides it |
| Grassland, plains, desert, tundra | 1024 x 1024 | No, already fine |
| Units | Mostly 128 or 256 | Later. There are hundreds |

**Do not commit enlarged copies of the game's own art.** This repository is public and the art is not ours. Either draw new textures, or have the packer make them on each player's machine from their own copy of the game.

The Mac version draws with Metal, so a simpler upscaler is possible in principle, but only by changing the game program.

## Limits to design around

- **No custom game core.** Those only load on Windows. Everything has to be Lua, XML or SQL, so some rules cannot be changed.
- **The AI only knows the stock rules.** It will not claim frontier or found colonies unless we script it. Each new system needs an answer to "what does the AI do with this?" A simple scripted rule is often enough.
- **State has to live in the game.** Saved mod data stays on each machine, so multiplayer rules should be worked out from the map, units and buildings. Anything with more to remember, such as a colony's loyalty, needs a place to store it. This is the biggest technical question for colonies and protectorates.
- **Every machine must get the same answer.** The rules for that are in the [README](README.md#rules-for-multiplayer-safe-lua).

## Open work

**Frontier**

- A Frontiersman unit: bought with gold, walks to unclaimed land, and is used up to found an outpost. Replaces forts as the main way to claim.
- Frontier that deepens by era, and a late step that turns settled frontier into ordinary land.
- Teach the AI to claim frontier.
- Resources on frontier land. See step 4b of the [plan](PLAN.md).
- Make it work with Scramble for Africa. The scenario starts with owned land that belongs to no city, which the current rules would release on turn one.

**Scramble for Africa**

- Play 20 or more turns between Windows and a Mac, with fighting and captured cities. The longest clean game so far is 3 turns.
- Check diplomacy. Its menus did not work in an early game that was already out of sync, and it has not been checked since.
- Replace the scenario script's saved data, which each machine keeps for itself.

**Multiplayer**

- Windows and Linux together, with the DLC pack and with MPPatch.
- Internet games. A Mac hosted one for a Linux player on 25 Dec 2026. It started out of step because the two made different maps. Try again with the fix described in the [README](README.md#different-maps-on-the-mac).
- Warn in the lobby when players have different packs. Pack IDs differ between Windows and Mac, so this needs a second ID that covers only the parts that must match.
- A persistent server and correspondence play. See "Open work" in the [README](README.md#open-work).

**Testing**

- Start a test game from the command line and run a file of console commands, with no clicking.
- Finish Tests 3 to 5 in [MAC_TESTING.md](MAC_TESTING.md).

## Questions to settle

1. **When does the focus start?** At Gunpowder, or earlier, so there is time to prepare?
2. **Rework the era for everyone, or as options?** Separate checkboxes are flexible. One combined "early modern" setting is easier to balance.
3. **How much of the Mediterranean should the scenario cover?** The central sea alone keeps it small. Adding Spain and the Levant makes it grander and slower.
4. **Do marches, colonies and protectorates come from Spheres of Influence, or beside it?** The graph above assumes marches and colonies need it.
5. **How historical should it be?** Real units and names, or general rules that fit any civ?
