extends SceneTree
## Headless quest validator.
## Usage: godot --headless --path . --script res://tools/validate_quests.gd
##
## Scans res://quests/*/ and validates every quest folder. Full rule set is
## listed in docs/IMPLEMENTATION-PLAN.md §4 (implemented in M3); M0 discovers
## quest folders and reports, so the gate is wired from day one.

func _initialize() -> void:
	var errors: Array[String] = []
	var quests := _discover_quests()
	if quests.is_empty():
		print("validate_quests: 0 quest folders under res://quests/ — nothing to validate yet (OK)")
	else:
		print("validate_quests: %d quest folder(s): %s" % [quests.size(), ", ".join(quests)])
		for q in quests:
			_validate_quest(q, errors)
	if errors.is_empty():
		print("validate_quests: PASS")
		quit(0)
	else:
		for e in errors:
			printerr("validate_quests: ERROR: " + e)
		print("validate_quests: FAIL (%d error(s))" % errors.size())
		quit(1)

func _discover_quests() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open("res://quests")
	if dir == null:
		return out
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			out.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out

## M0: only the manifest must exist and parse. M3 adds the full checks.
func _validate_quest(quest_dir: String, errors: Array[String]) -> void:
	var path := "res://quests/%s/quest.json" % quest_dir
	if not FileAccess.file_exists(path):
		errors.append("%s: missing quest.json" % quest_dir)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		errors.append("%s: quest.json is not a JSON object" % quest_dir)
		return
	var manifest: Dictionary = parsed
	if manifest.get("id", "") != quest_dir:
		errors.append("%s: manifest id %s != folder name" % [quest_dir, str(manifest.get("id", ""))])
	if int(manifest.get("format", 0)) != 1:
		errors.append("%s: manifest format must be 1" % quest_dir)
