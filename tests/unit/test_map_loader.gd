extends GdUnitTestSuite
## M1: Tiled-JSON map loader + room builder.

func test_loads_dev_room_layers_and_objects() -> void:
	var map := MapLoader.load_map("res://src/world/dev-room.tmj")
	assert_int(int(map.width)).is_equal(20)
	assert_int(int(map.height)).is_equal(12)
	var layers: Dictionary = map.layers
	assert_bool(layers.has("ground")).is_true()
	assert_bool(layers.has("detail")).is_true()
	assert_bool(layers.has("walls")).is_true()

	var walls: TileMapLayer = layers["walls"]
	# border is brick wall (atlas column 5, row 0), the interior is empty
	assert_int(walls.get_cell_source_id(Vector2i(0, 0))).is_equal(0)
	assert_vector(walls.get_cell_atlas_coords(Vector2i(0, 0))).is_equal(Vector2i(5, 0))
	assert_int(walls.get_cell_source_id(Vector2i(10, 5))).is_equal(-1)

	var ground: TileMapLayer = layers["ground"]
	assert_vector(ground.get_cell_atlas_coords(Vector2i(10, 6))).is_equal(Vector2i(2, 0))  # dirt path
	assert_vector(ground.get_cell_atlas_coords(Vector2i(4, 8))).is_equal(Vector2i(3, 0))   # water

	var detail: TileMapLayer = layers["detail"]
	assert_vector(detail.get_cell_atlas_coords(Vector2i(3, 2))).is_equal(Vector2i(1, 0))   # flowers

	var spawns: Array = []
	var enemies: Array = []
	var others := {}
	for o_v in map.objects:
		var o: Dictionary = o_v
		match str(o.type):
			"spawn":
				spawns.append(o)
			"enemy":
				enemies.append(o)
			_:
				others[str(o.type)] = o
	assert_int(spawns.size()).is_equal(1)
	assert_str(str(spawns[0].props.get("tag", ""))).is_equal("start")
	assert_vector(Vector2(spawns[0].x, spawns[0].y)).is_equal(Vector2(336, 208))
	assert_int(enemies.size()).is_equal(3)
	assert_str(str(enemies[0].props.get("kind", ""))).is_equal("core:slime")
	# M2 props: a plate linked to a gate by tag, plus a shrine
	assert_bool(others.has("switch")).is_true()
	assert_bool(others.has("gate")).is_true()
	assert_bool(others.has("shrine")).is_true()
	assert_str(str(others["switch"].props.get("tag", ""))).is_equal("gate-a")
	assert_str(str(others["gate"].props.get("tag", ""))).is_equal("gate-a")
	assert_vector(Vector2(others["switch"].x, others["switch"].y)).is_equal(Vector2(336, 176))
	assert_vector(Vector2(others["shrine"].x, others["shrine"].y)).is_equal(Vector2(560, 176))
	for l in layers.values():
		(l as Node).free()


func test_tileset_collision_marks_walls_water_only() -> void:
	var ts := MapLoader.tileset()
	assert_object(ts).is_not_null()
	assert_int(ts.tile_size.x).is_equal(32)
	var src := ts.get_source(0) as TileSetAtlasSource
	assert_object(src).is_not_null()
	for i in 8:
		var coords := Vector2i(i % 8, i / 8)
		assert_bool(src.has_tile(coords)).is_true()
		var td := src.get_tile_data(coords, 0)
		var collides := td.get_collision_polygons_count(0) > 0
		assert_bool(collides).is_equal(i in [3, 5, 7])


func test_room_builds_layers_and_spawns() -> void:
	var room := Room.from_map("res://src/world/dev-room.tmj")
	assert_object(room).is_not_null()
	assert_vector(room.size_px).is_equal(Vector2(640, 384))
	assert_bool(room.spawns.has("start")).is_true()
	assert_vector(room.spawns["start"]).is_equal(Vector2(336, 208))
	assert_int(room.objects_of("enemy").size()).is_equal(3)
	# four party slots spawn near "start", never on the same pixel
	var a := room.spawn_for_slot(0)
	var b := room.spawn_for_slot(1)
	assert_vector(a).is_equal(Vector2(336, 208))
	assert_bool(a != b).is_true()
	room.free()
