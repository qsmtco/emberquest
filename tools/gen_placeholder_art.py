#!/usr/bin/env python3
"""EmberQuest art generator — original generated pixel art (M5 pass).

Everything is drawn procedurally with Pillow, so the repo carries no hand-made
binary art. Output paths and frame grids are the ones the game code expects
(hero 4×4 sheet, 2-frame props, 8-tile core tileset, 64×32 enemy sheets, …) so
an Aseprite export can later replace any sheet 1:1.

Run:  python3 tools/gen_placeholder_art.py
"""
from __future__ import annotations

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TILE = 32

# ── palette ────────────────────────────────────────────────────────────────
OUTLINE = (36, 32, 30, 255)
GRASS = (79, 158, 74, 255)
GRASS_D = (62, 134, 60, 255)
GRASS_DD = (48, 112, 50, 255)
GRASS_L = (108, 188, 92, 255)
DIRT = (176, 137, 104, 255)
DIRT_D = (150, 113, 84, 255)
DIRT_L = (196, 160, 124, 255)
WATER = (58, 123, 213, 255)
WATER_D = (44, 98, 180, 255)
WATER_L = (124, 174, 242, 255)
WATER_LL = (196, 226, 255, 255)
STONE = (112, 118, 132, 255)
STONE_D = (84, 90, 104, 255)
STONE_DD = (62, 68, 80, 255)
STONE_L = (140, 146, 160, 255)
BRICK = (140, 128, 114, 255)
BRICK_D = (104, 94, 84, 255)
BRICK_L = (168, 154, 138, 255)
BRICK_M = (56, 50, 44, 255)
DFLOOR = (86, 94, 110, 255)
DFLOOR_D = (64, 70, 86, 255)
DFLOOR_L = (104, 113, 130, 255)
DWALL = (66, 74, 92, 255)
DWALL_L = (92, 102, 124, 255)
DWALL_M = (42, 48, 62, 255)
DWALL_D = (28, 33, 44, 255)

T_GRASS, T_GRASS_FLOWERS, T_DIRT, T_WATER, T_STONEFLOOR, T_BRICKWALL, T_DUNGEONFLOOR, T_DUNGEONWALL = range(8)
TILESET_COLUMNS = 8
COLLIDE = [T_WATER, T_BRICKWALL, T_DUNGEONWALL]


def _shade(c: tuple, f: float) -> tuple:
    return (max(0, min(255, int(c[0] * f))), max(0, min(255, int(c[1] * f))),
            max(0, min(255, int(c[2] * f))), c[3] if len(c) > 3 else 255)


def _mix(a: tuple, b: tuple, t: float) -> tuple:
    return (int(a[0] + (b[0] - a[0]) * t), int(a[1] + (b[1] - a[1]) * t),
            int(a[2] + (b[2] - a[2]) * t), 255)


def _px(im: Image.Image, x: int, y: int, c: tuple) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c)


def _speckle(d: ImageDraw.ImageDraw, ox: int, oy: int, rng: random.Random, n: int,
             cols: list, wrap: bool = True, size: int = 1) -> None:
    for _ in range(n):
        x = rng.randrange(TILE)
        y = rng.randrange(TILE)
        c = rng.choice(cols)
        d.point((ox + x, oy + y), fill=c)
        if size > 1:
            d.point((ox + (x + 1) % TILE, oy + y), fill=c)
            d.point((ox + x, oy + (y + 1) % TILE), fill=c)
        if not wrap:
            pass


# ── tileset ────────────────────────────────────────────────────────────────

def _tileset() -> Image.Image:
    img = Image.new("RGBA", (TILE * TILESET_COLUMNS, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(11)

    def ox(i: int) -> int:
        return i * TILE

    # 0 grass: base + dithered tufts
    d.rectangle((ox(0), 0, ox(0) + 31, 31), fill=GRASS)
    _speckle(d, ox(0), 0, rng, 46, [GRASS_D, GRASS_D, GRASS_L])
    for _ in range(14):
        tx, ty = rng.randrange(31), rng.randrange(30)
        d.line((ox(0) + tx, ty + 2, ox(0) + tx, ty), fill=GRASS_L)
        d.point((ox(0) + tx + 1, ty + 1), fill=GRASS_D)
        d.point((ox(0) + (tx - 1) % 32, ty + 1), fill=GRASS_L)

    # 1 grass + flowers
    d.rectangle((ox(1), 0, ox(1) + 31, 31), fill=GRASS)
    rng2 = random.Random(23)
    _speckle(d, ox(1), 0, rng2, 34, [GRASS_D, GRASS_L])
    for fx, fy, petal, core in [(7, 8, (250, 250, 250, 255), (255, 214, 90, 255)),
                                 (21, 11, (255, 160, 196, 255), (255, 238, 150, 255)),
                                 (12, 23, (176, 214, 255, 255), (255, 250, 210, 255)),
                                 (25, 25, (255, 160, 196, 255), (255, 238, 150, 255))]:
        bx, by = ox(1) + fx, fy
        d.point((bx, by - 1), fill=petal); d.point((bx - 1, by), fill=petal)
        d.point((bx + 1, by), fill=petal); d.point((bx, by + 1), fill=petal)
        d.point((bx, by), fill=core)
        d.point((bx + 1, by + 2), fill=GRASS_DD)

    # 2 dirt path with pebbles
    d.rectangle((ox(2), 0, ox(2) + 31, 31), fill=DIRT)
    rng3 = random.Random(31)
    _speckle(d, ox(2), 0, rng3, 40, [DIRT_D, DIRT_L])
    for px_, py_ in [(6, 7), (19, 13), (11, 22), (24, 26), (15, 5)]:
        d.point((ox(2) + px_, py_), fill=DIRT_L)
        d.point((ox(2) + px_ + 1, py_), fill=DIRT_L)
        d.point((ox(2) + px_, py_ - 1), fill=DIRT_L)
        d.point((ox(2) + px_ + 1, py_ + 1), fill=DIRT_D)
        d.point((ox(2) + px_, py_ + 1), fill=DIRT_D)

    # 3 water: ripple rows + sparkles
    d.rectangle((ox(3), 0, ox(3) + 31, 31), fill=WATER)
    for row_y in (4, 12, 20, 28):
        phase = (row_y // 8) % 2
        for sx in range(0, 32, 8):
            x0 = ox(3) + (sx + phase * 4) % 32
            for k in range(4):
                _px(img, x0 + k, row_y, WATER_L)
                _px(img, x0 + k, row_y + 1, WATER)
    for _ in range(6):
        sx, sy = rng.randrange(32), rng.randrange(32)
        d.point((ox(3) + sx, sy), fill=WATER_D)
    for sx, sy in [(5, 7), (21, 15), (13, 26)]:
        d.point((ox(3) + sx, sy), fill=WATER_LL)
        d.point((ox(3) + sx + 1, sy), fill=WATER_L)

    # 4 stone floor: paving slabs
    d.rectangle((ox(4), 0, ox(4) + 31, 31), fill=STONE)
    for gy in range(0, 32, 16):
        for gx in range(0, 32, 16):
            d.rectangle((ox(4) + gx + 1, gy + 1, ox(4) + gx + 14, gy + 14), fill=STONE)
            d.line((ox(4) + gx + 1, gy + 1, ox(4) + gx + 14, gy + 1), fill=STONE_L)
            d.line((ox(4) + gx + 1, gy + 1, ox(4) + gx + 1, gy + 14), fill=STONE_L)
            d.line((ox(4) + gx + 1, gy + 15, ox(4) + gx + 15, gy + 15), fill=STONE_DD)
            d.line((ox(4) + gx + 15, gy + 1, ox(4) + gx + 15, gy + 15), fill=STONE_DD)
    for _ in range(12):
        d.point((ox(4) + rng.randrange(32), rng.randrange(32)), fill=STONE_D)

    # 5 brick wall: coursed bricks with bevels
    d.rectangle((ox(5), 0, ox(5) + 31, 31), fill=BRICK_M)
    for row in range(4):
        y0 = row * 8
        off = 0 if row % 2 == 0 else 8
        for bx in range(-8, 32, 16):
            x0 = bx + off
            # clip manually
            xa, xb = max(0, x0), min(31, x0 + 15)
            if xb <= xa:
                continue
            shade = _shade(BRICK, rng.uniform(0.92, 1.08))
            d.rectangle((ox(5) + xa, y0 + 1, ox(5) + xb, y0 + 6), fill=shade)
            d.line((ox(5) + xa, y0 + 1, ox(5) + xb, y0 + 1), fill=BRICK_L)
            d.line((ox(5) + xa, y0 + 6, ox(5) + xb, y0 + 6), fill=BRICK_D)

    # 6 dungeon floor: cracked flagstones
    d.rectangle((ox(6), 0, ox(6) + 31, 31), fill=DFLOOR)
    for gx in (0, 16):
        d.line((ox(6) + gx, 0, ox(6) + gx, 31), fill=DFLOOR_D)
    for gy in (0, 16):
        d.line((ox(6), gy, ox(6) + 31, gy), fill=DFLOOR_D)
    _speckle(d, ox(6), 0, rng, 22, [DFLOOR_D, DFLOOR_L])
    d.line((ox(6) + 7, 5, ox(6) + 11, 9), fill=DFLOOR_D)
    d.line((ox(6) + 11, 9, ox(6) + 9, 13), fill=DFLOOR_D)
    d.line((ox(6) + 23, 22, ox(6) + 27, 26), fill=DFLOOR_D)

    # 7 dungeon wall: heavy beveled blocks
    d.rectangle((ox(7), 0, ox(7) + 31, 31), fill=DWALL_D)
    for row, (y0, y1) in enumerate([(0, 9), (10, 20), (21, 31)]):
        off = 0 if row % 2 == 0 else 10
        for bx in range(-10, 32, 20):
            x0 = bx + off
            x1 = x0 + 19
            xa, xb = max(0, x0), min(31, x1)
            if xb <= xa:
                continue
            fillc = _shade(DWALL, 0.94 + 0.1 * ((row + bx) % 3) / 2.0)
            d.rectangle((ox(7) + xa, y0, ox(7) + xb, y1), fill=fillc)
            d.line((ox(7) + xa, y0, ox(7) + xb, y0), fill=DWALL_L)
            d.line((ox(7) + xa, y0, ox(7) + xa, y1), fill=DWALL_L)
            d.line((ox(7) + xa, y1, ox(7) + xb, y1), fill=DWALL_M)
            d.line((ox(7) + xb, y0, ox(7) + xb, y1), fill=DWALL_M)
    for _ in range(10):
        d.point((ox(7) + rng.randrange(32), rng.randrange(32)), fill=DWALL_M)
    return img


# ── hero sheet (4 cols: idle, walk1, walk2, attack × 4 facings) ────────────

def _draw_hero(sh: Image.Image, ox: int, oy: int, facing: str, col: int) -> None:
    d = ImageDraw.Draw(sh)
    body = (240, 240, 240, 255)      # tinted by player colour via modulate
    body_s = (196, 196, 196, 255)
    skin = (255, 217, 179, 255)
    skin_s = (224, 180, 140, 255)
    hair = (150, 96, 48, 255)
    hair_d = (108, 66, 30, 255)
    boots = (86, 62, 44, 255)
    belt = (70, 52, 34, 255)
    gold = (236, 200, 90, 255)
    steel = (226, 232, 240, 255)
    steel_d = (150, 160, 176, 255)
    slash = (210, 240, 255, 255)

    bob = 1 if col == 1 else 0
    atk = col == 3
    # boots: alternate lifted foot on walk frames
    l_lift = -1 if col == 1 else 0
    r_lift = -1 if col == 2 else 0
    if facing in ("left", "right"):
        # side view: one boot forward / one back, shifted by swing
        fwd, back = (1, -1) if facing == "right" else (-1, 1)
        if col == 1:
            bx1, bx2 = 15 + fwd * 2, 14 + back * 2
        elif col == 2:
            bx1, bx2 = 15 + back * 2, 14 + fwd * 2
        else:
            bx1, bx2 = 15, 13
        d.rectangle((ox + bx1 - 2, oy + 25, ox + bx1 + 1, oy + 29), fill=OUTLINE)
        d.rectangle((ox + bx2 - 2, oy + 25, ox + bx2 + 1, oy + 29), fill=OUTLINE)
        d.rectangle((ox + bx1 - 1, oy + 25, ox + bx1, oy + 28), fill=boots)
        d.rectangle((ox + bx2 - 1, oy + 25, ox + bx2, oy + 28), fill=boots)
    else:
        d.rectangle((ox + 10, oy + 25 + l_lift, ox + 14, oy + 29 + l_lift), fill=OUTLINE)
        d.rectangle((ox + 17, oy + 25 + r_lift, ox + 21, oy + 29 + r_lift), fill=OUTLINE)
        d.rectangle((ox + 11, oy + 26 + l_lift, ox + 13, oy + 28 + l_lift), fill=boots)
        d.rectangle((ox + 18, oy + 26 + r_lift, ox + 20, oy + 28 + r_lift), fill=boots)

    # tunic (outline shape then fill) with bob + attack lean
    lean = 0
    if atk:
        lean = {"left": -1, "right": 1}.get(facing, 0)
    bx0 = ox + 8 + lean
    by0 = oy + 13 + bob
    d.rounded_rectangle((bx0, by0, bx0 + 15, by0 + 13), radius=4, fill=OUTLINE)
    d.rounded_rectangle((bx0 + 1, by0 + 1, bx0 + 14, by0 + 12), radius=3, fill=body)
    # tunic shading + belt + buckle
    d.line((bx0 + 1, by0 + 9, bx0 + 14, by0 + 9), fill=belt)
    d.point((bx0 + 7, by0 + 9), fill=gold)
    d.point((bx0 + 8, by0 + 9), fill=gold)
    d.line((bx0 + 3, by0 + 12, bx0 + 12, by0 + 12), fill=body_s)
    d.line((bx0 + 1, by0 + 2, bx0 + 1, by0 + 8), fill=body_s)

    # arms
    if facing in ("left", "right"):
        ax = bx0 + (12 if facing == "right" else 1)
        d.rectangle((ax, by0 + 3, ax + 2, by0 + 8), fill=OUTLINE)
        d.rectangle((ax + 1, by0 + 4, ax + 1, by0 + 7), fill=body)
        _px(sh, ax + 1, by0 + 8, skin)
    else:
        for ax in (bx0 - 2, bx0 + 15):
            d.rectangle((ax, by0 + 3, ax + 2, by0 + 8), fill=OUTLINE)
            d.rectangle((ax + 1, by0 + 4, ax + 1, by0 + 7), fill=body)
            _px(sh, ax + 1, by0 + 8, skin)

    # head
    hx = ox + 8 + (lean if facing in ("left", "right") else 0)
    hy = oy + 4 + bob
    d.rounded_rectangle((hx, hy, hx + 15, hy + 12), radius=5, fill=OUTLINE)
    if facing == "up":
        d.rounded_rectangle((hx + 1, hy + 1, hx + 14, hy + 11), radius=4, fill=hair)
        d.line((hx + 3, hy + 3, hx + 12, hy + 3), fill=hair_d)
        d.line((hx + 2, hy + 8, hx + 13, hy + 8), fill=hair_d)
        _px(sh, hx + 6, hy + 6, hair); _px(sh, hx + 9, hy + 6, hair)
    else:
        d.rounded_rectangle((hx + 1, hy + 1, hx + 14, hy + 11), radius=4, fill=skin)
        # hair cap on top
        d.rectangle((hx + 2, hy + 1, hx + 13, hy + 4), fill=hair)
        d.line((hx + 2, hy + 5, hx + 4, hy + 5), fill=hair)
        d.line((hx + 11, hy + 5, hx + 13, hy + 5), fill=hair)
        _px(sh, hx + 3, hy + 2, hair_d); _px(sh, hx + 9, hy + 2, hair_d); _px(sh, hx + 12, hy + 3, hair_d)
        if facing == "down":
            _px(sh, hx + 5, hy + 7, OUTLINE); _px(sh, hx + 10, hy + 7, OUTLINE)
            _px(sh, hx + 5, hy + 6, (255, 255, 255, 255)); _px(sh, hx + 10, hy + 6, (255, 255, 255, 255))
            d.point((hx + 7, hy + 9), fill=skin_s)
        elif facing == "left":
            _px(sh, hx + 4, hy + 7, OUTLINE); _px(sh, hx + 8, hy + 7, OUTLINE)
            _px(sh, hx + 4, hy + 6, (255, 255, 255, 255))
            d.line((hx + 5, hy + 10, hx + 7, hy + 10), fill=skin_s)
        else:
            _px(sh, hx + 7, hy + 7, OUTLINE); _px(sh, hx + 11, hy + 7, OUTLINE)
            _px(sh, hx + 7, hy + 6, (255, 255, 255, 255))
            d.line((hx + 9, hy + 10, hx + 11, hy + 10), fill=skin_s)

    # shield (left hand) on idle/walk: small round buckler
    if facing in ("down", "right") and not atk:
        sx = ox + 4 if facing == "down" else ox + 4
        sy = oy + 16 + bob
        d.ellipse((sx, sy, sx + 6, sy + 6), fill=OUTLINE)
        d.ellipse((sx + 1, sy + 1, sx + 5, sy + 5), fill=steel_d)
        d.point((sx + 3, sy + 3), fill=gold)

    # sword during attack
    if atk:
        hilt = steel_d
        if facing == "down":
            d.rectangle((ox + 14, oy + 25, ox + 17, oy + 31), fill=OUTLINE)
            d.rectangle((ox + 15, oy + 26, ox + 16, oy + 31), fill=steel)
            d.rectangle((ox + 12, oy + 26, ox + 19, oy + 27), fill=hilt)
            for sx2 in (9, 22):
                d.point((ox + sx2, oy + 29), fill=slash)
        elif facing == "up":
            d.rectangle((ox + 14, oy + 0, ox + 17, oy + 8), fill=OUTLINE)
            d.rectangle((ox + 15, oy + 1, ox + 16, oy + 7), fill=steel)
            d.rectangle((ox + 12, oy + 8, ox + 19, oy + 9), fill=hilt)
            for sx2 in (10, 21):
                d.point((ox + sx2, oy + 2), fill=slash)
        elif facing == "left":
            d.rectangle((ox + 0, oy + 16, ox + 9, oy + 19), fill=OUTLINE)
            d.rectangle((ox + 1, oy + 17, ox + 8, oy + 18), fill=steel)
            d.rectangle((ox + 9, oy + 14, ox + 10, oy + 21), fill=hilt)
            d.point((ox + 3, oy + 12), fill=slash); d.point((ox + 4, oy + 23), fill=slash)
        else:
            d.rectangle((ox + 22, oy + 16, ox + 31, oy + 19), fill=OUTLINE)
            d.rectangle((ox + 23, oy + 17, ox + 30, oy + 18), fill=steel)
            d.rectangle((ox + 21, oy + 14, ox + 22, oy + 21), fill=hilt)
            d.point((ox + 28, oy + 12), fill=slash); d.point((ox + 27, oy + 23), fill=slash)


def _hero_sheet() -> Image.Image:
    sh = Image.new("RGBA", (TILE * 4, TILE * 4), (0, 0, 0, 0))
    for row, facing in enumerate(("down", "left", "right", "up")):
        for col in range(4):
            _draw_hero(sh, col * TILE, row * TILE, facing, col)
    return sh


# ── enemies (64×32, 2 frames) ──────────────────────────────────────────────

def _slime_sheet() -> Image.Image:
    sh = Image.new("RGBA", (TILE * 2, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    out = (24, 58, 22, 255)
    mid = (98, 184, 70, 255)
    lite = (140, 216, 104, 255)
    dark = (66, 140, 54, 255)
    for i in range(2):
        ox = i * TILE
        top = 11 if i == 0 else 14
        bot = 26 if i == 0 else 25
        x0, x1 = (5, 26) if i == 0 else (4, 27)
        d.ellipse((ox + x0, top, ox + x1, bot), fill=out)
        d.ellipse((ox + x0 + 1, top + 1, ox + x1 - 1, bot - 1), fill=mid)
        d.ellipse((ox + x0 + 3, top + 2, ox + x0 + 12, top + 9), fill=lite)
        d.ellipse((ox + x0 + 2, bot - 6, ox + x1 - 3, bot - 1), fill=dark)
        # gloss + face
        d.ellipse((ox + 9, top + 3, ox + 12, top + 5), fill=(236, 255, 230, 255))
        ey = top + 8
        for ex in (11, 19):
            d.rectangle((ox + ex, ey, ox + ex + 2, ey + 2), fill=(250, 250, 250, 255))
            d.rectangle((ox + ex + (0 if ex < 15 else 1), ey + (1 if i == 0 else 0), ox + ex + 1 + (0 if ex < 15 else 1), ey + 2), fill=OUTLINE)
        d.line((ox + 14, ey + 6, ox + 17, ey + 6), fill=dark)
    return sh


def _skeleton_sheet() -> Image.Image:
    sh = Image.new("RGBA", (TILE * 2, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    out = (52, 46, 40, 255)
    bone = (234, 230, 214, 255)
    bone_d = (186, 180, 160, 255)
    glow = (255, 120, 90, 255)
    for i in range(2):
        ox = i * TILE
        bob = 0 if i == 0 else 1
        # legs
        d.line((ox + 13, 21 + bob, ox + 11, 28), fill=out, width=3)
        d.line((ox + 18, 21 + bob, ox + 20, 28), fill=out, width=3)
        d.line((ox + 13, 21 + bob, ox + 11, 28), fill=bone, width=1)
        d.line((ox + 18, 21 + bob, ox + 20, 28), fill=bone, width=1)
        # ribcage
        d.rounded_rectangle((ox + 9, 15 + bob, ox + 22, 24 + bob), radius=3, fill=out)
        d.rounded_rectangle((ox + 10, 16 + bob, ox + 21, 23 + bob), radius=2, fill=bone)
        for ry in (18, 20, 22):
            d.line((ox + 11, ry + bob, ox + 20, ry + bob), fill=bone_d)
        # arms
        d.line((ox + 8, 16 + bob, ox + 5, 22 + bob), fill=out, width=3)
        d.line((ox + 8, 16 + bob, ox + 5, 21 + bob), fill=bone, width=1)
        d.line((ox + 23, 16 + bob, ox + (25 if i == 0 else 27), 17 + bob), fill=out, width=3)
        d.line((ox + 23, 16 + bob, ox + (25 if i == 0 else 27), 17 + bob), fill=bone, width=1)
        # skull
        d.ellipse((ox + 8, 5 + bob, ox + 23, 18 + bob), fill=out)
        d.ellipse((ox + 9, 6 + bob, ox + 22, 17 + bob), fill=bone)
        d.rectangle((ox + 12, 15 + bob, ox + 19, 18 + bob), fill=bone)
        for jx in (13, 15, 17):
            d.line((ox + jx, 16 + bob, ox + jx, 18 + bob), fill=bone_d)
        # eyes: sockets with ember glow
        d.rectangle((ox + 11, 10 + bob, ox + 14, 13 + bob), fill=out)
        d.rectangle((ox + 17, 10 + bob, ox + 20, 13 + bob), fill=out)
        d.point((ox + 12, 11 + bob), fill=glow); d.point((ox + 19, 11 + bob), fill=glow)
        d.line((ox + 15, 14 + bob, ox + 15, 16 + bob), fill=out)
    return sh


def _pig_sheet() -> Image.Image:
    sh = Image.new("RGBA", (TILE * 2, TILE), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    out = (106, 62, 72, 255)
    body = (246, 178, 190, 255)
    body_d = (214, 142, 156, 255)
    lite = (255, 210, 218, 255)
    for i in range(2):
        ox = i * TILE
        bob = 0 if i == 0 else 1
        # legs alternate
        legs = [7, 12, 18, 23]
        for k, lx in enumerate(legs):
            ly = 24 + (1 if (k + i) % 2 == 0 else 0)
            d.rectangle((ox + lx, ly, ox + lx + 2, 28), fill=out)
            d.rectangle((ox + lx, ly, ox + lx + 1, 27), fill=body_d)
        # body + head
        d.ellipse((ox + 4, 11 + bob, ox + 24, 25 + bob), fill=out)
        d.ellipse((ox + 5, 12 + bob, ox + 23, 24 + bob), fill=body)
        d.ellipse((ox + 8, 13 + bob, ox + 16, 19 + bob), fill=lite)
        d.ellipse((ox + 19, 10 + bob, ox + 28, 19 + bob), fill=out)
        d.ellipse((ox + 20, 11 + bob, ox + 27, 18 + bob), fill=body)
        # ear + snout
        d.polygon([(ox + 21, 11 + bob), (ox + 22, 7 + bob), (ox + 24, 11 + bob)], fill=out)
        d.ellipse((ox + 24, 13 + bob, ox + 30, 17 + bob), fill=body_d, outline=out)
        d.point((ox + 26, 15 + bob), fill=out); d.point((ox + 28, 15 + bob), fill=out)
        d.point((ox + 23, 13 + bob), fill=OUTLINE)
        # tail curl
        d.arc((ox + 0, 13 + bob, ox + 6, 19 + bob), 300, 120, fill=out, width=2)
        # belly line
        d.line((ox + 10, 21 + bob, ox + 18, 21 + bob), fill=body_d)
    return sh


# ── hearts ─────────────────────────────────────────────────────────────────

def _heart(fill_ratio: float) -> Image.Image:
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
    hilite = (255, 168, 170, 255)
    empty = (64, 52, 56, 255)
    empty_l = (84, 70, 74, 255)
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
    # gloss
    for gx, gy in [(4, 4), (5, 4), (4, 5)]:
        c = hilite if fill_ratio > 0.4 else empty_l
        img.putpixel((gx, gy), c)
    return img


# ── world props ────────────────────────────────────────────────────────────

def _frame_tex(name: str, frames: int, draw_fn, frame_h: int = 32, frame_w: int = 32) -> Image.Image:
    sh = Image.new("RGBA", (frame_w * frames, frame_h), (0, 0, 0, 0))
    for i in range(frames):
        draw_fn(sh, i * frame_w, i)
    return sh


def _world_basic(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)

    # gate 32x32: iron-banded wooden gate (closed frame; hidden while open)
    g = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    wood, wood_l, wood_d = (138, 92, 48, 255), (170, 118, 66, 255), (96, 62, 32, 255)
    iron, iron_l, iron_d = (150, 156, 168, 255), (198, 204, 216, 255), (84, 88, 98, 255)
    d.rectangle((0, 0, 31, 31), fill=(40, 30, 22, 255))
    for x in (2, 8, 14, 20, 26):
        d.rectangle((x, 1, x + 3, 30), fill=wood)
        d.line((x, 2, x, 29), fill=wood_l)
        d.line((x + 3, 2, x + 3, 29), fill=wood_d)
    for band_y in (6, 22):
        d.rectangle((0, band_y, 31, band_y + 3), fill=iron)
        d.line((0, band_y, 31, band_y), fill=iron_l)
        d.line((0, band_y + 3, 31, band_y + 3), fill=iron_d)
        for rx in (2, 9, 16, 23):
            d.point((rx, band_y + 1), fill=iron_d)
            d.point((rx + 1, band_y + 2), fill=iron_l)
    d.rectangle((0, 0, 31, 31), outline=(24, 18, 14, 255))
    g.save(out_dir / "gate.png")

    # pressure plate 64x32: [0] up, [1] pressed (ember glow)
    def plate(sh, ox, i):
        d = ImageDraw.Draw(sh)
        d.ellipse((ox + 3, 8, ox + 28, 28), fill=OUTLINE)
        d.ellipse((ox + 4, 9, ox + 27, 27), fill=(104, 98, 92, 255))
        d.ellipse((ox + 4, 9, ox + 27, 15), outline=(150, 144, 136, 255))
        if i == 0:
            d.ellipse((ox + 8, 11, ox + 23, 24), fill=(166, 158, 146, 255), outline=(70, 64, 58, 255))
            d.polygon([(ox + 15, 14), (ox + 19, 18), (ox + 15, 22), (ox + 11, 18)], fill=(120, 112, 104, 255))
        else:
            d.ellipse((ox + 8, 13, ox + 23, 25), fill=(96, 70, 52, 255), outline=(52, 34, 22, 255))
            d.polygon([(ox + 15, 15), (ox + 19, 19), (ox + 15, 23), (ox + 11, 19)], fill=(255, 170, 70, 255))
            d.polygon([(ox + 15, 17), (ox + 17, 19), (ox + 15, 21), (ox + 13, 19)], fill=(255, 232, 150, 255))
    _frame_tex("plate", 2, plate).save(out_dir / "plate.png")

    # shrine 32x32: pedestal + layered ember flame
    s = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(s)
    d.rectangle((7, 21, 24, 29), fill=OUTLINE)
    d.rectangle((8, 22, 23, 28), fill=(120, 112, 104, 255))
    d.line((8, 22, 23, 22), fill=(160, 152, 142, 255))
    d.rectangle((10, 15, 21, 21), fill=OUTLINE)
    d.rectangle((11, 16, 20, 20), fill=(144, 136, 126, 255))
    d.rectangle((11, 16, 20, 17), fill=(178, 170, 158, 255))
    d.polygon([(16, 1), (22, 11), (16, 16), (10, 11)], fill=OUTLINE)
    d.polygon([(16, 3), (21, 11), (16, 15), (11, 11)], fill=(255, 122, 48, 255))
    d.polygon([(16, 6), (19, 11), (16, 14), (13, 11)], fill=(255, 196, 76, 255))
    d.polygon([(16, 9), (17.8, 11.5), (16, 13.4), (14.2, 11.5)], fill=(255, 246, 200, 255))
    _px(s, 7, 4, (255, 170, 70, 255)); _px(s, 25, 7, (255, 200, 96, 255))
    s.save(out_dir / "shrine.png")

    # ping marker 16x16: "!" with glow
    pm = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(pm)
    d.rectangle((5, 0, 10, 10), fill=OUTLINE)
    d.rectangle((6, 1, 9, 9), fill=(255, 224, 102, 255))
    d.rectangle((6, 1, 6, 8), fill=(255, 246, 190, 255))
    d.rectangle((5, 11, 10, 15), fill=OUTLINE)
    d.rectangle((6, 12, 9, 14), fill=(255, 224, 102, 255))
    d.point((4, 2), fill=(255, 190, 90, 255)); d.point((11, 6), fill=(255, 190, 90, 255))
    pm.save(out_dir / "ping.png")


def _world_m4(world_dir: Path, fx_dir: Path, en_dir: Path) -> None:
    fx_dir.mkdir(parents=True, exist_ok=True)

    # door: stone arch with a carved ember rune
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 30, 31), fill=OUTLINE)
    d.rectangle((2, 2, 29, 31), fill=(126, 118, 108, 255))
    d.line((2, 2, 29, 2), fill=(166, 158, 146, 255))
    for sx in (2, 26):
        d.line((sx, 3, sx, 30), fill=(96, 90, 82, 255))
    d.rectangle((6, 7, 25, 31), fill=OUTLINE)
    d.rectangle((7, 8, 24, 31), fill=(12, 10, 14, 255))
    d.rectangle((7, 24, 24, 31), fill=(20, 16, 20, 255))
    # keystone rune
    d.polygon([(16, 2), (20, 5), (16, 8), (12, 5)], fill=(255, 150, 60, 255))
    d.polygon([(16, 4), (18, 5), (16, 6.6), (14, 5)], fill=(255, 226, 140, 255))
    d.rectangle((0, 30, 31, 31), fill=(44, 38, 34, 255))
    im.save(world_dir / "door.png")

    # chest 64x32: [0] closed, [1] open with gold shine
    def chest(sh, ox, i):
        d = ImageDraw.Draw(sh)
        wood, wood_l, wood_d = (146, 98, 52, 255), (182, 130, 72, 255), (96, 62, 32, 255)
        gold, gold_l = (232, 190, 78, 255), (255, 232, 140, 255)
        if i == 0:
            d.rectangle((4, 13, 27, 28), fill=OUTLINE)
            d.rectangle((5, 14, 26, 27), fill=wood)
            d.line((5, 26, 26, 26), fill=wood_d)
            d.rectangle((4, 6, 27, 15), fill=OUTLINE)
            d.rectangle((5, 7, 26, 14), fill=wood_l)
            d.line((5, 7, 26, 7), fill=(208, 156, 96, 255))
            d.rectangle((13, 7, 18, 20), fill=gold)
            d.rectangle((15, 12, 16, 15), fill=OUTLINE)
            d.point((13, 8), fill=gold_l); d.point((18, 8), fill=gold_l)
            d.line((5, 18, 26, 18), fill=wood_d)
        else:
            d.rectangle((4, 6, 27, 11), fill=OUTLINE)
            d.rectangle((5, 7, 26, 10), fill=wood_l)
            d.rectangle((4, 13, 27, 28), fill=OUTLINE)
            d.rectangle((5, 14, 26, 27), fill=wood)
            d.rectangle((8, 12, 23, 17), fill=(255, 232, 140, 255))
            d.rectangle((10, 13, 21, 15), fill=(255, 250, 220, 255))
            for rx, ry in [(3, 9), (28, 8), (2, 16), (29, 16), (15, 3)]:
                d.point((ox + rx, ry), fill=gold_l)
    _frame_tex("chest", 2, chest).save(world_dir / "chest.png")

    # cracked_wall 32x32: fractured rock with moss
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((1, 1, 30, 30), fill=OUTLINE)
    d.rectangle((2, 2, 29, 29), fill=(124, 112, 100, 255))
    d.polygon([(2, 2), (29, 2), (29, 8), (2, 10)], fill=(146, 134, 120, 255))
    d.polygon([(2, 22), (29, 20), (29, 29), (2, 29)], fill=(98, 88, 78, 255))
    crack = (40, 34, 28, 255)
    d.line((10, 3, 14, 12), fill=crack, width=2)
    d.line((14, 12, 8, 19), fill=crack, width=2)
    d.line((14, 12, 22, 16), fill=crack, width=2)
    d.line((22, 16, 19, 27), fill=crack, width=2)
    d.line((8, 19, 15, 25), fill=crack)
    d.line((15, 25, 22, 24), fill=crack)
    d.line((11, 4, 15, 12), fill=(170, 158, 142, 255))
    for mx, my in [(3, 3), (4, 3), (5, 3), (4, 4), (26, 4), (27, 5), (6, 28), (7, 28)]:
        d.point((mx, my), fill=(96, 150, 82, 255))
    im.save(world_dir / "cracked_wall.png")

    # crystal switch 64x32: [0] dim, [1] lit
    def crystal(sh, ox, i):
        d = ImageDraw.Draw(sh)
        c_l, c_m, c_d, c_e = ((118, 148, 190, 255), (78, 100, 136, 255), (46, 60, 86, 255), (30, 38, 56, 255)) if i == 0 else \
                            ((214, 250, 255, 255), (120, 226, 255, 255), (58, 158, 220, 255), (24, 86, 150, 255))
        pts = [(ox + 16, 2), (ox + 25, 14), (ox + 16, 30), (ox + 7, 14)]
        d.polygon([(ox + 16, 1), (ox + 26, 14), (ox + 16, 31), (ox + 6, 14)], fill=OUTLINE)
        d.polygon(pts, fill=c_m)
        # facets: left light, right dark, top highlight
        d.polygon([(ox + 16, 3), (ox + 24, 14), (ox + 16, 29)], fill=c_d)
        d.polygon([(ox + 16, 3), (ox + 8, 14), (ox + 16, 29)], fill=c_l)
        d.polygon([(ox + 16, 3), (ox + 8, 14), (ox + 16, 12), (ox + 24, 14)], fill=c_m)
        d.line((ox + 16, 4, ox + 16, 28), fill=c_m)
        d.polygon([(ox + 13, 8), (ox + 16, 5), (ox + 16, 14), (ox + 12, 12)], fill=(250, 250, 255, 255) if i == 1 else (150, 176, 210, 255))
        if i == 1:
            for sx, sy in [(4, 6), (27, 9), (5, 23), (26, 24), (16, 0)]:
                d.point((ox + sx, sy), fill=(214, 250, 255, 255))
            d.point((ox + 3, 10), fill=(160, 226, 255, 255)); d.point((ox + 28, 19), fill=(160, 226, 255, 255))
    _frame_tex("crystal", 2, crystal).save(world_dir / "crystal.png")

    # hook target 64x32: [0] iron ring, [1] hooked (lit + claw)
    def hook(sh, ox, i):
        d = ImageDraw.Draw(sh)
        col = (156, 138, 106, 255) if i == 0 else (255, 214, 96, 255)
        col_l = (200, 184, 150, 255) if i == 0 else (255, 244, 180, 255)
        dark = (60, 50, 36, 255)
        d.ellipse((ox + 5, 4, ox + 26, 27), fill=OUTLINE)
        d.ellipse((ox + 7, 6, ox + 24, 25), outline=col, width=3)
        d.arc((ox + 7, 6, ox + 24, 25), 180, 300, fill=col_l, width=1)
        d.ellipse((ox + 12, 11, ox + 19, 18), fill=col, outline=dark)
        for rx, ry in [(9, 8), (22, 8), (9, 22), (22, 22)]:
            d.point((ox + rx, ry), fill=col_l)
        if i == 1:
            # hooked claw in the centre
            d.line((ox + 15, 10, ox + 15, 15), fill=dark, width=3)
            d.line((ox + 15, 15, ox + 19, 17), fill=dark, width=2)
            for sx, sy in [(4, 3), (28, 5), (3, 26), (27, 24)]:
                d.point((ox + sx, sy), fill=(255, 240, 170, 255))
    _frame_tex("hook_target", 2, hook).save(world_dir / "hook_target.png")

    # bush 32x32: three leaf clusters + berries
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    out = (22, 52, 24, 255)
    g1, g2, g3 = (58, 118, 56, 255), (78, 148, 70, 255), (112, 184, 94, 255)
    d.ellipse((1, 9, 30, 30), fill=out)
    d.ellipse((2, 10, 29, 29), fill=g1)
    d.ellipse((5, 5, 26, 22), fill=out)
    d.ellipse((6, 6, 25, 21), fill=g2)
    d.ellipse((14, 8, 27, 19), fill=out)
    d.ellipse((15, 9, 26, 18), fill=g2)
    for hx, hy in [(10, 9), (12, 11), (18, 11), (21, 13), (8, 16), (16, 17), (23, 21), (12, 22)]:
        d.point((hx, hy), fill=g3)
        d.point((hx + 1, hy), fill=g3)
    for bx, by in [(11, 15), (20, 22), (25, 17)]:
        d.point((bx, by), fill=(220, 70, 80, 255))
    im.save(world_dir / "bush.png")

    # npc 32x32: the Elder — robe, beard, wide hat, glowing staff
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    robe, robe_l, robe_d = (112, 96, 168, 255), (146, 128, 200, 255), (74, 62, 118, 255)
    d.polygon([(16, 4), (27, 30), (5, 30)], fill=OUTLINE)
    d.polygon([(16, 6), (25, 29), (7, 29)], fill=robe)
    d.line((13, 10, 10, 28), fill=robe_l)
    d.line((19, 10, 22, 28), fill=robe_d)
    d.line((7, 29, 25, 29), fill=robe_d)
    # face + beard
    d.ellipse((11, 7, 21, 17), fill=OUTLINE)
    d.ellipse((12, 8, 20, 16), fill=(255, 217, 179, 255))
    d.polygon([(11, 14), (21, 14), (16, 23)], fill=(240, 240, 236, 255))
    d.line((12, 14, 20, 14), fill=(200, 200, 196, 255))
    d.point((14, 11), fill=OUTLINE); d.point((18, 11), fill=OUTLINE)
    # hat
    d.polygon([(16, 0), (23, 8), (9, 8)], fill=OUTLINE)
    d.polygon([(16, 2), (21, 7), (11, 7)], fill=robe_l)
    d.line((8, 8, 24, 8), fill=OUTLINE)
    # staff with ember tip
    d.rectangle((24, 8, 26, 30), fill=OUTLINE)
    d.rectangle((25, 9, 25, 29), fill=(126, 92, 50, 255))
    d.ellipse((23, 4, 28, 9), fill=(255, 150, 60, 255), outline=OUTLINE)
    d.point((25, 6), fill=(255, 240, 180, 255))
    im.save(world_dir / "npc.png")

    # cage 64x32: [0] closed (bars), [1] open (bent bars / empty)
    def cage(sh, ox, i):
        d = ImageDraw.Draw(sh)
        d.rectangle((3, 26, 28, 30), fill=OUTLINE)
        d.rectangle((4, 27, 27, 29), fill=(96, 90, 84, 255))
        d.line((4, 27, 27, 27), fill=(140, 132, 124, 255))
        bar, bar_l, bar_d = (150, 156, 170, 255), (212, 218, 230, 255), (92, 98, 112, 255)
        if i == 0:
            for bx in (5, 10, 16, 21, 26):
                d.rectangle((ox + bx, 5, ox + bx + 1, 27), fill=OUTLINE)
                d.line((ox + bx, 6, ox + bx, 26), fill=bar)
                d.line((ox + bx + 1, 6, ox + bx + 1, 26), fill=bar_d)
            d.rectangle((ox + 4, 4, ox + 28, 6), fill=OUTLINE)
            d.line((ox + 5, 5, ox + 27, 5), fill=bar_l)
            # dragon behind the bars
            d.ellipse((ox + 11, 12, ox + 22, 25), fill=(255, 138, 60, 255), outline=(112, 50, 18, 255))
            d.ellipse((ox + 12, 13, ox + 21, 21), fill=(255, 168, 92, 255))
            d.point((ox + 14, 16), fill=OUTLINE); d.point((ox + 19, 16), fill=OUTLINE)
            d.polygon([(ox + 12, 12), (ox + 10, 7), (ox + 15, 11)], fill=(255, 190, 110, 255))
            d.polygon([(ox + 21, 12), (ox + 23, 7), (ox + 18, 11)], fill=(255, 190, 110, 255))
        else:
            # open: frame, one bent bar leaning outside
            d.rectangle((ox + 4, 4, ox + 28, 6), fill=OUTLINE)
            d.line((ox + 5, 5, ox + 27, 5), fill=bar_l)
            d.line((ox + 5, 6, ox + 2, 24), fill=OUTLINE, width=3)
            d.line((ox + 5, 6, ox + 2, 24), fill=bar, width=1)
            d.line((ox + 26, 6, ox + 29, 24), fill=OUTLINE, width=3)
            d.line((ox + 26, 6, ox + 29, 24), fill=bar, width=1)
            # happy dragon sitting free
            d.ellipse((ox + 11, 13, ox + 22, 26), fill=(255, 138, 60, 255), outline=(112, 50, 18, 255))
            d.ellipse((ox + 13, 15, ox + 20, 22), fill=(255, 190, 120, 255))
            d.point((ox + 14, 16), fill=OUTLINE); d.point((ox + 19, 16), fill=OUTLINE)
            d.polygon([(ox + 12, 13), (ox + 10, 8), (ox + 15, 12)], fill=(255, 190, 110, 255))
            d.polygon([(ox + 21, 13), (ox + 23, 8), (ox + 18, 12)], fill=(255, 190, 110, 255))
    _frame_tex("cage", 2, cage).save(world_dir / "cage.png")

    # bridge plank tile 32x32
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 31, 31), fill=OUTLINE)
    d.rectangle((1, 1, 30, 30), fill=(152, 108, 62, 255))
    for py in (1, 9, 17, 25):
        d.rectangle((1, py, 30, py + 7), fill=(158, 114, 66, 255))
        d.line((1, py, 30, py), fill=(194, 146, 92, 255))
        d.line((1, py + 7, 30, py + 7), fill=(100, 70, 40, 255))
        d.point((4, py + 3), fill=(70, 48, 26, 255)); d.point((27, py + 4), fill=(70, 48, 26, 255))
    im.save(world_dir / "bridge.png")

    # projectiles (16x16)
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line((2, 8, 12, 8), fill=OUTLINE, width=3)
    d.line((2, 8, 12, 8), fill=(226, 214, 190, 255), width=1)
    d.polygon([(11, 4), (15, 8), (11, 12)], fill=(214, 224, 236, 255), outline=OUTLINE)
    d.line((2, 6, 4, 8), fill=(216, 72, 70, 255)); d.line((2, 10, 4, 8), fill=(216, 72, 70, 255))
    im.save(world_dir / "arrow.png")

    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((2, 4, 13, 15), fill=OUTLINE)
    d.ellipse((3, 5, 12, 14), fill=(38, 38, 44, 255))
    d.ellipse((5, 6, 8, 9), fill=(96, 100, 116, 255))
    d.rectangle((7, 2, 9, 5), fill=(120, 96, 60, 255), outline=OUTLINE)
    d.line((9, 2, 12, 0), fill=(200, 190, 170, 255))
    d.point((12, 0), fill=(255, 214, 96, 255)); d.point((13, 1), fill=(255, 150, 60, 255))
    im.save(world_dir / "bomb.png")

    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.arc((1, 2, 14, 13), 200, 100, fill=OUTLINE, width=5)
    d.arc((1, 2, 14, 13), 200, 100, fill=(214, 172, 92, 255), width=3)
    d.arc((2, 3, 13, 12), 210, 90, fill=(252, 226, 160, 255), width=1)
    im.save(world_dir / "boomerang.png")

    # skeleton + pig sheets are drawn by their own functions below
    _skeleton_sheet().save(en_dir / "skeleton.png")
    _pig_sheet().save(en_dir / "pig.png")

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
    out = (112, 50, 18, 255)
    o1, o2 = (255, 138, 60, 255), (255, 172, 94, 255)
    belly = (255, 214, 140, 255)
    wing = (214, 104, 44, 255)
    # tail + wing
    d.line((26, 22, 30, 26), fill=out, width=3)
    d.polygon([(7, 15), (1, 10), (5, 18)], fill=wing, outline=out)
    # body
    d.ellipse((7, 12, 25, 27), fill=out)
    d.ellipse((8, 13, 24, 26), fill=o1)
    d.ellipse((11, 18, 21, 26), fill=belly)
    # feet
    d.rectangle((11, 25, 14, 28), fill=out); d.rectangle((18, 25, 21, 28), fill=out)
    # head
    d.ellipse((9, 4, 24, 17), fill=out)
    d.ellipse((10, 5, 23, 16), fill=o2)
    # horns
    d.polygon([(11, 6), (9, 1), (14, 5)], fill=(255, 214, 150, 255), outline=out)
    d.polygon([(22, 6), (24, 1), (19, 5)], fill=(255, 214, 150, 255), outline=out)
    # snout + eyes
    d.ellipse((13, 11, 21, 16), fill=o1)
    d.point((14, 12), fill=out); d.point((19, 12), fill=out)
    d.point((15, 14), fill=(120, 56, 20, 255)); d.point((18, 14), fill=(120, 56, 20, 255))
    im.save(qdir / "baby-dragon.png")


# ── logo (title screen) ────────────────────────────────────────────────────

GLYPHS = {
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
}


def _logo() -> Image.Image:
    """'EMBER QUEST' pixel wordmark with an ember flame, ~470×72."""
    text = "EMBER QUEST"
    sc = 6
    gw, gh = 5 * sc, 7 * sc
    gap = 6
    space_w = 3 * sc
    flame_w = 44
    margin = 8
    width = margin + flame_w + 8 + sum((space_w if ch == " " else gw) + gap for ch in text) + margin
    height = gh + 16
    img = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def ember(y: int) -> tuple:
        t = y / max(1, height - 1)
        if t < 0.45:
            return _mix((255, 240, 150), (255, 176, 60), t / 0.45)
        return _mix((255, 176, 60), (214, 78, 34), (t - 0.45) / 0.55)

    # flame icon
    fx = margin
    base_y = height - 8
    def flame(cx: int, tip: int, bot: int, w: int, col: tuple) -> None:
        pts = [(cx, tip), (cx + w // 2, tip + (bot - tip) // 3), (cx + w // 3, bot - 2),
               (cx, bot), (cx - w // 3, bot - 2), (cx - w // 2, tip + (bot - tip) // 3)]
        d.polygon(pts, fill=col)
    flame(fx + flame_w // 2 + 2, 6, base_y, flame_w, OUTLINE)
    flame(fx + flame_w // 2 + 2, 8, base_y - 2, flame_w - 6, (255, 122, 48, 255))
    flame(fx + flame_w // 2 + 2, 18, base_y - 4, flame_w - 16, (255, 196, 76, 255))
    flame(fx + flame_w // 2 + 2, 26, base_y - 8, 10, (255, 246, 200, 255))
    d.line((fx + 2, base_y + 4, fx + flame_w - 2, base_y + 4), fill=(120, 60, 30, 255), width=3)

    # glyph mask first (so the outline can be stamped underneath)
    x0 = margin + flame_w + 8
    mask = Image.new("L", (width, height), 0)
    md = ImageDraw.Draw(mask)
    cx = x0
    for ch in text:
        if ch == " ":
            cx += space_w + gap
            continue
        g = GLYPHS[ch]
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == "#":
                    md.rectangle((cx + gx * sc, 8 + gy * sc, cx + gx * sc + sc - 1, 8 + gy * sc + sc - 1), fill=255)
        cx += gw + gap
    # shadow + outline from the mask
    for dx, dy, col in [(3, 3, (40, 14, 10, 220)), (1, 0, OUTLINE), (-1, 0, OUTLINE), (0, 1, OUTLINE), (0, -1, OUTLINE)]:
        layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
        layer.paste(Image.new("RGBA", (width, height), col), (0, 0), mask)
        img.alpha_composite(layer, (dx, dy))
    # ember gradient fill
    fill = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    fp = fill.load()
    for y in range(height):
        c = ember(y)
        for x in range(width):
            fp[x, y] = c
    img.paste(fill, (0, 0), mask)
    # top shine line on letters
    return img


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
    (en_dir / "skeleton.json").write_text(json.dumps({
        "frame_size": TILE, "columns": 2, "rows": 1, "frames": ["idle", "rattle"],
    }, indent=2) + "\n")
    (en_dir / "pig.json").write_text(json.dumps({
        "frame_size": TILE, "columns": 2, "rows": 1, "frames": ["idle", "trot"],
    }, indent=2) + "\n")

    hud_dir = ROOT / "assets" / "sprites" / "hud"
    hud_dir.mkdir(parents=True, exist_ok=True)
    _heart(1.0).save(hud_dir / "heart_full.png")
    _heart(0.5).save(hud_dir / "heart_half.png")
    _heart(0.0).save(hud_dir / "heart_empty.png")

    _world_basic(ROOT / "assets" / "sprites" / "world")
    _world_m4(ROOT / "assets" / "sprites" / "world", ROOT / "assets" / "sprites" / "fx",
              ROOT / "assets" / "sprites" / "enemies")

    logo_dir = ROOT / "assets" / "branding"
    logo_dir.mkdir(parents=True, exist_ok=True)
    _logo().save(logo_dir / "logo.png")

    print("art written:")
    for p in sorted(list(ts_dir.glob("*.png")) + list(hero_dir.glob("*.png")) + list(en_dir.glob("*.png")) +
                    list(hud_dir.glob("*.png")) + list((ROOT / "assets" / "sprites" / "world").glob("*.png")) +
                    list(logo_dir.glob("*.png"))):
        print(f"   {p.relative_to(ROOT)}  {Image.open(p).size}")


if __name__ == "__main__":
    main()
