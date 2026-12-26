# EmberQuest — Implementation Plan (DRAFT for review)

Status: **approved 2026-12-25** — decisions D1–D8 locked (see §10). Building
starts at M0. Source of truth for the pitch:
`ember-package/product-description.md` + the two mockups.

Name: **EmberQuest**. Engine: Godot 4 (GDScript). One shared campaign, 1–4
players, quests as plugin folders.

---

## 0. Toolchain reality check

Nothing is installed on this machine today: no `godot`, no `tiled`, no
`aseprite`, no `gdUnit4` addon.

Bootstrap at M0 (no sudo needed):
- **Godot 4.x** headless Linux build from the official GitHub releases →
  `~/.local/bin/godot` (pin the exact version in `docs/TOOLCHAIN.md`).
  Needs 4.3+ for `TileMapLayer`; pick the current stable at go time.
- **gdUnit4** addon, pinned tag, vendored under `addons/gdUnit4/` (MIT).
- **Tiled** desktop app is optional (human editing only) — agents never
  need it: maps are plain JSON that our own loader reads.
- **Aseprite** is commercial; two options: (a) you already have it licensed
  → I drive its CLI batch export; (b) not installed → my generator script
  writes PNG sheets + Aseprite-shaped JSON with PIL (present), so files open
  in Aseprite later and nothing blocks the build loop.

---

## 1. Repo layout

Project root: `~/projects/emberquest` (rename from `ember` — see decision D5).
The current `ember-package/` moves to `docs/concept/` unchanged.

```
emberquest/
├─ project.godot                  Godot 4 project (main scene: boot)
├─ export_presets.cfg             Linux / Windows presets (M7)
├─ addons/gdUnit4/                vendored test framework (pinned)
├─ docs/
│   ├─ concept/                   product-description.md + the 2 mockups
│   ├─ TOOLCHAIN.md               versions, install/run commands
│   ├─ QUEST-AUTHORING.md         how to write a quest folder
│   └─ TILED-CONVENTIONS.md       layer/object naming rules
├─ tools/
│   ├─ validate_quests.gd         headless validator (also used by tests)
│   ├─ gen_placeholder_art.py     PIL: placeholder/real sheets + JSON
│   └─ run_tests.sh               godot --headless … gdUnit4 + validator
├─ src/                           CORE (no quest content here, ever)
│   ├─ autoload/                  singletons (see §3)
│   ├─ core/                      pure logic: toolkit table, points rules,
│   │                             quest manifest parser, save codec
│   ├─ world/                     map_loader.gd (Tiled JSON → nodes), room.gd,
│   │                             transitions.gd, camera_rig.gd
│   ├─ entities/
│   │   ├─ player/                player.tscn + player.gd (movement, sword,
│   │   │                         tools, ghost state)
│   │   ├─ enemies/               enemy.gd (base), slime, skeleton, pig
│   │   ├─ tools/                 bow, bombs, hookshot, lantern, boomerang,
│   │   │                         hammer  (ability nodes on the player)
│   │   ├─ projectiles/           arrow, bomb+explosion, hookshot chain,
│   │   │                         boomerang, hammer wave
│   │   └─ world/                 door, locked_door, cracked_wall, switch,
│   │                             pit, bridge, chest, pot, torch, save_shrine,
│   │                             dungeon_entrance, npc, cage
│   ├─ ui/                        hud.tscn, hearts_row.tscn, item_bar.tscn,
│   │                             dialogue.tscn, banner.tscn, revive_prompt.tscn,
│   │                             pause.tscn, title.tscn, lobby.tscn
│   ├─ net/                       (M6) session.gd, host.gd, client.gd, sync.gd
│   ├─ quest/                     quest_base.gd, quest_ctx.gd, quest_director.gd
│   └─ boot/                      boot.tscn / boot.gd
├─ assets/                        SHARED core assets (referenced as core:…)
│   ├─ tilesets/core.png|.json
│   ├─ sprites/heroes/  enemies/  hud/  icons/  items/  fx/
│   ├─ audio/sfx/  music/
│   └─ fonts/
├─ quests/
│   ├─ quest.schema.json          JSON Schema for quest.json (format 1)
│   └─ 01-save-the-baby-dragon/   THE reference quest (see §7)
│       ├─ quest.json             manifest
│       ├─ quest.gd               script (extends QuestBase)
│       ├─ maps/overworld-clearing.tmj
│       ├─ maps/dungeon-01.tmj … dungeon-0N.tmj
│       ├─ dialogue/elder.json …
│       ├─ sprites/baby-dragon.png
│       └─ README.md
└─ tests/                         gdUnit4 suites (see §8)
    ├─ unit/  quests/  integration/
```

Rules: `src/` and `assets/` never mention a quest id. A quest folder is
self-contained; delete it and the game boots, validates and plays without it.

---

## 2. Key architecture decisions

| # | Decision | Choice | Why |
|---|----------|--------|-----|
| A1 | Viewport | base **640×360**, 32×32 tiles (20×11.25 tiles visible), `canvas_items` stretch, integer scaling on, nearest filter | 16:9 like the mockups; 32px tiles read crisp at 2× |
| A2 | Map format | **Tiled JSON (`.tmj`)** opened/edited in Tiled, loaded at runtime by our own `src/world/map_loader.gd` | no Godot Tiled importer addon needed; JSON parser is built in; TMX XML parser avoided; diffs cleanly; headless-safe |
| A3 | Tilesets | one core `TileSet` resource built from `assets/tilesets/core.png` + `.json` atlas map; quest maps reference gids only | shared art, quests never ship tilesets |
| A4 | Quest = folder | `quest.json` manifest + optional `quest.gd` + its maps/dialogue/sprites | the product doc's "quests are plugins" |
| A5 | Quest logic | `QuestBase` + `QuestCtx` facade (small allow-listed API). Quest scripts never `get_node` core internals | keeps quests forward-compatible; validator can lint it |
| A6 | Camera | one shared camera per party, soft-leashed so nobody walks off-screen (Zelda/Four Swords style) | couch co-op needs one screen; online reuses the same rule for v1 |
| A7 | Authority | host-authoritative state (doors, switches, enemies, points); clients send input intents | simple, cheat-resistant enough for co-op; same code runs as headless server |
| A8 | Persistence | JSON save to `user://saves/slot_N.json` (party, quest states, flags, checkpoint) | text, diff-able, no binary formats |
| A9 | Numbers | every tunable (points table, revive cost, enemy scale, tool split) in `src/core/config.json` | balance without code edits |

---

## 3. Autoload singletons

| Autoload | Responsibility | Key signals |
|---|---|---|
| `Core` | boot state, scene switch, holds config (`config.json`) | `game_started`, `game_ended` |
| `Party` | roster 1–4: id, slot, colour, hearts/max, alive/ghost, tool set; spawn/despawn | `player_added/removed`, `player_died`, `player_revived`, `hearts_changed` |
| `Points` | shared party points; earn/spend; revive cost; wallet for saves | `points_changed`, `spend_failed` |
| `Tools` | tool definitions + the toolkit-split table by party size; shrine swaps | `toolset_changed` |
| `Quests` | registry (scan `res://quests/*/quest.json`), quest state (locked/active/done), objective tracking, flag store | `quest_started/objective_complete/quest_completed` |
| `Events` | thin signal bus every gameplay node emits to (`enemy_defeated`, `switch_activated`, `object_destroyed`, `item_collected`, `npc_talked`, `map_entered`, `flag_set`) | — (relay) |
| `Save` | save/load slots; serialize Party, Points, Quests | `saved`, `loaded` |
| `Net` | (M6) session host/client, transport, peer registry | `peer_joined/left`, `session_ready` |

`QuestDirector` (node in GameWorld, not an autoload) bridges `Events` +
`Quests` → objective evaluation → quest script callbacks.

### Toolkit rule (data-driven, `src/core/config.json` → `toolkit`)

| party size | sword | signature tools per player |
|---|---|---|
| 1 | yes | full kit (bow, bombs, hookshot, boomerang, hammer, lantern) |
| 2 | yes | player 0: bow + lantern · player 1: bombs + hookshot (+ boomerang/hammer split later) |
| 3 | yes | 2 tools each (bow+bombs · hookshot+lantern · boomerang+hammer) |
| 4 | yes | [bow, boomerang] · [bombs, hammer] · [hookshot] · [lantern] — all six tools stay in play (every quest solvable at any party size) |

Swapping happens at `save_shrine` nodes (village shrine + dungeon save
points): open a small UI listing this player's tools in the party pool.

### Death / revival rule (config)

- Dead player becomes a **ghost** (`Player.ghost = true`): can float within
  the room, cannot hit/be hit/carry, can **ping** (marker on screen + sound).
- A living player holds Interact (1 s) anywhere near the ghost → if
  `Points.total >= revive_cost`, spend and revive at 3 hearts (invuln 2 s).
- `revive_cost` starts at 40, +10 per revival this quest (config).
- Points earned: enemy kill (slime 5, skeleton 10, boss 50), secret found 25,
  room cleared 10, objective 20, quest reward (manifest).
- Enemy scaling (config): `count_mult = 1 + 0.35·(party−1)`,
  `hp_mult = 1 + 0.25·(party−1)` (tuned in M2 playtests).

---

## 4. Quest manifest — `quest.json` (format 1)

Schema file: `quests/quest.schema.json` (JSON Schema, draft 2020-12).
Example — quest 01:

```json
{
  "format": 1,
  "id": "01-save-the-baby-dragon",
  "title": "Save the Baby Dragon",
  "order": 1,
  "prerequisites": [],
  "briefing": "A baby dragon has been taken. Free it from the cage deep in the cliffside dungeon.",
  "start": { "map": "overworld-clearing", "spawn": "start" },
  "objectives": [
    { "id": "find-entrance", "text": "Find the dungeon entrance in the cliff",
      "when": { "event": "map_entered", "map": "dungeon-01" } },
    { "id": "bow-switch", "text": "Hit the crystal switch with an arrow",
      "when": { "event": "switch_activated", "tag": "room-02-bow" } },
    { "id": "bomb-wall", "text": "Blast the cracked wall open",
      "when": { "event": "object_destroyed", "kind": "cracked_wall", "tag": "room-03-wall" } },
    { "id": "cross-pit", "text": "Cross the pit and drop the bridge",
      "when": { "event": "switch_activated", "tag": "room-04-bridge" } },
    { "id": "light-the-dark", "text": "Bring a lantern into the dark gallery",
      "when": { "all": [
        { "event": "map_entered", "map": "dungeon-05" },
        { "event": "tool_used", "tool": "core:lantern", "tag": "dark-gallery" }
      ] } },
    { "id": "free-dragon", "text": "Open the cage and free the baby dragon",
      "when": { "event": "flag", "name": "dragon-freed" } }
  ],
  "rewards": { "points": 150, "items": ["core:heart_container"], "tools": [] },
  "maps": [
    { "id": "overworld-clearing", "kind": "overworld", "file": "maps/overworld-clearing.tmj" },
    { "id": "dungeon-01", "kind": "dungeon",    "file": "maps/dungeon-01.tmj" },
    { "id": "dungeon-02", "kind": "dungeon",    "file": "maps/dungeon-02.tmj" }
  ],
  "enemies": [
    { "id": "dragon-skeleton", "base": "core:skeleton", "hp": 3, "speed": 1.0 }
  ],
  "items": [],
  "dialogue": [
    { "id": "elder-hint", "file": "dialogue/elder.json" }
  ],
  "sprites": ["sprites/baby-dragon.png"],
  "script": "quest.gd"
}
```

Field rules
- **ids**: `id` string, must equal the folder name (`01-save-the-baby-dragon`);
  all references inside the manifest are quest-local ids and are namespaced
  at load to `<quest-id>/<local-id>`. Core assets use the `core:` prefix.
- **format**: integer 1 — the only version accepted today.
- **order**: int ≥ 1, unique across quests. **prerequisites**: list of quest
  ids that must be `done` first; validator requires they exist and that the
  graph is acyclic and lower-order-first.
- **start**: `{map, spawn}` — both must resolve in this quest's maps.
- **objectives[]**: `id` (local, unique), `text`, `when`. `when` is either one
  trigger or `{"all":[…]}` / `{"any":[…]}` of triggers.
  Trigger vocabulary (core, versioned):
  `map_entered{map}`, `switch_activated{tag}`, `object_destroyed{kind,tag?}`,
  `enemy_defeated{kind?,count?}`, `item_collected{id}`, `npc_talked{id}`,
  `tool_used{tool,tag?}`, `flag{name}` (set by the quest script via ctx),
  `dialogue_finished{id}`.
  A quest script may also call `ctx.complete_objective(id)` directly
  (`when: {"event": "script"}`).
- **rewards**: `points` int; `items`/`tools` are `core:` ids or local ids
  declared in this manifest.
- **maps[]**: `id`, `kind` (`overworld|dungeon|interior`), `file` relative to
  the quest folder. Maps must exist and load.
- **enemies[]** / **items[]** (optional): quest-local variants:
  `{id, base: "core:<kind>", …overrides}`; referenced from Tiled objects by id.
- **dialogue[]**: `{id, file}` JSON text blocks (speaker, lines, optional
  choices → only branching allowed is "show next / end" for v1).
- **sprites[]**: optional list of extra PNGs to register (preload hints).
- **script**: optional `quest.gd` filename (must exist if present).

Validator rules (run by `tools/validate_quests.gd` and the gdUnit suite)
1. `quest.json` parses and matches the schema; `format == 1`; ids valid.
2. Folder/id uniqueness; order unique; prerequisites exist, acyclic, earlier.
3. Every map file exists and loads: required layers (`ground`, `walls`,
   `world`), a `start` spawn, re-parseable object tiles.
4. Every `door.to_map` exists in this quest or is `core:overworld`; every
   `to_spawn` exists in the target map; map ids referenced by objectives exist.
5. Every objective: unique id, known trigger (or `script`), at least one
   objective; referenced tags exist in some map of the quest.
6. Reachability: BFS over walkable tiles per map; gate table maps obstacles →
   required tools (`cracked_wall` → bombs, `pit` → hookshot/bridge, `door:
   locked` → key, dark room → lantern); every objective's target must be
   reachable given the toolkit rules for **1, 2, 3 and 4 players** (a quest
   must be solvable solo and with any party size).
7. Key/door accounting: keys available ≥ locked doors; chests referenced exist.
8. Dialogue files parse; sprite files exist.
9. Script lint: `quest.gd` extends `QuestBase`; only `ctx.*` calls (no
   `get_node("/root/…")`, no `preload("res://src/…")`); syntax check by parse.

---

## 5. Tiled map conventions (`.tmj`)

Layers, bottom → top:
`ground` (tiles) · `detail` (tiles, non-colliding) · `walls` (tiles, collision
from tile flags) · `overhead` (tiles drawn above entities) · `world` (object
layer, the only layer with logic objects) · `triggers` (object layer, areas).

Object convention: Tiled object name + a `type` property (or `class`):

| type | properties | turns into |
|---|---|---|
| `spawn` | `name` (`start`, `door:door-a`) | spawn point marker |
| `door` | `to_map`, `to_spawn`, `locked` (bool), `key_tag` | Door / LockedDoor |
| `enemy` | `kind` (`core:slime` or local enemy id), `tag?` | enemy scene |
| `npc` | `id`, `dialogue?`, `sprite?` | NPC + dialogue trigger |
| `cage` | `id`, `flag` | cage (quest-script/flag driven) |
| `item` | `id` (`core:rupee_green` / local) | pickup |
| `chest` | `tag`, `content` (item id) | chest |
| `switch` | `kind` (`floor`\|`crystal`), `tag` | Switch (crystal needs arrow) |
| `cracked_wall` | `tag` | CrackedWall (bomb) |
| `pit` (rect) | — | Pit (collision + fall) |
| `bridge` | `tag`, `until_switch?` | Bridge (toggleable) |
| `torch` | `lit` (bool) | Torch (light) |
| `pot` | — | Pot (breakable) |
| `save_shrine` | `id` | Save + tool-swap shrine |
| `dungeon_entrance` | `to_map`, `to_spawn` | entrance (stairs in cliff face) |
| `trigger` | `tag`, `once` | Area2D → `Events.trigger_entered(tag)` |

Cuttable grass/bushes are **tile properties** (`cuttable: true`) on the
`detail` layer, not objects. Room size: dungeon rooms 20×11 tiles (one
screen); overworld may be 2×2+ screens with camera limits from map size.

---

## 6. Godot scene / node structure

```
Boot.tscn                      boot → Title (main menu) → Lobby (1–4 players)
Title.tscn                     logo, New Game / Continue / Quit
Lobby.tscn                     choose party size; device/name/colour per slot
GameWorld.tscn                 the gameplay root (below)
```
```
GameWorld (Node2D)
├─ RoomLoader (Node)                 loads quests/<q>/maps/<id>.tmj
│   └─ Room (Node2D)                one per map, freed on transition
│       ├─ Ground / Detail / Walls / Overhead   TileMapLayer (built by loader)
│       ├─ Entities (Node2D, y_sort_enabled)    enemies, props, pickups, NPCs…
│       ├─ Triggers (Node2D)                    Area2Ds from the triggers layer
│       └─ Lights (Node2D)                      torches; CanvasModulate for dark rooms
├─ Party (Node2D)                    Player instances parented into Entities
├─ CameraRig (Camera2D)              shared camera + room limits + soft leash
├─ UI (CanvasLayer)
│   ├─ HUD (Control)
│   │   ├─ HeartsRows/               one HeartsRow per player slot (colour, ½ hearts)
│   │   ├─ PointsLabel (★ 012450)
│   │   ├─ ItemBar (4 slots: icon + count/∞)
│   │   └─ RupeeLabel / KeyLabel
│   ├─ DialogueBox (Control)
│   ├─ Banner (objective / room name toast)
│   ├─ RevivePrompt (Label + hold bar)
│   ├─ Fade (ColorRect) / PauseMenu
├─ QuestDirector (Node)              Events + Quests → objective evaluation → QuestCtx
└─ NetSync (Node, M6)                host/client state replication
```
```
Player.tscn (CharacterBody2D)
├─ Sprite (AnimatedSprite2D: idle/walk_* 4-dir, attack_*; per-slot palette swap)
├─ Collision, Hurtbox (Area2D), InteractArea (Area2D)
├─ SwordArea (Area2D, enabled for the swing frames)
├─ Tools (Node)                      ToolBow, ToolBombs, ToolHookshot,
│                                    ToolLantern (PointLight2D), ToolBoomerang, ToolHammer
├─ Ghost (Node2D, hidden unless dead)  sprite tint + Ping action
└─ Prompt (Label, "hold Ⓐ to revive")
```
Entity scenes: `slime/skeleton/pig` (extend `enemy.gd`: hp, contact damage,
drops, `Events.enemy_defeated`), `arrow`, `bomb` (+ explosion Area2D),
`hookshot_chain` (ray + tip Area2D pulls player / triggers hook target),
`boomerang`, `hammer_wave`, `door`, `locked_door`, `cracked_wall`, `switch`,
`pit`, `bridge`, `chest`, `pot`, `torch`, `save_shrine`, `dungeon_entrance`,
`npc`, `cage`.

Input: keyboard + gamepad per slot (P1 arrows+Z/X, P2 WASD+J/K, P3/P4
gamepads); actions in `project.godot`: `move_*`, `attack`, `interact`,
`tool_use`, `tool_cycle`, `ping`. Couch devices are assigned in the Lobby.

---

## 7. Quest 01 (reference quest) — content plan

`quests/01-save-the-baby-dragon/`
- **overworld-clearing.tmj** — the mockup scene: cottage, pond + bridge,
  trees, cuttable bushes/grass, cracked rock (teaches bombs), dungeon
  entrance in the cliff, slimes + pigs, NPC "elder" giving the hint, save
  shrine.
- **dungeon-01.tmj** — entry room: slimes, pots, locked door (key from chest).
- **dungeon-02.tmj** — bow room: crystal switch behind a small gap; arrow
  opens the door (bow granted at the dungeon entrance chest by script).
- **dungeon-03.tmj** — cracked wall room (bombs).
- **dungeon-04.tmj** — pit room: hookshot a hook target to drop the bridge;
  floor switch opens the exit.
- **dungeon-05.tmj** — dark gallery: `CanvasModulate` dark + lantern light
  pool; skeletons.
- **dungeon-06.tmj** — cage room: baby dragon in the cage; script `quest.gd`
  handles the rescue (Enter → cage opens → `ctx.set_flag("dragon-freed")` →
  `ctx.complete_objective("free-dragon")` → reward + quest complete banner).
- 6 objectives, 1 dialogue, 1 extra sprite (`baby-dragon.png`), 1 quest-local
  enemy variant. Every room is solvable with 1, 2, 3 or 4 players
  (validator-run) — solo gets the full kit; 4 players split the tools.

---

## 8. Test structure (gdUnit4, headless)

```
tests/
├─ unit/
│   ├─ test_quest_manifest.gd     parser + schema rules, bad manifests rejected
│   ├─ test_toolkit.gd            split table for 1/2/3/4 players, shrine swap
│   ├─ test_points_revival.gd     earn table, revive cost, ghost state rules
│   ├─ test_party.gd              roster slots/colours/hearts, join/leave
│   ├─ test_save_system.gd        round-trip save → load equality
│   └─ test_map_loader.gd         fixture .tmj → layers + typed objects
├─ quests/
│   └─ test_all_quests.gd         the validator rules §4 (1–9) over every
│                                 quests/*/ folder found at runtime
└─ integration/
    ├─ test_boot.gd               headless boot → title → lobby → GameWorld
    ├─ test_gameplay_flow.gd      spawn 4, kill slime → points, die → ghost
    │                             → revive spends points, shrine tool swap,
    │                             save/load mid-quest
    └─ test_quest01_walkthrough.gd  drives quest 01 with scripted inputs /
                                    debug hooks: objectives 1..6 complete in
                                    order, reward granted, quest state = done
```
Run: `tools/run_tests.sh` =
`godot --headless --audio-driver Dummy --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode`
then `godot --headless --path . --script tools/validate_quests.gd`.
Both must be green for every commit. M6 adds
`tests/integration/test_net_two_clients.gd` (two headless clients against a
headless server join, see each other, finish a door/switch round-trip).

Headless notes: no window/audio (`--headless --audio-driver Dummy`), use
`PhysicsServer` frames deterministically (`--fixed-fps 60` in tests),
`get_tree().quit()` in test teardown.

---

## 9. Milestones

| # | Deliverable | Gate |
|---|---|---|
| M0 | toolchain doc, Godot + gdUnit4 pinned, `project.godot`, boot scene, `run_tests.sh`, empty validator | tests run green on empty project |
| M1 | **Online foundation + solo slice**: ENet host/join + `--server` headless mode skeleton (`Net` autoload, lobby handshake, peer registry, input intent channel), Tiled-JSON loader + one dev room; player (move/sword); slime; hearts; HUD; pause — all state changes routed through host-authoritative RPCs | `test_map_loader`, boot test, `test_net_handshake` (server + 1 headless client join, receive world snapshot); playable slice hosted locally with a connected client |
| M2 | Party 1–4 online (join/leave, colours, slot assignment), divided toolkit + shrine swap, 4-row hearts HUD, ghost + points revival, enemy scaling, host→client state sync for enemies/pickups/switches | `test_toolkit`, `test_points_revival`, `test_party`; `test_net_two_clients` (two headless clients in one room, both move, one switch toggles for both) |
| M3 | Quest system: manifest parser/schema, registry, `QuestBase`/`QuestCtx`, `QuestDirector`, validator + `test_all_quests` harness; quest state replicated by host | validator green on an empty quest + one demo quest; demo quest boots from the menu (host + client) |
| M4 | **Quest 01 content**: overworld clearing + 6 dungeon rooms (bow switch, cracked wall, hookshot bridge, lantern dark, cage + dragon), elder dialogue, rescue script, rewards | `test_quest01_walkthrough` green (solo + 2-client); validator green for 1/2/3/4-player toolkit reachability |
| M5 | Art & audio pass to mockup target (Aseprite-style sheets, per-colour hero palettes, lantern light pools, torches, HUD per mockups), SFX/music hooks, screenshots vs mockups | visual QA screenshots; no placeholder rects left; tests still green |
| M6 | Online hardening: reconnect/late join mid-quest, lobby/resume UX, LAN + internet playtest over two machines, latency/interpolation check, headless dedicated-server run book | 2-network-machine playtest notes; `test_net_reconnect`; run book in docs |
| M7 | Exports (Linux/Windows + server build) via export templates, README/run docs, credits/license (original art) | exported client boots to title on a clean machine and joins a server build |

---

## 10. Decisions needed before M0

| # | Question | **Decision (locked)** |
|---|---|---|
| D1 | Couch, online, or both for v1? | **Online** — netcode is in from M1, not bolted on later. Host/join + `--server` headless mode are first-class; every system is host-authoritative. Each player is a client with their own screen; every screen renders the same shared camera with the soft leash. |
| D2 | Tool assignment | **Shrine swap** — fixed split table by party size; tools can only be swapped at save shrines / save points |
| D3 | v1 campaign length | **Yes** — 1 overworld area + quest 01 (1 dungeon, 6 rooms) as the complete vertical slice |
| D4 | Map format | **`.tmj` (Tiled JSON) + our own runtime loader** (no importer addon) |
| D5 | Repo dir | **Rename to `~/projects/emberquest`**, move the package to `docs/concept/` |
| D6 | Base resolution | **640×360 @ 32 px tiles**, integer scaling |
| D7 | Aseprite | **Script-generated Aseprite-compatible sheets** (PIL); optional Aseprite polish later |
| D8 | Godot version | **Latest stable 4.x at M0** (≥ 4.3), pinned in `docs/TOOLCHAIN.md` |

---

## 11. Risks / notes

- **Scope**: quest 01 is 7 maps + ~25 entity types + HUD + save + party…
  The M1–M4 order delivers a playable vertical slice before any netcode.
- **Godot 4 API drift**: pin the engine version; `TileMapLayer` (4.3+)
  replaces deprecated `TileMap`.
- **No importer addon** (decision A2) → we own ~250 lines of TMJ loader and
  must keep it aligned with Tiled's JSON (tile ids, flips, object types).
  A fixture map + `test_map_loader` guards this.
- **Reachability validator is a heuristic**: gate table is explicit; a quest
  can still be badly *designed* while passing. The quest 01 walkthrough test
  is the real gate.
- **Original IP**: every sprite/tile/name is original EmberQuest art; the
  mockups only define style.
```

---

## 12. Progress log

- **M0 done** (commit `99397e1`): Godot **4.8-stable** at
  `~/tools/godot-4.8` (symlink `~/.local/bin/godot`), gdUnit4 **6.2.3**
  vendored, `project.godot` (640×360, `canvas_items`, integer scale,
  gl_compatibility, nearest filter), `Core` autoload, boot screen,
  `tools/run_tests.sh` (import → gdUnit4 → validator), validator skeleton,
  off-screen screenshot helper, repo renamed to `~/projects/emberquest`,
  package moved to `docs/concept/`.
- **M1 done**: online foundation + solo slice.
  - **Net** autoload (`src/autoload/net.gd`): ENet host/join (UDP 7930,
    4 clients), hello → welcome roster handshake, reliable commands,
    unreliable intents + snapshots (~30 Hz), host-authoritative simulation.
    CLI: `--server` (dedicated), `--host`, `--join`. Lobby UI (name, address,
    Host game / Join game) in `src/boot/boot.gd`.
  - **World**: `MapLoader` (Tiled JSON `.tmj` → TileMapLayer + object dicts,
    runtime TileSet with collision from `assets/tilesets/core.json`), `Room`
    (`spawn_for_slot`), `src/world/dev-room.tmj` 20×12 sandbox
    (`tools/gen_dev_room.py`), `Player` (8-dir move, sword swing, hearts,
    invuln, death → respawn), `Slime` AI, `Hud` (heart rows per party member
    in slot colours, toast line, pause overlay), pause (solo only).
  - **Placeholder art** (`tools/gen_placeholder_art.py`): core tileset (8
    tiles, collide 3/5/7), hero 4×4 sheet (down/left/right/up × idle/walk/walk/
    attack, tinted per slot), slime 2 frames, hearts.
  - **Tests (12)**: map loader, tileset collision, room spawns, player/slime
    logic, net handshake integration (dedicated server subprocess + real ENet
    client: roster, snapshot players=1/slimes=3, intent → movement).
  - **Verified visually**: Xvfb host + headless probe client → roster 2,
    snapshot players=2/slimes=3, Guest walked ~133 px right; screenshot
    `ember-m1-host.png` (two heroes, name tags, two heart rows, three slimes).
  - Known M1 simplifications: no ghost/points revival yet (M2), death =
    1.5 s respawn; no interpolation beyond replica lerp; no prediction;
    pause only when alone; tool pickups/toolkit not in yet (M2).

- **M2 done**: party / toolkit / revival.
  - **Rules modules**: `src/core/config.json` + `Config`; `Toolkit` (split,
    tools_for, apply_swap, valid_distribution, sort_tools); `Balance` (earn
    table, start points 30, revive cost 40 + 10·n, enemy count/hp scaling).
    The 4-player split is [bow, boomerang] [bombs, hammer] [hookshot]
    [lantern] so all six tools are always in the party (the M3 reachability
    validator requires every quest solvable at any party size). `Net.MAX_PARTY`
    = 4 including a non-dedicated host.
  - **Player**: ghost state (drifts at 70 % speed, pings with a marker,
    takes no damage), `tools` list, revive in place with 2 s invulnerability,
    `intent_interact` held state.
  - **World**: `Gate` + `PressurePlate` (tag-linked; a plate opens its gate
    while a living player stands on it), `Pickup` (slime → heart, +1 hp),
    `Shrine` + swap menu (rows: partner / you give / you get; Attack swaps;
    host validates both alive + requester at a shrine + real tool holders),
    party points (start 30, +5/slime, revives cost 40 + 10 each), revive =
    hold interact 1.0 s within 28 px, enemy count scaling (3→4/5/6 for
    1/2/3/4 players) and hp scaling, dev-room sandbox wave respawn after 5 s.
  - **Wire**: snapshots re-encoded compact — `SnapCodec` arrays of 32-bit
    ints (x10 fixed-point positions) — a 2-player snapshot dropped from
    1423 B (over the ENet MTU → fragmentation warning) to a few hundred B.
    New snapshot fields: per-player tools / revive progress / ping, gates,
    plates, pickups, pts, revives.
  - **Tests (34 total, +22)**: unit `test_toolkit`, `test_balance`,
    `test_party`; integration `test_host_sim` (in-process host + fake peers
    via `Net.roster` + `roster_changed` + `intent_received.emit`: toolkit
    rebalance, enemy scaling, plate→gate open/close, ghost revive costing
    points, revive refused when broke, ghost ping marker, shrine swap
    accept/refuse, heart drop heal) and `test_net_two_clients` (dedicated
    server + probe subprocess + in-test client: both move, 3/3 toolkit split
    in snapshots, plate→gate observed by both clients via the probe's JSON
    summary). `test_net_handshake` and the map-loader test updated for the
    compact snapshot + new dev-room objects.
  - **Verified visually**: `ember-m2-host.png` (tool text in HUD rows,
    `PTS 30 revive 40` top-right, 4 slimes at 2 players, Guest blocked at the
    closed gate, shrine flame, plate by the spawn).

- **M3 done**: quest system.
  - **Schema + parser**: `quests/quest.schema.json` (JSON Schema 2020-12),
    `SchemaCheck` (minimal schema-subset validator in GDScript),
    `QuestManifest.parse()` (structure check, id == folder name,
    normalisation `_dir` / `_map_files` / `_script_path`).
  - **Autoloads**: `Quests` (scans res://quests/*/quest.json, sorted ids,
    room lookup: first_room / quest_starting_at / map_id_for_room,
    tracker_lines) and `Events` (signal bus: map_entered, switch_activated,
    object_destroyed, enemy_defeated, item_collected, npc_talked, tool_used,
    flag_set, dialogue_finished, trigger_entered).
  - **Quest runtime**: `QuestBase` hooks (on_start / on_event /
    on_objective_completed / on_complete), `QuestCtx` (complete_objective,
    set_flag/get_flag, award_points, say — the only surface quest.gd may
    use), `QuestDirector` (host): activates the quest for the loaded room,
    evaluates declarative triggers (map_entered, switch_activated,
    enemy_defeated with count, flag, …, all/any), runs the script, grants
    rewards, exposes state `[id, [done…], completed, [flags]]` in snapshots.
    GameWorld emits Events (plate rising edge → switch_activated; slime kill
    → enemy_defeated; room start → map_entered) and renders the HUD quest
    tracker (host-local from the director, clients from the snapshot).
  - **Validator**: `QuestValidator` implements the §4 rule set — schema, id,
    unique order, prerequisites exist/lower order/acyclic, map files + layers
    + start spawn, per-map BFS reachability (wall/water tiles; tag-linked
    gates passable when a reachable plate opens them; fixpoint loop), trigger
    vocabulary + referenced tags/kinds/flags/dialogue/npcs/tools, gate →
    switch link, reward ids, dialogue/sprites, quest.gd lint. Run by
    `tools/validate_quests.gd` and `tests/quests/test_all_quests.gd`.
  - **Demo quest** `quests/00-demo-quest/` (temporary, M4 replaces it):
    clearing map (copy of the dev room via `python3 tools/gen_dev_room.py
    <out>`), objectives slay-slimes (count 3) → open-gate (switch tag
    gate-a) → blessing (flag set by quest.gd when open-gate completes),
    +25 PTS reward, `ctx.say` on start.
  - **Boot**: `--host` / `--server` start the first quest's start map
    (fallback Core.DEV_ROOM sandbox when no quests exist); the client looks
    the quest up from the room path and gets state via snapshots (`q`).
  - **Tests (47 total, +13)**: `test_quest_schema` (6), `test_quest_logic`
    (6: real Events → QuestDirector → demo quest.gd → objectives → reward
    state), `test_all_quests` (2); handshake + two-client tests updated for
    the quest map, replicated quest state and a flake-proof plate settle.
  - Fixed along the way: client revived-cost field mismatch ("rv" vs "rev");
    `MapLoader.load_map` now exposes `layer_names` (object layers included)
    for the validator.
  - Verified visually: `ember-m3-host.png` — quest tracker top-right
    (`QUEST: Demo: Clear the Clearing`, three `[ ]` lines) and the toast
    "Demo quest started — clear the clearing!".

- **M4 done**: quest 01 content + dungeon mechanics.
  - **World objects** (built from the map's `world` layer, host-simulated,
    replicated in snapshots): `door` (room transitions; stepping on one moves
    the whole party to `to_map`/`to_spawn`, 30-tick cooldown), `chest`
    (interact → `content` "key" adds a party key + `item_collected("core:key")`,
    anything else emits `item_collected`), `locked_gate` (consumes a key when a
    living player touches it), `switch` kinds: `floor` (pressure plate),
    `crystal` (arrow/boomerang), `hook` (hookshot ray) — the latter two latch
    on and emit `switch_activated(tag)`, `cracked_wall` (bomb blast destroys,
    emits `object_destroyed("cracked_wall", tag)`), `pit` (rect, one solid cell
    per tile), `bridge` (rect, solid until its switch tag is active: planks
    drawn + pit cells freed), `bush` (sword cuts it), `npc` (interact → dialogue
    + `npc_talked`), `cage` (interact → opens, shows the quest's baby-dragon
    sprite, emits `object_used(id)`), `darkness` (room uses CanvasModulate dark
    + PointLight2D on lantern holders).
  - **Tools**: `active_tool` per player (cycle intent `c`, use intent `u`,
    interact tap intent `e`; HUD tool line); bow arrows, boomerang (out and
    back), bombs (1.5 s fuse, radius blast), hookshot (straight ray, lateral
    tolerance, wall-blocked), lantern passive. Host projectile list replicated
    as `pj`; `damage_enemy` shared by sword/projectiles/bombs (points by kind).
  - **Enemies**: Slime class is now kind-driven from `config.json → enemies`
    (`core:slime`, `core:skeleton` hp 2 chase 140, `core:pig` wanders, no
    damage); snapshot slime row carries a kind id; `Balance` earn table got
    `pig: 0`, `skeleton: 10` (already).
  - **Dialogue**: quest `dialogue` JSON files (`speaker`, `lines`) loaded at
    quest start; HUD dialogue box; any player's attack/interact tap advances;
    `dialogue_finished` fires at the end.
  - **Quest 01** `quests/01-save-the-baby-dragon/`: 7 maps generated by
    `tools/gen_quest01_maps.py` (overworld-clearing, dungeon-entry, dungeon-bow,
    dungeon-bombwall, dungeon-pit, dungeon-dark, dungeon-cage), 6 objectives
    (map_entered dungeon-entry; switch d2-gate; object_destroyed cracked_wall
    d3-wall; switch d4-bridge; map_entered dungeon-dark; flag dragon-freed),
    elder dialogue, baby-dragon sprite, quest.gd (opening say, met-elder flag,
    object_used dragon-cage → flag + ctx.award_points(10)), reward 150 PTS.
  - **New event/trigger**: `object_used(tag)` on the Events bus, in
    `QuestManifest.TRIGGER_EVENTS`, the schema enum, QuestDirector and validator.
  - **Validator M4**: summaries for all new object types; per-map BFS fixpoint
    with pits/bridges/gates/locked gates; latches activatable by clear
    straight line (≤ 6 tiles, no wall) from a reachable tile; keys from
    reachable key chests open locked gates; door target map + arrival spawn
    checks; bridge switch links; npc dialogue ids; `object_used` → cage ids;
    toolkit coverage: bow/bombs/hookshot/lantern must be held at every party
    size 1–4; `object_destroyed cracked_wall` needs a reachable wall of that tag.
  - **Game fixes**: players now collide on their own layer (2, mask 1) — two
    overlapping `CharacterBody2D` heroes were depenetration-launched (found by
    the 2p walkthrough); `_sync_roster` always re-assigns toolkits (a peer
    joining a dedicated host didn't change party size 0→1 and got no tools).
  - **Boot**: `--quest <id>` flag selects the quest to start (default: first by
    order); quest 01 is now the boot quest (order 1), demo stays at order 100.
  - **Tests (49 total, +2)**: `test_quest01_walkthrough` (solo + 2 players):
    real in-process dedicated host, teleports between spots, real doors,
    chest/key/locked gate, bow crystal across pit, bomb cracked wall, hookshot
    ring → bridge, lantern light per holder, cage → flag → quest complete,
    points +160 (150 reward + 10 script), snapshot `q` completed, tracker
    header "QUEST COMPLETE"; handshake/two-client tests updated for the quest
    01 boot (clearing map, 4 enemies incl. pigs, 6 objectives) and the demo
    quest run via `--quest 00-demo-quest`.
  - Verified visually: `ember-m4-quest01.png`.

- **M5 done**: art + audio pass.
  - **Art** (`tools/gen_placeholder_art.py`, same output layout as before):
    richer 8-tile tileset (textured grass/tufts, flowers, pebbles, ripples,
    slab paving, beveled bricks, cracked dungeon flagstones, heavy dungeon
    blocks), new 4×4 hero sheet (bob/step walk frames, shield, boots, hair,
    sword + slash arcs on attack, back view for "up"), slime (gloss, eyes,
    squash), skeleton (skull, ribs, ember eye sockets, rattle), pig (snout,
    ears, tail, trot), all world props (iron-banded gate, ember pressure
    plate, layered shrine flame, runed door, chest closed/open with shine,
    mossy cracked rock, 3-facet crystal dim/lit, riveted hook ring + claw,
    leafy bush, Elder with hat/beard/glowing staff, cage bars / freed dragon,
    planks, arrow/bomb/boomerang, hearts with gloss), the lantern light and
    the quest baby dragon. New `assets/branding/logo.png` (pixel "EMBER QUEST"
    wordmark + ember flame) shown on the title screen (Label fallback when
    missing). HUD got dark backdrops behind the PTS line and quest tracker and
    a full-screen **QUEST COMPLETE** victory overlay (title + "Press E or
    Space to continue"), dismissed locally by E/Space.
  - **Audio** (`tools/gen_audio.py`, stdlib `wave`/math chiptune synth):
    26 SFX (swing, hit, enemy_die, hurt, death, ping, pickup, point,
    tool_cycle, arrow, bomb_drop, explosion, hookshot, crystal, gate, unlock,
    chest, key, door, revive, dialogue, objective, quest_complete) and 3
    seamless loops (menu G-major 100 bpm, overworld C-major 120 bpm, dungeon
    A-minor 96 bpm) + `assets/audio/manifest.json`. New `Audio` autoload
    (Music/SFX buses, 10-voice SFX pool, looping WAVs via LOOP_FORWARD with
    loop_end = length·mix_rate, volume setters).
  - **Wiring**: boot plays `menu` music; `_load_room` picks the track from the
    manifest map kind (`dungeon`/`overworld`, path fallback); host sim plays
    SFX from Player/GameWorld events (swing, hurt/death, hit/kill, pickups,
    gates/unlock/bridge, crystal latch, explosion, projectiles, hookshot,
    chest/key/cage, dialogue, ping, revive, door, objective, quest complete);
    clients play their own input sounds (swing, tool use) and derive world
    sounds from snapshot edges (gates/chests/latches/cracked/cages rising
    edges, keys, enemy deaths, new projectiles, own hp/death/revive, dialogue
    text change, quest done-count/completion) — quest completion also shows
    the victory overlay on clients.
  - **Compile-context fix**: `-s` tool scripts compile dependency scripts
    before autoloads exist, so bare `Audio.` broke `net_probe.gd` compilation
    (via Player). Player/GameWorld now look the autoload up at runtime
    (`get_node_or_null("/root/Audio")`) through `_play_sfx`.
  - **Screenshot review**: new `tools/shoot_maps.gd` (host mode, camera on the
    local player, optional 4th arg `victory` shows the overlay) rendered all
    7 quest maps + the dev room (scratch contact sheet, vision-reviewed: pit
    chasm, dark gallery + lantern pool, cage/dragon, choke wall, crystal
    alcove all read correctly) and the title screen with the logo.
  - **Tests (55 total, +6)**: `test_audio` (buses, manifest ↔ files ↔ Audio
    cache, music length/loop_mode/loop_end, play/switch), `test_art_assets`
    (sheet geometry: hero 128×128, enemies 64×32, tileset 256×32, 64×32
    two-frame props, light 128×128, logo size, all referenced sprites exist),
    walkthrough asserts the victory overlay appears with the quest title and
    hides on dismiss.
