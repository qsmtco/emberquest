# EmberQuest dungeon v2 — six painted rooms

Paintings 1600x960 matching implemented quest 01-save-the-baby-dragon, game rooms 640x384, scale 2.5.
Order: dungeon-entry, dungeon-bow, dungeon-bombwall, dungeon-pit, dungeon-dark, dungeon-cage.
room-map.json: every door/spawn/object/enemy from DUNGEON-FLOW, game + painting (x2.5) coordinates, names/tags preserved.
collision.json + overlay-<room>.jpg: shapes derived from flow coordinates. MUST verify/align against paintings; cut door openings in border walls; gate/cracked-wall/bridge toggle with mechanics.
Sprites (heroes/enemies/dragon) go on top, Y-sort by feet. Cage painting is empty; add baby dragon sprite.
