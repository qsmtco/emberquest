Current dungeon quest flow, exactly as implemented (quest 01-save-the-baby-dragon, 6 objectives in quest.json order: enter-dungeon, bow-room, bomb-wall, cross-pit, dark-gallery, free-dragon). No changes made — read-only dump.

M11 note: the six dungeon rooms are now painted-background rooms (maps/dungeon-*.paint.json, paintings from art_src/refs/emberquest-dungeon-v2.zip at 640x384). Every name, tag, position and mechanic below is unchanged; only the tile backgrounds were replaced. Door sprites are suppressed in painted rooms (the painted arch is the door) and gate sprites are offset to sit inside the painted gate openings.

Entry context (not a dungeon room):
- Clearing (painted, id "clearing"): party spawns at the crossing — spawn tags start (381,334), party_spawn_2 (397,334), party_spawn_3 (381,350), party_spawn_4 (397,350); return spawn dungeon-door (390,116).
- Door "to-dungeon" (390,91, hidden) -> dungeon-entry at spawn "from-overworld". Stepping within door_radius (14px) of a door moves the whole party; 30-tick door cooldown after each transition.
- NPC "elder" (id elder, dialogue elder-hint): talking sets flag met-elder (flavour only, not an objective). Shrine "shrine-ow". Enemies: slime-1/slime-2 (core:slime), pig-1/pig-2 (core:pig). Bushes bush-1..4.

Room 1 of 6: dungeon-entry (id "dungeon-entry", maps/dungeon-entry.paint.json, 20x12 tiles)
- Spawns: "from-overworld" (336,336) south arrival, "from-bow" (336,80) return arrival north of the locked gate.
- Doors: "to-overworld" (336,368) south -> clearing at "dungeon-door". Exit "to-bow" (336,16) north -> dungeon-bow at "from-entry", reachable only past the locked gate.
- Mechanic/gate: chest "d1-chest" (144,144), tag d1-key, content "key" — interact (E) gives the party 1 key ("key" joins the Q tool cycle while held). Locked gate "d1-gate" (336,48), tag d1-gate: unlocks by bumping within 36px OR selecting key + F within 44px; spends the key, gate opens permanently. That is the only key/locked gate in the quest.
- Enemies: slime-1 (464,176), slime-2 (464,272), both core:slime.
- Decor (names not relied on by tests): decor-torch-12/13, decor-moss-14, decor-cobweb-15/16.
- Unlocks: opening d1-gate reaches door to-bow.

Room 2 of 6: dungeon-bow (id "dungeon-bow", maps/dungeon-bow.paint.json)
- Spawn: "from-entry" (336,336).
- Doors: "to-entry" (336,368) south -> dungeon-entry at "from-bow". Exit "to-03" (336,16) north -> dungeon-bombwall at "from-bow", behind gate d2-gate.
- Mechanic/gate: pit "d2-pit" (320,128, 32x32) sits in the centre corridor. Crystal latch switch "d2-crystal" (336,112), kind crystal, tag d2-gate — north of the pit, so it must be shot over the pit with the bow (arrow tool-use from south of the pit). Activating it opens gate "d2-gate" (336,48), tag d2-gate (plate-mode gate driven by that switch tag). Completes objective "bow-room" (switch_activated tag d2-gate).
- Enemies: slime-1 (144,208) core:slime.
- Decor: decor-torch-9/10, decor-cobweb-11/12, decor-stone_broken-13.
- Unlocks: d2-crystal shot -> d2-gate open -> door to-03.

Room 3 of 6: dungeon-bombwall (id "dungeon-bombwall", maps/dungeon-bombwall.paint.json)
- Spawns: "from-bow" (336,336) south arrival, "from-pit" (336,48) return arrival north of the cracked wall.
- Doors: "to-02" (336,368) south -> dungeon-bow at "from-entry". Exit "to-04" (336,16) north -> dungeon-pit at "from-wall", past the cracked wall.
- Mechanic/gate: cracked wall "d3-wall" (336,208), tag d3-wall, blocks the centre corridor. Bomb it with the bombs tool (1.5s fuse); destroyed wall clears the passage permanently. Completes objective "bomb-wall" (object_destroyed kind cracked_wall tag d3-wall). No gate object in this room.
- Enemies: skel-1 (176,112) core:skeleton, slime-1 (496,272) core:slime.
- Decor: decor-torch-9/10, decor-cobweb-11, decor-stone_broken-12.
- Unlocks: d3-wall bombed -> walk north past it -> door to-04.

Room 4 of 6: dungeon-pit (id "dungeon-pit", maps/dungeon-pit.paint.json)
- Spawns: "from-wall" (336,336) south arrival, "from-dark" (336,80) return arrival north of exit gate d4-gate.
- Doors: "to-03" (336,368) south -> dungeon-bombwall at "from-pit". Exit "to-05" (336,16) north -> dungeon-dark at "from-pit", behind gate d4-gate.
- Mechanic 1 (crossing): pit "d4-pit" (32,160, 576x64) is a full-width chasm row. Hook latch switch "d4-hook" (336,112), kind hook, tag d4-bridge, on the north ledge — hookshot it from the south ledge. Activating it raises bridge "d4-bridge" (320,160, 32x64, switch tag d4-bridge), filling its pit column so the party can walk across. Completes objective "cross-pit" (switch_activated tag d4-bridge).
- Mechanic 2 (exit): crystal latch "d4-crystal" (176,80), kind crystal, tag d4-exit, on the north ledge west side — shoot it with the bow. Opens gate "d4-gate" (336,48), tag d4-exit.
- Enemies: slime-1 (144,272) core:slime (south side).
- Decor: decor-torch-12/13, decor-arch-14, decor-cobweb-15.
- Unlock chain: d4-hook hit -> bridge up -> cross -> d4-crystal shot -> d4-gate open -> door to-05.

Room 5 of 6: dungeon-dark (id "dungeon-dark", maps/dungeon-dark.paint.json)
- Spawns: "from-pit" (336,336) south arrival, "from-cage" (336,80) return arrival north of gate d5-gate.
- Doors: "to-04" (336,368) south -> dungeon-pit at "from-dark". Exit "to-06" (336,16) north -> dungeon-cage at "from-dark", behind gate d5-gate.
- Mechanic/gate: darkness object "dark-1" (336,208) makes the whole room dark (CanvasModulate; only players holding "lantern" in tools get a light). Crystal latch "d5-crystal" (528,80), kind crystal, tag d5-gate, east end of the north ledge — shoot it with the bow (test fires from (432,80) facing right). Opens gate "d5-gate" (336,48), tag d5-gate. Objective "dark-gallery" completes on entering the room (map_entered dungeon-dark), before the crystal.
- Enemies: skel-1 (144,176), skel-2 (496,272), both core:skeleton.
- Decor: decor-torch_flame-11/12, decor-rune-13, decor-cobweb-14/15.
- Unlocks: d5-crystal shot -> d5-gate open -> door to-06.

Room 6 of 6: dungeon-cage (id "dungeon-cage", maps/dungeon-cage.paint.json)
- Spawn: "from-dark" (336,336). No forward door — this is the terminus.
- Door: "to-05" (336,368) south -> dungeon-dark at "from-cage" (backtrack only).
- Mechanic: cage "dragon-cage" (336,112), id dragon-cage. Interact (E) next to it opens the cage, emits object_used tag dragon-cage; quest.gd sets flag "dragon-freed" and awards +10 points. That flag completes objective "free-dragon" and the quest; manifest reward +150 points on completion (walkthrough asserts points0 + 160 total); victory overlay shows.
- Enemies: none authored.
- Objects: shrine "shrine-d6" (144,112), id shrine-d6 (tool swap). Decor: decor-torch_flame-6/7, decor-rune-8, decor-arch-9, decor-moss-10/11.
- Unlocks: nothing further — freeing the dragon ends the quest.

Unlock chain, end to end:
1. Talk to elder (flag met-elder, optional flavour) -> door to-dungeon.
2. Chest d1-chest gives key -> unlock locked gate d1-gate (key spent) -> door to-bow.
3. Bow shot activates crystal d2-crystal -> gate d2-gate opens -> door to-03.
4. Bomb destroys cracked wall d3-wall -> door to-04.
5. Hookshot activates d4-hook -> bridge d4-bridge rises over pit d4-pit; bow shot activates d4-crystal -> gate d4-gate opens -> door to-05.
6. Enter dark room (objective) -> bow shot activates d5-crystal -> gate d5-gate opens -> door to-06.
7. E on dragon-cage -> dragon-freed flag -> quest complete (+150 reward, +10 script points).

Names the tests/quest code rely on:
- Doors by name: to-dungeon, to-overworld, to-bow, to-entry, to-03, to-02, to-04, to-05, to-06 (to-03/to-04/to-05 each exist in two rooms as the paired forward/back doors).
- Spawn tags: start, dungeon-door, from-overworld, from-bow (used in both dungeon-entry and dungeon-bombwall as arrival tags), from-entry, from-pit (entry/bombwall return and pit arrival), from-wall, from-dark (pit/cage), from-pit (dark arrival), from-cage.
- world.chests["d1-chest"], world.gates["d1-gate"], world.crystals["d2-crystal"], world.gates["d2-gate"], world.cracked["d3-wall"], world.crystals["d4-hook"], world.bridges["d4-bridge"], world.crystals["d4-crystal"], world.gates["d4-gate"], world.crystals["d5-crystal"], world.gates["d5-gate"], world.cages["dragon-cage"], world.npcs["elder"].
- Switch tags: d2-gate, d4-bridge, d4-exit, d5-gate; chest tag d1-key/content "key"; cracked-wall tag d3-wall.
- Tool holders assumed by the walkthrough's 2-player split: slot 0 holds bow, slot 1 holds bombs + hookshot; solo runs get the full kit. Enemy counts authored above are base counts — host scales population with party size, so live counts in snapshots can exceed them at 2-4 players.
