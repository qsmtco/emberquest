# Product Description — Multiplayer Top-Down Adventure (working title TBD)

## The game in one line

A 90s-style top-down adventure — overworld, dungeons, item progression, like A Link to the Past — built from the start for 1–4 players playing together through one shared campaign. Not level scrambles, not an MMO. The full old-school game, co-op.

## Premise

**Save the baby dragon.** That's the heart of the game. A baby dragon has been taken — caged somewhere deep in the first dungeon — and the party's first quest is to fight through and free it. Everything else (the divided toolkit, the points-for-revival, the shared campaign) hangs off that simple, readable goal: get the little dragon out.

### First quest: rescue the baby dragon

- The game opens in the village clearing (see `mockup-overworld-outside.webp`): the party learns movement, swords, and their divided tools on slimes and cuttable grass, then enters the dungeon in the cliff face.
- The first dungeon (see `mockup-dungeon-inside.webp`) teaches the co-op toolkit one room at a time — bow switch, bomb the cracked wall, hookshot the pit, lantern through the dark — ending in the locked room where the baby dragon is caged.
- Freeing the dragon is the first campaign milestone. What the dragon does after that — follows the party, helps in puzzles, needs escorting home — is the hook for quest two.

## Core idea: one hero's toolkit, divided by the party

In a classic Zelda, one hero carries everything: sword, bow, bombs, hookshot, boomerang, hammer, lantern. Here, that toolkit is split across the party, and the split depends on how many people are playing:

- **1 player:** one hero, full toolkit. Plays like the classic game.
- **2 players:** the toolkit divides in half — e.g. one carries sword + bow + lantern, the other sword + bombs + hookshot. Dungeon puzzles need both.
- **3–4 players:** each player holds one or two signature tools. Nobody can finish a dungeon alone; everybody is necessary.

Everyone keeps a basic sword so nobody is helpless in a fight. The signature tools are what make each player matter. Tools can be swapped at save points / village shrines so a party is never hard-locked by an early choice.

## How a session plays

- **Shared overworld:** the party explores together — villages, secrets, heart pieces, optional caves. Players can spread out in the overworld; dungeons pull the party together.
- **Dungeons are the co-op core:** rooms designed around the divided toolkit — one player hookshots across a gap and drops a bridge, another bombs a cracked wall while a third holds a switch with the boomerang.
- **Shared rupees and keys, personal hearts and items.** No hoarding, no one player carrying the run.
- **Death and revival:** when a player dies, they stay down as a ghost who can float and ping. To bring them back, the living players must spend the points the party collects through playing — kills, secrets, dungeon progress. Revival isn't free and it isn't automatic: it's a party decision. Spend points now to get your bow player back, or push on short-handed and bank them. If the party can't afford a revival, they earn the points back by playing — which means fighting on a player down. No respawn-at-the-entrance, no sitting out with nothing to do. No friendly fire, but bombs knock teammates around — that's funny, keep it.
- **Enemy scaling:** enemy count and health scale with party size so 4 players isn't a cakewalk and solo isn't a wall.

## Quests are plugins

Quests are not hard-coded into the game. Each quest is a self-contained plugin package that plugs into the core game:

- **One folder per quest** under `quests/` — e.g. `quests/01-save-the-baby-dragon/`. Drop the folder in, the game finds it. Remove it, the quest is gone. No core code changes either way.
- **A quest declares itself in one manifest file** (plain text/JSON): id, title, order/prerequisites, starting location, objectives, rewards, and which maps, enemies, items, and dialogue it brings.
- **Quests bring their own content:** their Tiled maps (overworld area, dungeon rooms), enemy placements, NPC/dialogue lines, and any quest-specific sprites — all inside the quest folder, referencing shared core assets (heroes, HUD, common enemies, tilesets) instead of duplicating them.
- **Core game provides the hooks:** quest start/complete events, objective tracking, party points, divided toolkit, save/load of quest state. A quest script (GDScript) uses those hooks; it never reaches into core internals.
- **Write a quest = write a folder.** A human or an agent can author a new quest end-to-end — manifest, maps, script, dialogue — and plug it in without touching the engine code. The headless test suite validates every quest folder it finds: manifest parses, maps load, objectives reachable, prerequisites satisfiable.
- The baby-dragon rescue is quest `01`, built exactly this way, as the reference example every later quest copies.

## Graphics

Top-down 2D, nice but not crazy: clean hand-drawn-style pixel art at a modern resolution (think 32×32 tiles rendered crisp), warm palette, soft shadows, simple lighting from lanterns and torches. Readable first — you can always tell what's a wall, what's a pit, and who is who. Each player a distinct color so the party reads at a glance.

### Graphics mockups (reference images, same folder as this file)

- **`mockup-dungeon-inside.webp`** — dungeon room, four players: green with bow, red holding a bomb, blue firing the hookshot across a pit, purple carrying the lantern with a visible light pool. Torch-lit stone walls, locked door, cracked wall, floor switch, pots, slimes and skeletons. HUD: four rows of hearts in player colors (green/red/blue/purple) top-left; shared points counter (star icon) and item icons (bow, bombs, hookshot, lantern) top-right.
- **`mockup-overworld-outside.webp`** — overworld village clearing, same party and HUD: cottage, pond with bridge, pine trees, cuttable bushes/grass, cracked rock, dungeon entrance in a cliff face, slimes and pig enemies.

These two images are the art target: match this style, palette, character proportions, and HUD layout. They are concept mockups, not final assets — build real sprites/tiles in Aseprite to this look.

## Tech stack (full stack, agent-built)

- **Godot 4** — engine; MIT, no royalties, no subscription. Scenes are plain text, runs headless from the command line, so coding agents can build, validate, test, and export without the GUI editor.
- **GDScript** — the language agents write.
- **Tiled** — maps. Saves as text (TMX/JSON), so agents can read, generate, and edit rooms and the overworld as data; a human can open the same files and tweak visually.
- **Aseprite** — sprites and animation. Batch CLI exports sprite sheets + JSON, so agents can regenerate sheets in the build loop.
- **gdUnit4** — automated tests run headless in the agent loop (boot the game, load every room, check puzzle solvability hooks).
- **Godot built-in multiplayer** (ENet/WebSocket) with a headless dedicated server — same codebase runs client and server.

Why this stack: every artifact is a text file in git — code, scenes, maps, sprite metadata. A supervisor/coder/debugger agent loop can generate dozens of rooms, diff them like code, run tests, and ship builds. No GUI-only state, no licensing, no platform rent.

## What it is not

- Not a Zelda clone with Nintendo IP — original world, characters, and art; the *shape* is the 90s top-down adventure.
- Not level-based party scrambles (Four Swords / Tri Force Heroes already did that).
- Not personal-progression multiplayer where friends are ghosts in your game (Hyrule Online's model) — here the campaign itself is shared and the puzzles assume a party.

## Open questions

- Same couch, online, or both? (Stack supports both; online-first shapes netcode decisions.)
- Fixed tool assignment per player slot, or free swap at shrines only?
- Campaign length target: one overworld + how many dungeons for v1?
