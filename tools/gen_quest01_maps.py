#!/usr/bin/env python3
"""Writes the 7 maps of quest 01 (01-save-the-baby-dragon) as Tiled JSON.

Maps: overworld-clearing (start), dungeon-entry, dungeon-bow, dungeon-bombwall,
dungeon-pit, dungeon-dark, dungeon-cage. Objects cover: spawn, door, enemy, npc,
shrine, chest, gate, locked_gate, cracked_wall, switch (floor/crystal/hook),
pit (rect), bridge (rect), bush, cage, darkness.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TILE = 32
OUT_DIR = ROOT / "quests" / "01-save-the-baby-dragon" / "maps"

T_GRASS, T_FLOWERS, T_DIRT, T_WATER, T_STONE, T_BRICK, T_DFLOOR, T_DWALL = range(8)

# ── room grids ────────────────────────────────────────────────────────────
ROOMS = {
    "overworld-clearing": [
        "####################",
        "#gggggggggggggggggg#",
        "#ggffgggggggggggffg#",
        "#gggggggggggggggggg#",
        "#gggggggggddggggggg#",
        "#gggggggggddggggggg#",
        "#gggggggggddggggggg#",
        "#ggffgggggddgggggfg#",
        "#gggggggggddggggggg#",
        "#gggwwggggddggggggg#",
        "#ggwwwwgggggggggggg#",
        "#ggwwwwgggggggggggg#",
        "#gggggggggggggggggg#",
        "####################",
    ],
    "dungeon-entry": [
        "##########.#########",
        "#..................#",
        "#..................#",
        "#...#..........#...#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#...#..........#...#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
    "dungeon-bow": [
        "##########.#########",
        "#..................#",
        "#.......#####......#",
        "#.......##.##......#",
        "#.......##.##......#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
    "dungeon-bombwall": [
        "##########.#########",
        "#..................#",
        "#..................#",
        "#...#..........#...#",
        "#..................#",
        "#..................#",
        "##########.#########",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
    "dungeon-pit": [
        "##########.#########",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
    "dungeon-dark": [
        "##########.#########",
        "#..................#",
        "#..................#",
        "#...#..........#...#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#...#..........#...#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
    "dungeon-cage": [
        "####################",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "#..................#",
        "##########.#########",
    ],
}

# ── objects ───────────────────────────────────────────────────────────────
# point: (type, name, tx, ty, [(k, v), ...])
# rect : (type, name, tx, ty, [(k, v), ...], w_tiles, h_tiles)  (tx,ty = top-left)
OBJECTS = {
    "overworld-clearing": [
        ("spawn", "start", 10, 11, [("tag", "start")]),
        ("spawn", "dungeon-door", 10, 3, [("tag", "dungeon-door")]),
        ("door", "to-dungeon", 10, 2, [("to_map", "dungeon-entry"), ("to_spawn", "from-overworld"), ("hidden", "1")]),
        ("npc", "elder", 7, 8, [("id", "elder"), ("name", "Elder"), ("dialogue", "elder-hint")]),
        ("shrine", "shrine-ow", 16, 3, [("id", "shrine-ow")]),
        ("enemy", "slime-1", 4, 7, [("kind", "core:slime")]),
        ("enemy", "slime-2", 15, 9, [("kind", "core:slime")]),
        ("enemy", "pig-1", 13, 4, [("kind", "core:pig")]),
        ("enemy", "pig-2", 6, 11, [("kind", "core:pig")]),
        ("bush", "bush-1", 14, 7, []),
        ("bush", "bush-2", 15, 7, []),
        ("bush", "bush-3", 3, 8, []),
        ("bush", "bush-4", 16, 11, []),
        # M5 concept-alignment decor (AI art)
        ("decor", "cliff-entrance", 10, 2, [("sprite", "assets/sprites/decor/cliff_entrance.png")]),
        ("decor", "cottage", 5, 4, [("sprite", "assets/sprites/decor/cottage.png"), ("solid", "96,30,40")]),
        ("decor", "pine-1", 2, 2, [("sprite", "assets/sprites/decor/tree_pine.png"), ("sway", "1"), ("solid", "14,10,38")]),
        ("decor", "pine-2", 17, 2, [("sprite", "assets/sprites/decor/tree_pine.png"), ("sway", "1"), ("solid", "14,10,38")]),
        ("decor", "pine-3", 2, 6, [("sprite", "assets/sprites/decor/tree_pine.png"), ("sway", "1"), ("solid", "14,10,38")]),
        ("decor", "pine-4", 17, 7, [("sprite", "assets/sprites/decor/tree_pine.png"), ("sway", "1"), ("solid", "14,10,38")]),
        ("decor", "pine-5", 12, 11, [("sprite", "assets/sprites/decor/tree_pine.png"), ("sway", "1"), ("solid", "14,10,38")]),
        ("decor", "oak-1", 13, 2, [("sprite", "assets/sprites/decor/tree_round.png"), ("sway", "1"), ("solid", "14,10,32")]),
        ("decor", "oak-2", 8, 10, [("sprite", "assets/sprites/decor/tree_round.png"), ("sway", "1"), ("solid", "14,10,32")]),
        ("decor", "fence-1", 3, 6, [("sprite", "assets/sprites/decor/fence.png")]),
        ("decor", "fence-2", 8, 6, [("sprite", "assets/sprites/decor/fence_b.png")]),
        ("decor", "signpost", 9, 10, [("sprite", "assets/sprites/decor/signpost.png")]),
        ("decor", "flowers-1", 8, 4, [("sprite", "assets/sprites/decor/flowers.png")]),
        ("decor", "flowers-2", 9, 7, [("sprite", "assets/sprites/decor/flowers.png")]),
        ("decor", "flowers-3", 13, 8, [("sprite", "assets/sprites/decor/flowers.png")]),
        ("decor", "bench", 8, 5, [("sprite", "assets/sprites/decor/bench.png")]),
        ("decor", "boulder", 18, 9, [("sprite", "assets/sprites/decor/boulder.png")]),
        ("decor", "stump", 15, 5, [("sprite", "assets/sprites/decor/stump.png")]),
        ("decor", "bridge", 5, 10, [("sprite", "assets/sprites/decor/bridge_wood.png")]),
    ],
    "dungeon-entry": [
        ("spawn", "from-overworld", 10, 10, [("tag", "from-overworld")]),
        ("spawn", "from-bow", 10, 2, [("tag", "from-bow")]),
        ("door", "to-overworld", 10, 11, [("to_map", "clearing"), ("to_spawn", "dungeon-door")]),
        ("locked_gate", "d1-gate", 10, 1, [("tag", "d1-gate")]),
        ("door", "to-bow", 10, 0, [("to_map", "dungeon-bow"), ("to_spawn", "from-entry")]),
        ("chest", "d1-chest", 4, 4, [("tag", "d1-key"), ("content", "key")]),
        ("enemy", "slime-1", 14, 5, [("kind", "core:slime")]),
        ("enemy", "slime-2", 14, 8, [("kind", "core:slime")]),
        ("bush", "bush-1", 6, 2, []),
        ("bush", "bush-2", 7, 2, []),
    ],
    "dungeon-bow": [
        ("spawn", "from-entry", 10, 10, [("tag", "from-entry")]),
        ("door", "to-entry", 10, 11, [("to_map", "dungeon-entry"), ("to_spawn", "from-bow")]),
        ("switch", "d2-crystal", 10, 3, [("kind", "crystal"), ("tag", "d2-gate")]),
        ("pit", "d2-pit", 10, 4, [], 1, 1),
        ("gate", "d2-gate", 10, 1, [("tag", "d2-gate")]),
        ("door", "to-03", 10, 0, [("to_map", "dungeon-bombwall"), ("to_spawn", "from-bow")]),
        ("enemy", "slime-1", 4, 6, [("kind", "core:slime")]),
    ],
    "dungeon-bombwall": [
        ("spawn", "from-bow", 10, 10, [("tag", "from-bow")]),
        ("spawn", "from-pit", 10, 1, [("tag", "from-pit")]),
        ("door", "to-02", 10, 11, [("to_map", "dungeon-bow"), ("to_spawn", "from-entry")]),
        ("cracked_wall", "d3-wall", 10, 6, [("tag", "d3-wall")]),
        ("door", "to-04", 10, 0, [("to_map", "dungeon-pit"), ("to_spawn", "from-wall")]),
        ("enemy", "skel-1", 5, 3, [("kind", "core:skeleton")]),
        ("enemy", "slime-1", 15, 8, [("kind", "core:slime")]),
    ],
    "dungeon-pit": [
        ("spawn", "from-wall", 10, 10, [("tag", "from-wall")]),
        ("door", "to-03", 10, 11, [("to_map", "dungeon-bombwall"), ("to_spawn", "from-pit")]),
        ("pit", "d4-pit", 1, 5, [], 18, 2),
        ("bridge", "d4-bridge", 10, 5, [("switch", "d4-bridge")], 1, 2),
        ("spawn", "from-dark", 10, 2, [("tag", "from-dark")]),
        ("switch", "d4-hook", 10, 3, [("kind", "hook"), ("tag", "d4-bridge")]),
        ("switch", "d4-crystal", 5, 2, [("kind", "crystal"), ("tag", "d4-exit")]),
        ("gate", "d4-gate", 10, 1, [("tag", "d4-exit")]),
        ("door", "to-05", 10, 0, [("to_map", "dungeon-dark"), ("to_spawn", "from-pit")]),
        ("enemy", "slime-1", 4, 8, [("kind", "core:slime")]),
    ],
    "dungeon-dark": [
        ("spawn", "from-pit", 10, 10, [("tag", "from-pit")]),
        ("spawn", "from-cage", 10, 2, [("tag", "from-cage")]),
        ("door", "to-04", 10, 11, [("to_map", "dungeon-pit"), ("to_spawn", "from-dark")]),
        ("darkness", "dark-1", 10, 6, []),
        ("switch", "d5-crystal", 16, 2, [("kind", "crystal"), ("tag", "d5-gate")]),
        ("gate", "d5-gate", 10, 1, [("tag", "d5-gate")]),
        ("door", "to-06", 10, 0, [("to_map", "dungeon-cage"), ("to_spawn", "from-dark")]),
        ("enemy", "skel-1", 4, 5, [("kind", "core:skeleton")]),
        ("enemy", "skel-2", 15, 8, [("kind", "core:skeleton")]),
    ],
    "dungeon-cage": [
        ("spawn", "from-dark", 10, 10, [("tag", "from-dark")]),
        ("door", "to-05", 10, 11, [("to_map", "dungeon-dark"), ("to_spawn", "from-cage")]),
        ("cage", "dragon-cage", 10, 3, [("id", "dragon-cage")]),
        ("shrine", "shrine-d6", 4, 3, [("id", "shrine-d6")]),
    ],
}


def tile_for(ch: str) -> tuple[int, int, int]:
    """char -> (ground gid, detail gid, walls gid)"""
    if ch == "#":
        return 0, 0, T_DWALL + 1
    if ch == "W":
        return 0, 0, T_BRICK + 1
    if ch == ".":
        return T_DFLOOR + 1, 0, 0
    if ch == "g":
        return T_GRASS + 1, 0, 0
    if ch == "f":
        return T_GRASS + 1, T_FLOWERS + 1, 0
    if ch == "d":
        return T_DIRT + 1, 0, 0
    if ch == "w":
        return T_WATER + 1, 0, 0
    if ch == "_":
        return T_STONE + 1, 0, 0
    raise ValueError(f"unknown grid char {ch!r}")


def build_map(name: str) -> dict:
    rows = ROOMS[name]
    h = len(rows)
    w = len(rows[0])
    assert all(len(r) == w for r in rows), f"{name}: ragged rows"
    ground, detail, walls = [], [], []
    for row in rows:
        for ch in row:
            g, d, wl = tile_for(ch)
            ground.append(g)
            detail.append(d)
            walls.append(wl)
    objects = []
    for idx, spec in enumerate(OBJECTS.get(name, []), start=1):
        otype, oname, tx, ty = spec[0], spec[1], spec[2], spec[3]
        props = spec[4] if len(spec) > 4 else []
        if len(spec) >= 7:
            ww, hh = spec[5] * TILE, spec[6] * TILE
            x, y = tx * TILE, ty * TILE
            point = False
        else:
            ww = hh = 0
            x, y = tx * TILE + TILE // 2, ty * TILE + TILE // 2
            point = True
        o = {
            "id": idx, "name": oname, "type": otype,
            "x": x, "y": y, "width": ww, "height": hh, "rotation": 0,
            "visible": True, "point": point,
        }
        if props:
            o["properties"] = [{"name": k, "type": "string", "value": v} for k, v in props]
        objects.append(o)
    return {
        "compressionlevel": -1,
        "width": w, "height": h, "tilewidth": TILE, "tileheight": TILE,
        "orientation": "orthogonal", "renderorder": "right-down",
        "infinite": False, "version": "1.10", "tiledversion": "1.11.0",
        "type": "map", "nextlayerid": 6, "nextobjectid": len(objects) + 1,
        "layers": [
            {"id": 1, "name": "ground", "type": "tilelayer", "width": w, "height": h,
             "data": ground, "visible": True, "opacity": 1, "x": 0, "y": 0},
            {"id": 2, "name": "detail", "type": "tilelayer", "width": w, "height": h,
             "data": detail, "visible": True, "opacity": 1, "x": 0, "y": 0},
            {"id": 3, "name": "walls", "type": "tilelayer", "width": w, "height": h,
             "data": walls, "visible": True, "opacity": 1, "x": 0, "y": 0},
            {"id": 4, "name": "overhead", "type": "tilelayer", "width": w, "height": h,
             "data": [0] * (w * h), "visible": True, "opacity": 1, "x": 0, "y": 0},
            {"id": 5, "name": "world", "type": "objectgroup", "objects": objects,
             "visible": True, "opacity": 1, "draworder": "topdown", "x": 0, "y": 0},
        ],
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name in ROOMS:
        m = build_map(name)
        out = OUT_DIR / f"{name}.tmj"
        out.write_text(json.dumps(m, indent=1) + "\n")
        print(f"wrote {out.relative_to(ROOT)} ({m['width']}x{m['height']}, {len(OBJECTS.get(name, []))} objects)")


if __name__ == "__main__":
    main()
