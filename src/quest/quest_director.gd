class_name QuestDirector
extends Node
## Host-side quest runtime. Owns the active quest's objective state, listens to
## the Events bus, runs quest.gd through a QuestCtx, grants rewards and exposes
## a compact state array for snapshots / the HUD tracker.

signal state_changed

var quest_id: String = ""
var manifest: Dictionary = {}
var objectives: Array = []
var obj_done: Array = []          # bool per objective
var flags: Dictionary = {}
var completed: bool = false
var quest_script: QuestBase = null
var ctx: QuestCtx = null
var world: Node = null            # GameWorld (toast + points); may be null in tests
var _counts: Dictionary = {}      # "enemy|<kind>" -> count
var _signals_connected := false

func start_quest(p_quest_id: String, p_world: Node) -> bool:
	quest_id = p_quest_id
	world = p_world
	manifest = Quests.get_manifest(quest_id)
	if manifest.is_empty():
		push_error("QuestDirector: unknown quest '%s'" % quest_id)
		return false
	objectives = manifest.get("objectives", [])
	obj_done.clear()
	for i in objectives.size():
		obj_done.append(false)
	flags.clear()
	completed = false
	_counts.clear()
	_connect_events()
	ctx = QuestCtx.new(self, quest_id)
	if quest_script == null:
		var sp := str(manifest.get("_script_path", ""))
		if sp != "" and ResourceLoader.exists(sp):
			var res: Variant = load(sp)
			if res is Script:
				var inst: Variant = (res as Script).new()
				if inst is QuestBase:
					quest_script = inst as QuestBase
					quest_script.quest_id = quest_id
					quest_script.attach(ctx)
					add_child(quest_script)
				else:
					push_error("QuestDirector: %s does not extend QuestBase" % sp)
					inst = null
	if quest_script != null:
		quest_script.on_start()
	state_changed.emit()
	return true

func _connect_events() -> void:
	if _signals_connected:
		return
	_signals_connected = true
	Events.map_entered.connect(func(map_id: String) -> void: _handle("map_entered", {"map": map_id}))
	Events.switch_activated.connect(func(tag: String) -> void: _handle("switch_activated", {"tag": tag}))
	Events.object_destroyed.connect(func(kind: String, tag: String) -> void: _handle("object_destroyed", {"kind": kind, "tag": tag}))
	Events.enemy_defeated.connect(func(kind: String, tag: String) -> void: _handle("enemy_defeated", {"kind": kind, "tag": tag}))
	Events.item_collected.connect(func(id: String) -> void: _handle("item_collected", {"id": id}))
	Events.npc_talked.connect(func(id: String) -> void: _handle("npc_talked", {"id": id}))
	Events.tool_used.connect(func(tool: String, tag: String) -> void: _handle("tool_used", {"tool": tool, "tag": tag}))
	Events.flag_set.connect(func(name: String) -> void: _handle("flag_set", {"name": name}))
	Events.dialogue_finished.connect(func(id: String) -> void: _handle("dialogue_finished", {"id": id}))
	Events.trigger_entered.connect(func(tag: String) -> void: _handle("trigger_entered", {"tag": tag}))
	Events.object_used.connect(func(tag: String) -> void: _handle("object_used", {"tag": tag}))

func _handle(ev: String, payload: Dictionary) -> void:
	if manifest.is_empty() or completed:
		return
	if ev == "enemy_defeated":
		var key := "enemy|" + str(payload.get("kind", ""))
		_counts[key] = int(_counts.get(key, 0)) + 1
	if quest_script != null:
		quest_script.on_event(ev, payload)
	if completed:
		return
	for i in objectives.size():
		if i < obj_done.size() and obj_done[i]:
			continue
		var when: Variant = (objectives[i] as Dictionary).get("when", {})
		if typeof(when) == TYPE_DICTIONARY and _matches(when as Dictionary, ev, payload):
			_complete(i)
			if completed:
				break

func _matches(when: Dictionary, ev: String, payload: Dictionary) -> bool:
	if when.has("all"):
		var arr: Variant = when["all"]
		if typeof(arr) != TYPE_ARRAY or (arr as Array).is_empty():
			return false
		for w in (arr as Array):
			if typeof(w) != TYPE_DICTIONARY or not _matches(w as Dictionary, ev, payload):
				return false
		return true
	if when.has("any"):
		var arr2: Variant = when["any"]
		if typeof(arr2) != TYPE_ARRAY:
			return false
		for w in (arr2 as Array):
			if typeof(w) == TYPE_DICTIONARY and _matches(w as Dictionary, ev, payload):
				return true
		return false
	var kind := str(when.get("event", ""))
	match kind:
		"map_entered":
			return ev == "map_entered" and str(payload.get("map", "")) == str(when.get("map", ""))
		"switch_activated":
			return ev == "switch_activated" and str(payload.get("tag", "")) == str(when.get("tag", ""))
		"object_destroyed":
			return ev == "object_destroyed" \
				and (not when.has("kind") or str(payload.get("kind", "")) == str(when["kind"])) \
				and (not when.has("tag") or str(payload.get("tag", "")) == str(when["tag"]))
		"enemy_defeated":
			return ev == "enemy_defeated" and _enemy_match(when, payload)
		"item_collected":
			return ev == "item_collected" and str(payload.get("id", "")) == str(when.get("id", ""))
		"npc_talked":
			return ev == "npc_talked" and str(payload.get("id", "")) == str(when.get("id", ""))
		"tool_used":
			if ev != "tool_used":
				return false
			if when.has("tool") and str(payload.get("tool", "")) != str(when["tool"]):
				return false
			if when.has("tag") and str(payload.get("tag", "")) != str(when["tag"]):
				return false
			return true
		"flag":
			return ev == "flag_set" and str(payload.get("name", "")) == str(when.get("name", ""))
		"dialogue_finished":
			return ev == "dialogue_finished" and str(payload.get("id", "")) == str(when.get("id", ""))
		"object_used":
			return ev == "object_used" and str(payload.get("tag", "")) == str(when.get("tag", ""))
		"script":
			return false
	return false

func _enemy_match(when: Dictionary, payload: Dictionary) -> bool:
	var want_kind := str(when.get("kind", ""))
	if want_kind != "" and str(payload.get("kind", "")) != want_kind:
		return false
	if when.has("tag") and str(payload.get("tag", "")) != str(when["tag"]):
		return false
	var need := maxi(1, int(when.get("count", 1)))
	if need > 1:
		return int(_counts.get("enemy|" + want_kind, 0)) >= need
	return true

func complete_objective(qid: String, oid: String, _from_script: bool = false) -> void:
	if qid != quest_id or completed:
		return
	for i in objectives.size():
		if str((objectives[i] as Dictionary).get("id", "")) == oid and not obj_done[i]:
			_complete(i)
			return

func _complete(i: int) -> void:
	if i < 0 or i >= obj_done.size() or obj_done[i]:
		return
	obj_done[i] = true
	var od: Dictionary = objectives[i]
	if quest_script != null:
		quest_script.on_objective_completed(str(od.get("id", "")))
	if world != null:
		world.quest_toast("Objective complete: %s" % str(od.get("text", "")))
	state_changed.emit()
	if not completed and _all_done():
		_finish()

func _all_done() -> bool:
	if obj_done.is_empty():
		return false
	for d in obj_done:
		if not d:
			return false
	return true

func _finish() -> void:
	completed = true
	if quest_script != null:
		quest_script.on_complete()
	var pts := 0
	var rw: Variant = manifest.get("rewards", {})
	if typeof(rw) == TYPE_DICTIONARY:
		pts = int((rw as Dictionary).get("points", 0))
	if pts > 0 and world != null:
		world.award_quest_points(pts)
	if world != null:
		world.quest_toast("Quest complete: %s  (+%d embers)" % [str(manifest.get("title", quest_id)), pts])
	state_changed.emit()

func set_flag(qid: String, name: String) -> void:
	if qid != quest_id or name == "":
		return
	if flags.has(name):
		return
	flags[name] = true
	Events.flag_set.emit(name)

func get_flag(name: String) -> bool:
	return flags.has(name)

func award_points(qid: String, amount: int) -> void:
	if qid != quest_id or amount <= 0:
		return
	if world != null:
		world.award_quest_points(amount)

func say(qid: String, text: String) -> void:
	if qid != quest_id:
		return
	if world != null:
		world.quest_toast(text)

## Compact state for snapshots / HUD: [quest_id, [done 0|1 ...], completed 0|1, [flags]]
func snapshot_state() -> Array:
	if manifest.is_empty():
		return []
	var done: Array = []
	for d in obj_done:
		done.append(1 if d else 0)
	var fl: Array = flags.keys()
	fl.sort()
	return [quest_id, done, 1 if completed else 0, fl]
