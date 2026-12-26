extends SceneTree
## Headless quest validator.
## Usage: godot --headless --path . --script res://tools/validate_quests.gd
##
## Runs QuestValidator (docs/IMPLEMENTATION-PLAN.md §4) over res://quests/*/
## and exits 0 (pass) / 1 (errors). The same validator runs inside the gdUnit
## suite tests/quests/test_all_quests.gd.

func _initialize() -> void:
	var res := QuestValidator.validate_all()
	var errors: Array = res.get("errors", [])
	var warnings: Array = res.get("warnings", [])
	var quests: Array = res.get("quests", [])
	if quests.is_empty():
		print("validate_quests: 0 quest folders under res://quests/ — nothing to validate (OK)")
	else:
		print("validate_quests: %d quest folder(s): %s" % [quests.size(), ", ".join(quests)])
	for w in warnings:
		print("validate_quests: WARN: %s" % str(w))
	if errors.is_empty():
		print("validate_quests: PASS")
		quit(0)
	else:
		for e in errors:
			printerr("validate_quests: ERROR: " + str(e))
		print("validate_quests: FAIL (%d error(s))" % errors.size())
		quit(1)
