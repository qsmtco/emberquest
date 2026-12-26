class_name QuestValidator
extends RefCounted
## Validates quest folders against docs/IMPLEMENTATION-PLAN.md §4 (format 1).
## Shared by tools/validate_quests.gd and tests/quests/test_all_quests.gd.
##
## Per quest: schema + id/folder, map files + layers, start spawn, per-map
## reachability (walls, water, tag-linked gates opened by reachable plates),
## objective trigger vocabulary + referenced tags/kinds/flags/dialogue,
## gate→switch links, reward ids, dialogue/sprites, quest.gd lint.
## Cross quest: unique order, prerequisites exist + have lower order + acyclic.

const QUESTS_DIR := "res://quests"
const KNOWN_CORE_ENEMIES: Array[String] = ["core:slime"]
const CORE_TOOLS: Array[String] = ["bow", "bombs", "hookshot", "boomerang", "hammer", "lantern"]
const SCRIPT_FORBIDDEN: Array[String] = [
	"get_node(", "get_tree(", "preload(", " load(", "multiplayer", "rpc(", "rpc_id(",
	"Input.", "ProjectSettings", "FileAccess", "DirAccess", "OS.", "/root",
]
const TRIGGER_FIELDS := {
	"map_entered": "map", "switch_activated": "tag", "enemy_defeated": "kind",
	"item_collected": "id", "npc_talked": "id", "tool_used": "tool",
	"flag": "name", "dialogue_finished": "id",
}

static func validate_all() -> Dictionary:
	var out := {"errors": [], "warnings": [], "quests": [], "ok": false}
	var errors: Array = out.errors
	var warnings: Array = out.warnings
	var dirs: Array[String] = []
	var dir := DirAccess.open(QUESTS_DIR)
	if dir != null:
		dir.list_dir_begin()
		var entry := dir.get_next()
		while entry != "":
			if dir.current_is_dir() and not entry.begins_with(".") \
					and FileAccess.file_exists("%s/%s/quest.json" % [QUESTS_DIR, entry]):
				dirs.append(entry)
			entry = dir.get_next()
		dir.list_dir_end()
	dirs.sort()
	out.quests = dirs

	var parsed := {}
	for qd in dirs:
		var res := QuestManifest.parse(qd)
		for e in (res.errors as Array):
			errors.append(str(e))
		if bool(res.ok):
			parsed[qd] = res.manifest

	# order uniqueness
	var orders := {}
	for qd in parsed:
		var o := int((parsed[qd] as Dictionary).get("order", 0))
		if orders.has(o):
			errors.append("%s: order %d is already used by %s" % [qd, o, str(orders[o])])
		else:
			orders[o] = qd
	# prerequisites: exist, lower order; then cycle detection
	for qd in parsed:
		var m: Dictionary = parsed[qd]
		for pre_v in m.get("prerequisites", []):
			var pre := str(pre_v)
			if not parsed.has(pre):
				errors.append("%s: prerequisite '%s' is not a quest folder" % [qd, pre])
			elif int((parsed[pre] as Dictionary).get("order", 0)) >= int(m.get("order", 0)):
				errors.append("%s: prerequisite '%s' must have a lower order" % [qd, pre])
	var state := {}
	for qd in parsed:
		_cycle_check(qd, parsed, state, errors)

	# per-quest content
	for qd in parsed:
		_validate_content(qd, parsed[qd], errors, warnings)

	out.ok = errors.is_empty()
	return out

static func _cycle_check(qd: String, parsed: Dictionary, state: Dictionary, errors: Array) -> bool:
	if int(state.get(qd, 0)) == 2:
		return false
	if int(state.get(qd, 0)) == 1:
		errors.append("%s: prerequisite cycle detected" % qd)
		return true
	state[qd] = 1
	var m: Dictionary = parsed[qd]
	for pre_v in m.get("prerequisites", []):
		var pre := str(pre_v)
		if parsed.has(pre):
			if _cycle_check(pre, parsed, state, errors):
				state[qd] = 2
				return true
	state[qd] = 2
	return false

static func _validate_content(qd: String, m: Dictionary, errors: Array, warnings: Array) -> void:
	# ---- maps ----
	var info := {}
	var map_ids := {}
	for mv_v in m.get("maps", []):
		var mv: Dictionary = mv_v
		var mid := str(mv.get("id", ""))
		var rel := str(mv.get("file", ""))
		if map_ids.has(mid):
			errors.append("%s: duplicate map id '%s'" % [qd, mid])
			continue
		map_ids[mid] = true
		var path := "%s/%s/%s" % [QUESTS_DIR, qd, rel]
		if not FileAccess.file_exists(path):
			errors.append("%s: map '%s' file missing: %s" % [qd, mid, rel])
			continue
		var mp := MapLoader.load_map(path)
		var lnames: Array = mp.get("layer_names", [])
		var sum := _map_summary(mp)
		for l_v in (mp.layers as Dictionary).values():
			if l_v is Node:
				(l_v as Node).free()
		if int(sum.w) <= 0 or int(sum.h) <= 0:
			errors.append("%s: map '%s' has no size" % [qd, mid])
			continue
		for req in ["ground", "walls"]:
			if not lnames.has(req):
				errors.append("%s: map '%s' is missing the '%s' tile layer" % [qd, mid, req])
		if not lnames.has("world"):
			warnings.append("%s: map '%s' has no 'world' object layer" % [qd, mid])
		info[mid] = sum

	# ---- start + reachability ----
	var start_d: Dictionary = m.get("start", {})
	var start_map := str(start_d.get("map", ""))
	var start_spawn := str(start_d.get("spawn", ""))
	if not map_ids.has(start_map):
		errors.append("%s: start.map '%s' is not listed in maps[]" % [qd, start_map])
	elif info.has(start_map):
		var spawns: Dictionary = (info[start_map] as Dictionary).spawns
		if not spawns.has(start_spawn):
			errors.append("%s: start.spawn '%s' not found in map '%s'" % [qd, start_spawn, start_map])
	for mid in info:
		var sum2: Dictionary = info[mid]
		var st := ""
		if mid == start_map and (sum2.spawns as Dictionary).has(start_spawn):
			st = start_spawn
		var reach := _map_reachability(sum2, st)
		sum2["reach"] = reach.reach
		if (reach.reach as Dictionary).is_empty():
			errors.append("%s: map '%s' has no reachable spawn point" % [qd, mid])
	# gates need a linked switch
	for mid in info:
		var sum3: Dictionary = info[mid]
		for gtag_v in (sum3.gate_tags as Array):
			if not _any_map_has(info, "switch_tags", str(gtag_v)):
				errors.append("%s: map '%s': gate tag '%s' has no linked switch" % [qd, mid, str(gtag_v)])

	# ---- dialogue (ids needed by triggers) ----
	var dialogue_ids := {}
	for dv_v in m.get("dialogue", []):
		var dv: Dictionary = dv_v
		var did := str(dv.get("id", ""))
		dialogue_ids[did] = true
		var dp := "%s/%s/%s" % [QUESTS_DIR, qd, str(dv.get("file", ""))]
		if not FileAccess.file_exists(dp):
			errors.append("%s: dialogue '%s' file missing: %s" % [qd, did, str(dv.get("file", ""))])
		elif typeof(JSON.parse_string(FileAccess.get_file_as_string(dp))) != TYPE_DICTIONARY:
			errors.append("%s: dialogue '%s' is not a JSON object" % [qd, did])

	# ---- script (needed by flag triggers) ----
	var script_text := _load_script_text(qd, m, errors)

	# ---- objectives ----
	var seen_obj := {}
	for ov_v in m.get("objectives", []):
		var ov: Dictionary = ov_v
		var oid := str(ov.get("id", ""))
		if seen_obj.has(oid):
			errors.append("%s: duplicate objective id '%s'" % [qd, oid])
		seen_obj[oid] = true
		var when: Variant = ov.get("when", {})
		if typeof(when) == TYPE_DICTIONARY:
			_validate_trigger(qd, when as Dictionary, "objectives.%s.when" % oid, info, m, script_text, dialogue_ids, errors)

	# ---- rewards ----
	var local_items := {}
	for it_v in m.get("items", []):
		if typeof(it_v) == TYPE_DICTIONARY:
			local_items[str((it_v as Dictionary).get("id", ""))] = true
	var rw: Variant = m.get("rewards", {})
	if typeof(rw) == TYPE_DICTIONARY:
		for key in ["items", "tools"]:
			for id_v in (rw as Dictionary).get(key, []):
				var rid := str(id_v)
				if not rid.begins_with("core:") and not local_items.has(rid):
					errors.append("%s: reward %s '%s' is neither core:... nor declared in the manifest" % [qd, key, rid])

	# ---- sprites ----
	for sv in m.get("sprites", []):
		var sp := "%s/%s/%s" % [QUESTS_DIR, qd, str(sv)]
		if not FileAccess.file_exists(sp):
			errors.append("%s: sprite missing: %s" % [qd, str(sv)])

static func _validate_trigger(qd: String, when: Dictionary, where: String, info: Dictionary, m: Dictionary, script_text: String, dialogue_ids: Dictionary, errors: Array) -> void:
	if when.has("all") or when.has("any"):
		if when.has("all") and when.has("any"):
			errors.append("%s: %s: a trigger cannot have both all and any" % [qd, where])
		var key := "all" if when.has("all") else "any"
		var arr_v: Variant = when[key]
		if typeof(arr_v) != TYPE_ARRAY or (arr_v as Array).is_empty():
			errors.append("%s: %s: '%s' must be a non-empty list of triggers" % [qd, where, key])
			return
		for i in (arr_v as Array).size():
			var sub: Variant = (arr_v as Array)[i]
			if typeof(sub) != TYPE_DICTIONARY:
				errors.append("%s: %s: %s[%d] is not a trigger object" % [qd, where, key, i])
			else:
				_validate_trigger(qd, sub as Dictionary, "%s.%s[%d]" % [where, key, i], info, m, script_text, dialogue_ids, errors)
		return
	var ev := str(when.get("event", ""))
	if not QuestManifest.TRIGGER_EVENTS.has(ev):
		errors.append("%s: %s: unknown trigger event '%s'" % [qd, where, ev])
		return
	if TRIGGER_FIELDS.has(ev) and not when.has(TRIGGER_FIELDS[ev]):
		errors.append("%s: %s: trigger '%s' needs a '%s' field" % [qd, where, ev, TRIGGER_FIELDS[ev]])
		return
	match ev:
		"map_entered":
			var mid := str(when.get("map", ""))
			if not (m.get("_map_files", {}) as Dictionary).has(mid):
				errors.append("%s: %s: map_entered references unknown map '%s'" % [qd, where, mid])
		"switch_activated":
			var tag := str(when.get("tag", ""))
			if not _any_map_has(info, "switch_tags", tag):
				errors.append("%s: %s: no switch with tag '%s' in the quest's maps" % [qd, where, tag])
			else:
				var reachable := false
				for mid2 in info:
					var sum: Dictionary = info[mid2]
					for pv in (sum.plates as Array):
						var pd: Dictionary = pv
						if str(pd.tag) == tag and (sum.reach as Dictionary).has(pd.tile):
							reachable = true
				if not reachable:
					errors.append("%s: %s: switch '%s' is not reachable from the map spawn" % [qd, where, tag])
		"enemy_defeated":
			var k := str(when.get("kind", ""))
			if not (KNOWN_CORE_ENEMIES.has(k) or _local_entity(m, "enemies", k)):
				errors.append("%s: %s: unknown enemy kind '%s'" % [qd, where, k])
			else:
				var ok := false
				for mid3 in info:
					var sum2: Dictionary = info[mid3]
					for ev2 in (sum2.enemies as Array):
						var ed: Dictionary = ev2
						if str(ed.kind) == k and (sum2.reach as Dictionary).has(ed.tile):
							ok = true
				if not ok:
					errors.append("%s: %s: no reachable enemy of kind '%s' in the quest's maps" % [qd, where, k])
		"item_collected":
			var id := str(when.get("id", ""))
			if not id.begins_with("core:") and not _local_entity(m, "items", id):
				errors.append("%s: %s: item_collected references unknown item '%s'" % [qd, where, id])
		"npc_talked":
			var nid := str(when.get("id", ""))
			if not _npc_exists(info, nid):
				errors.append("%s: %s: npc_talked references unknown npc '%s'" % [qd, where, nid])
		"tool_used":
			var tool := str(when.get("tool", ""))
			var bare := tool.substr(5) if tool.begins_with("core:") else tool
			if not CORE_TOOLS.has(bare):
				errors.append("%s: %s: tool_used references unknown tool '%s'" % [qd, where, tool])
		"flag":
			var fname := str(when.get("name", ""))
			if script_text == "" or not script_text.contains("\"%s\"" % fname):
				errors.append("%s: %s: flag '%s' is never set by the quest script" % [qd, where, fname])
		"dialogue_finished":
			var did := str(when.get("id", ""))
			if not dialogue_ids.has(did):
				errors.append("%s: %s: dialogue_finished references unknown dialogue '%s'" % [qd, where, did])
		"object_destroyed", "script":
			pass

# ── map summaries + reachability ──────────────────────────────────────────

static func _map_summary(mp: Dictionary) -> Dictionary:
	var w := int(mp.get("width", 0))
	var h := int(mp.get("height", 0))
	var tile := int(mp.get("tile", 32))
	var meta := MapLoader.tileset_meta()
	var cols := int(meta.get("columns", 8))
	var collide: Array = []
	for c in meta.get("collide", []):
		collide.append(int(c))
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	blocked.fill(0)
	var layers: Dictionary = mp.get("layers", {})
	for lname in ["ground", "detail", "walls", "overhead"]:
		if not layers.has(lname):
			continue
		var l: TileMapLayer = layers[lname]
		for cell_v in l.get_used_cells():
			var cell: Vector2i = cell_v
			if cell.x < 0 or cell.y < 0 or cell.x >= w or cell.y >= h:
				continue
			var ac := l.get_cell_atlas_coords(cell)
			var idx := ac.y * cols + ac.x
			if idx in collide:
				blocked[cell.y * w + cell.x] = 1
	var spawns := {}
	var gate_tags: Array = []
	var gates := {}
	var plates: Array = []
	var switch_tags: Array = []
	var enemies: Array = []
	var npc_ids: Array = []
	for o_v in mp.get("objects", []):
		var o: Dictionary = o_v
		var props: Dictionary = o.props
		var tile_pos := Vector2i(int(float(o.x) / float(tile)), int(float(o.y) / float(tile)))
		match str(o.type):
			"spawn":
				spawns[str(props.get("tag", o.name))] = tile_pos
			"gate":
				var gt := str(props.get("tag", o.name))
				gates[tile_pos] = gt
				if not gate_tags.has(gt):
					gate_tags.append(gt)
			"switch":
				var st := str(props.get("tag", o.name))
				plates.append({"tag": st, "tile": tile_pos})
				if not switch_tags.has(st):
					switch_tags.append(st)
			"enemy":
				enemies.append({"kind": str(props.get("kind", "core:slime")), "tile": tile_pos})
			"npc":
				npc_ids.append(str(props.get("id", o.name)))
	return {
		"w": w, "h": h, "tile": tile, "blocked": blocked,
		"spawns": spawns, "gates": gates, "gate_tags": gate_tags,
		"plates": plates, "switch_tags": switch_tags,
		"enemies": enemies, "npc_ids": npc_ids,
	}

## BFS reachable tiles from the spawn; gate tiles block unless a plate with
## the same tag is reachable (iterated to a fixpoint).
static func _map_reachability(sum: Dictionary, start_tag: String = "") -> Dictionary:
	var w := int(sum.w)
	var h := int(sum.h)
	var spawns: Dictionary = sum.spawns
	var start_tile := Vector2i(-1, -1)
	if start_tag != "" and spawns.has(start_tag):
		start_tile = spawns[start_tag]
	elif spawns.has("start"):
		start_tile = spawns["start"]
	elif not spawns.is_empty():
		start_tile = spawns.values()[0]
	var out := {"start_tile": start_tile, "reach": {}, "open_tags": {}}
	if start_tile.x < 0:
		return out
	var open_tags := {}
	var gates: Dictionary = sum.gates
	var plates: Array = sum.plates
	var reach := {}
	for pass_i in 8:
		reach = _bfs(w, h, sum.blocked, gates, open_tags, start_tile)
		var changed := false
		for pv in plates:
			var pd: Dictionary = pv
			var t: Vector2i = pd.tile
			if reach.has(t) and not open_tags.has(str(pd.tag)):
				open_tags[str(pd.tag)] = true
				changed = true
		if not changed:
			break
	out.reach = reach
	out.open_tags = open_tags
	return out

static func _bfs(w: int, h: int, blocked: PackedByteArray, gates: Dictionary, open_tags: Dictionary, start: Vector2i) -> Dictionary:
	var seen := {}
	if start.x < 0 or start.y < 0 or start.x >= w or start.y >= h:
		return seen
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cur.x + d.x
			var ny: int = cur.y + d.y
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var n := Vector2i(nx, ny)
			if seen.has(n):
				continue
			if blocked[ny * w + nx] == 1:
				continue
			if gates.has(n) and not open_tags.has(str(gates[n])):
				continue
			seen[n] = true
			queue.append(n)
	return seen

# ── helpers ───────────────────────────────────────────────────────────────

static func _any_map_has(info: Dictionary, field: String, value: String) -> bool:
	for mid in info:
		for v in ((info[mid] as Dictionary)[field] as Array):
			if str(v) == value:
				return true
	return false

static func _local_entity(m: Dictionary, list_key: String, id: String) -> bool:
	for ev_v in m.get(list_key, []):
		if typeof(ev_v) == TYPE_DICTIONARY and str((ev_v as Dictionary).get("id", "")) == id:
			return true
	return false

static func _npc_exists(info: Dictionary, id: String) -> bool:
	for mid in info:
		if ((info[mid] as Dictionary).npc_ids as Array).has(id):
			return true
	return false

static func _load_script_text(qd: String, m: Dictionary, errors: Array) -> String:
	var sp := str(m.get("_script_path", ""))
	if sp == "":
		return ""
	if not FileAccess.file_exists(sp):
		errors.append("%s: quest script missing: %s" % [qd, sp.get_file()])
		return ""
	var text := FileAccess.get_file_as_string(sp)
	for e in lint_script_text(text):
		errors.append("%s: quest script: %s" % [qd, e])
	return text

## Lint a quest.gd for the allowed surface (plain text scan).
static func lint_script_text(text: String) -> Array[String]:
	var out: Array[String] = []
	if not ("extends QuestBase" in text):
		out.append("must extend QuestBase")
	for bad in SCRIPT_FORBIDDEN:
		if text.contains(bad):
			out.append("may only talk through ctx (found '%s')" % bad)
	return out
