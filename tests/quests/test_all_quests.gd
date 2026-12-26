extends GdUnitTestSuite
## M3: the quest validator must pass for every quest folder under res://quests/.

func test_all_quests_validate() -> void:
	var res := QuestValidator.validate_all()
	var errors: Array = res.get("errors", [])
	if not errors.is_empty():
		print("validator errors:\n  %s" % "\n  ".join(PackedStringArray(errors)))
	assert_int(errors.size()).is_equal(0)
	assert_bool(bool(res.get("ok", false))).is_true()
	var quests: Array = res.get("quests", [])
	assert_bool(quests.size() >= 1).is_true()
	assert_bool(quests.has("00-demo-quest")).is_true()

func test_registry_loaded_without_errors() -> void:
	assert_int(Quests.load_errors.size()).is_equal(0)
	assert_bool(Quests.manifests.has("00-demo-quest")).is_true()
