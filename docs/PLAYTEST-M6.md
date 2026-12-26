# M6 playtest notes (one-box, loopback)

Date: 2026-12-25 · Godot 4.8-stable · Ubuntu, loopback (127.0.0.1), separate OS
processes (no real-network latency/loss injected).

## Automated coverage (all in `tools/run_tests.sh`)

| suite | what it proves |
| --- | --- |
| `test_net_handshake.gd` | hello → welcome → roster → first snapshot; handshake state |
| `test_net_two_clients.gd` | dedicated server subprocess + 2 clients: roster 2, 3+3 toolkit split, movement both ways, plate → gate visible to both |
| `test_net_reconnect.gd` (new) | dedicated server subprocess + a stationary probe client + the test client: walk clearing → cliff door → dungeon-entry (whole party moves rooms), open the key chest, bump the locked gate (key spent), **drop the connection, join again** → late-join room command for `dungeon-entry`, open chest/gate + keys=0 restored from snapshot, exactly 2 players (no ghost), 3+3 toolkit re-assigned, newcomer spawned next to the living teammate (< 40 px, not the room centre); runs in ~13 s |
| `test_net_interp.gd` (new) | replica easing: 48 px step moves ~4.7 px on the first 1/60 s, monotone, within 1 px after ~1.5 s; `net_apply` snaps only for jumps > 64 px; `net.interp_rate` present in config |

## Multi-process boot-flow run (scratch script `ember_m6_playtest_v2.sh`)

Dedicated server (`--server --port 7982 --quest 01-save-the-baby-dragon`) plus
three headless clients started with the real boot flow
(`--join 127.0.0.1:7982 --name Pn`):

| step | observed |
| --- | --- |
| P1 joins | `EMBER_CLIENT_JOINED roster=1`, first snapshot `players=1 slimes=4` |
| P2 joins | `roster=2`, `players=2 slimes=5` |
| P3 joins | `roster=3`, `players=3 slimes=7` (enemy scaling) |
| P3 is `kill`ed | still in the roster for ~5–10 s (ENet peer timeout); **after 11 s** the host had evicted it |
| P3 joins again | `roster=3`, `players=3 slimes=7` — clean late join, no ghost slot |
| server is `kill`ed | each client printed `EMBER_LOBBY_RETURN Disconnected: server closed the connection — press Join to reconnect` after ~10–12 s (ENet timeout) |
| script errors | 0 in all 4 client logs |

Notes
- Graceful exits (closing the window, `Net.leave_game()`) are removed at once —
  the integration test shows a reconnect with no timeout wait. Only `kill -9` /
  SIGTERM without ENet close waits for the ~5–10 s ENet timeout.
- Earlier run that rejoined 2 s after `kill`: roster read 4 / players 4 — the
  ghost had not timed out yet. Expected, see RUNBOOK §4.

## Interpolation check

- `net.interp_rate = 14.0` (per second) in `src/core/config.json`; replicas do
  `position.lerp(net_target, min(1, rate * delta))`, snap only if the new
  target is > 64 px away.
- At 60 fps the first-frame factor is 0.233; at 30 Hz snapshots (every 2
  physics frames) that hides a full inter-snapshot step: a hero at 110 px/s
  moves 3.7 px between snapshots and settles at roughly `speed / rate ≈ 8 px`
  of trail in steady state — well under one tile (32 px) and the 14 px door /
  24 px interact radii, so triggers and prompts are unaffected. Unit numbers
  are in `test_net_interp.gd`.

## Not covered on this box (needs two real machines)

- Real LAN / WAN latency, jitter, packet loss and reordering (only loopback ran
  here; no `tc netem` shaping was applied).
- NAT traversal / port-forwarding on a real router, Wi-Fi behaviour.
- Mixed OS (Linux host ↔ Windows client) and Godot version mismatch (both ends
  must run the same protocol version).

### Two-machine checklist (≈5 minutes)

1. Both machines on the same Wi-Fi/LAN, same project checkout (`emberquest`),
   Godot 4.8. On the host: `hostname -I`, start `--host --port 7930 --name A`.
2. On the second machine: `godot --path . -- --join <host-ip>:7930 --name B`.
   Expect `EMBER_CLIENT_JOINED roster=2` → `EMBER_CLIENT_SNAPSHOT players=2` and
   B's hero standing next to A in the clearing.
3. Play together for a minute: both walk into the cliff door → same dungeon
   room; A opens the key chest, B uses the key (Q/F) on the gate; verify B sees
   A's arrow/bomb and the explosion; B tries the shrine swap (2 players, 3
   tools each).
4. Kill B's window (close it) → A sees B's hero vanish after the next snapshot;
   start B again, press **Join game** → B is back as a late join (same room,
   open chest/gate, keys kept).
5. Kill A (close window) → B should land back in the lobby with
   "Disconnected: server closed the connection — press Join to reconnect".
6. Internet: repeat over Tailscale (host's `100.x.y.z` address) with the other
   machine on a phone hotspot — record RTT feel and any stutter here.
