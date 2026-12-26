extends Node
## Quests autoload — discovers quest folders under res://quests/, holds their
## normalised manifests and answers room / tracker queries.

const DIR := "res://quests"

var manifests: Dictionary = {}        # quest id -> normalised manifest
var load_errors: Array[String] = []

func _ready() -> void:
	reload()

func reload() -> void:
	manifests.clear()
	load_errors.clear()
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	var dirs: Array[String] = []
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			dirs.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	dirs.sort()
	for d in dirs:
		if not FileAccess.file_exists("%s/%s/quest.json" % [DIR, d]):
			continue  # plain folder, not a quest
		var res := QuestManifest.parse(d)
		if bool(res.ok):
			var m: Dictionary = res.manifest
			manifests[str(m["id"])] = m
		else:
			for e in (res.errors as Array):
				load_errors.append(str(e))

## Quest ids sorted by manifest order, then id.
func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in manifests:
		ids.append(str(id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var oa := int(manifests[a].get("order", 0))
		var ob := int(manifests[b].get("order", 0))
		if oa != ob:
			return oa < ob
		return a < b)
	return ids

func get_manifest(id: String) -> Dictionary:
	if manifests.has(id):
		return manifests[id]
	return {}

## res path of the map a quest starts in ("" when unknown).
func room_for_quest(id: String) -> String:
	var m := get_manifest(id)
	if m.is_empty():
		return ""
	var start_d: Variant = m.get("start", {})
	var start_map := ""
	if typeof(start_d) == TYPE_DICTIONARY:
		start_map = str((start_d as Dictionary).get("map", ""))
	var files: Variant = m.get("_map_files", {})
	if typeof(files) == TYPE_DICTIONARY:
		return str((files as Dictionary).get(start_map, ""))
	return ""

## The room the first quest (by order) starts in — "" when there are no quests.
func first_room() -> String:
	var ids := all_ids()
	if ids.is_empty():
		return ""
	return room_for_quest(ids[0])

## Quest id whose start.map is this room ("" when the room is not a quest start).
func quest_starting_at(room_path: String) -> String:
	if room_path == "":
		return ""
	for id in all_ids():
		if room_for_quest(id) == room_path:
			return id
	return ""

## Quest-local map id for a room path ("" when not part of the quest).
func map_id_for_room(qid: String, room_path: String) -> String:
	var m := get_manifest(qid)
	var files: Variant = m.get("_map_files", {})
	if typeof(files) == TYPE_DICTIONARY:
		for mid in (files as Dictionary):
			if str((files as Dictionary)[mid]) == room_path:
				return str(mid)
	return ""

## HUD tracker lines from a snapshot state array:
##   [quest_id, [done 0/1 per objective], completed 0/1, [flags...]]  ("" -> [])
func tracker_lines(state: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(state) != TYPE_ARRAY or (state as Array).is_empty():
		return out
	var st: Array = state
	if st.is_empty():
		return out
	var m := get_manifest(str(st[0]))
	if m.is_empty():
		return out
	var done_flag := st.size() > 2 and int(st[2]) == 1
	out.append(("QUEST COMPLETE: " if done_flag else "QUEST: ") + str(m.get("title", "")))
	var objs: Array = m.get("objectives", [])
	var done: Array = []
	if st.size() > 1 and typeof(st[1]) == TYPE_ARRAY:
		done = st[1]
	for i in objs.size():
		var is_done := i < done.size() and int(done[i]) == 1
		out.append(("[x] " if is_done else "[ ] ") + str((objs[i] as Dictionary).get("text", "")))
	return out
