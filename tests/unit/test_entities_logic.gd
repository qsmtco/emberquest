extends GdUnitTestSuite
## M1: pure logic rules for Player and Slime (no scene tree needed).

func test_facing_from_move() -> void:
	assert_int(Player.facing_from_move(Vector2(1, 0))).is_equal(2)
	assert_int(Player.facing_from_move(Vector2(-1, 0))).is_equal(1)
	assert_int(Player.facing_from_move(Vector2(0, 1))).is_equal(0)
	assert_int(Player.facing_from_move(Vector2(0, -1))).is_equal(3)
	assert_int(Player.facing_from_move(Vector2(1, 0.4))).is_equal(2)
	assert_int(Player.facing_from_move(Vector2(-0.2, -1))).is_equal(3)


func test_player_damage_invulnerability_and_death() -> void:
	var p := Player.new()
	p.is_simulated = true
	p.max_hp = 3
	p.hp = 3
	var deaths := [0]
	p.died.connect(func(_pl): deaths[0] += 1)

	assert_bool(p.take_damage(1)).is_true()
	assert_int(p.hp).is_equal(2)
	assert_bool(p.invuln > 0.0).is_true()
	# invulnerable right after a hit
	assert_bool(p.take_damage(1)).is_false()
	assert_int(p.hp).is_equal(2)

	p.invuln = 0.0
	assert_bool(p.take_damage(2)).is_true()
	assert_int(p.hp).is_equal(0)
	assert_bool(p.dead).is_true()
	assert_int(deaths[0]).is_equal(1)
	# dead players take no further damage
	p.invuln = 0.0
	assert_bool(p.take_damage(1)).is_false()

	p.revive()
	assert_bool(p.dead).is_false()
	assert_int(p.hp).is_equal(3)
	p.free()


func test_player_swing_hit_area() -> void:
	var p := Player.new()
	p.position = Vector2(100, 100)
	p.facing = 2  # right
	assert_bool(p.swing_hits(Vector2(120, 100))).is_true()   # in front
	assert_bool(p.swing_hits(Vector2(80, 100))).is_false()   # behind
	assert_bool(p.swing_hits(Vector2(100, 140))).is_false()  # far away
	p.facing = 0  # down
	assert_bool(p.swing_hits(Vector2(100, 124))).is_true()
	p.free()


func test_slime_hit_and_death() -> void:
	var s := Slime.new()
	s.is_simulated = true
	s.max_hp = 1
	s.hp = 1
	assert_bool(s.take_hit(1)).is_true()
	assert_bool(s.dead).is_true()
	assert_bool(s.take_hit(1)).is_false()
	s.free()
