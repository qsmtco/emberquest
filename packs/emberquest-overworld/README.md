# EmberQuest overworld — first layout pass

48 x 32 tiles, 16 px grid. `overworld.tmj` is a Tiled JSON map with three layers:

- `ground` — tile IDs: 1 grass, 2 grass variant, 3 path/bridge deck, 4 water, 5 sand bank, 6 stone/cliff edge, 7 flowers, 8 tall grass.
- `collision` — 1 = blocked. Water, cottage, fences, trees, rocks, and map border block movement. Paths, the bridge deck, garden gate, and dungeon mouth are walkable.
- `objects` — named placements for the dungeon entrance, cottage, garden fences, bridge, Elder, four party spawns, signposts, trees, bushes, and rocks.

## What changed from the screenshot

- The pond is no longer a bare rectangle: sand banks edge the water and corners are cut.
- The bridge now connects the north bank to the south shore; its deck replaces water tiles so the party can actually cross.
- The two random fences became a cottage garden fence with a gate aligned to the cottage door and path.
- One path network ties it together: dungeon (north) -> village crossing -> cottage garden, and pond bridge -> south path -> main path.
- Party spawns sit at the village crossing near the Elder, facing the dungeon path.

## Agent integration notes

Replace `tileset-placeholder.png` with the real tileset (Retro Diffusion or a CC0 pack such as Ninja Adventure / Kenney Roguelike-RPG), keeping tile IDs 1-8 mapped to grass, grass variant, path, water, bank, stone, flowers, tall grass. Keep object names stable; quest plugins should reference `cliff_dungeon_entrance`, `elder_npc`, and the four `party_spawn_*` points by name. Do not scatter decorative sprites without a purpose: fences enclose, bridges connect banks, paths lead to doors.
