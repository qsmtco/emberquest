extends GdUnitTestSuite
## M11: every dungeon door transition works BOTH ways on the painted
## rooms (v2 paintings, .paint.json), landing the party on the pairing
## spawn tag. Teleporting onto the door trigger (the walkthrough's
## technique) exercises the same host transition code as walking in;
## the reconnect integration test covers the physical walk into
## dungeon-entry. Names/tags are the flow names (docs/DUNGEON-FLOW.md).

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7983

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

func _enter_door(door_name: String, next_suffix: String, spawn_tag: String) -> void:
	var found := false
	for dv in world.doors:
		if str((dv as Dictionary).name) == door_name:
			_player.position = (dv as Dictionary).pos as Vector2
			found = true
			break
	assert_bool(found).is_true()
	for i in 240:
		if world.room_path.ends_with(next_suffix):
			break
		await get_tree().physics_frame
	assert_bool(world.room_path.ends_with(next_suffix)).is_true()
	assert_bool(world.room is PaintedRoom).is_true()
	if next_suffix.contains("dungeon-"):
		assert_vector(world.room.size_px).is_equal(Vector2(640, 384))
	await _wait_physics(2)
	# slot-0 arrival lands on the pairing spawn tag (allow a few px of
	# depenetration settling right after the teleport)
	assert_bool(world.room.spawns.has(spawn_tag)).is_true()
	print("TRANSITION door=", door_name, " -> ", next_suffix, " spawn=", spawn_tag,
		" expected=", world.room.spawns[spawn_tag], " actual=", _player.position,
		" vel=", _player.velocity, " intent=", _player.intent_move)
	assert_float(_player.position.distance_to(world.room.spawns[spawn_tag])).is_less(20.0)

func test_all_dungeon_doors_work_both_ways() -> void:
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
	# forward chain clearing -> cage
	await _enter_door("to-dungeon", "dungeon-entry.paint.json", "from-overworld")
	await _enter_door("to-bow", "dungeon-bow.paint.json", "from-entry")
	await _enter_door("to-03", "dungeon-bombwall.paint.json", "from-bow")
	await _enter_door("to-04", "dungeon-pit.paint.json", "from-wall")
	await _enter_door("to-05", "dungeon-dark.paint.json", "from-pit")
	await _enter_door("to-06", "dungeon-cage.paint.json", "from-dark")
	# back chain in reverse
	await _enter_door("to-05", "dungeon-dark.paint.json", "from-cage")
	await _enter_door("to-04", "dungeon-pit.paint.json", "from-dark")
	await _enter_door("to-03", "dungeon-bombwall.paint.json", "from-pit")
	await _enter_door("to-02", "dungeon-bow.paint.json", "from-entry")
	await _enter_door("to-entry", "dungeon-entry.paint.json", "from-bow")
	await _enter_door("to-overworld", "overworld-clearing.paint.json", "dungeon-door")
	_cleanup()
