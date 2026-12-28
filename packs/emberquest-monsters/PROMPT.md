# emberquest-monsters

Agent: read this whole file and implement it. Assets are in this zip.

## agent-prompt.txt

Use the EmberQuest monster pack in emberquest-monsters.zip.

Sheets: skeleton.png, bat.png, mushroom.png, spider.png, ghost.png, goblin.png, mimic.png, stone-golem.png.
Each is transparent 1024x1024, 4x4 grid of 256x256 cells. Rows: down, up, left, right; 4 frames per row.

Slice in Godot (AnimatedSprite2D/SpriteFrames or AtlasTexture), nearest-neighbor, Y-sort by feet/base. Scale consistently with heroes and painted doors; stone golem larger as boss. Clean magenta fringe if present. Suggested placement: slime/pig/mushroom/goblin overworld; skeleton/bat/spider/ghost/mimic dungeon; golem as dungeon guardian/boss. Wire each as an enemy using existing enemy behavior/stats patterns; do not break quest object names or tests.

Acceptance: screenshots of overworld and dungeon rooms showing monsters animated in place, golem at larger boss scale, no magenta halos, existing quest/tests pass.

## README

# EmberQuest monster pack

Transparent 1024x1024 sprite sheets, 4x4 grid of 256x256 cells. Rows: down, up, left, right; 4 frames each.

Skeleton, bat, mushroom, spider, ghost, goblin, mimic, stone golem (boss). Magenta already keyed out; clean fringe if needed.

