# EmberQuest

A shared-campaign top-down adventure in the 90s style — overworld, dungeons,
item progression — built for **1–4 players online**. One hero's toolkit is
divided among the party; quests are self-contained plugin folders.
Asset packs live in `packs/` (extracted source packs with their `PROMPT.md` integration notes; the zipped originals were removed as duplicates of the extracted packs). MIT licensed — see `LICENSE`.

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
| M5 art + audio pass | done — procedural pixel-art pass + chiptune audio (26 SFX + 3 music loops, audio autoload, victory overlay, logo, screenshot review of every map); **AI art install pass** replaced the art with Retro Diffusion output: per-slot recoloured hero sheets, AI slime/skeleton/pig sheets, AI tileset (grass/dirt/stone/flagstone), 12 decor sprites (cottage, cliff entrance, pines, oaks, fences, signpost, flowers, bench, boulder, stump, bridge), AI Elder + dragon, icon HUD (slot-coloured hearts, gem points, 6 tool slots + key counter), `decor` map objects, hidden doors, `--room <map>` dev flag |
| M6 online hardening | done — late join mid-quest (room command names the host's current room; newcomer spawns next to a living hero or nearest walkable tile; full state from the snapshot), reconnect/lobby resume (client returns to the lobby with the reason + remembered name/address, Join rejoins as a late join; prefs in `user://settings.cfg`), replica interpolation via `net.interp_rate` (default 14/s, snap > 64 px), key-gate bump radius fixed to 36 px (corner contact is ~31 px), tests `test_net_reconnect` (real ENet: walk clearing→dungeon→chest→gate→drop→rejoin) + `test_net_interp`, run book `docs/RUNBOOK.md`, playtest notes `docs/PLAYTEST-M6.md` |
| M7+ HUD frame | done — **all HUD moved out of the game view** into a themed frame around it: `GameShell` renders the 640×360 game in a `SubViewport` at (120, 28) and reparents the `Hud` beside it; canvas 928×484, window 1856×968 (game area 1280×720, untouched). Top bar: ember + EMBERQUEST, contextual prompt or room name, gem + points, heart + revive cost. Left: PARTY cards (slot-recoloured hero portrait, name, slot-coloured hearts, DOWN skull + revive bar) and YOUR KIT (4-column tool slot grid, gold active frame, key count, control hint). Right: QUEST scroll (emblem, title, checkbox checklist, ★ QUEST COMPLETE ★). Chat strip below = chat + gold ◆ toasts + modal panels for dialogue, shrine swap, pause and victory. Wood-panel tiles + RD emblems (scroll+quill, sword-shield, ember skull) + pixel checkboxes; `test_hud_layout` asserts no HUD rect touches the game rect |
| M7+ chat strip | done — party chat box in the strip below the game view (part of the HUD frame, 640×96): Enter (or click) opens the input, Enter sends, Esc cancels, gameplay keys are ignored while typing (`Core.input_blocked()`); host-relayed reliable chat RPCs with roster names + slot colours, 50-line session log, 20-line history to late joiners, bbcode-escaped text; `test_chat` + chat steps in `test_net_reconnect` |
| M7 exports | done — `export_presets.cfg` with three presets (Linux, Linux Server, Windows Desktop, x86_64, embedded PCK; quests JSON/TMJ included, tests/tools/docs/art_out excluded), builds in `build/` (Linux client 77 MB, dedicated server 77 MB, Windows exe 105 MB), verified: exported server + two exported clients over loopback (roster 1→2, players 1→2, slimes 4→5, 0 errors), exported client boots to the title screen and joins in-game (screenshots), clean-directory run with fresh `HOME`, `LICENSE` (MIT) + `CREDITS.md` (AI-art provenance + Retro Diffusion terms), export docs in `docs/RUNBOOK.md` §8 and `docs/TOOLCHAIN.md` |
| M8 frame, decor & zoom | done — themed frame chrome + pause panel around the game view, dungeon decor (torches/cobwebs/runes/moss/arches) in every cliff room, busy dungeon floor tile softened, and the game viewport grown 640×360 → 832×500 (canvas 1120×624, window 2240×1248) so a full 640×384 room fits at 1.3× camera zoom |
| M9 painted overworld | done — the village clearing is now a **painted-background room** (`packs/emberquest-overworld/` source pack → `assets/painted/overworld-background.png` at 768×512 ( uniform 0.5× of the pack's 1536×1024 painting — **M9b**: at native scale heroes/enemies read ~2× too small against the cottage/trees/bridge, so the whole painted world (image, collision, objects) was scaled 0.5×; still larger than the view, camera still scrolls, heroes NOT scaled up) + `quests/01-save-the-baby-dragon/maps/overworld-clearing.paint.json`): its own `PaintedMapLoader`/`PaintedRoom` path (the 32px tile loader still serves the dungeon and every tile map), collision polygons/circles from the pack (bridge deck + dungeon doorway walkable, border walls at the painting's edge), gameplay objects remapped to painted landmarks keeping every legacy name (`start`, `dungeon-door`, `to-dungeon`, `elder`, `shrine-ow`, slimes/pigs, `party_spawn_2..4`). Camera scrolls over the big world (limits fixed to view-edge semantics — the old vis/2 formula only worked via inverted-limit centring on dungeon-sized rooms). Screenshot-verified: hero + Elder + slime + both pigs at the crossing, hero mid-bridge over the pond, hero below the cliff doorway |
| M10 cast sheets | done — the `emberquest-sprites.zip` cast (hero-green/red/blue/purple, elder, slime, pig, baby-dragon; 1024×1024 4×4 sheets of 256px cells, rows down/up/left/right) replaces the legacy character art: `CastSheets` slices AtlasTextures in-engine (nearest-neighbour), feet-anchored at per-sheet scales (heroes/elder 0.16 → ~32px figures matching painted doors, slime 0.14, pig 0.145 per-row feet, dragon 0.15), slot colours green/red/blue/purple, HUD portraits from the same sheets. Semi-transparent magenta fringe defringed on install (51–93 px/sheet, opaque art untouched). Elder now renders at hero height (legacy NPC sheet was ~1.5×). Skeleton keeps its legacy sheet (no cast sheet). Cage art re-baked bars-only; the new dragon stands behind the bars when closed and in the broken cage when open. Screenshot-verified: four coloured heroes walking in four facings + Elder/slimes/pigs on the painted clearing, baby dragon in the cage room, no magenta halos |
| M11 painted dungeon | done — all six dungeon rooms are now painted-background rooms (`maps/dungeon-*.paint.json` + `assets/painted/dungeon-*.png`, from `emberquest-dungeon-v2.zip` paintings 1600×960 scaled /2.5 to 640×384): same `PaintedMapLoader`/`PaintedRoom` path as the clearing, objects/spawns/doors/enemies copied exactly from the tile maps (verified identical to the pack's room-map.json), collision aligned to the paintings (border walls with door gaps cut, bombwall divider sides at the painted band, painted pit/chasm rects movement-only so arrows/hookshot still fly over, gate/cracked/cage rects debug-only since their entities toggle or carry no collision). Door sprites suppressed in painted rooms (painted arch is the door) and gate sprites offset into the painted openings. Fixed en route: pending-free prop/enemy nodes from the previous room could depenetrate the party at arrival spawns sharing coordinates (pit exit gate vs bombwall return spawn) — `_clear_room` now frees them immediately like the room. `test_dungeon_transitions` walks every door both ways; full walkthrough + reconnect pass unchanged. Screenshots: all six rooms + per-room collision-debug overlays |
| M12 village + interiors | done — `emberquest-village.zip` stage 1 of 4 (plan in the M12 report): painted village east of the clearing (`maps/village.paint.json`, 800×480 at the M9b 0.5× scale) with aligned collision (building footprints with door gaps cut at the inn/weapon/armory doors, fountain shrunk to basin, well recentered, stalls shrunk to counters, west entrance gap) and four painted shop interiors (inn/weapon-shop/armory/food-shop, 640×384) entered via whole-party doors; the food stall is an E-interact door (`interact=1` — touch does not trigger it). Keepers (cast sheets, defringed) stand behind measured counters with per-NPC talk radius (90–150 over the counter) and shop flavour dialogue. New door east off the clearing; quest flow/names unchanged. Economy (embers rename, finite ammo, shop UI) is M13, durability M14, villagers/cutscene/quest-02 hook M15 per the agreed staging. Tests: `test_village` (loader, collision probes, keepers) + `test_village_transitions` (every round trip); gate ALL GREEN (93) |
| M13 embers + shops + finite ammo | done — village pack stage 2 of 4: currency display renamed points → **embers** everywhere (top bar, revive label, defeat/revive/quest-complete toasts, prompts); party-shared finite ammo (start 10 arrows / 4 bombs, host-authoritative, snapshot-synced `am`/`tr` fields, HUD kit-slot count badges) with refuse-at-zero toasts and an anti-softlock emergency cache (one pack granted when at zero AND embers below the pack price); enemies occasionally drop bonus arrow/bomb pickups beside their heart. Shop UI reuses the shrine-menu modal in the chat strip: E at a keeper opens it (balance, stock for the weapon shop, revive-cost warning when a purchase would drop below revive cost, W/S + Attack buy + Esc), buys ride the `{"shop": {...}}` intent to host validation (keeper proximity, tier-sequential ownership, balance — all-or-nothing). Weapon shop: arrow/bomb packs + sword tiers 2/3 (swing damage = tier). Food shop: bread/stew/feast heals. Inn: rest = full heal + village save point (late-join fallback). Armory: leather/chain/shield tier purchases (durability wear is M14). Walkthrough gained ammo asserts (quest route spends 3 arrows + 1 bomb from the starting stock) |
| M14 durability | done — village pack stage 3 of 4: party-shared durability pools (snapshot `du`, HUD kit badges for boomerang/hookshot/lantern, one-time low/broken toasts): sword 100/200/400 by tier wears per enemy hit landed (broken sword fights as a stick, damage 1, until repaired; tier purchases come with fresh pools); boomerang 30 throws; hookshot 50 uses; armor leather 50 / chain 100 (chance-block 25%/50%, halved below half durability, 0 broken — chance-block because HP is integer and contact damage is mostly 1); shield 40 front-blocks all damage from the facing hemisphere; lantern oil 100 burns 1 per 2 s in dark rooms only (lights die at 0). Anti-softlock: broken boomerang/hookshot get a +10 emergency repair when the party cannot afford that pool's repair share, and entering the dark with 0 oil + <5 embers grants +20 oil. Armory gains Lantern Oil refill (5) and **Repair All** priced per pool at `ceil(missing/max × full × 0.5)` (sword fulls 25/40/100, boomerang 15, hookshot 30, armor 25/60, shield 40), shown live in the menu. test_durability covers wear/broken fallback/emergency grants/refusals, shield front-vs-back, armor block rate + wear, oil burn + grants, repair pricing/refusal, oil buy |
| M15 villagers + cutscene + quest 02 hook | done — village pack stage 4 of 4: 14 villagers (farmer, woman, 2 kids, old woman, guard, merchant, 2 fighters, homeless man, bard, hunter, priest, dog) as `Villager` entities with cast-sheet walk anims, host-simulated behaviours (wander with collision-checked targets, guard plaza patrol, kids chasing a fountain circuit, fighters sparring by the armory, dog following kids/party, merchant/homeless/priest stationed) and packed-position snapshot sync (`vil`, every 3rd snapshot, clients lerp). Talk = nearest-villager E with per-kind dialogue (shop/durability/armory/food/inn hints per pack); priest sells a 3-ember +1 HP blessing (pack left the choice open); dog E = pet emote + follow. **Big-dragon cutscene** on cage open: deterministic phases (rumble + shake → crash with background swap to the smashed cage painting + heroes knocked south, no damage → dragon descends, snatches the baby from the cage (the cage's own sprite is hidden so it can't be left behind) → flies off north-east), controls locked, E/attack skips, stage synced (`cs` = [stage, t×10]) so clients/late joiners land mid/late-phase; once-only — re-entry is the smashed room with no baby. Afterwards the Elder gives east-to-Cinderville lines (`elder-after`), the homeless man by the fountain carries the (!) marker, his dialogue starts the quest-02 stub objective ("Follow the dragon" tracker banner, `q2` synced; merchant corroborates afterwards), and `quests/02-follow-the-dragon/` exists as a validated stub plugin (director never replaces a running quest). test_villagers + test_cutscene cover behaviour/talk/heal/pet/hook/elder-after and trigger/swap/knockback/skip/once-only/re-entry. Screenshots: bustling plaza (13+ NPCs grounded), mid-cutscene dragon over the smashed platform |
| M16 props pack | done — painted prop sprites replace the placeholder blocks: shrine (lit flame; shrines are reusable so always lit — shrine-unlit kept in assets), chest/chest-open, gate/gate-open (open leaf swaps in instead of vanishing; collision toggle unchanged), crystal-switch/crystal-lit, hookshot-post latch, cracked-wall/cracked-wall-broken (rubble stays, walkable), cage/cage-open (empty painted bars, cast baby still drawn behind; the M15 dragon-hidden flag now survives refreshes so the baby can't reappear in the smashed room on clients), bush. All sprites bottom-anchored at the entity origin (feet line) with per-prop scales from measured figures (shrine 0.168, chest 0.137, gate 0.211, crystal 0.159, hook post 0.156, cracked 0.180, bush 0.174, cage 0.247) so Y-sort walks heroes behind/in front correctly; collision shapes, names, positions and mechanics untouched. New scaled/bottom-anchored `Decor.setup_scaled` path adds a signpost at the clearing crossroads and a campfire at the village inn front. Skipped per prompt conditions: pot/barrel (no breakable-pot entities exist), torch/fountain/market-stall/boulder (already baked into the painted rooms), door-open (painted doors have no leaf entity). test_prop_sprites covers every state swap + anchoring + cage hidden persistence; art/cast geometry asserts updated to the new sprite sizes |

## Play

`--host` / `--server` boot the **first quest** under `quests/` — currently
**01 — Save the Baby Dragon** (`quests/01-save-the-baby-dragon/`): talk to the
Elder in the clearing, then take the cliff door into a 6-room dungeon. Pick
another quest's start map with `--quest <id>` (e.g. `--quest 00-demo-quest`
for the small M3 demo, or `--quest sandbox`-free: with no quests installed the
game falls back to `src/world/dev-room.tmj`). Dev/screenshot helper:
`--quest <id> --room <map-id>` boots straight into a specific map of that quest
(e.g. `--room dungeon-entry`).

Online play: LAN, internet (Tailscale or UDP 7930 port-forward), the dedicated
server, systemd unit, late-join / reconnect semantics and log markers are in
**`docs/RUNBOOK.md`**; the M6 one-box playtest results and a two-machine
checklist are in `docs/PLAYTEST-M6.md`. If the connection drops, a client is
sent back to the lobby with its name/address prefilled — press **Join game** to
reconnect (a late join: party progress is kept).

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
**M toggle sound on/off** (also the lobby's Sound button; persisted in
`user://settings.cfg`) · **Enter chat** (then Enter sends, Esc cancels) ·
Esc / P pause (solo only). Hold E next to a downed
teammate to revive them; press E at a shrine for the tool swap menu. As a
ghost: move around and press Space to ping.

HUD & chat: the HUD is a themed frame **around** the game view, not an overlay —
the 640×360 game sits in the middle of a 928×484 canvas (window 1856×968):
top bar (logo, prompt/room name, gems, revive cost), left column (PARTY cards +
YOUR KIT), right column (QUEST checklist scroll), and the chat strip below.
Dialogue, the shrine swap menu, pause and quest-complete banners appear in the
chat strip as modal panels, and toasts show up there as gold ◆ lines — nothing
is drawn on top of the game. Chat: the strip below the game view. Press **Enter** (or click the strip) to type,
**Enter** sends, **Esc** cancels; while typing, gameplay keys are ignored (so
typing never swings, pauses or toggles sound). The host relays every line to
all players reliably, keeps the last 50 lines for the session and replays the
last 20 to late joiners; names are coloured by party slot, and message text is
escaped so brackets show literally. In the lobby there is no chat strip.

Tools: **bow** shoots arrows (crystal switches), **boomerang** flies out and
back (also hits crystals), **bombs** explode after 1.5 s (cracked walls,
enemies), **hookshot** fires a straight ray up to 170 px (hook rings),
**lantern** lights dark rooms automatically while you hold it, hammer is not
usable yet. **Keys**: when the party holds a key it joins everyone's Q cycle
(key icon slot, with the count); select it and press F next to a locked gate
to unlock it, or press E at the gate, or simply walk into the gate (bump
unlock). The key is consumed on unlock and drops out of the cycle. Arrows, boomerangs and bombs are drawn for host and clients alike
(the host renders its own projectiles; the snapshot carries each projectile's
kind, position and direction so arrows rotate to their flight direction and
boomerangs spin); bombs leave a 20 fps 8-frame fireball flipbook when the fuse
runs out (also on clients, triggered when the bomb disappears from the
snapshot). The tool slot bar (bottom-left) shows what you hold — the active
slot is gold-framed; the current tool is also in snapshots so every client
sees it.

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

- Art: the **AI-installed** set (concept-alignment pass) is the shipped art —
  hero `hero_0..3.png` (one recoloured 4×4 sheet per player slot: green, red,
  blue, purple; no modulate tint), AI slime/skeleton/pig 64×32 sheets,
  AI-cropped `core.png` tiles (grass/dirt from the overworld wang sheet, stone/
brick/floor/wall from the dungeon sheet, pond water from the water wang sheet;
only `stone_floor` is still procedural), AI bush sprite,
  `assets/sprites/decor/*` (cottage, cliff entrance, pines, oaks, fences,
  signpost, flowers, bench, boulder, stump, bridge), AI Elder (`world/npc.png`)
  and baby dragon, HUD icons (`heart_s0..3`, `heart_empty_s*`, `icon_bow` /
  bombs / hookshot / boomerang / hammer / lantern / key / gem / flame / coin).
  `python3 tools/gen_placeholder_art.py` remains as the reproducible
  procedural fallback (its frame grids are what the code expects; the AI
  installer wrote compatible sizes — see `docs/AI-ART.md`).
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
- HUD art (revamp): `hud_scroll` (scroll + quill), `hud_party` (shield + crossed
  swords) and `hud_skull` (ember-eyed) came from the `hud_emblems` Retro
  Diffusion atlas (`rd_core__inventory_items`, autosliced); `check_off/on.png`
  and the tileable wood `panel_tex.png` are hand-pixelled in the install pass;
  party portraits reuse frame 0 of the per-slot hero sheets.
- Decor props are map objects of type `decor` (`sprite` path, optional
  `sway`, optional `solid: "w,h,offset_y"` collision at the base); a `door`
  with `hidden: "1"` keeps the transition but draws nothing (the cliff
  entrance sprite replaces the arch).
- Concept-alignment art pipeline: `python3 tools/ai_art.py` (Retro Diffusion
  v2 client + `tools/art_jobs.json` prompt catalogue + palette/ref locks,
  slicing, quantise, contact sheets). See `docs/AI-ART.md`.

## Builds & exports (M7)

```bash
godot --headless --path . --import                                    # class cache first
godot --headless --path . --export-release "Linux" build/linux/EmberQuest.x86_64
godot --headless --path . --export-release "Linux Server" build/server/EmberQuestServer.x86_64
godot --headless --path . --export-release "Windows Desktop" build/windows/EmberQuest.exe
```

- Builds are self-contained (PCK embedded), ~77 MB Linux / ~105 MB Windows, and
  `build/` is git-ignored. Export templates: Godot 4.8-stable
  `~/.local/share/godot/export_templates/4.8.stable/` (see `docs/TOOLCHAIN.md`).
- Run the exported builds:

```bash
./build/server/EmberQuestServer.x86_64 --headless -- --server --port 7930   # dedicated server
./build/linux/EmberQuest.x86_64                                             # client (lobby)
./build/linux/EmberQuest.x86_64 -- --join <ip>:7930 --name Guest            # client straight into a game
```

- Release builds **block-buffer stdout** when redirected: wrap in
  `stdbuf -oL -eL` (or run on a pty / pass `--log-file`) to see the
  `EMBER_*` markers and logs promptly — the RUNBOOK systemd unit does this.
- The Windows `.exe` is a GUI PE32+ build with the PCK embedded; it has not been
  run on this machine (no Windows/wine here) — export is verified structurally
  (`file` → PE32+ x86-64) and the PCK is the same one the Linux builds ran.
- Verified: exported server + 2 exported headless clients over loopback
  (`EMBER_CLIENT_SNAPSHOT players=2 slimes=5`, no script errors), exported
  client rendered under Xvfb: title screen and in-game clearing with full art
  and HUD, and an exported run from a copy outside the repo with a fresh
  `HOME` (no pre-existing `user://`).
- Licence/credits: `LICENSE` (MIT, code), `CREDITS.md` (all art/audio original;
  Retro Diffusion provenance + terms notes).

## Tests

```bash
tools/run_tests.sh      # headless gate: gdUnit4 suites (64 tests) + quest validator + art selftest
```
