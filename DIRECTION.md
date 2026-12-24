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
| **March** | Frontier under a military governor | Stronger defence and cheaper troops, less income |
| **Colony** | A distant settlement tied to home | Sends goods home, depends on sea routes, may break away |
| **Protectorate** | A city-state or weak civ under protection | Keeps its own rule, gives up its foreign policy |

These are sketches, not designs. For each one, the test is whether it gives the player a new decision, and not just another bonus.

## Scenarios

**Decided (24 Dec 2026): build a scenario that starts around 1500 first**, before reworking the full game. It starts in the era we care about, so ideas can be tried quickly, and the parts that work can move into the full game later.

A first version needs little: a map, 4 to 6 civs with cities already founded, starting technologies around Gunpowder, unclaimed land worth fighting over, and an end date. Where to set it is open. It needs neighbours on land for marches, and distant coasts for colonies.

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
- Make it work with Scramble for Africa. The scenario starts with owned land that belongs to no city, which the current rules would release on turn one.

**Scramble for Africa**

- Play 20 or more turns between Windows and a Mac, with fighting and captured cities. The longest clean game so far is 3 turns.
- Check diplomacy. Its menus did not work in an early game that was already out of sync, and it has not been checked since.
- Replace the scenario script's saved data, which each machine keeps for itself.

**Multiplayer**

- Windows and Linux together, with the DLC pack and with MPPatch.
- Internet games. Only LAN has been tried.
- Warn in the lobby when players have different packs. Pack IDs differ between Windows and Mac, so this needs a second ID that covers only the parts that must match.
- A persistent server and correspondence play. See "Open work" in the [README](README.md#open-work).

**Testing**

- Start a test game from the command line and run a file of console commands, with no clicking.
- Finish Tests 3 to 5 in [MAC_TESTING.md](MAC_TESTING.md).

## Questions to settle

1. **When does the focus start?** At Gunpowder, or earlier, so there is time to prepare?
2. **Rework the era for everyone, or as options?** Separate checkboxes are flexible. One combined "early modern" setting is easier to balance.
3. **Where is the 1500 scenario set?** A real region, or an invented map?
4. **Do marches, colonies and protectorates come from Spheres of Influence, or beside it?** The graph above assumes marches and colonies need it.
5. **How historical should it be?** Real units and names, or general rules that fit any civ?
