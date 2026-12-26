extends GdUnitTestSuite
## M3: quest manifest schema + parser (SchemaCheck / QuestManifest).

## Raw manifest as authored (without the parser's "_…" normalised keys).
func _demo_manifest() -> Dictionary:
	var res := QuestManifest.parse("00-demo-quest")
	var m: Dictionary = (res.manifest as Dictionary).duplicate(true)
	for k in m.keys():
		if str(k).begins_with("_"):
			m.erase(k)
	return m


func test_demo_quest_parses_and_is_normalised() -> void:
	var res := QuestManifest.parse("00-demo-quest")
	assert_bool(bool(res.ok)).is_true()
	assert_int((res.errors as Array).size()).is_equal(0)
	var m: Dictionary = res.manifest
	assert_str(str(m.id)).is_equal("00-demo-quest")
	assert_int(int(m.format)).is_equal(1)
	var files: Dictionary = m._map_files
	assert_bool(files.has("clearing")).is_true()
	assert_str(str(files["clearing"])).is_equal("res://quests/00-demo-quest/maps/clearing.tmj")
	assert_str(str(m._script_path)).is_equal("res://quests/00-demo-quest/quest.gd")
	assert_str(str(m._dir)).is_equal("res://quests/00-demo-quest")


func test_unknown_quest_folder_does_not_parse() -> void:
	var res := QuestManifest.parse("no-such-quest")
	assert_bool(bool(res.ok)).is_false()
	assert_int((res.errors as Array).size()).is_greater(0)


func test_schema_accepts_the_demo_manifest() -> void:
	var errs := SchemaCheck.validate(_demo_manifest(), QuestManifest.schema())
	assert_int(errs.size()).is_equal(0)


func test_schema_rejects_broken_manifests() -> void:
	var schema := QuestManifest.schema()
	var good := _demo_manifest()
	# missing required field
	var b1 := good.duplicate(true)
	b1.erase("title")
	var e1 := SchemaCheck.validate(b1, schema)
	assert_int(e1.size()).is_equal(1)
	assert_bool(str(e1[0]).contains("title")).is_true()
	# wrong const
	var b2 := good.duplicate(true)
	b2["format"] = 2
	assert_int(SchemaCheck.validate(b2, schema).size()).is_equal(1)
	# bad id pattern
	var b3 := good.duplicate(true)
	b3["id"] = "Bad_Id"
	assert_int(SchemaCheck.validate(b3, schema).size()).is_equal(1)
	# empty objectives
	var b4 := good.duplicate(true)
	(b4["objectives"] as Array).clear()
	assert_int(SchemaCheck.validate(b4, schema).size()).is_equal(1)
	# unknown top-level field
	var b5 := good.duplicate(true)
	b5["unknown"] = 1
	assert_int(SchemaCheck.validate(b5, schema).size()).is_equal(1)
	# unknown trigger event
	var b6 := good.duplicate(true)
	((b6["objectives"] as Array)[0] as Dictionary)["when"] = {"event": "nonsense"}
	assert_int(SchemaCheck.validate(b6, schema).size()).is_equal(1)
	# wrong type for a nested field
	var b7 := good.duplicate(true)
	b7["order"] = "first"
	assert_int(SchemaCheck.validate(b7, schema).size()).is_equal(1)
	# map kind must be one of the enum
	var b8 := good.duplicate(true)
	((b8["maps"] as Array)[0] as Dictionary)["kind"] = "space"
	assert_int(SchemaCheck.validate(b8, schema).size()).is_equal(1)
	# additionalProperties: false on start
	var b9 := good.duplicate(true)
	(b9["start"] as Dictionary)["extra"] = true
	assert_int(SchemaCheck.validate(b9, schema).size()).is_equal(1)


func test_script_linter() -> void:
	var good := "extends QuestBase\n\nfunc on_start() -> void:\n\tctx.say(\"hello\")\n"
	assert_int(QuestValidator.lint_script_text(good).size()).is_equal(0)
	var bad := "extends Node\n\nfunc on_start() -> void:\n\tget_node(\"/root/Core\")\n"
	var errs := QuestValidator.lint_script_text(bad)
	assert_bool(errs.size() >= 2).is_true()
	var bad2 := "extends QuestBase\n\nfunc f() -> void:\n\tvar t = get_tree()\n"
	assert_int(QuestValidator.lint_script_text(bad2).size()).is_equal(1)
