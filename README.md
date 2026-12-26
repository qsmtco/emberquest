# EmberQuest

A shared-campaign top-down adventure in the 90s style — overworld, dungeons,
item progression — built for **1–4 players online**. One hero's toolkit is
divided among the party; quests are self-contained plugin folders.

- Concept + mockups: `docs/concept/`
- Implementation plan (approved): `docs/IMPLEMENTATION-PLAN.md`
- Toolchain + commands: `docs/TOOLCHAIN.md`

## Status

| milestone | state |
|---|---|
| M0 toolchain + skeleton | done |
| M1 online foundation + solo slice | done — lobby, ENet host/join, dedicated `--server`, Tiled-JSON room, hero + sword, slimes, hearts, HUD, pause |
| M2 party / toolkit / revival | done — divided toolkit + shrine swap, party points, ghost death + hold-interact revive + ping, pressure plate → gate, heart drops, enemy scaling, compact snapshots |
| M3 quest system + validator | done — quest.schema.json, manifest parser, Quests/Events autoloads, QuestBase/QuestCtx/QuestDirector, objective triggers + HUD tracker, snapshot quest state, full validator, demo quest |
| M4 quest 01 content | done — 7-map quest `01-save-the-baby-dragon`: doors + room transitions, chests/keys/locked gates, crystal + hook latches, cracked walls (bombs), pits + bridges, dark gallery (lantern), NPC + dialogue, cage + dragon, cuttable bushes, bow/boomerang/bombs/hookshot tools, skeleton + pig enemies, walkthrough test (solo + 2p) |
| M5 art + audio pass | done — regenerated pixel-art pass (tiles, 4-dir hero + sword frames, slimes/skeletons/pigs, all props, logo), title-screen logo + menu music, HUD victory overlay, 26 chiptune SFX + 3 looping music tracks on Music/SFX buses (host sim + client snapshot-diff audio), screenshot review of every map |
| M6 online hardening | next |
| M7 exports | not started |

## Play (M4 slice)

`--host` / `--server` boot the **first quest** under `quests/` — currently
**01 — Save the Baby Dragon** (`quests/01-save-the-baby-dragon/`): talk to the
Elder in the clearing, then take the cliff door into a 6-room dungeon. Pick
another quest's start map with `--quest <id>` (e.g. `--quest 00-demo-quest`
for the small M3 demo, or `--quest sandbox`-free: with no quests installed the
game falls back to `src/world/dev-room.tmj`).

```bash
# lobby: pick a name, Host game or Join game (Host listens on UDP 7930)
godot --path .

# dedicated headless server (others join your IP:7930)
godot --headless --path . -- --server --port 7930

# host with a local player, straight into the room
godot --path . -- --host --port 7930 --name Hostie

# join someone's game (or use the Join button in the lobby)
godot --path . -- --join 192.168.1.20:7930 --name Guest
```

Controls: arrows / WASD move · Space / Z / J attack · **E / X interact / talk
/ open** · **Q / R cycle the active tool** · **F / C use the active tool** ·
Esc / P pause (solo only). Hold E next to a downed teammate to revive them;
press E at a shrine for the tool swap menu. As a ghost: move around and press
Space to ping.

Tools: **bow** shoots arrows (crystal switches), **boomerang** flies out and
back (also hits crystals), **bombs** explode after 1.5 s (cracked walls,
enemies), **hookshot** fires a straight ray up to 170 px (hook rings),
**lantern** lights dark rooms automatically while you hold it, hammer is not
usable yet. The tool line (bottom-left) shows what you hold; the current tool
is also in snapshots so every client sees it.

Rules in the sandbox room (`src/world/dev-room.tmj`):

- Party of 1–4 (green / red / blue / purple, slots 0–3). The toolkit splits by
  party size (`src/core/config.json → toolkit`): 1 = all six tools · 2 = 3
  each · 3 = 2 each · 4 = [bow, boomerang] [bombs, hammer] [hookshot]
  [lantern]. Everyone keeps the sword. Change it when the party changes.
- The **shrine** (flame pedestal, right side) lets two players swap tools:
  stand at it, press E, pick partner / your tool / their tool with the
  arrows, Attack to swap.
- Party **points** (start 30, +5 per slime) pay for revives: base 40, +10 per
  revive done. Downed players become ghosts; a living teammate holds E next
  to the ghost for 1 s to revive them (needs enough points).
- The **pressure plate** north of the spawn opens the **gate** on the path
  while someone stands on it — one player holds it, another walks through.
- Slimes drop hearts (heal 1); enemy count and HP scale with party size; the
  sandbox respawns a wave a few seconds after it is cleared.

**Quest 01 — Save the Baby Dragon** (`quests/01-save-the-baby-dragon/`):
overworld clearing (Elder dialogue, shrine, slimes, pigs, bushes, cliff door)
→ dungeon-entry (chest with a key → locked gate) → dungeon-bow (shoot the
crystal across a pit) → dungeon-bombwall (bomb the cracked wall) →
dungeon-pit (hook the ring to raise the bridge, shoot the exit crystal) →
dungeon-dark (lantern light; skeletons; shoot the far crystal) →
dungeon-cage (free the dragon; rescue sets the flag, +10 then **+150**
party points). Six objectives tick `[x]` on every client; the tracker sits
under the points counter. Every puzzle is solvable at any party size 1–4
because every split contains bow, bombs, hookshot and lantern.

**Demo quest** (`quests/00-demo-quest/`): tiny 3-objective quest (3 slimes,
plate → gate, script flag, +25 PTS) — run it with `--quest 00-demo-quest`.
The sandbox room respawns slime waves 5 s after a clear.

Quests are plugin folders: `quests/<id>/quest.json` (see
`quests/quest.schema.json`) + maps + optional `quest.gd` that only talks to
the game through `ctx` (`ctx.set_flag`, `ctx.complete_objective`,
`ctx.award_points`, `ctx.say`). Validate with `tools/validate_quests.gd`.

## Art & audio (M5)

- All art is generated procedurally: `python3 tools/gen_placeholder_art.py`
  writes the 8-tile tileset, the 4×4 hero sheet (idle/walk/walk/attack × 4
  facings, tinted per player), slime/skeleton/pig sheets, every world prop
  (gate, plate, shrine, door, chest, cracked wall, crystal, hook ring, bush,
  elder, cage, bridge, projectiles), hearts, the lantern light and
  `assets/branding/logo.png` (shown on the title screen). Frame grids are
  unchanged, so an Aseprite export can replace any sheet 1:1 later.
- Audio: `python3 tools/gen_audio.py` (stdlib-only chiptune synth) writes 26
  SFX + 3 seamless music loops (`menu`, `overworld`, `dungeon`) as WAVs plus
  `assets/audio/manifest.json`. The `Audio` autoload pools 10 SFX voices on the
  **SFX** bus and loops music on the **Music** bus (Music −9 dB, SFX −4 dB).
- Music follows the room: overworld maps → `overworld`, dungeon maps →
  `dungeon`, title screen → `menu`. The host plays SFX from the simulation;
  clients derive theirs from snapshot edges (gates, chests, crystals, kills,
  own hurt/death/revive, dialogue, objective, quest complete) and their own
  inputs (swing, tool use).
- Finishing a quest shows a **QUEST COMPLETE** overlay on every client
  (dismiss with E / Space).
- Map review shots: `tools/shoot_maps.gd` renders any room to PNG under xvfb
  (`godot --path . -s res://tools/shoot_maps.gd -- <room.tmj> <out.png> 40`).
- Concept-alignment art pipeline: `python3 tools/ai_art.py` (Retro Diffusion
  v2 client + `tools/art_jobs.json` prompt catalogue + palette/ref locks,
  slicing, quantise, contact sheets). See `docs/AI-ART.md`.

## Tests

```bash
tools/run_tests.sh      # headless gate: gdUnit4 suites (55 tests) + quest validator
```
