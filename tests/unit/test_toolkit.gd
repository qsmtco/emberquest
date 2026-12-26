extends GdUnitTestSuite
## M2: divided toolkit rules (config-driven split + shrine swap).

func test_split_covers_every_tool_once_for_each_party_size() -> void:
	for n in [1, 2, 3, 4]:
		assert_bool(Toolkit.covers_all_tools(n)).is_true()
		assert_int(Toolkit.split(n).size()).is_equal(n)


func test_tools_for_known_splits() -> void:
	assert_int(Toolkit.tools_for(1, 0).size()).is_equal(6)
	assert_int(Toolkit.tools_for(2, 0).size()).is_equal(3)
	assert_int(Toolkit.tools_for(2, 1).size()).is_equal(3)
	assert_int(Toolkit.tools_for(3, 0).size()).is_equal(2)
	assert_int(Toolkit.tools_for(3, 1).size()).is_equal(2)
	assert_int(Toolkit.tools_for(3, 2).size()).is_equal(2)
	assert_str("|".join(Toolkit.tools_for(4, 0))).is_equal("bow|boomerang")
	assert_str("|".join(Toolkit.tools_for(4, 1))).is_equal("bombs|hammer")
	assert_str("|".join(Toolkit.tools_for(4, 2))).is_equal("hookshot")
	assert_str("|".join(Toolkit.tools_for(4, 3))).is_equal("lantern")
	assert_bool(Toolkit.has_tool(Toolkit.tools_for(2, 0), "bow")).is_true()
	assert_bool(Toolkit.has_tool(Toolkit.tools_for(4, 0), "bombs")).is_false()
	# out-of-range party sizes clamp to a supported table
	assert_bool(Toolkit.tools_for(7, 0).has("bow")).is_true()
	assert_bool(Toolkit.split(0).is_empty()).is_false()


func test_apply_swap() -> void:
	var a: Array[String] = ["bow", "lantern", "boomerang"]
	var b: Array[String] = ["bombs", "hookshot", "hammer"]
	assert_bool(Toolkit.apply_swap(a, b, "bow", "bombs")).is_true()
	assert_bool(a.has("bombs")).is_true()
	assert_bool(a.has("bow")).is_false()
	assert_bool(b.has("bow")).is_true()
	assert_bool(b.has("bombs")).is_false()
	assert_int(a.size()).is_equal(3)
	assert_int(b.size()).is_equal(3)
	# invalid swaps are refused and leave both lists untouched
	assert_bool(Toolkit.apply_swap(a, b, "hammer", "hookshot")).is_false()
	assert_bool(Toolkit.apply_swap(a, b, "lantern", "lantern")).is_false()
	assert_bool(Toolkit.apply_swap(a, b, "", "hookshot")).is_false()
	assert_bool(Toolkit.valid_distribution({1: a, 2: b})).is_true()
	a.append("bombs")
	assert_bool(Toolkit.valid_distribution({1: a, 2: b})).is_false()


func test_sort_tools_follows_config_order() -> void:
	var t: Array[String] = ["lantern", "bow", "bombs"]
	Toolkit.sort_tools(t)
	assert_str("|".join(t)).is_equal("bow|bombs|lantern")


func test_sword_is_not_part_of_the_split() -> void:
	for n in [1, 2, 3, 4]:
		for g in Toolkit.split(n):
			assert_bool("sword" in (g as Array)).is_false()


func test_key_joins_the_cycle_only_while_held() -> void:
	var p := Player.new()
	p.tools = ["bow", "bombs"]
	p.active_tool = "bombs"
	p.key_available = false
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("bow")
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("bombs")
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("bow")          # no key in the cycle
	p.key_available = true
	p.active_tool = "bow"
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("bombs")
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("key")
	p.cycle_tool()
	assert_str(p.active_tool).is_equal("bow")
	# spending the last key drops "key" from the cycle and fixes the selection
	p.active_tool = "key"
	p.key_available = false
	p.fix_active_tool()
	assert_str(p.active_tool).is_equal("bow")
	p.free()
