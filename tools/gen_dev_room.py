#!/usr/bin/env python3
"""Writes the M1 sandbox room as Tiled JSON (src/world/dev-room.tmj).

Layout (20×12 tiles of 32 px):
  W wall (collides) · g grass · f flowers (detail) · d dirt path · w water
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TILE = 32
W, H = 20, 12

# tile indices in assets/tilesets/core.png (gid = index + 1)
T_GRASS, T_FLOWERS, T_DIRT, T_WATER, T_STONEFLOOR, T_BRICKWALL = 0, 1, 2, 3, 4, 5

ROWS = [
    "WWWWWWWWWWWWWWWWWWWW",
    "WggggggggggggggggggW",
    "WggfgggggggggggggggW",
    "WgggggggggggggfggggW",
    "WggggggggggggggggggW",
    "WggggggggddggggggggW",
    "WddddddddddddddddddW",
    "WggggggggddggggggggW",
    "WggwwwwggggggggfgggW",
    "WggwwwwggggggggggggW",
    "WggggggggggggggggggW",
    "WWWWWWWWWWWWWWWWWWWW",
]

# entity placements: (type, name, tx, ty, properties)
OBJECTS = [
    ("spawn", "start", 10, 6, [("tag", "start")]),
    ("enemy", "slime-1", 4, 3, [("kind", "core:slime")]),
    ("enemy", "slime-2", 15, 4, [("kind", "core:slime")]),
    ("enemy", "slime-3", 14, 9, [("kind", "core:slime")]),
    ("switch", "plate-a", 10, 5, [("kind", "floor"), ("tag", "gate-a")]),
    ("gate", "gate-a", 13, 6, [("tag", "gate-a")]),
    ("shrine", "shrine-a", 17, 5, [("id", "shrine-a")]),
]


def tile_center(tx: int, ty: int) -> tuple[int, int]:
    return tx * TILE + TILE // 2, ty * TILE + TILE // 2


def main() -> None:
    assert len(ROWS) == H and all(len(r) == W for r in ROWS), "bad ROWS shape"
    ground, detail, walls = [], [], []
    for row in ROWS:
        for ch in row:
            ground.append(T_GRASS + 1)
            detail.append(0)
            walls.append(0)
            i = len(ground) - 1
            if ch == "W":
                ground[i] = 0
                walls[i] = T_BRICKWALL + 1
            elif ch == "d":
                ground[i] = T_DIRT + 1
            elif ch == "w":
                ground[i] = T_WATER + 1
            elif ch == "f":
                detail[i] = T_FLOWERS + 1

    objects = []
    for idx, (otype, oname, tx, ty, props) in enumerate(OBJECTS, start=1):
        x, y = tile_center(tx, ty)
        is_spawn = otype == "spawn"
        objects.append({
            "id": idx, "name": oname, "type": otype,
            "x": x, "y": y, "width": 0, "height": 0, "rotation": 0,
            "visible": True, "point": True,
            "properties": [{"name": k, "type": "string", "value": v} for k, v in props],
        })

    def tilelayer(lid: int, name: str, data: list[int]) -> dict:
        return {"id": lid, "name": name, "type": "tilelayer", "data": data,
                "width": W, "height": H, "x": 0, "y": 0, "opacity": 1, "visible": True}

    tmj = {
        "compressionlevel": -1, "height": H, "width": W, "infinite": False,
        "layers": [
            tilelayer(1, "ground", ground),
            tilelayer(2, "detail", detail),
            tilelayer(3, "walls", walls),
            {"id": 4, "name": "world", "type": "objectgroup", "draworder": "topdown",
             "objects": objects, "x": 0, "y": 0, "opacity": 1, "visible": True},
        ],
        "nextlayerid": 5, "nextobjectid": len(objects) + 1,
        "orientation": "orthogonal", "renderorder": "right-down",
        "tiledversion": "1.11.0", "tileheight": TILE, "tilewidth": TILE,
        "type": "map", "version": "1.10",
    }
    out = ROOT / "src" / "world" / "dev-room.tmj"
    if len(sys.argv) > 1:
        out = Path(sys.argv[1])
        if not out.is_absolute():
            out = ROOT / out
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(tmj, indent=1) + "\n")
    try:
        shown = out.relative_to(ROOT)
    except ValueError:
        shown = out
    print(f"wrote {shown} ({W}x{H} tiles, {len(objects)} objects)")


if __name__ == "__main__":
    main()
