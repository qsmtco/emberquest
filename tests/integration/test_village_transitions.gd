extends GdUnitTestSuite
## M12: clearing <-> village <-> shop interiors transitions (whole-party
## door system; food stall via E-interact door). Teleporting onto door
## triggers exercises the same host transition code as walking in; the
## physical clearing walk is covered by test_net_reconnect.

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7985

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

func _wait_room(suffix: String) -> void:
	for i in 240:
		if world.room_path.ends_with(suffix):
			break
		await get_tree().physics_frame
	assert_bool(world.room_path.ends_with(suffix)).is_true()
	await _wait_physics(2)

func _enter_door(door_name: String, next_suffix: String, spawn_tag: String) -> void:
	var found := false
	for dv in world.doors:
		if str((dv as Dictionary).name) == door_name:
			_player.position = (dv as Dictionary).pos as Vector2
			found = true
			break
	assert_bool(found).is_true()
	await _wait_room(next_suffix)
	assert_bool(world.room is PaintedRoom).is_true()
	assert_bool(world.room.spawns.has(spawn_tag)).is_true()
	assert_float(_player.position.distance_to(world.room.spawns[spawn_tag])).is_less(20.0)

func _intent(d: Dictionary) -> void:
	var base := {"m": [0.0, 0.0], "a": false, "i": false}
	for k in d:
		base[k] = d[k]
	Net.intent_received.emit(_player.peer_id, base)

func test_village_and_shop_round_trips() -> void:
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
	# clearing east -> village west entrance (physical walk covered elsewhere)
	await _enter_door("to-village", "village.paint.json", "from-clearing")
	assert_vector(world.room.size_px).is_equal(Vector2(800, 480))
	# inn round trip + keeper present with shop talk radius
	await _enter_door("to-inn", "inn.paint.json", "from-village")
	assert_bool(world.npcs.has("innkeeper")).is_true()
	assert_float(float((world.npcs["innkeeper"] as Dictionary).radius)).is_equal(150.0)
	await _enter_door("to-village", "village.paint.json", "inn-front")
	# weapon shop round trip
	await _enter_door("to-weapon", "weapon-shop.paint.json", "from-village")
	assert_bool(world.npcs.has("weapon-keeper")).is_true()
	await _enter_door("to-village", "village.paint.json", "weapon-front")
	# armory round trip
	await _enter_door("to-armory", "armory.paint.json", "from-village")
	assert_bool(world.npcs.has("blacksmith")).is_true()
	await _enter_door("to-village", "village.paint.json", "armory-front")
	# food stall: touch must NOT trigger; E-interact does
	_player.position = Vector2(280, 200)
	await _wait_physics(20)
	assert_bool(world.room_path.ends_with("village.paint.json")).is_true()
	assert_str(world._make_prompt(_player)).is_equal("Press E to enter")
	_intent({"e": true})
	await _wait_room("food-shop.paint.json")
	assert_bool(world.npcs.has("food-keeper")).is_true()
	await _enter_door("to-village", "village.paint.json", "stall-front")
	# back west to the clearing
	await _enter_door("to-clearing", "overworld-clearing.paint.json", "from-village")
	_cleanup()
