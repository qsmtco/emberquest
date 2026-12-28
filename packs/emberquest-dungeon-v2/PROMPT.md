# emberquest-dungeon-v2

Agent: read this whole file and implement it. Assets are in this zip.

## agent-prompt.txt

Replace the dungeon room backgrounds with the six paintings in emberquest-dungeon-v2.zip, matching the implemented quest 01-save-the-baby-dragon exactly. Do not change quest flow, room order, mechanics, or any names/tags.

Rooms in order: dungeon-entry, dungeon-bow, dungeon-bombwall, dungeon-pit, dungeon-dark, dungeon-cage. Each painting is 1600x960; game room coordinates are 640x384; scale factor 2.5. Use room-map.json for every door, spawn, object and enemy position (game and painting coordinates included). Preserve all door names (to-overworld, to-bow, to-entry, to-03, to-02, to-04, to-05, to-06), spawn tags, object names/tags (d1-chest/d1-key, d1-gate, d2-pit, d2-crystal/d2-gate, d3-wall, d4-pit, d4-hook/d4-bridge, d4-crystal/d4-exit, d4-gate, dark-1, d5-crystal/d5-gate, d5-gate, dragon-cage, shrine-d6) and enemy names exactly.

Mechanics unchanged: chest key unlocks d1-gate; bow shot over d2-pit activates d2-crystal opening d2-gate; bomb destroys d3-wall; hookshot d4-hook raises d4-bridge over d4-pit, bow activates d4-crystal opening d4-gate; dungeon-dark stays dark (lantern light only), bow activates d5-crystal opening d5-gate; interact dragon-cage frees dragon. Sprites on top with Y-sort; baby dragon sprite inside empty cage.

Collision: start from collision.json / overlay-<room>.jpg, then verify and align every shape against its painting (paintings are not pixel-exact to tiles). Cut door openings in border walls; gates, cracked wall and bridge collision toggle with their mechanics; chasm blocks walking except bridge column.

Acceptance: screenshot all six rooms with sprites; collision-debug screenshot per room; walk each transition both ways; full quest walkthrough and existing tests pass.

## README

# EmberQuest dungeon v2 — six painted rooms

Paintings 1600x960 matching implemented quest 01-save-the-baby-dragon, game rooms 640x384, scale 2.5.
Order: dungeon-entry, dungeon-bow, dungeon-bombwall, dungeon-pit, dungeon-dark, dungeon-cage.
room-map.json: every door/spawn/object/enemy from DUNGEON-FLOW, game + painting (x2.5) coordinates, names/tags preserved.
collision.json + overlay-<room>.jpg: shapes derived from flow coordinates. MUST verify/align against paintings; cut door openings in border walls; gate/cracked-wall/bridge toggle with mechanics.
Sprites (heroes/enemies/dragon) go on top, Y-sort by feet. Cage painting is empty; add baby dragon sprite.

