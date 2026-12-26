extends GdUnitTestSuite
## M6: replica interpolation — replicas ease toward net_target and snap only on
## big jumps (teleport / room change / revive). Tuned by config net.interp_rate.

func test_replica_converges_smoothly() -> void:
	var p := Player.new()
	p.is_simulated = false
	p.position = Vector2.ZERO
	p.net_target = Vector2(48, 0)
	var rate := Config.num("net", "interp_rate", 14.0)
	assert_float(rate).is_greater(1.0)
	var prev := 48.0
	var first_step := 0.0
	for i in 90:
		p._physics_process(1.0 / 60.0)
		var d := p.position.distance_to(p.net_target)
		assert_float(d).is_less_equal(prev + 0.001)       # monotone, never overshoots
		assert_float(p.position.x).is_less_equal(48.001)
		if i == 0:
			first_step = 48.0 - d
		prev = d
	assert_float(first_step).is_greater(4.0)               # moves visibly in the first 1/60 s
	assert_float(first_step).is_less(20.0)                 # …but not an instant snap
	assert_float(prev).is_less(1.0)                        # ~1.5 s of 60 fps → within 1 px
	p.free()

func test_net_apply_snaps_only_on_big_jumps() -> void:
	var p := Player.new()
	p.is_simulated = false
	p.position = Vector2(100, 100)
	p.net_apply({"x": 120.0, "y": 100.0, "hp": 3, "mhp": 3, "dead": false, "s": "idle", "d": 0})
	assert_float(p.position.x).is_equal(100.0)             # 20 px: target only, eased next frames
	assert_float(p.net_target.x).is_equal(120.0)
	p.net_apply({"x": 400.0, "y": 300.0, "hp": 3, "mhp": 3, "dead": false, "s": "idle", "d": 0})
	assert_float(p.position.x).is_equal(400.0)             # > 64 px: hard snap
	assert_float(p.position.y).is_equal(300.0)
	p.free()

func test_rate_comes_from_config() -> void:
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://src/core/config.json"))
	assert_object(cfg).is_not_null()
	var net_sec: Variant = (cfg as Dictionary).get("net", null)
	assert_bool(typeof(net_sec) == TYPE_DICTIONARY).is_true()
	assert_float(float((net_sec as Dictionary).get("interp_rate", 0.0))).is_greater(5.0)
