extends GdUnitTestSuite
## M12: painted village + shop interiors — loader objects, aligned
## collision (door gaps cut, fountain/well corrected), keeper NPCs.

const VILLAGE := "res://quests/01-save-the-baby-dragon/maps/village.paint.json"

func _blocked(map: Dictionary, x: float, y: float) -> bool:
	return PaintedMapLoader.point_blocked(Vector2(x, y), map)

func test_village_loads_with_doors_and_spawns() -> void:
	var map := PaintedMapLoader.load_map(VILLAGE)
	assert_bool(bool(map.painted)).is_true()
	assert_int(int(map.width_px)).is_equal(800)
	assert_int(int(map.height_px)).is_equal(480)
	var by_name := {}
	for o_v in (map.objects as Array):
		var o: Dictionary = o_v
		by_name[str(o.name)] = o
	for required in ["from-clearing", "inn-front", "weapon-front", "armory-front",
			"stall-front", "to-clearing", "to-inn", "to-weapon", "to-armory", "food-stall"]:
		assert_bool(by_name.has(required)).is_true()
	assert_str(str(by_name["to-inn"].props.get("to_map", ""))).is_equal("inn")
	assert_str(str(by_name["to-inn"].props.get("to_spawn", ""))).is_equal("from-village")
	assert_str(str(by_name["food-stall"].props.get("interact", ""))).is_equal("1")
	assert_str(str(by_name["to-clearing"].props.get("to_spawn", ""))).is_equal("from-village")

func test_village_collision_aligned_with_door_gaps() -> void:
	var map := PaintedMapLoader.load_map(VILLAGE)
	# buildings solid deep inside footprints
	assert_bool(_blocked(map, 170, 100)).is_true()   # inn
	assert_bool(_blocked(map, 640, 90)).is_true()    # weapon shop
	assert_bool(_blocked(map, 120, 300)).is_true()   # blacksmith
	assert_bool(_blocked(map, 680, 280)).is_true()   # cottage-purple
	assert_bool(_blocked(map, 600, 390)).is_true()   # cottage-green
	# door gaps walkable at the trigger points
	assert_bool(_blocked(map, 192, 158)).is_false()  # inn door channel
	assert_bool(_blocked(map, 556, 110)).is_false()  # weapon west gap
	assert_bool(_blocked(map, 200, 341)).is_false()  # armory east gap
	assert_bool(_blocked(map, 10, 220)).is_false()   # west entrance gap
	# fountain solid centre, walkable ring just outside the basin
	assert_bool(_blocked(map, 400, 220)).is_true()
	assert_bool(_blocked(map, 400, 172)).is_false()
	# well solid, border solid, stalls solid
	assert_bool(_blocked(map, 488, 153)).is_true()
	assert_bool(_blocked(map, 400, 10)).is_true()
	assert_bool(_blocked(map, 280, 163)).is_true()

func test_interiors_have_keepers_behind_counters() -> void:
	var expect := {
		"inn": ["innkeeper", "inn-front"],
		"weapon-shop": ["weapon-keeper", "weapon-front"],
		"armory": ["blacksmith", "armory-front"],
		"food-shop": ["food-keeper", "stall-front"],
	}
	for room in expect:
		var map := PaintedMapLoader.load_map("res://quests/01-save-the-baby-dragon/maps/%s.paint.json" % room)
		assert_int(int(map.width_px)).is_equal(640)
		assert_int(int(map.height_px)).is_equal(384)
		var keeper: Dictionary = {}
		var exit_door: Dictionary = {}
		for o_v in (map.objects as Array):
			var o: Dictionary = o_v
			if str(o.type) == "npc":
				keeper = o
			if str(o.name) == "to-village":
				exit_door = o
		assert_str(str(keeper.get("name", ""))).is_equal(expect[room][0])
		assert_str(str(keeper.props.get("shop", ""))).is_equal(room)
		assert_str(str(keeper.props.get("sheet", ""))).ends_with(".png")
		assert_str(str(exit_door.props.get("to_map", ""))).is_equal("village")
		assert_str(str(exit_door.props.get("to_spawn", ""))).is_equal(expect[room][1])
		# keeper standable-behind-counter: counter solid south of keeper
		var kp := Vector2(float(keeper.x), float(keeper.y))
		assert_bool(PaintedMapLoader.point_blocked(kp + Vector2(0, 30), map)).is_true()

func test_village_room_builds() -> void:
	var room := PaintedRoom.from_painted(VILLAGE)
	assert_vector(room.size_px).is_equal(Vector2(800, 480))
	var bg := room.get_node_or_null("PaintedBackground") as Sprite2D
	assert_object(bg).is_not_null()
	assert_int(bg.texture.get_width()).is_equal(800)
	assert_bool(room.spawns.has("from-clearing")).is_true()
	room.free()
