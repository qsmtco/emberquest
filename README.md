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
| M3 quest system + validator | next |
| M4 quest 01 content | not started |
| M5 art + audio pass | not started |
| M6 online hardening | not started |
| M7 exports | not started |

## Play (M2 slice)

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

Controls: arrows / WASD move · Space / Z / J attack · **E / X interact**
(hold near a downed teammate to revive them, press at the shrine for the tool
swap menu) · Esc / P pause (solo only). As a ghost: move around and press
Space to ping.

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

## Tests

```bash
tools/run_tests.sh      # headless gate: gdUnit4 suites (34 tests) + quest validator
```
