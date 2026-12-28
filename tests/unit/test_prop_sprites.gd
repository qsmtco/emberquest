extends GdUnitTestSuite
## M16 (props pack): painted prop sprites — state texture swaps
## (chest/gate/crystal/cracked/cage), base anchoring, lit-shrine rule,
## cage dragon hidden-flag persistence. Visual-only: no mechanics here.

func _tex_path(s: Sprite2D) -> String:
	return s.texture.resource_path if s.texture != null else ""

func _anchored(s: Sprite2D, bottom_px: float, scale: float) -> bool:
	return not s.centered and absf(s.offset.y + bottom_px) < 0.01 and absf(s.scale.x - scale) < 0.01

func test_shrine_painted_lit() -> void:
	var sh := Shrine.new()
	var spr := sh.get_child(0) as Sprite2D
	assert_str(_tex_path(spr)).ends_with("world/shrine.png")
	assert_bool(_anchored(spr, 218.0, 0.1682)).is_true()
	sh.free()

func test_chest_open_swap() -> void:
	var ch := Chest.new()
	assert_str(_tex_path(ch._sprite)).ends_with("world/chest.png")
	assert_bool(_anchored(ch._sprite, 165.0, 0.1366)).is_true()
	ch.set_open(true)
	assert_str(_tex_path(ch._sprite)).ends_with("world/chest-open.png")
	assert_float(ch._sprite.offset.y).is_equal(-205.0)
	ch.set_open(false)
	assert_str(_tex_path(ch._sprite)).ends_with("world/chest.png")
	ch.free()

func test_gate_open_swaps_instead_of_hiding() -> void:
	var g := Gate.new()
	assert_str(_tex_path(g._sprite)).ends_with("world/gate.png")
	g.set_open(true)
	assert_str(_tex_path(g._sprite)).ends_with("world/gate-open.png")
	assert_bool(g.visible).is_true()
	g.set_open(false)
	assert_str(_tex_path(g._sprite)).ends_with("world/gate.png")
	g.free()

func test_crystal_lit_and_hook_post() -> void:
	var c := LatchSwitch.new()
	c.setup("crystal", "d2-gate")
	assert_str(_tex_path(c._sprite)).ends_with("world/crystal-switch.png")
	c.set_active(true)
	assert_str(_tex_path(c._sprite)).ends_with("world/crystal-lit.png")
	var h := LatchSwitch.new()
	h.setup("hook", "d4-bridge")
	assert_str(_tex_path(h._sprite)).ends_with("world/hookshot-post.png")
	h.set_active(true)
	assert_str(_tex_path(h._sprite)).ends_with("world/hookshot-post.png")
	c.free()
	h.free()

func test_cracked_wall_rubble_swap() -> void:
	var w := CrackedWall.new()
	assert_str(_tex_path(w._sprite)).ends_with("world/cracked-wall.png")
	w.set_destroyed(true)
	assert_str(_tex_path(w._sprite)).ends_with("world/cracked-wall-broken.png")
	assert_bool(w.visible).is_true()  # rubble stays, walkable (shape disabled)
	w.free()

func test_bush_anchored() -> void:
	var b := Bush.new()
	assert_str(_tex_path(b._sprite)).ends_with("world/bush.png")
	assert_bool(_anchored(b._sprite, 164.0, 0.1739)).is_true()
	b.free()

func test_cage_swap_and_baby_hidden_persistence() -> void:
	var cg := Cage.new()
	var tex := load("res://quests/01-save-the-baby-dragon/sprites/baby-dragon.png") as Texture2D
	assert_object(tex).is_not_null()
	cg.set_dragon_texture(tex)
	assert_str(_tex_path(cg._sprite)).ends_with("world/cage.png")
	assert_bool(cg._dragon.visible).is_true()
	cg.set_open(true)
	assert_str(_tex_path(cg._sprite)).ends_with("world/cage-open.png")
	# M15 regression: hiding the baby (dragon took it) must survive refreshes
	cg.set_dragon_visible(false)
	cg.set_open(false)
	cg.set_open(true)
	assert_bool(cg._dragon.visible).is_false()
	cg.free()
