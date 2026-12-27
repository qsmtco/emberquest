extends GdUnitTestSuite
## M14: durability pools — sword wear + broken-stick fallback, boomerang/
## hookshot endurance with emergency repairs, shield front-block, armor
## chance-block with wear, lantern oil burn + dark-entry emergency oil,
## armory Repair All / oil refill.

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7991

var world: GameWorld
var _player: Player

func _cleanup() -> void:
	Net.leave_game()
	get_tree().paused = false
	Core.clear_game()
	world = null
	_player = null

func after_test() -> void:
	_cleanup()

func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _intent(d: Dictionary) -> void:
	var base := {"m": [0.0, 0.0], "a": false, "i": false}
	for k in d:
		base[k] = d[k]
	Net.intent_received.emit(_player.peer_id, base)

func _buy(shop: String, item: String) -> void:
	_intent({"shop": {"shop": shop, "item": item}})
	await _wait_physics(3)

func _goto_room(map_id: String, spawn_tag: String, suffix: String) -> void:
	world._change_room(map_id, spawn_tag)
	for i in 240:
		if world.room_path.ends_with(suffix):
			break
		await get_tree().physics_frame
	assert_bool(world.room_path.ends_with(suffix)).is_true()
	await _wait_physics(2)

func _cycle_to(tool: String) -> void:
	for i in 12:
		if _player.active_tool == tool:
			return
		_intent({"c": true})
		await _wait_physics(3)
	assert_str(_player.active_tool).is_equal(tool)

func _proj_count(kind: String) -> int:
	var n := 0
	for pj_v in world.projectiles:
		if str((pj_v as Dictionary).get("kind", "")) == kind:
			n += 1
	return n

func test_durability_pools_and_wear() -> void:
	Net.host_game(PORT, "", true)
	Core.enter_game(Quests.room_for_quest(QUEST_ID), false)
	for i in 120:
		await get_tree().process_frame
		if Core.world != null and is_instance_valid(Core.world):
			world = Core.world as GameWorld
			if world != null and world.room != null:
				break
	assert_object(world).is_not_null()
	await _wait_physics(3)
	Net.roster[301] = {"name": "P1", "slot": Net.free_slot(Net.roster)}
	Net.roster_changed.emit()
	await _wait_physics(2)
	_player = world.players.get(301)
	assert_object(_player).is_not_null()
	_player.invuln = 99999.0
	# fresh pools
	assert_int(world.sword_dur).is_equal(100)
	assert_int(world.boomerang_dur).is_equal(30)
	assert_int(world.hookshot_dur).is_equal(50)
	assert_int(world.lantern_oil).is_equal(100)

	# ── sword wear + tier damage + broken stick ──
	var s: Slime = world.slimes[0]
	s.hp = 99
	s.max_hp = 99
	_player.position = s.position + Vector2(-20, 0)
	_player.facing = 2  # right, toward the slime
	world._on_player_swung(_player, 2)
	assert_int(s.hp).is_equal(98)  # tier 1 damage
	assert_int(world.sword_dur).is_equal(99)
	world.sword_tier = 3
	world.sword_dur = 400
	world._on_player_swung(_player, 2)
	assert_int(s.hp).is_equal(95)  # tier 3 damage
	assert_int(world.sword_dur).is_equal(399)
	world.sword_dur = 1
	world._on_player_swung(_player, 2)
	assert_int(s.hp).is_equal(92)  # last swing at tier 3
	assert_int(world.sword_dur).is_equal(0)
	world._on_player_swung(_player, 2)
	assert_int(s.hp).is_equal(91)  # broken stick: damage 1
	world.sword_tier = 1
	world.sword_dur = 100

	# ── boomerang endurance + emergency repair ──
	await _cycle_to("boomerang")
	world.boomerang_dur = 1
	_intent({"u": true})
	await _wait_physics(4)
	assert_int(world.boomerang_dur).is_equal(0)
	assert_int(_proj_count("boomerang")).is_greater(0)
	world.points = 0  # below the 8-ember full-repair share
	_intent({"u": true})
	await _wait_physics(4)
	assert_int(world.boomerang_dur).is_equal(9)  # emergency +10, throw spends 1
	world.points = 50
	world.boomerang_dur = 0
	var boom_before := _proj_count("boomerang")
	_intent({"u": true})
	await _wait_physics(4)
	assert_int(world.boomerang_dur).is_equal(0)  # refused, can afford repair
	assert_int(_proj_count("boomerang")).is_equal(boom_before)

	# ── hookshot wear + refusal ──
	await _cycle_to("hookshot")
	world.hookshot_dur = 0
	world.points = 0
	_intent({"u": true})
	await _wait_physics(4)
	assert_int(world.hookshot_dur).is_equal(9)  # emergency repair granted
	world.points = 50
	world.hookshot_dur = 0
	_intent({"u": true})
	await _wait_physics(4)
	assert_int(world.hookshot_dur).is_equal(0)  # refused: affordable repair exists
	world.hookshot_dur = 50

	# ── shield front-block / armor chance-block ──
	_player.max_hp = 9999
	_player.hp = 500
	_player.invuln = 0.0
	_player.facing = 2  # right
	world.shield_tier = 1
	world.shield_dur = 40
	world._apply_player_damage(_player, 1, _player.position + Vector2(30, 0))
	assert_int(_player.hp).is_equal(500)  # front-blocked
	assert_int(world.shield_dur).is_equal(39)
	_player.invuln = 0.0
	world._apply_player_damage(_player, 1, _player.position + Vector2(-30, 0))
	assert_int(_player.hp).is_equal(499)  # hit from behind gets through
	assert_int(world.shield_dur).is_equal(39)
	world.shield_tier = 0
	world.armor_tier = 2
	world.armor_dur = 100
	world.points = 0
	var hp_before := _player.hp
	for i in 40:
		_player.invuln = 0.0
		world._apply_player_damage(_player, 1, _player.position + Vector2(-30, 0))
	var hp_loss := hp_before - _player.hp
	assert_bool(hp_loss >= 6 and hp_loss <= 34).is_true()  # ~50% blocked
	assert_int(world.armor_dur).is_equal(60)  # every reaching hit wears 1
	world.armor_tier = 0
	_player.max_hp = 3
	_player.hp = 3
	_player.invuln = 99999.0

	# ── lantern oil: burns in the dark, emergency grant when broke ──
	await _goto_room("dungeon-dark", "from-pit", "dungeon-dark.paint.json")
	world.lantern_oil = 100
	world._oil_t = 0.0
	world.points = 50
	await _wait_physics(300)  # 5 s in the dark
	assert_bool(world.lantern_oil >= 96 and world.lantern_oil <= 98).is_true()
	world.lantern_oil = 0
	world.points = 0
	await _goto_room("dungeon-entry", "from-overworld", "dungeon-entry.paint.json")
	await _goto_room("dungeon-dark", "from-pit", "dungeon-dark.paint.json")
	assert_bool(world.lantern_oil >= 19).is_true()  # emergency +20 on dark entry
	world.lantern_oil = 0
	world.points = 50
	await _goto_room("dungeon-entry", "from-overworld", "dungeon-entry.paint.json")
	await _goto_room("dungeon-dark", "from-pit", "dungeon-dark.paint.json")
	assert_int(world.lantern_oil).is_equal(0)  # can afford oil: no grant

	# ── armory: Repair All pricing/effect + oil refill ──
	await _goto_room("armory", "from-village", "armory.paint.json")
	_player.position = Vector2(512, 200)
	world.sword_tier = 1
	world.sword_dur = 50
	world.boomerang_dur = 0
	world.hookshot_dur = 50
	# sword 50/100 missing *25*0.5 -> 7 ; boomerang full missing *15*0.5 -> 8
	assert_int(world._repair_cost()).is_equal(15)
	world.points = 5
	await _buy("armory", "repair")
	assert_int(world.sword_dur).is_equal(50)  # unchanged: cannot afford full repair
	assert_int(world.points).is_equal(5)
	world.points = 100
	await _buy("armory", "repair")
	assert_int(world.points).is_equal(85)
	assert_int(world.sword_dur).is_equal(100)
	assert_int(world.boomerang_dur).is_equal(30)
	world.lantern_oil = 10
	await _buy("armory", "oil")
	assert_int(world.lantern_oil).is_equal(100)
	assert_int(world.points).is_equal(80)
	# upgrade purchase resets that pool fresh
	await _buy("armory", "leather")
	assert_int(world.armor_dur).is_equal(50)
	world.armor_dur = 3
	world.points = 100
	await _buy("armory", "chain")
	assert_int(world.armor_tier).is_equal(2)
	assert_int(world.armor_dur).is_equal(100)
	_cleanup()
