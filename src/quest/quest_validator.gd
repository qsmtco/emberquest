class_name QuestValidator
extends RefCounted
## Validates quest folders against docs/IMPLEMENTATION-PLAN.md §4 (format 1).
## Shared by tools/validate_quests.gd and tests/quests/test_all_quests.gd.
##
## Per quest: schema + id/folder, map files + layers, start spawn, per-map
## reachability (walls/water; pits; bridges opened by reachable/latchable
## switches; gates opened by reachable plates or activatable crystal/hook
## latches — crystals/hooks can be hit along a clear line; locked gates opened
## by keys from reachable key chests), door targets + arrival spawns, trigger
## vocabulary + referenced tags/kinds/flags/dialogue/tools/objects, gate and
## bridge switch links, reward ids, dialogue/sprites, quest.gd lint, and
## toolkit coverage: bow / bombs / hookshot / lantern must exist in the party
## for every party size 1–4 whenever the quest needs them.
## Cross quest: unique order, prerequisites exist + lower order + acyclic.

const QUESTS_DIR := "res://quests"
const KNOWN_CORE_ENEMIES: Array[String] = ["core:slime", "core:skeleton", "core:pig", "core:bat", "core:mushroom", "core:spider", "core:ghost", "core:goblin", "core:mimic", "core:stone-golem"]
const CORE_TOOLS: Array[String] = ["bow", "bombs", "hookshot", "boomerang", "hammer", "lantern"]
const SCRIPT_FORBIDDEN: Array[String] = [
	"get_node(", "get_tree(", "preload(", " load(", "multiplayer", "rpc(", "rpc_id(",
	"Input.", "ProjectSettings", "FileAccess", "DirAccess", "OS.", "/root",
]
const TRIGGER_FIELDS := {
	"map_entered": "map", "switch_activated": "tag", "enemy_defeated": "kind",
	"item_collected": "id", "npc_talked": "id", "tool_used": "tool",
	"flag": "name", "dialogue_finished": "id", "object_used": "tag",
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

	var orders := {}
	for qd in parsed:
		var o := int((parsed[qd] as Dictionary).get("order", 0))
		if orders.has(o):
			errors.append("%s: order %d is already used by %s" % [qd, o, str(orders[o])])
		else:
			orders[o] = qd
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

# ── toolkit coverage ──────────────────────────────────────────────────────

static func party_has_tool(party: int, tool: String) -> bool:
	for slot in party:
		if tool in Toolkit.tools_for(party, slot):
			return true
	return false

## True when `tool` is held by someone in the party at every size 1..4.
static func tool_available_all_sizes(tool: String) -> bool:
	for n in [1, 2, 3, 4]:
		if not party_has_tool(n, tool):
			return false
	return true

# ── per-quest content ─────────────────────────────────────────────────────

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
		var is_painted := PaintedMapLoader.is_painted_path(path)
		var mp := PaintedMapLoader.load_map(path) if is_painted else MapLoader.load_map(path)
		var lnames: Array = mp.get("layer_names", [])
		var sum := _map_summary(mp)
		for l_v in (mp.layers as Dictionary).values():
			if l_v is Node:
				(l_v as Node).free()
		if int(sum.w) <= 0 or int(sum.h) <= 0:
			errors.append("%s: map '%s' has no size" % [qd, mid])
			continue
		if is_painted:
			# M9 painted rooms have no tile layers: the background image is
			# the ground, collision polygons/circles are the walls.
			var bg := str(mp.get("background", ""))
			if bg == "" or not FileAccess.file_exists(bg):
				errors.append("%s: map '%s' painted background missing: %s" % [qd, mid, bg])
		else:
			for req in ["ground", "walls"]:
				if not lnames.has(req):
					errors.append("%s: map '%s' is missing the '%s' tile layer" % [qd, mid, req])
		if not lnames.has("world"):
			warnings.append("%s: map '%s' has no 'world' object layer" % [qd, mid])
		info[mid] = sum

	# ---- start + reachability (fixpoint per map) ----
	var start_d: Dictionary = m.get("start", {})
	var start_map := str(start_d.get("map", ""))
	var start_spawn := str(start_d.get("spawn", ""))
	if not map_ids.has(start_map):
		errors.append("%s: start.map '%s' is not listed in maps[]" % [qd, start_map])
	elif info.has(start_map):
		if not ((info[start_map] as Dictionary).spawns as Dictionary).has(start_spawn):
			errors.append("%s: start.spawn '%s' not found in map '%s'" % [qd, start_spawn, start_map])
	for mid in info:
		var sum2: Dictionary = info[mid]
		var st := ""
		if mid == start_map and (sum2.spawns as Dictionary).has(start_spawn):
			st = start_spawn
		var reach := _map_reachability(sum2, st)
		sum2["reach"] = reach.reach
		sum2["open_tags"] = reach.open_tags
		if (reach.reach as Dictionary).is_empty():
			errors.append("%s: map '%s' has no reachable spawn point" % [qd, mid])

	# ---- doors: target map + arrival spawn; bridges/gates: switch links ----
	for mid in info:
		var sum3: Dictionary = info[mid]
		for dv in (sum3.doors as Array):
			var d: Dictionary = dv
			var tm := str(d.to_map)
			var ts := str(d.to_spawn)
			if not map_ids.has(tm):
				errors.append("%s: map '%s': door '%s' goes to unknown map '%s'" % [qd, mid, str(d.name), tm])
			elif info.has(tm) and not ((info[tm] as Dictionary).spawns as Dictionary).has(ts):
				errors.append("%s: map '%s': door '%s' arrives at unknown spawn '%s' in '%s'" % [qd, mid, str(d.name), ts, tm])
		for bv in (sum3.bridges as Array):
			var b: Dictionary = bv
			if not _any_map_has(info, "switch_tags", str(b.switch)):
				errors.append("%s: map '%s': bridge '%s' switch tag '%s' has no switch" % [qd, mid, str(b.name), str(b.switch)])
		for gtag_v in (sum3.gate_tags as Array):
			if not _any_map_has(info, "switch_tags", str(gtag_v)):
				errors.append("%s: map '%s': gate tag '%s' has no linked switch" % [qd, mid, str(gtag_v)])
		for dsp_v in (sum3.decor_sprites as Array):
			var dsp := str(dsp_v)
			if dsp == "":
				continue
			var dpath := dsp if dsp.begins_with("res://") else "res://" + dsp
			if not FileAccess.file_exists(dpath):
				errors.append("%s: map '%s': decor sprite missing: %s" % [qd, mid, dsp])

	# ---- toolkit coverage ----
	var needs_crystal := false
	var needs_hook := false
	var needs_bomb := false
	var needs_lantern := false
	for mid in info:
		var sm: Dictionary = info[mid]
		for sv in (sm.switches as Array):
			var sd: Dictionary = sv
			if str(sd.kind) == "crystal":
				needs_crystal = true
			elif str(sd.kind) == "hook":
				needs_hook = true
		if not (sm.cracked as Array).is_empty():
			needs_bomb = true
		if bool(sm.dark):
			needs_lantern = true
	if needs_crystal and not tool_available_all_sizes("bow"):
		errors.append("%s: crystal switch requires the bow for every party size 1-4" % qd)
	if needs_hook and not tool_available_all_sizes("hookshot"):
		errors.append("%s: hook target requires the hookshot for every party size 1-4" % qd)
	if needs_bomb and not tool_available_all_sizes("bombs"):
		errors.append("%s: cracked wall requires bombs for every party size 1-4" % qd)
	if needs_lantern and not tool_available_all_sizes("lantern"):
		errors.append("%s: dark room requires the lantern for every party size 1-4" % qd)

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
	for mid in info:
		for nv in ((info[mid] as Dictionary).npcs as Array):
			var nd: Dictionary = nv
			if str(nd.dialogue) != "" and not dialogue_ids.has(str(nd.dialogue)):
				errors.append("%s: map '%s': npc '%s' uses unknown dialogue '%s'" % [qd, mid, str(nd.id), str(nd.dialogue)])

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
				var activate_ok := false
				for mid2 in info:
					if ((info[mid2] as Dictionary).open_tags as Dictionary).has(tag):
						activate_ok = true
				if not activate_ok:
					errors.append("%s: %s: switch '%s' can never be activated (unreachable plate, crystal or hook target)" % [qd, where, tag])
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
		"object_destroyed":
			var dk := str(when.get("kind", ""))
			var dtag := str(when.get("tag", ""))
			if dk == "cracked_wall":
				if dtag == "":
					errors.append("%s: %s: object_destroyed cracked_wall needs a tag" % [qd, where])
				var found := false
				for mid4 in info:
					var sum4: Dictionary = info[mid4]
					for cw_v in (sum4.cracked as Array):
						var cw: Dictionary = cw_v
						if str(cw.tag) == dtag and _near_reach(sum4, cw.tile):
							found = true
				if not found:
					errors.append("%s: %s: no reachable cracked_wall with tag '%s' in the quest's maps" % [qd, where, dtag])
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
		"object_used":
			var utag := str(when.get("tag", ""))
			if not _cage_exists(info, utag):
				errors.append("%s: %s: object_used references unknown object '%s'" % [qd, where, utag])
		"script":
			pass

# ── map summaries + reachability ──────────────────────────────────────────

static func _rect_tiles(o: Dictionary) -> Array:
	var out: Array = []
	var x := float(o.x)
	var y := float(o.y)
	var w := float(o.w)
	var h := float(o.h)
	if w <= 0.0 or h <= 0.0:
		return out
	var x0 := int(floor(x / 32.0))
	var y0 := int(floor(y / 32.0))
	var x1 := int(floor((x + w - 1.0) / 32.0))
	var y1 := int(floor((y + h - 1.0) / 32.0))
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			out.append(Vector2i(tx, ty))
	return out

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
	if bool(mp.get("painted", false)):
		# M9: rasterize painted collision polygons/circles (bridge deck and
		# dungeon doorway stay out of the blocked set in the source data).
		blocked = PaintedMapLoader.rasterize_blocked(mp, w, h)
	var layers: Dictionary = mp.get("layers", {})
	for lname in ["ground", "detail", "walls", "overhead"]:
		if not layers.has(lname):
			continue
		var l: TileMapLayer = layers[lname]
		for cell_v in l.get_used_cells():
			var cell: Vector2i = cell_v
			if cell.x < 0 or cell.y < 0 or cell.y >= h or cell.x >= w:
				continue
			var ac := l.get_cell_atlas_coords(cell)
			var idx := ac.y * cols + ac.x
			if idx in collide:
				blocked[cell.y * w + cell.x] = 1
	var spawns := {}
	var gate_tags: Array = []
	var gates := {}
	var locked_gates: Array = []
	var plates: Array = []
	var switches: Array = []
	var switch_tags: Array = []
	var chests: Array = []
	var cracked: Array = []
	var bridges: Array = []
	var pit_raw: Array = []
	var doors: Array = []
	var npcs: Array = []
	var cages: Array = []
	var enemies: Array = []
	var decor_sprites: Array = []
	var dark := false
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
			"locked_gate":
				locked_gates.append({"name": str(o.name), "tile": tile_pos})
			"switch":
				var kind := str(props.get("kind", "floor"))
				var st := str(props.get("tag", o.name))
				if kind == "floor":
					plates.append({"tag": st, "tile": tile_pos})
				else:
					switches.append({"name": str(o.name), "tag": st, "kind": kind, "tile": tile_pos})
				if not switch_tags.has(st):
					switch_tags.append(st)
			"chest":
				var content := str(props.get("content", ""))
				chests.append({"name": str(o.name), "tile": tile_pos, "content": content, "key": content == "key"})
			"cracked_wall":
				cracked.append({"name": str(o.name), "tag": str(props.get("tag", o.name)), "tile": tile_pos})
			"bridge":
				var btiles := _rect_tiles(o)
				bridges.append({"name": str(o.name), "switch": str(props.get("switch", props.get("tag", o.name))), "tiles": btiles})
			"pit":
				for t_v in _rect_tiles(o):
					pit_raw.append(t_v)
			"door":
				doors.append({"name": str(o.name), "tile": tile_pos, "to_map": str(props.get("to_map", "")), "to_spawn": str(props.get("to_spawn", "start"))})
			"npc":
				npcs.append({"id": str(props.get("id", o.name)), "tile": tile_pos, "dialogue": str(props.get("dialogue", ""))})
			"cage":
				cages.append({"id": str(props.get("id", o.name)), "tile": tile_pos})
			"enemy":
				enemies.append({"kind": str(props.get("kind", "core:slime")), "tile": tile_pos})
			"decor":
				decor_sprites.append(str(props.get("sprite", "")))
			"building":
				decor_sprites.append(str(props.get("sprite", "")))
				if str(props.get("to_map", "")) != "":
					doors.append({"name": str(o.name), "tile": tile_pos, "to_map": str(props.get("to_map", "")), "to_spawn": str(props.get("to_spawn", "start"))})
			"darkness":
				dark = true
	var bridge_tiles := {}
	for b_v in bridges:
		for t_v2 in ((b_v as Dictionary).tiles as Array):
			bridge_tiles[t_v2] = true
	var pit_tiles := {}
	for tp in pit_raw:
		if not bridge_tiles.has(tp):
			pit_tiles[tp] = true
	return {
		"w": w, "h": h, "tile": tile, "blocked": blocked,
		"spawns": spawns, "gates": gates, "gate_tags": gate_tags,
		"locked_gates": locked_gates, "plates": plates,
		"switches": switches, "switch_tags": switch_tags,
		"chests": chests, "cracked": cracked,
		"bridges": bridges, "pit_tiles": pit_tiles,
		"doors": doors, "npcs": npcs, "cages": cages, "enemies": enemies,
		"decor_sprites": decor_sprites, "dark": dark,
	}

## Fixpoint: plates reachable → tags; crystal/hook latches activatable → tags;
## keys from reachable key chests open locked gates; bridges/gates open by tag.
static func _map_reachability(sum: Dictionary, start_tag: String = "") -> Dictionary:
	var spawns: Dictionary = sum.spawns
	var start_tile := Vector2i(-1, -1)
	if start_tag != "" and spawns.has(start_tag):
		start_tile = spawns[start_tag]
	elif spawns.has("start"):
		start_tile = spawns["start"]
	elif not spawns.is_empty():
		start_tile = spawns.values()[0]
	var out := {"start_tile": start_tile, "reach": {}, "open_tags": {}, "open_bridge": {}, "open_locked": {}}
	if start_tile.x < 0:
		return out
	var open_tags := {}
	var open_bridge := {}
	var open_locked := {}
	var reach := {}
	for pass_i in 14:
		reach = _bfs_m4(sum, open_tags, open_bridge, open_locked, start_tile)
		var changed := false
		for pv in (sum.plates as Array):
			var pd: Dictionary = pv
			if reach.has(pd.tile) and not open_tags.has(str(pd.tag)):
				open_tags[str(pd.tag)] = true
				changed = true
		for sv in (sum.switches as Array):
			var sd: Dictionary = sv
			var stag := str(sd.tag)
			if open_tags.has(stag):
				continue
			var tool := "bow" if str(sd.kind) == "crystal" else "hookshot"
			if not tool_available_all_sizes(tool):
				continue
			if _latch_can_activate(sum, reach, sd.tile):
				open_tags[stag] = true
				changed = true
		var keys_avail := 0
		for cv in (sum.chests as Array):
			var cd: Dictionary = cv
			if bool(cd.key) and reach.has(cd.tile):
				keys_avail += 1
		if open_locked.size() < keys_avail:
			for lg_v in (sum.locked_gates as Array):
				var lg: Dictionary = lg_v
				if not open_locked.has(str(lg.name)):
					open_locked[str(lg.name)] = true
					changed = true
					break
		for bv in (sum.bridges as Array):
			var bd: Dictionary = bv
			if not open_bridge.has(str(bd.name)) and open_tags.has(str(bd.switch)):
				open_bridge[str(bd.name)] = true
				changed = true
		if not changed:
			break
	out.reach = reach
	out.open_tags = open_tags
	out.open_bridge = open_bridge
	out.open_locked = open_locked
	return out

## Crystal/hook target activatable: tile reachable, or a clear straight line
## (same row/column, up to 6 tiles, no wall between) from a reachable tile.
static func _latch_can_activate(sum: Dictionary, reach: Dictionary, t: Vector2i) -> bool:
	var w := int(sum.w)
	var h := int(sum.h)
	if reach.has(t):
		return true
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for step in range(1, 7):
			var c: Vector2i = t + d * step
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
				break
			if (sum.blocked as PackedByteArray)[c.y * w + c.x] == 1:
				break
			if reach.has(c):
				return true
	return false

static func _bfs_m4(sum: Dictionary, open_tags: Dictionary, open_bridge: Dictionary, open_locked: Dictionary, start: Vector2i) -> Dictionary:
	var w := int(sum.w)
	var h := int(sum.h)
	var dyn: PackedByteArray = (sum.blocked as PackedByteArray).duplicate()
	for pt_v in (sum.pit_tiles as Dictionary).keys():
		var pt: Vector2i = pt_v
		dyn[pt.y * w + pt.x] = 1
	for bv in (sum.bridges as Array):
		var bd: Dictionary = bv
		if not open_bridge.has(str(bd.name)):
			for t_v in (bd.tiles as Array):
				var bt: Vector2i = t_v
				dyn[bt.y * w + bt.x] = 1
	for lg_v in (sum.locked_gates as Array):
		var lg: Dictionary = lg_v
		if not open_locked.has(str(lg.name)):
			var lt: Vector2i = lg.tile
			dyn[lt.y * w + lt.x] = 1
	for gt_v in (sum.gates as Dictionary).keys():
		var gt: Vector2i = gt_v
		if not open_tags.has(str((sum.gates as Dictionary)[gt_v])):
			dyn[gt.y * w + gt.x] = 1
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
			if dyn[ny * w + nx] == 1:
				continue
			seen[n] = true
			queue.append(n)
	return seen

# ── helpers ───────────────────────────────────────────────────────────────

static func _near_reach(sum: Dictionary, tile: Vector2i) -> bool:
	var reach: Dictionary = sum.reach
	if reach.has(tile):
		return true
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if reach.has(tile + d):
			return true
	return false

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
		for nv in ((info[mid] as Dictionary).npcs as Array):
			if str((nv as Dictionary).id) == id:
				return true
	return false

static func _cage_exists(info: Dictionary, id: String) -> bool:
	for mid in info:
		for cv in ((info[mid] as Dictionary).cages as Array):
			if str((cv as Dictionary).id) == id:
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
