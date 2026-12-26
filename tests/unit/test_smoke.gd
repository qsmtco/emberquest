extends GdUnitTestSuite
## M0 smoke tests: the project is configured and the Core autoload is alive.

func test_project_settings() -> void:
	assert_str(ProjectSettings.get_setting("application/config/name")).is_equal("EmberQuest")
	assert_str(ProjectSettings.get_setting("application/run/main_scene")).is_equal("res://src/boot/boot.tscn")


func test_viewport_and_stretch() -> void:
	# M7 revamp: the 640×360 game sits inside a themed frame (top bar, side
	# panels, chat below) — canvas 928×484, window 2× = 1856×968
	assert_int(int(ProjectSettings.get_setting("display/window/size/viewport_width"))).is_equal(int(GameShell.CANVAS_W))
	assert_int(int(ProjectSettings.get_setting("display/window/size/viewport_height"))).is_equal(int(GameShell.CANVAS_H))
	assert_int(int(ProjectSettings.get_setting("display/window/size/window_width_override"))).is_equal(2 * int(GameShell.CANVAS_W))
	assert_int(int(ProjectSettings.get_setting("display/window/size/window_height_override"))).is_equal(2 * int(GameShell.CANVAS_H))
	assert_str(ProjectSettings.get_setting("display/window/stretch/mode")).is_equal("canvas_items")
	assert_str(ProjectSettings.get_setting("display/window/stretch/scale_mode")).is_equal("integer")


func test_core_autoload_available() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var core: Node = tree.root.get_node_or_null("Core")
	assert_object(core).is_not_null()
	assert_str(core.GAME_NAME).is_equal("EmberQuest")
	assert_str(core.VERSION).is_not_empty()


func test_boot_scene_loads() -> void:
	var packed := load("res://src/boot/boot.tscn")
	assert_object(packed).is_not_null()
	var inst: Node = packed.instantiate()
	assert_object(inst).is_not_null()
	assert_str(inst.name).is_equal("Boot")
	inst.free()
