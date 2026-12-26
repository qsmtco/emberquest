extends GdUnitTestSuite
## M5: art asset shapes match the frame grids / sizes the code expects.

func _tex(path: String) -> Texture2D:
	assert_bool(ResourceLoader.exists(path)).is_true()
	var t: Texture2D = load(path) as Texture2D
	assert_object(t).is_not_null()
	return t

func test_sheet_geometry() -> void:
	var hero := _tex("res://assets/sprites/heroes/hero.png")
	assert_vector(Vector2(hero.get_width(), hero.get_height())).is_equal(Vector2(128, 128))
	for n in ["slime", "skeleton", "pig"]:
		var t := _tex("res://assets/sprites/enemies/%s.png" % n)
		assert_vector(Vector2(t.get_width(), t.get_height())).is_equal(Vector2(64, 32))
	var ts := _tex("res://assets/tilesets/core.png")
	assert_vector(Vector2(ts.get_width(), ts.get_height())).is_equal(Vector2(256, 32))
	for p in ["chest", "crystal", "hook_target", "cage", "plate"]:
		var t2 := _tex("res://assets/sprites/world/%s.png" % p)
		assert_int(t2.get_width()).is_equal(64)
		assert_int(t2.get_height()).is_equal(32)
	var light := _tex("res://assets/sprites/fx/light.png")
	assert_vector(Vector2(light.get_width(), light.get_height())).is_equal(Vector2(128, 128))
	var logo := _tex("res://assets/branding/logo.png")
	assert_int(logo.get_width()).is_greater(300)
	assert_int(logo.get_height()).is_greater(40)

func test_all_referenced_sprites_exist() -> void:
	for n in ["gate", "plate", "shrine", "ping", "door", "chest", "cracked_wall", "crystal",
			"hook_target", "bush", "npc", "cage", "bridge", "arrow", "bomb", "boomerang"]:
		assert_bool(ResourceLoader.exists("res://assets/sprites/world/%s.png" % n)).is_true()
	for n in ["heart_full", "heart_half", "heart_empty"]:
		assert_bool(ResourceLoader.exists("res://assets/sprites/hud/%s.png" % n)).is_true()
	assert_bool(ResourceLoader.exists("res://quests/01-save-the-baby-dragon/sprites/baby-dragon.png")).is_true()
