# EmberQuest run book (M6)

Host-authoritative ENet coop for 1–4 heroes. All traffic is **UDP 7930** (change
with `--port`). One Godot project serves as host, dedicated server and client.

## 1. LAN game (fastest)

```bash
cd ~/projects/emberquest

# find this machine's LAN address
hostname -I                      # e.g. 192.168.1.225

# host WITH a player (the host also plays)
godot --path . -- --host --port 7930 --name Hostie

# dedicated server (no local player; anyone joins, host can watch from a client)
godot --headless --path . -- --server --port 7930

# a player joins (another machine, or the same box for a test)
godot --path . -- --join 192.168.1.225:7930 --name Guest
```

Open the firewall once on the host machine (Linux): `sudo ufw allow 7930/udp`
(or the distro equivalent). On Windows accept the Defender prompt for Godot on
private networks.

Lobby alternative: run `godot --path .` on every machine, type name → one player
presses **Host game** (listens on UDP 7930), the others type `<ip>:7930` and
press **Join game**. Host/join flags just skip the form.

## 2. Internet play

Pick one:

**a) Tailscale (recommended — no port forwarding).** Both machines on the same
tailnet (this box's tailnet address: see `tailscale ip -4`, e.g.
`100.101.131.76`). Host listens as above, friends join the tailnet and use
`--join 100.x.y.z:7930`. Works behind NAT/CGNAT; TCP/UDP flows directly or
through the relay.

**b) Router port forward.** Forward **UDP 7930** on the router to the host's
LAN IP; share the WAN address (`curl -s ifconfig.me`); players use
`--join <wan-ip>:7930`. Only UDP is needed. If your ISP uses CGNAT (WAN IP ≠
router WAN IP) use Tailscale instead.

Optional args: `--quest <id>` boots a specific quest (default: first quest),
`--room <map-id>` starts on one map of it (dev/screenshots), `--name <name>`
(≤16 chars).

## 3. Dedicated server as a service (systemd user unit)

`~/.config/systemd/user/emberquest.service`:

```ini
[Unit]
Description=EmberQuest dedicated server
After=network-online.target

[Service]
WorkingDirectory=/home/mushy/projects/emberquest
ExecStart=/usr/local/bin/godot --headless --path /home/mushy/projects/emberquest -- --server --port 7930
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
```

```bash
systemctl --user daemon-reload
systemctl --user enable --now emberquest.service
journalctl --user -u emberquest -f       # logs (look for EMBER_SERVER_READY)
loginctl enable-linger mushy              # keep it running without a login session
```

Stop with `systemctl --user stop emberquest`. Check it's listening:
`ss -lunp | grep 7930`.

## 4. Session semantics (late join, drops, reconnect)

- **Late join**: a player who joins at any time is sent the current room, gets
  a free party slot, spawns next to a living hero (or the nearest walkable tile
  when alone) and receives the full host state from the next snapshot: room,
  heroes, enemies, quest flags, chests, gates, latches, keys, points, dialogue,
  projectiles. Nothing needs to be replayed.
- **Drop / crash**: a client that closes the window disconnects gracefully and
  is removed at once (hero freed, toolkit split and enemy scaling re-assigned).
  A killed/crashed process lingers until ENet's peer timeout (**~5–10 s**);
  a rejoin during that window is treated as an extra player until the ghost is
  evicted (4-player cap applies).
- **Reconnect**: after losing the host, a client is returned to the lobby with
  a message (`Disconnected: … — press Join to reconnect`) and its name/address
  prefilled (saved in `user://settings.cfg`). Press **Join game** (or Enter) to
  rejoin: it is a late join, party progress is kept; your hero is a fresh
  adventurer (full HP at the join spawn) because hero position/HP are not
  persisted across sessions.
- **Host quits / server dies**: clients return to the lobby the same way (after
  the ENet timeout if the host process was killed hard).
- **Chat**: the strip below the game view talks to the whole party (host
  relays reliably, last 50 lines kept, last 20 replayed to late joiners).
  Enter opens the input / sends, Esc cancels; gameplay keys are ignored while
  typing.
- **Pause** only works solo: with other players connected Esc shows
  "can't pause while others are connected".
- **Limits**: 4 players (`MAX_PARTY`); snapshots 30 Hz unreliable-ordered,
  intents every physics tick unreliable-ordered, roster/commands reliable.

## 5. Log markers (grep the logs)

| marker | meaning |
| --- | --- |
| `EMBER_SERVER_READY port=N` | dedicated server listening |
| `EMBER_HOST_READY port=N` | host-with-player listening |
| `EMBER_SERVER_FAILED` / `EMBER_HOST_FAILED` | port busy / bind error |
| `EMBER_CLIENT_CONNECTING ip:port` | client dialling |
| `EMBER_CLIENT_JOINED roster=N` | welcome received; roster size N |
| `EMBER_CLIENT_SNAPSHOT players=N slimes=M` | first snapshot: world is live |
| `EMBER_CLIENT_FAILED reason` | connection failed / kicked (e.g. "lobby full") |
| `EMBER_LOBBY_RETURN <message>` | client fell back to the lobby after a disconnect |

## 6. Troubleshooting

| symptom | check |
| --- | --- |
| stuck on "connecting" | same subnet / Tailscale up, UDP 7930 allowed (`ss -lunp \| grep 7930`), right IP:port, server log shows READY |
| "join failed: lobby full" | 4 players already (dedicated: 4 clients; non-dedicated host: 3 clients + host) |
| "connection failed" straight away | wrong port, server not listening, firewall dropping UDP |
| everyone freezes but stays connected | host machine stalled / Wi-Fi hiccup — host-authoritative, clients resume when snapshots flow |
| joiner sees an empty room | wait for `EMBER_CLIENT_SNAPSHOT` (host sends the room command right after the handshake) |
| stutter on the client only | check `net.interp_rate` in `src/core/config.json` (default 14/s) |

## 7. Verification commands

```bash
tools/run_tests.sh                                   # full gate (unit + integration + validator + art selftest)
# single net suites:
timeout 120 godot --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd \
  -a res://tests/integration/test_net_reconnect.gd -c --ignoreHeadlessMode
# headless probe client (dev): join, walk right for 2 s, quit after 8 s, JSON summary
godot --headless --path . -s res://tools/net_probe.gd -- 127.0.0.1:7930 Probe 2.0 8.0 /tmp/probe.json
```

## 8. Exported builds (M7)

```bash
godot --headless --path . --import
godot --headless --path . --export-release "Linux"          build/linux/EmberQuest.x86_64
godot --headless --path . --export-release "Linux Server"   build/server/EmberQuestServer.x86_64
godot --headless --path . --export-release "Windows Desktop" build/windows/EmberQuest.exe
```

- Presets live in `export_presets.cfg`: **Linux** (client, `runnable`), **Linux
  Server** (`dedicated_server=true`, feature tag `server`), **Windows Desktop**.
  All x86_64, PCK embedded, `export_filter=all_resources` with
  `include_filter="*.json, *.tmj"` (quest data, maps, config, audio manifest)
  and tests/tools/docs/art_out excluded.
- `build/` is git-ignored; export templates (4.8.stable) are expected in
  `~/.local/share/godot/export_templates/4.8.stable/`.
- Run the exported dedicated server:

```bash
stdbuf -oL -eL ./build/server/EmberQuestServer.x86_64 --headless -- --server --port 7930
# or keep a log file:  ./EmberQuestServer.x86_64 --headless --log-file /var/log/ember.log -- --server --port 7930
```

- **stdout buffering**: exported release builds block-buffer stdout when it is
  redirected to a file/pipe, so plain logs look empty until exit. Prefix with
  `stdbuf -oL -eL` (or use `--log-file`, or a pty) to get `EMBER_*` markers
  immediately. The systemd unit for an exported server:

```ini
ExecStart=/usr/bin/stdbuf -oL -eL /opt/emberquest/EmberQuestServer.x86_64 --headless -- --server --port 7930
```

- Exported clients run the same lobby/join/host flags as the editor build:
  `./EmberQuest.x86_64`, `-- --join <ip>:7930 --name X`, `-- --host --port 7930`.
- Verified on this box (M7): exported server + two exported headless clients on
  loopback (roster 1→2, players 1→2, slimes 4→5, 0 script errors); exported
  Linux client under Xvfb boots to the title screen and joins an exported server
  in-game; a copy of both binaries run from outside the repo with a fresh
  `HOME` works. The Windows `.exe` is verified structurally only (PE32+ x86-64,
  same PCK) — run it on a Windows machine to confirm.
