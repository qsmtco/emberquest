# Toolchain — pinned versions

| tool | version | where |
|---|---|---|
| Godot | **4.8-stable** official `linux.x86_64` | `~/tools/godot-4.8/Godot_v4.8-stable_linux.x86_64` (symlink `~/.local/bin/godot`) |
| gdUnit4 addon | **v6.2.3** (godot-gdunit-labs/gdUnit4, MIT) | vendored in `addons/gdUnit4/` |
| Python + Pillow | 3.x, Pillow 13 | art/tooling scripts in `tools/` |
| Tiled | optional (humans only) | `.tmj` maps are edited by hand; the game loads them with `src/world/map_loader.gd` (M1) |
| Aseprite | optional, commercial — not installed | `tools/gen_placeholder_art.py` writes Aseprite-compatible sheets (M1/M5) |

## Install (clean machine)

```bash
mkdir -p ~/tools/godot-4.8 ~/.local/bin
cd /tmp
curl -sSL -o godot48.zip https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip -o -q godot48.zip -d ~/tools/godot-4.8
chmod +x ~/tools/godot-4.8/Godot_v4.8-stable_linux.x86_64
ln -sf ~/tools/godot-4.8/Godot_v4.8-stable_linux.x86_64 ~/.local/bin/godot
godot --headless --version     # → 4.8.stable.official.6b1d9928d

# gdUnit4 pinned (vendored in the repo; refresh with):
curl -sSL https://github.com/godot-gdunit-labs/gdUnit4/archive/refs/tags/v6.2.3.tar.gz | tar -xz -C /tmp
cp -r /tmp/gdUnit4-6.2.3/addons/gdUnit4 addons/gdUnit4
```

## Commands

```bash
# one-time import (creates .godot/)
godot --headless --path . --import

# full test gate = gdUnit4 suites + quest validator
tools/run_tests.sh

# pieces, run separately
godot --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests -c --ignoreHeadlessMode
godot --headless --path . --script res://tools/validate_quests.gd

# run the game (needs a display; headless only for logic/tests)
godot --path .

# dedicated server / host with local player / join
godot --headless --path . -- --server --port 7930
godot --path . -- --host --port 7930 --name Hostie
godot --path . -- --join 127.0.0.1:7930 --name Guest

# headless probe client: joins, walks right, prints what the server sent
godot --headless --path . -s res://tools/net_probe.gd -- 127.0.0.1:7930 Probe 3.0

# regenerate placeholder art / dev room
python3 tools/gen_placeholder_art.py
python3 tools/gen_dev_room.py

# render the main scene off-screen and save a PNG (uses Xvfb + Mesa llvmpipe)
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 -s res://tools/screenshot.gd -- /tmp/shot.png 20
```

Notes:
- `--ignoreHeadlessMode` is required by gdUnit4 in `--headless` runs;
  `-c` = don't fail-fast (run every suite).
- gdUnit4 writes reports to `reports/` (git-ignored).
- OpenGL compatibility renderer (`gl_compatibility`), base viewport 640×360,
  `canvas_items` stretch, integer scale, nearest texture filter.
