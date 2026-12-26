#!/usr/bin/env python3
"""EmberQuest placeholder art generator (M1/M5).

Writes flat-colour placeholder sprites + tileset PNGs into assets/.
Sheets are laid out so they can be replaced 1:1 by Aseprite exports later
(Aseprite-compatible frame grids + JSON metadata next to them).

Run:  python3 tools/gen_placeholder_art.py
"""
from __future__ import annotations

import json
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TILE = 32
random.seed(7)

# ── palette ────────────────────────────────────────────────────────────────
OUTLINE = (36, 32, 30, 255)
GRASS = (79, 158, 74, 255)
GRASS_D = (68, 142, 64, 255)
GRASS_L = (92, 173, 84, 255)
DIRT = (176, 137, 104, 255)
DIRT_D = (150, 113, 84, 255)
WATER = (58, 123, 213, 255)
WATER_L = (116, 166, 240, 255)
STONE = (107, 114, 128, 255)
STONE_D = (86, 92, 105, 255)
BRICK = (138, 127, 116, 255)
BRICK_D = (96, 88, 80, 255)
BRICK_M = (58, 52, 46, 255)
DFLOOR = (86, 94, 108, 255)
DFLOOR_D = (70, 77, 90, 255)
DWALL = (64, 72, 88, 255)
DWALL_M = (40, 46, 58, 255)

# tile indices (firstgid 1 → index+1 in TMJ)
T_GRASS, T_GRASS_FLOWERS, T_DIRT, T_WATER, T_STONEFLOOR, T_BRICKWALL, T_DUNGEONFLOOR, T_DUNGEONWALL = range(8)
TILESET_COLUMNS = 8
COLLIDE = [T_WATER, T_BRICKWALL, T_DUNGEONWALL]


def _px(sp: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= x < sp.width and 0 <= y < sp.height:
        sp.putpixel((x, y), c)


def _tileset() -> Image.Image:
    img = Image.new("RGBA", (TILE * TILESET_COLUMNS, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def cell(i: int) -> tuple[int, int, int, int]:
        return (i * TILE, 0, i * TILE + TILE, TILE)

    # 0 grass
    d.rectangle(cell(T_GRASS), fill=GRASS)
    for _ in range(26):
        x, y = random.randrange(TILE), random.randrange(TILE)
        d.point((T_GRASS * TILE + x, y), fill=random.choice([GRASS_D, GRASS_L]))
    # 1 grass + flowers
    d.rectangle(cell(T_GRASS_FLOWERS), fill=GRASS)
    for _ in range(18):
        x, y = random.randrange(TILE), random.randrange(TILE)
        d.point((T_GRASS_FLOWERS * TILE + x, y), fill=random.choice([GRASS_D, GRASS_L]))
    for fx, fy, col in [(7, 8, (255, 255, 255, 255)), (20, 12, (255, 170, 200, 255)),
                        (12, 22, (255, 226, 110, 255)), (24, 24, (255, 255, 255, 255))]:
        bx = T_GRASS_FLOWERS * TILE + fx
        d.point((bx, fy - 1), fill=col)
        d.point((bx - 1, fy), fill=col)
        d.point((bx + 1, fy), fill=col)
        d.point((bx, fy + 1), fill=col)
        d.point((bx, fy), fill=(250, 240, 120, 255))
    # 2 dirt path
    d.rectangle(cell(T_DIRT), fill=DIRT)
    for _ in range(24):
        x, y = random.randrange(TILE), random.randrange(TILE)
        d.point((T_DIRT * TILE + x, y), fill=DIRT_D)
    # 3 water
    d.rectangle(cell(T_WATER), fill=WATER)
    for wy in (6, 14, 22):
        for wx in range(3, TILE - 4, 3):
            d.point((T_WATER * TILE + wx + (wy % 4), wy), fill=WATER_L)
            d.point((T_WATER * TILE + wx + 1 + (wy % 4), wy), fill=WATER_L)
    # 4 stone floor
    d.rectangle(cell(T_STONEFLOOR), fill=STONE)
    for gy in range(0, TILE, 16):
        d.line((T_STONEFLOOR * TILE, gy, T_STONEFLOOR * TILE + TILE - 1, gy), fill=STONE_D)
    for gx in range(0, TILE, 16):
        d.line((T_STONEFLOOR * TILE + gx, 0, T_STONEFLOOR * TILE + gx, TILE - 1), fill=STONE_D)
    # 5 brick wall (collides)
    d.rectangle(cell(T_BRICKWALL), fill=BRICK_M)
    for row in range(4):
        y0 = row * 8
        d.rectangle((T_BRICKWALL * TILE + 1, y0 + 1, T_BRICKWALL * TILE + TILE - 2, y0 + 7), fill=BRICK)
        off = 0 if row % 2 == 0 else 8
        for bx in range(off, TILE, 16):
            d.line((T_BRICKWALL * TILE + bx, y0, T_BRICKWALL * TILE + bx, y0 + 8), fill=BRICK_M)
        d.line((T_BRICKWALL * TILE, y0, T_BRICKWALL * TILE + TILE - 1, y0), fill=BRICK_M)
    # 6 dungeon floor
    d.rectangle(cell(T_DUNGEONFLOOR), fill=DFLOOR)
    for gy in range(0, TILE, 16):
        d.line((T_DUNGEONFLOOR * TILE, gy, T_DUNGEONFLOOR * TILE + TILE - 1, gy), fill=DFLOOR_D)
    for gx in (0, 16):
        d.line((T_DUNGEONFLOOR * TILE + gx, 0, T_DUNGEONFLOOR * TILE + gx, TILE - 1), fill=DFLOOR_D)
    for _ in range(10):
        x, y = random.randrange(TILE), random.randrange(TILE)
        d.point((T_DUNGEONFLOOR * TILE + x, y), fill=DFLOOR_D)
    # 7 dungeon wall (collides)
    d.rectangle(cell(T_DUNGEONWALL), fill=DWALL)
    for row in range(4):
        y0 = row * 8
        d.line((T_DUNGEONWALL * TILE, y0, T_DUNGEONWALL * TILE + TILE - 1, y0), fill=DWALL_M)
        off = 0 if row % 2 == 0 else 8
        for bx in range(off, TILE, 16):
            d.line((T_DUNGEONWALL * TILE + bx, y0, T_DUNGEONWALL * TILE + bx, y0 + 8), fill=DWALL_M)
    return img


def _hero_sheet() -> Image.Image:
    """4 columns (idle, walk1, walk2, attack) × 4 rows (down, left, right, up)."""
    sh = Image.new("RGBA", (TILE * 4, TILE * 4), (0, 0, 0, 0))

    body = (236, 236, 236, 255)
    face = (255, 217, 179, 255)
    dark = (60, 60, 60, 255)

    for row, facing in enumerate(("down", "left", "right", "up")):
        for col in range(4):
            ox, oy = col * TILE, row * TILE
            # feet (walk cycle shifts them)
            f_shift = 0 if col != 1 else -1
            f_shift2 = 0 if col != 2 else 1
            d = ImageDraw.Draw(sh)
            # body
            d.rounded_rectangle((ox + 9, oy + 14, ox + 22, oy + 26), radius=4, fill=body, outline=dark)
            # head
            d.rounded_rectangle((ox + 10, oy + 5, ox + 21, oy + 15), radius=4, fill=face if facing != "up" else body, outline=dark)
            # feet
            d.rectangle((ox + 11, oy + 26 + f_shift, ox + 14, oy + 29 + f_shift), fill=dark)
            d.rectangle((ox + 17, oy + 26 + f_shift2, ox + 20, oy + 29 + f_shift2), fill=dark)
            # eyes
            if facing == "down":
                _px(sh, ox + 13, oy + 10, dark); _px(sh, ox + 18, oy + 10, dark)
            elif facing == "left":
                _px(sh, ox + 12, oy + 10, dark); _px(sh, ox + 15, oy + 10, dark)
            elif facing == "right":
                _px(sh, ox + 16, oy + 10, dark); _px(sh, ox + 19, oy + 10, dark)
            # attack: sword slash in the facing direction
            if col == 3:
                if facing == "down":
                    d.line((ox + 16, oy + 27, ox + 16, oy + 31), fill=(255, 255, 255, 255), width=3)
                elif facing == "up":
                    d.line((ox + 16, oy + 4, ox + 16, oy + 0), fill=(255, 255, 255, 255), width=3)
                elif facing == "left":
                    d.line((ox + 7, oy + 19, ox + 1, oy + 19), fill=(255, 255, 255, 255), width=3)
                else:
                    d.line((ox + 24, oy + 19, ox + 30, oy + 19), fill=(255, 255, 255, 255), width=3)
    return sh


def _slime_sheet() -> Image.Image:
    """2 frames of 32×32 (squash & stretch)."""
    sh = Image.new("RGBA", (TILE * 2, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    green = (106, 192, 74, 255)
    for i in range(2):
        ox = i * TILE
        top = 12 if i == 0 else 14
        d.ellipse((ox + 6, top, ox + 25, 26), fill=green, outline=(24, 60, 20, 255))
        _px(sh, ox + 12, top + 7, (255, 255, 255, 255))
        _px(sh, ox + 19, top + 7, (255, 255, 255, 255))
        _px(sh, ox + 12, top + 8, OUTLINE)
        _px(sh, ox + 19, top + 8, OUTLINE)
    return sh


def _heart(fill_ratio: float) -> Image.Image:
    """16×16 heart; fill_ratio 1.0 full, 0.5 half, 0.0 empty."""
    pattern = [
        "..##...##..",
        ".####.####.",
        "###########",
        "###########",
        "###########",
        ".#########.",
        "..#######..",
        "...#####...",
        "....###....",
        ".....#.....",
    ]
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    full = (230, 80, 90, 255)
    empty = (64, 52, 56, 255)
    outline = (30, 20, 22, 255)
    cols = len(pattern[0])
    for y, row in enumerate(pattern):
        for x, ch in enumerate(row):
            if ch != "#":
                continue
            filled = (x + 0.5) / cols <= fill_ratio
            col = full if filled else empty
            img.putpixel((x + 2, y + 3), col)
            if y == 0 or pattern[y - 1][x] != "#":
                img.putpixel((x + 2, y + 2), outline)
            if x == 0 or row[x - 1] != "#":
                img.putpixel((x + 1, y + 3), outline)
            if x == cols - 1 or row[x + 1] != "#":
                img.putpixel((x + 3, y + 3), outline)
    return img


def _world_sprites(out_dir: Path) -> None:
    """gate, pressure plate (2 frames), shrine, ping marker."""
    out_dir.mkdir(parents=True, exist_ok=True)
    # gate 32x32: barred wooden gate (drawn closed; hidden while open)
    g = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    wood = (138, 92, 48, 255)
    dark = (58, 40, 24, 255)
    iron = (150, 156, 168, 255)
    d.rectangle((0, 0, 31, 31), fill=dark)
    for x in (3, 9, 15, 21, 27):
        d.rectangle((x, 2, x + 3, 29), fill=wood)
    d.rectangle((0, 12, 31, 15), fill=iron)
    d.rectangle((0, 24, 31, 27), fill=iron)
    g.save(out_dir / "gate.png")

    # pressure plate 64x32: [0] up, [1] pressed
    pl = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(pl)
    for i in range(2):
        ox = i * 32
        d.ellipse((ox + 4, 8, ox + 27, 27), fill=(96, 90, 84, 255), outline=(40, 36, 32, 255))
        if i == 0:
            d.ellipse((ox + 8, 11, ox + 23, 23), fill=(158, 150, 138, 255), outline=(70, 64, 58, 255))
        else:
            d.ellipse((ox + 8, 13, ox + 23, 24), fill=(104, 176, 96, 255), outline=(50, 90, 46, 255))
    pl.save(out_dir / "plate.png")

    # shrine 32x32: pedestal + ember flame
    s = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(s)
    d.rectangle((8, 20, 23, 28), fill=(120, 112, 104, 255), outline=(48, 42, 38, 255))
    d.rectangle((11, 15, 20, 20), fill=(140, 132, 122, 255), outline=(48, 42, 38, 255))
    d.polygon([(16, 2), (21, 11), (16, 15), (11, 11)], fill=(255, 138, 60, 255))
    d.polygon([(16, 7), (18.5, 12), (16, 14), (13.5, 12)], fill=(255, 224, 102, 255))
    s.save(out_dir / "shrine.png")

    # ping marker 16x16: "!"
    pm = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(pm)
    d.rectangle((6, 1, 9, 9), fill=(255, 224, 102, 255), outline=(60, 44, 12, 255))
    d.rectangle((6, 12, 9, 15), fill=(255, 224, 102, 255), outline=(60, 44, 12, 255))
    pm.save(out_dir / "ping.png")




def _m4_sprites(world_dir: Path, fx_dir: Path, en_dir: Path) -> None:
    """M4: doors, chests, cracked walls, switches, bushes, npc, cage, bridge,
    projectiles, skeleton/pig enemy sheets, the lantern light texture and the
    quest 01 baby-dragon sprite."""
    fx_dir.mkdir(parents=True, exist_ok=True)
    # door 32x32: stone arch with a dark opening
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((2, 2, 29, 31), fill=(112, 104, 96, 255), outline=(44, 38, 34, 255))
    d.rectangle((7, 8, 24, 31), fill=(14, 12, 14, 255), outline=(60, 52, 46, 255))
    d.rectangle((0, 30, 31, 31), fill=(44, 38, 34, 255))
    im.save(world_dir / "door.png")

    # chest 64x32: [0] closed, [1] open
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        d.rectangle((6, 14, 25, 27), fill=(140, 96, 52, 255), outline=(50, 34, 18, 255))
        if i == 0:
            d.rectangle((6, 8, 25, 15), fill=(164, 114, 62, 255), outline=(50, 34, 18, 255))
            d.rectangle((14, 14, 17, 19), fill=(236, 200, 90, 255), outline=(90, 70, 20, 255))
        else:
            d.rectangle((6, 6, 25, 10), fill=(164, 114, 62, 255), outline=(50, 34, 18, 255))
            d.rectangle((9, 12, 22, 16), fill=(255, 226, 120, 255))
    im.save(world_dir / "chest.png")

    # cracked_wall 32x32: cracked boulder/wall
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 30, 30), fill=(126, 112, 100, 255), outline=(48, 40, 34, 255))
    crack = (48, 40, 34, 255)
    d.line((9, 2, 14, 12), fill=crack, width=2)
    d.line((14, 12, 8, 20), fill=crack, width=2)
    d.line((14, 12, 22, 17), fill=crack, width=2)
    d.line((22, 17, 20, 28), fill=crack, width=2)
    d.line((8, 20, 16, 26), fill=crack, width=2)
    im.save(world_dir / "cracked_wall.png")

    # crystal switch 64x32: [0] dim, [1] lit
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        body = (86, 110, 140, 255) if i == 0 else (110, 220, 255, 255)
        edge = (40, 52, 70, 255) if i == 0 else (200, 245, 255, 255)
        d.polygon([(ox + 16, 3), (ox + 25, 15), (ox + 16, 29), (ox + 7, 15)], fill=body, outline=edge)
        d.polygon([(ox + 16, 9), (ox + 20, 15), (ox + 16, 23), (ox + 12, 15)], fill=(255, 255, 255, 255) if i == 1 else (60, 76, 98, 255))
    im.save(world_dir / "crystal.png")

    # hook target 64x32: [0] ring, [1] hooked (lit)
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        col = (150, 132, 104, 255) if i == 0 else (255, 224, 102, 255)
        d.ellipse((ox + 7, 6, ox + 25, 24), outline=col, width=3)
        d.ellipse((ox + 13, 12, ox + 19, 18), fill=col)
    im.save(world_dir / "hook_target.png")

    # bush 32x32
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((3, 8, 28, 28), fill=(64, 128, 62, 255), outline=(24, 56, 26, 255))
    d.ellipse((8, 5, 22, 19), fill=(80, 150, 72, 255), outline=(24, 56, 26, 255))
    d.point((12, 12), fill=(120, 190, 104, 255)); d.point((18, 10), fill=(120, 190, 104, 255))
    im.save(world_dir / "bush.png")

    # npc 32x32: robed elder with a staff
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(16, 4), (26, 29), (6, 29)], fill=(122, 104, 168, 255), outline=(48, 40, 72, 255))
    d.ellipse((11, 6, 21, 16), fill=(255, 217, 179, 255), outline=(70, 54, 40, 255))
    d.rectangle((23, 6, 25, 29), fill=(120, 88, 48, 255))
    d.ellipse((21, 3, 27, 9), fill=(255, 200, 96, 255))
    im.save(world_dir / "npc.png")

    # cage 64x32: [0] closed (dragon inside), [1] open (bars gone)
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        d.rectangle((4, 26, 27, 29), fill=(90, 84, 78, 255), outline=(36, 32, 30, 255))
        if i == 0:
            for bx in (6, 11, 16, 21, 26):
                d.line((ox + bx, 6, ox + bx, 27), fill=(168, 172, 182, 255), width=2)
            d.line((ox + 4, 6, ox + 28, 6), fill=(168, 172, 182, 255), width=2)
        # little dragon peeking behind the bars
        d.ellipse((ox + 11, 13, ox + 21, 24), fill=(255, 138, 60, 255), outline=(120, 56, 20, 255))
        d.point((ox + 14, 17), fill=(30, 20, 10, 255)); d.point((ox + 18, 17), fill=(30, 20, 10, 255))
        d.polygon([(ox + 12, 13), (ox + 11, 9), (ox + 15, 12)], fill=(255, 170, 80, 255))
        d.polygon([(ox + 20, 13), (ox + 21, 9), (ox + 17, 12)], fill=(255, 170, 80, 255))
    im.save(world_dir / "cage.png")

    # bridge plank tile 32x32
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 1, 31, 30), fill=(150, 108, 62, 255), outline=(64, 44, 24, 255))
    for y in (8, 16, 24):
        d.line((0, y, 31, y), fill=(96, 68, 38, 255))
    im.save(world_dir / "bridge.png")

    # projectiles (16x16)
    for name, col, shape in (("arrow", (240, 240, 240, 255), "arrow"), ("bomb", (40, 40, 44, 255), "round"), ("boomerang", (210, 170, 90, 255), "boomerang")):
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if shape == "arrow":
            d.line((2, 8, 13, 8), fill=col, width=2)
            d.polygon([(13, 4), (15, 8), (13, 12)], fill=col)
        elif shape == "round":
            d.ellipse((3, 3, 12, 12), fill=col, outline=(120, 120, 130, 255))
            d.line((10, 2, 13, 4), fill=(255, 200, 80, 255))
        else:
            d.arc((2, 2, 13, 13), 20, 160, fill=col, width=3)
            d.arc((5, 5, 10, 10), 20, 160, fill=col, width=2)
        im.save(world_dir / f"{name}.png")

    # skeleton + pig enemy sheets 64x32 (2 frames each)
    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        bob = 0 if i == 0 else 1
        d.ellipse((ox + 9, 8 + bob, ox + 22, 19 + bob), fill=(232, 228, 212, 255), outline=(60, 56, 48, 255))
        d.point((ox + 13, 12 + bob), fill=(30, 24, 20, 255)); d.point((ox + 18, 12 + bob), fill=(30, 24, 20, 255))
        d.line((ox + 15, 20 + bob, ox + 15, 27), fill=(232, 228, 212, 255), width=2)
        d.line((ox + 11, 24 + bob, ox + 19, 24 + bob), fill=(232, 228, 212, 255), width=2)
        d.line((ox + 6, 16 + bob, ox + 10, 20 + bob), fill=(210, 206, 190, 255), width=2)
    im.save(en_dir / "skeleton.png")

    im = Image.new("RGBA", (64, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for i in range(2):
        ox = i * 32
        d.ellipse((ox + 5, 12, ox + 26, 26), fill=(246, 178, 190, 255), outline=(110, 66, 76, 255))
        d.ellipse((ox + 20, 10, ox + 29, 18), fill=(246, 178, 190, 255), outline=(110, 66, 76, 255))
        d.point((ox + 25, 14), fill=(60, 40, 46, 255))
        d.rectangle((ox + 8, 25, ox + 11, 28), fill=(120, 76, 84, 255))
        d.rectangle((ox + 19, 25, ox + 22, 28), fill=(120, 76, 84, 255))
    im.save(en_dir / "pig.png")

    # lantern light texture 128x128 (radial alpha falloff)
    light = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    px = light.load()
    for y in range(128):
        for x in range(128):
            dx, dy = x - 63.5, y - 63.5
            dist = (dx * dx + dy * dy) ** 0.5 / 63.5
            if dist < 1.0:
                a = int(255 * ((1.0 - dist) ** 1.6))
                px[x, y] = (255, 236, 190, a)
    light.save(fx_dir / "light.png")

    # quest 01 sprite: baby dragon 32x32
    qdir = ROOT / "quests" / "01-save-the-baby-dragon" / "sprites"
    qdir.mkdir(parents=True, exist_ok=True)
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((8, 12, 24, 26), fill=(255, 138, 60, 255), outline=(120, 56, 20, 255))
    d.ellipse((11, 6, 23, 17), fill=(255, 160, 80, 255), outline=(120, 56, 20, 255))
    d.polygon([(12, 8), (10, 3), (15, 7)], fill=(255, 190, 110, 255))
    d.polygon([(22, 8), (24, 3), (19, 7)], fill=(255, 190, 110, 255))
    d.point((14, 11), fill=(30, 20, 10, 255)); d.point((20, 11), fill=(30, 20, 10, 255))
    d.ellipse((12, 20, 20, 25), fill=(255, 210, 130, 255))
    im.save(qdir / "baby-dragon.png")


def main() -> None:
    ts_dir = ROOT / "assets" / "tilesets"
    ts_dir.mkdir(parents=True, exist_ok=True)
    _tileset().save(ts_dir / "core.png")
    (ts_dir / "core.json").write_text(json.dumps({
        "image": "core.png",
        "tile_size": TILE,
        "columns": TILESET_COLUMNS,
        "tiles": TILESET_COLUMNS,
        "collide": COLLIDE,
        "names": ["grass", "grass_flowers", "dirt", "water", "stone_floor",
                  "brick_wall", "dungeon_floor", "dungeon_wall"],
    }, indent=2) + "\n")

    hero_dir = ROOT / "assets" / "sprites" / "heroes"
    hero_dir.mkdir(parents=True, exist_ok=True)
    _hero_sheet().save(hero_dir / "hero.png")
    (hero_dir / "hero.json").write_text(json.dumps({
        "frame_size": TILE,
        "columns": 4, "rows": 4,
        "rows_by_facing": ["down", "left", "right", "up"],
        "columns_by_anim": ["idle", "walk1", "walk2", "attack"],
        "tint": True,
    }, indent=2) + "\n")

    en_dir = ROOT / "assets" / "sprites" / "enemies"
    en_dir.mkdir(parents=True, exist_ok=True)
    _slime_sheet().save(en_dir / "slime.png")
    (en_dir / "slime.json").write_text(json.dumps({
        "frame_size": TILE, "columns": 2, "rows": 1, "frames": ["idle", "hop"],
    }, indent=2) + "\n")

    hud_dir = ROOT / "assets" / "sprites" / "hud"
    hud_dir.mkdir(parents=True, exist_ok=True)
    _heart(1.0).save(hud_dir / "heart_full.png")
    _heart(0.5).save(hud_dir / "heart_half.png")
    _heart(0.0).save(hud_dir / "heart_empty.png")

    _world_sprites(ROOT / "assets" / "sprites" / "world")
    _m4_sprites(ROOT / "assets" / "sprites" / "world", ROOT / "assets" / "sprites" / "fx",
                ROOT / "assets" / "sprites" / "enemies")

    print("placeholder art written:")
    world_dir = ROOT / "assets" / "sprites" / "world"
    for p in sorted(list(ts_dir.glob("*")) + list(hero_dir.glob("*")) + list(en_dir.glob("*")) + list(hud_dir.glob("*")) + list(world_dir.glob("*"))):
        print("  ", p.relative_to(ROOT), Image.open(p).size if p.suffix == ".png" else "")


if __name__ == "__main__":
    main()
