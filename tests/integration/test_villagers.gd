extends GdUnitTestSuite
## M15: Cinderville villagers — count/kinds, host wander + patrol +
## chase movement, talk dialogues, priest heal, dog pet/follow,
## homeless quest-02 hook (+ marker), elder-after dialogue.

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7993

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

func _villager(kind: String) -> Villager:
	for v_v in world.villagers:
		var v: Villager = v_v
		if v.kind == kind:
			return v
	return null


func _park_shadows(except_kind: String) -> void:
	# Move easily-shadowed wanderers west so they cannot win the
	# nearest-villager interact at the target's spot during this phase.
	for k in ["dog", "kid", "kid2", "merchant"]:
		if k != except_kind:
			var v := _villager(k)
			if v != null:
				v.position = Vector2(60, 220) if k != "dog" else Vector2(80, 240)


func _talk_to(vil: Villager) -> String:
	# Drive the real host interact path directly (deterministic vs the
	# wandering cast shadowing intent timing): teleport adjacent, call
	# _try_interact, return the opening dialogue line seen.
	for round_no in 6:
		_park_shadows(vil.kind)
		_player.position = vil.position + Vector2(0, 8)
		world._try_interact(_player, 24.0)
		if not world.dialogue_text().is_empty():
			return world.dialogue_text()
		await _wait_physics(3)
	return ""

func _finish_dialogue() -> void:
	for i in 40:
		if world.dialogue_text().is_empty():
			await _wait_physics(10)
			if world.dialogue_text().is_empty():
				return
		_intent({"e": true})
		await _wait_physics(4)

func test_villagers_wander_talk_and_quest_hook() -> void:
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
	await _goto_room("village", "from-clearing", "village.paint.json")

	# full cast present
	assert_int(world.villagers.size()).is_equal(14)
	for kind in ["merchant", "homeless", "priest", "guard", "dog", "kid",
			"kid2", "fighter1", "fighter2", "bard", "hunter", "farmer", "woman", "old-woman"]:
		assert_object(_villager(kind)).is_not_null()

	# guard patrols, kids chase: both actually travel
	var guard := _villager("guard")
	var kid := _villager("kid")
	var g0 := guard.position
	var k0 := kid.position
	await _wait_physics(240)
	assert_float(guard.position.distance_to(g0)).is_greater(15.0)
	assert_float(kid.position.distance_to(k0)).is_greater(10.0)

	# fighters stay planted sparring at their anchors
	var f1 := _villager("fighter1")
	assert_str(f1.mode).is_equal("spar")
	assert_float(f1.position.distance_to(f1.anchor)).is_less(6.0)

	# merchant talk (flavour before the hook)
	assert_str(await _talk_to(_villager("merchant"))).contains("Merchant")
	await _finish_dialogue()
	assert_str(world.dialogue_text()).is_equal("")

	# priest: 3 embers for +1 HP to the buyer (park merchant+dog west so
	# they cannot shadow the priest under nearest-villager interact)
	await _finish_dialogue()
	_villager("merchant").position = Vector2(60, 220)
	_villager("dog").position = Vector2(80, 240)
	var priest := _villager("priest")
	_player.hp = 1
	world.points = 10
	for attempt in 6:
		if _player.hp >= 2:
			break
		_park_shadows("priest")
		_player.position = priest.position + Vector2(0, 10)
		world._try_interact(_player, 24.0)
		await _wait_physics(4)
		if not world.dialogue_text().is_empty():
			await _finish_dialogue()
	assert_int(_player.hp).is_equal(2)
	assert_int(world.points).is_equal(7)

	# dog: pet sets follow + emote (merchant parked west above)
	var dog := _villager("dog")
	for attempt in 6:
		if dog.follow_t > 0.0:
			break
		_player.position = dog.position + Vector2(0, 8)
		world._try_interact(_player, 24.0)
		await _wait_physics(4)
		if not world.dialogue_text().is_empty():
			await _finish_dialogue()
	assert_bool(dog.follow_t > 0.0).is_true()

	# homeless hook: marker after dragon-freed, dialogue starts quest 02
	world._cutscene_stage = 2
	await _wait_physics(5)
	assert_bool((_villager("homeless")._label.text).contains("(!)")).is_true()
	await _finish_dialogue()
	_villager("dog").position = Vector2(80, 240)  # keep the dog from shadowing the homeless man
	assert_str(await _talk_to(_villager("homeless"))).contains("mountains")
	await _finish_dialogue()
	assert_bool(world._quest02_started).is_true()
	# tracker shows the quest-02 objective banner
	world._refresh_quest_tracker()
	var all_text := ""
	for lbl_v in world.hud.find_children("*", "Label", true, false):
		all_text += (lbl_v as Label).text + "\n"
	assert_bool(all_text.contains("Follow the dragon")).is_true()

	# elder-after in the clearing once the dragon is gone
	await _goto_room("clearing", "start", "overworld-clearing.paint.json")
	_player.position = (world.npcs["elder"] as Dictionary).pos as Vector2 + Vector2(0, 10)
	_intent({"e": true})
	await _wait_physics(4)
	assert_str(world.dialogue_text()).contains("big dragon")
	_cleanup()
