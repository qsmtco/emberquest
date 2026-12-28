extends GdUnitTestSuite
## M5: art asset shapes match the frame grids / sizes the code expects.

func _tex(path: String) -> Texture2D:
	assert_bool(ResourceLoader.exists(path)).is_true()
	var t: Texture2D = load(path) as Texture2D
	assert_object(t).is_not_null()
	return t

func test_sheet_geometry() -> void:
	# M10: cast sheets are 1024x1024 4x4 grids of 256px cells, sliced
	# in-engine by CastSheets. Skeleton keeps its legacy 64x32 sheet.
	# Tileset, world props, fx and logo unchanged.
	for n in ["hero-green", "hero-red", "hero-blue", "hero-purple", "elder", "slime", "pig"]:
		var cs := _tex("res://assets/sprites/cast/%s.png" % n)
		assert_vector(Vector2(cs.get_width(), cs.get_height())).is_equal(Vector2(1024, 1024))
	var skel := _tex("res://assets/sprites/enemies/skeleton.png")
	assert_vector(Vector2(skel.get_width(), skel.get_height())).is_equal(Vector2(64, 32))
	var ts := _tex("res://assets/tilesets/core.png")
	assert_vector(Vector2(ts.get_width(), ts.get_height())).is_equal(Vector2(256, 32))
	var td := _tex("res://assets/tilesets/dungeon.png")
	assert_vector(Vector2(td.get_width(), td.get_height())).is_equal(Vector2(256, 32))
	for p in ["crystal", "hook_target", "plate"]:
		var t2 := _tex("res://assets/sprites/world/%s.png" % p)
		assert_int(t2.get_width()).is_equal(64)
		assert_int(t2.get_height()).is_equal(32)
	# M16 props pack: chest/cage (+open variants) are large trimmed singles
	for p2 in [["chest", 178, 169], ["chest-open", 196, 208], ["cage", 158, 194], ["cage-open", 176, 192]]:
		var t3 := _tex("res://assets/sprites/world/%s.png" % str(p2[0]))
		assert_int(t3.get_width()).is_equal(int(p2[1]))
		assert_int(t3.get_height()).is_equal(int(p2[2]))
	var light := _tex("res://assets/sprites/fx/light.png")
	assert_vector(Vector2(light.get_width(), light.get_height())).is_equal(Vector2(128, 128))
	var logo := _tex("res://assets/branding/logo.png")
	assert_int(logo.get_width()).is_greater(300)
	assert_int(logo.get_height()).is_greater(40)

func test_ai_art_assets() -> void:
	# M10: per-slot cast hero sheets (green/red/blue/purple), decor props,
	# icon HUD, dragon cast sheet (1024x1024, sliced by Cage/CastSheets)
	for s in 4:
		var h := _tex("res://assets/sprites/heroes/hero_%d.png" % s)
		assert_vector(Vector2(h.get_width(), h.get_height())).is_equal(Vector2(96, 128))
		assert_bool(ResourceLoader.exists("res://assets/sprites/hud/heart_s%d.png" % s)).is_true()
		assert_bool(ResourceLoader.exists("res://assets/sprites/hud/heart_empty_s%d.png" % s)).is_true()
	var big := {"tree_pine": Vector2(64, 96), "tree_round": Vector2(64, 80), "cottage": Vector2(128, 112),
		"cliff_entrance": Vector2(128, 96), "bridge_wood": Vector2(96, 64)}
	for n in big:
		var t := _tex("res://assets/sprites/decor/%s.png" % n)
		assert_vector(Vector2(t.get_width(), t.get_height())).is_equal(big[n])
	for n in ["fence", "fence_b", "signpost", "stump", "boulder", "flowers", "bench"]:
		var t2 := _tex("res://assets/sprites/decor/%s.png" % n)
		assert_int(t2.get_width()).is_greater(8)
		assert_int(t2.get_height()).is_greater(8)
	for n in ["bow", "bombs", "lantern", "boomerang", "hammer", "key", "gem", "flame"]:
		var ti := _tex("res://assets/sprites/hud/icon_%s.png" % n)
		assert_int(ti.get_width()).is_greater(8)
		assert_int(ti.get_height()).is_greater(8)
	var dragon := _tex("res://quests/01-save-the-baby-dragon/sprites/baby-dragon.png")
	assert_vector(Vector2(dragon.get_width(), dragon.get_height())).is_equal(Vector2(1024, 1024))

func test_all_referenced_sprites_exist() -> void:
	for n in ["gate", "plate", "shrine", "ping", "door", "chest", "cracked_wall", "crystal",
			"hook_target", "bush", "npc", "cage", "bridge", "arrow", "bomb", "boomerang"]:
		assert_bool(ResourceLoader.exists("res://assets/sprites/world/%s.png" % n)).is_true()
	for n in ["heart_full", "heart_half", "heart_empty"]:
		assert_bool(ResourceLoader.exists("res://assets/sprites/hud/%s.png" % n)).is_true()
	assert_bool(ResourceLoader.exists("res://quests/01-save-the-baby-dragon/sprites/baby-dragon.png")).is_true()
