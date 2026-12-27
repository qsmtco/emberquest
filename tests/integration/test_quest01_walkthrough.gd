extends GdUnitTestSuite
## M4 integration: plays quest 01 (01-save-the-baby-dragon) end-to-end on a real
## in-process dedicated host — once solo (1 player, full kit) and once with two
## players (3+3 split toolkit, so each puzzle is solved by whoever holds the
## tool: bow → slot 0, bombs/hookshot → slot 1). Teleports replace walking;
## doors, chests, keys, latches, bombs, hooks, lighting, dialogue targets,
## quest triggers, rewards and snapshot state are all real host code.

const QUEST_ID := "01-save-the-baby-dragon"

var world: GameWorld
var _pid_next := 301
var _players: Array = []

func _cleanup() -> void:
	Net.leave_game()
	get_tree().paused = false
	Core.clear_game()       # frees the GameShell (game viewport + chat strip) and the world
	world = null
	_players.clear()

func after_test() -> void:
	_cleanup()

func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _boot(port: int) -> void:
	Net.host_game(port, "", true)
	Core.enter_game(Quests.room_for_quest(QUEST_ID), false)
	for i in 120:
		await get_tree().process_frame
		if Core.world != null and is_instance_valid(Core.world):
			world = Core.world as GameWorld
			if world != null and world.room != null:
				break
	assert_object(world).is_not_null()
	await _wait_physics(3)

func _fake_join(pname: String) -> Player:
	var pid := _pid_next
	_pid_next += 1
	Net.roster[pid] = {"name": pname, "slot": Net.free_slot(Net.roster)}
	Net.roster_changed.emit()
	var p: Player = world.players.get(pid)
	assert_object(p).is_not_null()
	_players.append(p)
	return p

func _intent(p: Player, d: Dictionary) -> void:
	var base := {"m": [0.0, 0.0], "a": false, "i": false}
	for k in d:
		base[k] = d[k]
	Net.intent_received.emit(p.peer_id, base)

func _holder(tool: String) -> Player:
	for p_v in _players:
		var p: Player = p_v
		if tool in p.tools:
			return p
	assert_bool(false).is_true()
	return null

func _select_tool(p: Player, tool: String) -> void:
	for i in 8:
		if p.active_tool == tool:
			return
		_intent(p, {"c": true})
		await _wait_physics(1)
	assert_str(p.active_tool).is_equal(tool)

func _tp_all(pos: Vector2) -> void:
	for p_v in _players:
		(p_v as Player).position = pos

func _wait_room(suffix: String) -> void:
	for i in 180:
		if world.room_path.ends_with(suffix):
			break
		await get_tree().physics_frame
	if not world.room_path.ends_with(suffix):
		var pp := []
		for p_v in _players:
			var p: Player = p_v
			pp.append([p.peer_id, p.position, p.dead])
		print("WAIT_ROOM_FAIL want=", suffix, " got=", world.room_path, " cd=", world._door_cd, " players=", pp, " doors=", world.doors)
	assert_bool(world.room_path.ends_with(suffix)).is_true()
	await _wait_physics(2)

func _enter_door(door_name: String, next_suffix: String) -> void:
	var found := false
	for dv in world.doors:
		if str((dv as Dictionary).name) == door_name:
			_tp_all((dv as Dictionary).pos as Vector2)
			found = true
			break
	assert_bool(found).is_true()
	await _wait_room(next_suffix)

func _run_walkthrough(party_size: int, port: int) -> void:
	await _boot(port)
	var q: QuestDirector = world.director
	assert_object(q).is_not_null()
	assert_str(q.quest_id).is_equal(QUEST_ID)
	for i in party_size:
		await _fake_join("P%d" % (i + 1))
	await _wait_physics(2)
	for p_v in _players:
		(p_v as Player).invuln = 99999.0
	assert_bool(world.room_path.ends_with("overworld-clearing.paint.json")).is_true()
	assert_int(q.obj_done.size()).is_equal(6)
	assert_bool(q.obj_done[0]).is_false()
	assert_int(world.points).is_equal(Balance.start_points())
	var points0 := world.points

	# ── clearing: prompt near the Elder, talk (E), advance his dialogue, met-elder flag ──
	var elder: Dictionary = world.npcs.get("elder", {})
	assert_bool(elder.has("name")).is_true()
	assert_str(str(elder.get("name", ""))).is_equal("Elder")
	var npc_talker: Player = _players[0]
	npc_talker.position = (elder.pos as Vector2) + Vector2(0, 8)
	await _wait_physics(1)
	assert_str(world._make_prompt(npc_talker)).is_equal("Press E to talk to Elder")
	_intent(npc_talker, {"e": true})
	await _wait_physics(3)
	assert_bool(world.dialogue_text().begins_with("Elder: ")).is_true()
	assert_bool(q.get_flag("met-elder")).is_true()
	var dlg_lines := 4
	for i in dlg_lines:
		_intent(npc_talker, {"a": true})
		await _wait_physics(2)
	assert_str(world.dialogue_text()).is_equal("")   # closed after the last line
	assert_bool(world.keys == 0 and world.dialogue_text() == "").is_true()

	# ── overworld → dungeon-entry through the cliff door ──
	await _enter_door("to-dungeon", "dungeon-entry.paint.json")
	assert_bool(q.obj_done[0]).is_true()          # enter-dungeon

	# ── dungeon-entry: chest → key → locked gate ──
	var chest: Chest = world.chests.get("d1-chest")
	assert_object(chest).is_not_null()
	var actor: Player = _players[0]
	actor.position = chest.position + Vector2(0, 6)
	_intent(actor, {"e": true})
	await _wait_physics(3)
	assert_bool(chest.is_open).is_true()
	assert_int(world.keys).is_equal(1)
	var lgate: Gate = world.gates.get("d1-gate")
	assert_object(lgate).is_not_null()
	assert_bool(lgate.open).is_false()
	# the party key joins the Q cycle while it is held; standing one tile away
	# (40 px: outside the 26 px bump radius) must not consume it by itself
	actor.position = lgate.position + Vector2(0, 40)
	actor.facing = 3
	await _wait_physics(2)
	var guard := 0
	while actor.active_tool != "key" and guard < 12:
		_intent(actor, {"c": true})
		await _wait_physics(1)
		guard += 1
	assert_str(actor.active_tool).is_equal("key")
	assert_bool(lgate.open).is_false()
	# F with the key selected unlocks the gate and spends the key; the fighter
	# falls back to a real tool (key leaves the cycle)
	_intent(actor, {"u": true})
	await _wait_physics(3)
	assert_bool(lgate.open).is_true()
	assert_int(world.keys).is_equal(0)
	assert_bool(actor.active_tool != "key").is_true()
	assert_bool(actor.active_tool in actor.tools).is_true()
	await _enter_door("to-bow", "dungeon-bow.paint.json")

	# ── dungeon-bow: shoot the crystal across the pit ──
	var bowman := _holder("bow")
	await _select_tool(bowman, "bow")
	bowman.position = Vector2(336, 224)           # south of the painted pit hole (game y172-206, M11), facing up at (10,3)
	bowman.facing = 3
	await _wait_physics(1)
	assert_bool((world.crystals["d2-crystal"] as LatchSwitch).active).is_false()
	_intent(bowman, {"u": true})
	await _wait_physics(2)
	# host/solo must render its own projectiles (regression: it simulated them
	# but only clients created sprites, so weapons looked like they never fired)
	assert_int(world._proj_nodes.size()).is_greater(0)
	await _wait_physics(60)
	assert_bool((world.crystals["d2-crystal"] as LatchSwitch).active).is_true()
	assert_int(world.ammo_arrows).is_equal(9)  # M13: one arrow spent
	assert_bool((world.gates["d2-gate"] as Gate).open).is_true()
	assert_bool(q.obj_done[1]).is_true()          # bow-room
	await _enter_door("to-03", "dungeon-bombwall.paint.json")

	# ── dungeon-bombwall: bomb the cracked wall ──
	var bomber := _holder("bombs")
	await _select_tool(bomber, "bombs")
	bomber.position = Vector2(336, 240)           # tile (10,7), facing the wall at (10,6)
	bomber.facing = 3
	await _wait_physics(1)
	var wall: CrackedWall = world.cracked.get("d3-wall")
	assert_object(wall).is_not_null()
	assert_bool(wall.destroyed).is_false()
	_intent(bomber, {"u": true})
	await _wait_physics(115)                      # fuse 1.5 s (90 ticks) + margin
	assert_bool(wall.destroyed).is_true()
	assert_int(world.ammo_bombs).is_equal(3)  # M13: one bomb spent
	assert_bool(q.obj_done[2]).is_true()          # bomb-wall
	await _enter_door("to-04", "dungeon-pit.paint.json")

	# ── dungeon-pit: hook the ring → bridge rises; shoot the side crystal → exit gate ──
	var hooker := _holder("hookshot")
	await _select_tool(hooker, "hookshot")
	hooker.position = Vector2(336, 240)           # tile (10,7), facing the ring at (10,3)
	hooker.facing = 3
	await _wait_physics(1)
	var bridge: Bridge = world.bridges.get("d4-bridge")
	assert_object(bridge).is_not_null()
	assert_bool(bridge.is_open).is_false()
	_intent(hooker, {"u": true})
	await _wait_physics(6)
	assert_bool((world.crystals["d4-hook"] as LatchSwitch).active).is_true()
	assert_bool(bridge.is_open).is_true()
	assert_bool(q.obj_done[3]).is_true()          # cross-pit
	var bowman2 := _holder("bow")
	await _select_tool(bowman2, "bow")
	bowman2.position = Vector2(272, 80)           # tile (8,2), facing LEFT at the crystal (5,2)
	bowman2.facing = 1
	await _wait_physics(1)
	_intent(bowman2, {"u": true})
	await _wait_physics(40)
	assert_bool((world.crystals["d4-crystal"] as LatchSwitch).active).is_true()
	assert_int(world.ammo_arrows).is_equal(8)
	assert_bool((world.gates["d4-gate"] as Gate).open).is_true()
	await _enter_door("to-05", "dungeon-dark.paint.json")

	# ── dungeon-dark: dark room; only the lantern holder carries light ──
	assert_bool(q.obj_done[4]).is_true()          # dark-gallery (map_entered)
	assert_bool(world._room_dark).is_true()
	assert_bool(world._darkness_node != null and world._darkness_node.visible).is_true()
	for p_v in _players:
		var p: Player = p_v
		assert_bool(p._light.visible).is_equal("lantern" in p.tools)
	var bowman3 := _holder("bow")
	await _select_tool(bowman3, "bow")
	bowman3.position = Vector2(432, 80)           # tile (13,2), facing right at (16,2)
	bowman3.facing = 2
	await _wait_physics(1)
	_intent(bowman3, {"u": true})
	await _wait_physics(45)
	assert_bool((world.crystals["d5-crystal"] as LatchSwitch).active).is_true()
	assert_int(world.ammo_arrows).is_equal(7)
	assert_bool((world.gates["d5-gate"] as Gate).open).is_true()
	await _enter_door("to-06", "dungeon-cage.paint.json")

	# ── dungeon-cage: free the baby dragon ──
	var cage: Cage = world.cages.get("dragon-cage")
	assert_object(cage).is_not_null()
	assert_bool(cage.is_open).is_false()
	assert_bool(q.completed).is_false()
	actor = _players[0]
	actor.position = cage.position + Vector2(0, 8)
	_intent(actor, {"e": true})
	await _wait_physics(4)
	assert_bool(cage.is_open).is_true()
	assert_bool(q.get_flag("dragon-freed")).is_true()
	assert_bool(q.obj_done[5]).is_true()          # free-dragon
	assert_bool(q.completed).is_true()
	# M5: the victory overlay shows on completion and hides locally
	assert_bool(world.hud.is_victory_visible()).is_true()
	assert_str(world.hud._victory_title).is_equal("Save the Baby Dragon")
	world.hud.hide_victory()
	assert_bool(world.hud.is_victory_visible()).is_false()
	# rewards: +150 quest points and +10 from the script's ctx.award_points
	assert_int(world.points).is_equal(points0 + 160)
	var st: Array = q.snapshot_state()
	assert_int(int(st[2])).is_equal(1)
	for d in (st[1] as Array):
		assert_int(int(d)).is_equal(1)
	var snap: Dictionary = world._host_snapshot()
	var qs: Array = snap.get("q", [])
	assert_str(str(qs[0])).is_equal(QUEST_ID)
	assert_int(int(qs[2])).is_equal(1)
	# HUD tracker lines reflect the finished quest
	var lines: Array[String] = Quests.tracker_lines(qs)
	assert_bool(lines[0].begins_with("QUEST COMPLETE:")).is_true()
	_cleanup()

func test_quest01_walkthrough_solo() -> void:
	await _run_walkthrough(1, 7957)

func test_quest01_walkthrough_two_players() -> void:
	await _run_walkthrough(2, 7958)
