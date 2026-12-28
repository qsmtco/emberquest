extends GdUnitTestSuite
## M15: big-dragon cutscene — triggers on cage open, smashed-bg swap at
## impact, heroes knocked south, skippable, once-only (re-entry lands
## in the smashed room with no replay), controls restored afterwards.

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7995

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

func _goto_room(map_id: String, spawn_tag: String, suffix: String) -> void:
	world._change_room(map_id, spawn_tag)
	for i in 240:
		if world.room_path.ends_with(suffix):
			break
		await get_tree().physics_frame
	assert_bool(world.room_path.ends_with(suffix)).is_true()
	await _wait_physics(2)

func _bg_path() -> String:
	var bg := world.room.get_node_or_null("PaintedBackground") as Sprite2D
	if bg == null or bg.texture == null:
		return ""
	return bg.texture.resource_path

func test_cutscene_triggers_once_and_skips() -> void:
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
	await _goto_room("dungeon-cage", "from-dark", "dungeon-cage.paint.json")
	assert_int(world._cutscene_stage).is_equal(0)
	assert_bool(_bg_path().contains("smashed")).is_false()

	# open the cage -> cutscene starts
	_player.position = Vector2(336, 130)
	_intent({"e": true})
	for i in 120:
		if world._cutscene_active:
			break
		await get_tree().physics_frame
	assert_bool(world._cutscene_active).is_true()
	assert_int(world._cutscene_stage).is_equal(1)

	# past the impact frame: smashed background + dragon on screen
	await _wait_physics(170)
	assert_bool(_bg_path().contains("smashed")).is_true()
	assert_object(world._dragon_node).is_not_null()
	assert_bool(world._dragon_node.visible).is_true()
	assert_float(_player.position.y).is_greater(145.0)  # knocked south

	# skip via interact intent -> done, nodes cleaned
	_intent({"e": true})
	await _wait_physics(6)
	assert_bool(world._cutscene_active).is_false()
	assert_int(world._cutscene_stage).is_equal(2)
	assert_object(world._dragon_node).is_null()

	# controls restored
	var x0 := _player.position.x
	_intent({"m": [1.0, 0.0]})
	await _wait_physics(30)
	assert_float(_player.position.x).is_greater(x0 + 5.0)

	# re-entry: smashed room immediately, no replay
	await _goto_room("dungeon-entry", "from-overworld", "dungeon-entry.paint.json")
	await _goto_room("dungeon-cage", "from-dark", "dungeon-cage.paint.json")
	assert_int(world._cutscene_stage).is_equal(2)
	assert_bool(world._cutscene_active).is_false()
	assert_bool(_bg_path().contains("smashed")).is_true()
	_cleanup()
