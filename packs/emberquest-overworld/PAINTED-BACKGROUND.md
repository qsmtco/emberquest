# Painted overworld background

`overworld-background.png` is one finished 1536x1024 background image. Heroes, NPCs, enemies, and interactive sprites go on top.

Collision does **not** come from the picture. Add invisible Godot `StaticBody2D` / `CollisionPolygon2D` shapes over it using `overworld-collision.json`; `overworld-collision-overlay.jpg` shows those blocked areas in red. The bridge deck and dungeon doorway are intentionally left walkable. Use Y-sort by feet position for trees/cottage depth.

This is the pre-rendered-background approach: better-looking and simpler for one village clearing, harder to edit than tiles. Keep the Tiled layout as the blueprint if the world grows.
