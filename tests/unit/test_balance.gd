extends GdUnitTestSuite
## M2: point economy, revive cost, enemy scaling (pure rules from config.json).

func test_earn_table() -> void:
	assert_int(Balance.earn("slime")).is_equal(5)
	assert_int(Balance.earn("skeleton")).is_equal(10)
	assert_int(Balance.earn("secret")).is_equal(25)
	assert_int(Balance.earn("objective")).is_equal(20)
	assert_int(Balance.earn("nope")).is_equal(0)


func test_start_points() -> void:
	assert_int(Balance.start_points()).is_equal(30)


func test_revive_cost_escalates() -> void:
	assert_int(Balance.revive_cost(0)).is_equal(40)
	assert_int(Balance.revive_cost(1)).is_equal(50)
	assert_int(Balance.revive_cost(2)).is_equal(60)
	assert_int(Balance.revive_cost(-3)).is_equal(40)


func test_enemy_count_scales_with_party_size() -> void:
	assert_int(Balance.enemy_count(3, 1)).is_equal(3)
	assert_int(Balance.enemy_count(3, 2)).is_equal(4)
	assert_int(Balance.enemy_count(3, 3)).is_equal(5)
	assert_int(Balance.enemy_count(3, 4)).is_equal(6)
	assert_int(Balance.enemy_count(1, 1)).is_equal(1)
	assert_int(Balance.enemy_count(2, 2)).is_equal(3)


func test_enemy_hp_scales_with_party_size() -> void:
	assert_int(Balance.enemy_hp(1, 1)).is_equal(1)
	assert_int(Balance.enemy_hp(1, 2)).is_equal(1)
	assert_int(Balance.enemy_hp(1, 3)).is_equal(2)   # 1 * 1.5 = 1.5 -> 2
	assert_int(Balance.enemy_hp(2, 2)).is_equal(3)
	assert_int(Balance.enemy_hp(1, 4)).is_equal(2)
