extends GdUnitTestSuite
## M9: painted-background overworld — loader, room scene, collision and
## camera at native 1536x1024. The tile loader/path stays untouched for the
## dungeon (covered by test_map_loader + the quest-01 walkthrough).

const PAINT_PATH := "res://quests/01-save-the-baby-dragon/maps/overworld-clearing.paint.json"

var _room: PaintedRoom
var _body: CharacterBody2D

func after_test() -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_body = null
	if _room != null and is_instance_valid(_room):
		_room.queue_free()
	_room = null

func _fresh_room() -> PaintedRoom:
	_room = PaintedRoom.from_painted(PAINT_PATH)
	add_child(_room)
	return _room

func _dummy_at(pos: Vector2) -> CharacterBody2D:
	_body = CharacterBody2D.new()
	_body.collision_layer = 2
	_body.collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	_body.add_child(shape)
	_body.position = pos
	add_child(_body)
	return _body

func _drive(vel: Vector2, frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame
		_body.velocity = vel
		_body.move_and_slide()

func test_painted_loader_preserves_quest_objects() -> void:
	assert_bool(PaintedMapLoader.is_painted_path(PAINT_PATH)).is_true()
	assert_bool(PaintedMapLoader.is_painted_path("res://x/dungeon-entry.tmj")).is_false()
	var map := PaintedMapLoader.load_map(PAINT_PATH)
	assert_bool(bool(map.painted)).is_true()
	assert_str(str(map.kind)).is_equal("painted")
	# shipped world is the painting at uniform 0.5x (768x512, M9b: heroes
	# read ~2x too small against the landmarks at native 1536x1024);
	# counted as 24x16 host grid cells
	assert_int(int(map.width_px)).is_equal(768)
	assert_int(int(map.height_px)).is_equal(512)
	assert_int(int(map.width)).is_equal(24)
	assert_int(int(map.height)).is_equal(16)
	assert_str(str(map.background)).is_equal("res://assets/painted/overworld-background.png")
	assert_bool(FileAccess.file_exists(str(map.background))).is_true()
	assert_int((map.collision_polygons as Dictionary).size()).is_equal(7)
	assert_int((map.tree_circles as Array).size()).is_equal(21)

	var by_name := {}
	for o_v in (map.objects as Array):
		var o: Dictionary = o_v
		by_name[str(o.name)] = o
	# every name the quest/tests relied on, with its props intact
	for required in ["start", "dungeon-door", "to-dungeon", "elder", "shrine-ow",
			"slime-1", "slime-2", "pig-1", "pig-2",
			"party_spawn_2", "party_spawn_3", "party_spawn_4"]:
		assert_bool(by_name.has(required)).is_true()
	var door: Dictionary = by_name["to-dungeon"]
	assert_str(str(door.type)).is_equal("door")
	assert_str(str(door.props.get("to_map", ""))).is_equal("dungeon-entry")
	assert_str(str(door.props.get("to_spawn", ""))).is_equal("from-overworld")
	assert_str(str(door.props.get("hidden", ""))).is_equal("1")
	var elder: Dictionary = by_name["elder"]
	assert_str(str(elder.type)).is_equal("npc")
	assert_str(str(elder.props.get("id", ""))).is_equal("elder")
	assert_str(str(elder.props.get("dialogue", ""))).is_equal("elder-hint")
	assert_str(str(by_name["slime-1"].props.get("kind", ""))).is_equal("core:slime")
	assert_str(str(by_name["slime-2"].props.get("kind", ""))).is_equal("core:slime")
	assert_str(str(by_name["pig-1"].props.get("kind", ""))).is_equal("core:pig")
	assert_str(str(by_name["pig-2"].props.get("kind", ""))).is_equal("core:pig")

func test_painted_collision_probes() -> void:
	var map := PaintedMapLoader.load_map(PAINT_PATH)
	# blocked: cottage, pond both sides of the bridge, cliff, garden fences
	assert_bool(PaintedMapLoader.point_blocked(Vector2(152, 110), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(100, 400), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(225, 400), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(300, 50), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(600, 40), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(150, 275), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(66, 235), map)).is_true()
	# tree footprint (circle centre and the visible trunk base both blocked)
	assert_bool(PaintedMapLoader.point_blocked(Vector2(312, 410), map)).is_true()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(301, 431), map)).is_true()
	# walkable: bridge deck bank-to-bank, dungeon doorway notch, garden
	# interior + north opening, crossing, all authored spawns
	assert_bool(PaintedMapLoader.point_blocked(Vector2(138, 400), map)).is_false()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(151, 350), map)).is_false()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(390, 89), map)).is_false()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(390, 116), map)).is_false()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(150, 235), map)).is_false()
	assert_bool(PaintedMapLoader.point_blocked(Vector2(388, 315), map)).is_false()
	for o_v in (map.objects as Array):
		var o: Dictionary = o_v
		assert_bool(PaintedMapLoader.point_blocked(Vector2(float(o.x), float(o.y)), map)).is_false()

func test_painted_room_builds_sprite_collision_and_spawns() -> void:
	var room := _fresh_room()
	assert_vector(room.size_px).is_equal(Vector2(768, 512))
	var bg := room.get_node_or_null("PaintedBackground") as Sprite2D
	assert_object(bg).is_not_null()
	assert_int(bg.texture.get_width()).is_equal(768)
	assert_int(bg.texture.get_height()).is_equal(512)
	assert_vector(bg.position).is_equal(Vector2.ZERO)
	var body := room.get_node_or_null("PaintedCollision") as StaticBody2D
	assert_object(body).is_not_null()
	# 7 authored polygons + 21 tree circles + 4 border walls
	assert_int(body.get_child_count()).is_equal(32)
	# four distinct party spawns: legacy "start" + party_spawn_2..4
	assert_vector(room.spawns["start"]).is_equal(Vector2(381, 334))
	var seen := {}
	for slot in 4:
		var p := room.spawn_for_slot(slot)
		assert_bool(seen.has(p)).is_false()
		seen[p] = true
	assert_int(room.objects_of("enemy").size()).is_equal(4)
	assert_int(room.objects_of("npc").size()).is_equal(1)

func test_painted_physics_blocks_cottage_and_crosses_bridge() -> void:
	var room := _fresh_room()
	var map: Dictionary = room.map_data
	# walk north into the cottage from the garden: stopped at its wall,
	# never inside the cottage polygon
	_dummy_at(Vector2(152, 235))
	await _drive(Vector2(0, -220), 45)
	assert_float(_body.position.y).is_greater(170.0)
	assert_float(_body.position.y).is_less(235.0)
	assert_bool(PaintedMapLoader.point_blocked(_body.position, map)).is_false()
	# walk north into a tree footprint from the south: stopped by the trunk
	_body.position = Vector2(312, 492)
	await _drive(Vector2(0, -220), 45)
	assert_float(_body.position.y).is_greater(425.0)
	assert_float(_body.position.y).is_less(492.0)
	# cross the pond bridge south bank -> north bank along the deck
	_body.position = Vector2(138, 502)
	await _drive(Vector2(0, -220), 60)
	assert_float(_body.position.y).is_less(350.0)
	assert_bool(PaintedMapLoader.point_blocked(_body.position, map)).is_false()

func test_painted_room_in_gameworld_camera_scrolls() -> void:
	Net.host_game(7987, "", true)
	Core.enter_game(PAINT_PATH, false)
	var world: GameWorld = null
	for i in 120:
		await get_tree().process_frame
		if Core.world != null and is_instance_valid(Core.world):
			world = Core.world as GameWorld
			if world != null and world.room != null:
				break
	assert_object(world).is_not_null()
	assert_object(world.room).is_not_null()
	assert_bool(world.room is PaintedRoom).is_true()
	assert_vector(world.room.size_px).is_equal(Vector2(768, 512))
	# camera limits are view-edge bounds (0 .. room size): the centre clamps
	# to [vis/2, room-vis/2] = [320..448] x [192..320] at the live 832x500
	# viewport / 1.3x zoom — the 768x512 world still scrolls on both axes
	assert_int(world.camera.limit_left).is_equal(0)
	assert_int(world.camera.limit_right).is_equal(768)
	assert_int(world.camera.limit_top).is_equal(0)
	assert_int(world.camera.limit_bottom).is_equal(512)
	# host blocked grid rasterized from the painted collision (24x16 cells)
	assert_int(world._bw).is_equal(24)
	assert_int(world._bh).is_equal(16)
	assert_bool(world._tile_blocked(Vector2(152, 110))).is_true()
	assert_bool(world._tile_blocked(Vector2(138, 400))).is_false()
	assert_bool(world._tile_blocked(Vector2(390, 89))).is_false()
	# gameplay objects survived the painted load by their legacy names
	assert_bool(world.npcs.has("elder")).is_true()
	assert_int(world.doors.size()).is_equal(2)  # to-dungeon + to-village (M12)
	assert_str(str((world.doors[0] as Dictionary).name)).is_equal("to-dungeon")
	assert_int(world.slimes.size()).is_equal(4)
	Net.leave_game()
	Core.clear_game()
