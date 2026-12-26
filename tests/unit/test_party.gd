extends GdUnitTestSuite
## M2: party helpers in the Net autoload (colours, slot assignment, names).

func test_color_for_slot_cycles_four_colours() -> void:
	assert_int(Net.COLORS.size()).is_equal(4)
	for i in 4:
		assert_bool(Net.color_for_slot(i) == Net.COLORS[i]).is_true()
	assert_bool(Net.color_for_slot(4) == Net.COLORS[0]).is_true()
	assert_bool(Net.color_for_slot(1) != Net.color_for_slot(0)).is_true()


func test_clean_name() -> void:
	assert_str(Net._clean_name("  Musky  ")).is_equal("Musky")
	assert_str(Net._clean_name("")).is_equal("Hero")
	assert_str(Net._clean_name("   ")).is_equal("Hero")
	assert_str(Net._clean_name("\n\t")).is_equal("Hero")
	assert_str(Net._clean_name("a\nb\tc")).is_equal("a b c")
	assert_str(Net._clean_name("abcdefghijklmnopqrstuvwxyz")).is_equal("abcdefghijklmnop")


func test_free_slot_takes_lowest_free_slot() -> void:
	assert_int(Net.free_slot({})).is_equal(0)
	assert_int(Net.free_slot({1: {"name": "A", "slot": 0}})).is_equal(1)
	assert_int(Net.free_slot({1: {"name": "A", "slot": 0}, 2: {"name": "B", "slot": 2}})).is_equal(1)
	assert_int(Net.free_slot({
		1: {"name": "A", "slot": 0}, 2: {"name": "B", "slot": 1},
		3: {"name": "C", "slot": 2},
	})).is_equal(3)
	assert_int(Net.MAX_PARTY).is_equal(4)
