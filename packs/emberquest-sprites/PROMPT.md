# emberquest-sprites

Agent: read this whole file and implement it. Assets are in this zip.

## agent-prompt.txt

Use the EmberQuest cast sprite sheets in emberquest-sprites.zip for the characters and monsters.

Sheets included: hero-green.png, hero-red.png, hero-blue.png, hero-purple.png, elder.png, slime.png, pig.png, baby-dragon.png.
Each sheet is transparent 1024x1024, a 4x4 grid of 256x256 cells. Rows: 1 walk down, 2 walk up, 3 walk left, 4 walk right. Four frames per row.

Slice each sheet in Godot (AnimatedSprite2D/SpriteFrames or AtlasTexture), nearest-neighbor filtering, and scale heroes, elder, slime, pig, and baby dragon consistently against the painted cottage door and dungeon doors. Clean any magenta fringe on sprite edges if present. Use Y-sort by feet position. Preserve existing object names the quest/tests rely on: elder, slimes, pigs, party spawns, dungeon start, dungeon door, shrine.

Acceptance: screenshot of the painted overworld with all four heroes, the elder, a slime, and a pig walking/animated; screenshot of the dragon cage room with the baby dragon in the cage; no magenta halos; existing quest/tests still pass.

## README

# EmberQuest cast sprite sheets

Transparent PNG sprite sheets, 1024x1024, exact 4x4 grid (256x256 cells).
Rows: 1 walk down, 2 walk up, 3 walk left, 4 walk right. 4 frames per row.

- hero-green.png / hero-red.png / hero-blue.png / hero-purple.png (recolors of same hero)
- elder.png, slime.png, pig.png, baby-dragon.png

Magenta background already keyed to transparency; check edges and clean fringe if needed. Scale to match painted cottage door; nearest-neighbor.

