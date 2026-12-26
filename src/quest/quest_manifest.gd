class_name QuestManifest
extends RefCounted
## Parses + normalises quest.json manifests (format 1) and checks their
## structure against quests/quest.schema.json.

const SCHEMA_PATH := "res://quests/quest.schema.json"

const TRIGGER_EVENTS: Array[String] = [
	"map_entered", "switch_activated", "object_destroyed", "enemy_defeated",
	"item_collected", "npc_talked", "tool_used", "flag", "dialogue_finished",
	"object_used", "script",
]

static var _schema: Dictionary = {}

static func schema() -> Dictionary:
	if _schema.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_schema = parsed
	return _schema

## Structural check against the JSON schema — list of human-readable errors.
static func check_structure(manifest: Dictionary) -> Array[String]:
	return SchemaCheck.validate(manifest, schema())

## Parse one quest folder (folder name under res://quests/).
## Returns {"ok": bool, "errors": Array[String], "manifest": Dictionary}.
## A valid manifest is normalised with:
##   "_dir"          res://quests/<id>
##   "_map_files"    { map_id: res path }
##   "_script_path"  res path of quest.gd ("" when the manifest has no script)
static func parse(quest_dir: String) -> Dictionary:
	var out := {"ok": false, "errors": [], "manifest": {}}
	var folder := "res://quests/%s" % quest_dir
	var path := folder + "/quest.json"
	if not FileAccess.file_exists(path):
		(out.errors as Array).append("%s: missing quest.json" % quest_dir)
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		(out.errors as Array).append("%s: quest.json is not a JSON object" % quest_dir)
		return out
	var m: Dictionary = parsed
	out.manifest = m
	for e in check_structure(m):
		(out.errors as Array).append("%s: %s" % [quest_dir, e])
	if typeof(m.get("id", null)) == TYPE_STRING and str(m["id"]) != quest_dir:
		(out.errors as Array).append("%s: id '%s' must equal the folder name" % [quest_dir, str(m["id"])])
	if not (out.errors as Array).is_empty():
		out.ok = false
		return out
	# normalise
	m["_dir"] = folder
	var map_files := {}
	for mv in (m.get("maps", []) as Array):
		if typeof(mv) == TYPE_DICTIONARY:
			var md: Dictionary = mv
			map_files[str(md.get("id", ""))] = folder + "/" + str(md.get("file", ""))
	m["_map_files"] = map_files
	if typeof(m.get("script", null)) == TYPE_STRING and str(m["script"]) != "":
		m["_script_path"] = folder + "/" + str(m["script"])
	else:
		m["_script_path"] = ""
	out.ok = true
	return out
