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
| M2 party / toolkit / revival | next |
| M3 quest system + validator | not started |
| M4 quest 01 content | not started |
| M5 art + audio pass | not started |
| M6 online hardening | not started |
| M7 exports | not started |

## Play the M1 slice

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

Controls: arrows / WASD move · Space / Z / J attack · Esc / P pause (solo only).
Up to 4 clients; party colours are green / red / blue / purple (slots 0–3).
M1 room: the sandbox clearing in `src/world/dev-room.tmj` with 3 slimes.

## Tests

```bash
tools/run_tests.sh      # headless gate: gdUnit4 suites (12) + quest validator
```
