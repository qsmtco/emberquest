# emberquest-overworld

Agent: read this whole file and implement it. Assets are in this zip.

## agent-prompt.txt

Integrate the attached EmberQuest overworld layout (overworld.tmj, 48x32, 16px grid) into the Godot project.

- Import overworld.tmj in Tiled/Godot with three layers: ground, collision, objects.
- Replace tileset-placeholder.png with our real tileset, mapping tile IDs: 1 grass, 2 grass variant, 3 path/bridge deck, 4 water, 5 sand bank, 6 stone/cliff, 7 flowers, 8 tall grass.
- Keep object names stable: cliff_dungeon_entrance, cottage, pond_bridge, elder_npc, hero_spawn, party_spawn_2/3/4, signposts.
- Collision: water, cottage, fences, trees, rocks, border block movement. Bridge deck, garden gate (x=10-11,y=16), paths, and dungeon mouth (x=23-24,y=4) must be walkable.
- Acceptance test: party spawns at the village crossing, can walk north into the dungeon entrance, west into the cottage garden through the gate, and south across the pond bridge to the south path without crossing water or fences. Screenshot the overworld and compare with overworld-preview.png before reporting done.

## painted-background-agent-prompt.txt

Use overworld-background.png as one painted background sprite for the EmberQuest village clearing. Do not rebuild it from tiles. Place hero/NPC/enemy sprites on top with Y-sort by feet position.

Add invisible collision from overworld-collision.json (1536x1024 pixel coordinates, origin top-left): StaticBody2D with CollisionPolygon2D for cliff/dungeon walls, cottage, pond left/right of bridge, and garden fences; circle shapes for tree trunks. Leave bridge deck and dungeon doorway walkable; doorway is an entrance trigger.

Acceptance test with screenshots/video: hero cannot walk through cottage, pond, fences, cliff, or tree trunks; hero can cross the bridge bank-to-bank, enter the garden opening, walk the paths to the dungeon doorway, and pass behind tree canopies correctly. Compare collision placement with overworld-collision-overlay.jpg and adjust polygons to the painted art if a shape is visibly off.

## README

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

