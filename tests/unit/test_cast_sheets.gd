extends GdUnitTestSuite
## M10: cast sprite sheets sliced in-engine via CastSheets — facing-row
## remap (cast rows are down/up/left/right), feet anchoring, per-kind
## scales, skeleton legacy fallback, cage dragon behind bars.

func _region(tex: Texture2D) -> Rect2:
	var at := tex as AtlasTexture
	assert_object(at).is_not_null()
	return at.region

func test_cast_sheets_slice_4x4_and_remap_facing() -> void:
	var frames := CastSheets.frames_for("res://assets/sprites/cast/hero-green.png")
	assert_int(frames.size()).is_equal(4)
	assert_int((frames[0] as Array).size()).is_equal(4)
	# row0 (down) col0 = top-left cell; row1 = up; row2 = left; row3 = right
	assert_bool(_region(frames[0][0]) == Rect2(0, 0, 256, 256)).is_true()
	assert_bool(_region(frames[1][2]) == Rect2(512, 256, 256, 256)).is_true()
	assert_bool(_region(frames[3][1]) == Rect2(256, 768, 256, 256)).is_true()
	# gameplay facing ints: 0 down, 1 left, 2 right, 3 up
	assert_int(CastSheets.row_for_facing(0)).is_equal(0)
	assert_int(CastSheets.row_for_facing(1)).is_equal(2)
	assert_int(CastSheets.row_for_facing(2)).is_equal(3)
	assert_int(CastSheets.row_for_facing(3)).is_equal(1)
	# cached: same array instance on second load
	assert_bool(CastSheets.frames_for("res://assets/sprites/cast/hero-green.png") == frames).is_true()

func test_player_draws_cast_frames_feet_anchored() -> void:
	var p := Player.new()
	p.setup(1, 0, "P", Color.WHITE)
	# slot 0 = hero-green, idle down frame, feet at cell y=228, scale 0.16
	assert_bool(_region(p._sprite.texture) == Rect2(0, 0, 256, 256)).is_true()
	assert_bool(p._sprite.centered).is_false()
	assert_bool(absf(p._sprite.scale.x - 0.16) < 0.001).is_true()
	assert_vector(p._sprite.offset).is_equal(Vector2(-128, -228))
	# facing left (1) while walking: cast row 2, a walk column
	p.facing = 1
	p.state = "walk"
	p.walk_t = 0.2
	p.update_visual()
	var reg := _region(p._sprite.texture)
	assert_float(reg.position.y).is_equal(512.0)
	assert_bool(reg.position.x >= 256.0).is_true()
	p.free()

func test_slime_and_pig_use_cast_skeleton_stays_legacy() -> void:
	var s := Slime.new()
	s.setup_kind("core:slime")
	assert_object(s._sprite.texture as AtlasTexture).is_not_null()
	assert_bool(s._sprite.centered).is_false()
	s.free()
	var pg := Slime.new()
	pg.setup_kind("core:pig")
	assert_object(pg._sprite.texture as AtlasTexture).is_not_null()
	pg.free()
	var sk := Slime.new()
	sk.setup_kind("core:skeleton")
	assert_int(sk._sprite.hframes).is_equal(2)
	assert_str(str(sk._sprite.texture.resource_path)).ends_with("skeleton.png")
	sk.free()

func test_elder_and_cage_dragon() -> void:
	var npc := Npc.new()
	npc.setup("elder", "Elder", "")
	assert_bool(_region(npc._sprite.texture) == Rect2(0, 0, 256, 256)).is_true()
	assert_bool(absf(npc._sprite.scale.x - 0.16) < 0.001).is_true()
	assert_vector(npc._sprite.offset).is_equal(Vector2(-128, -234))
	npc.free()
	var cage := Cage.new()
	var tex: Texture2D = load("res://quests/01-save-the-baby-dragon/sprites/baby-dragon.png")
	cage.set_dragon_texture(tex)
	# closed: painted cage + cast dragon visible behind the bars
	assert_str(cage._sprite.texture.resource_path).ends_with("world/cage.png")
	assert_bool(cage._dragon.visible).is_true()
	assert_bool(_region(cage._dragon.texture) == Rect2(0, 0, 256, 256)).is_true()
	cage.set_open(true)
	assert_str(cage._sprite.texture.resource_path).ends_with("world/cage-open.png")
	assert_bool(cage._dragon.visible).is_true()
	cage.free()
