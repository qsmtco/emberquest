class_name GameWorld
extends Node2D
## One running session: a room + party + slimes + world props.
## Host-authoritative: the host (or dedicated server) simulates everything and
## streams snapshots at ~30 Hz; clients send input intents and render replicas.
##
## M2 systems: divided toolkit per party size + shrine swap, party points,
## ghost death + hold-interact revival, pressure plates → gates, heart drops.

const SNAPSHOT_EVERY := 2      # physics frames between snapshots (~30 Hz)
const CONTACT_DIST := 14.0
const PLATE_RADIUS := 13.0
const PICKUP_RADIUS := 13.0

var room_path: String = ""
var client_mode: bool = false

var room: Room
var entities: Node2D
var camera: Camera2D
var hud: Hud

var players: Dictionary = {}       # peer_id -> Player (host: simulated; client: replicas)
var slimes: Array = []             # host: simulated Slimes
var slimes_by_id: Dictionary = {}  # host: eid -> Slime; client: replicas
var gates: Dictionary = {}         # object name -> Gate
var plates: Dictionary = {}        # object name -> PressurePlate
var shrines: Array = []            # Array[Vector2]
var pickups: Dictionary = {}       # host: uid -> Pickup; client: replicas

# party wallet (host authoritative; clients mirror from snapshots)
var points: int = 0
var revives_done: int = 0

# M3: quest runtime (host) / last quest state seen in a snapshot (client)
var director: QuestDirector = null
var _client_quest_state: Array = []

var _frame := 0
var _snap_tick := 0
var _eid_next := 1
var _uid_next := 1
var _notified: Dictionary = {}     # host: peer ids already sent the start command
var _paused := false
var _last_client_mv := Vector2.ZERO
var _last_client_i := false
var _client_first_snap := false

# host: enemy scaling bookkeeping
var _slime_spawns: Array = []      # base spawn points from the room
var _base_enemy_count := 0
var _slime_hp_base := 1
var _last_party_size := 0
var _sandbox_respawn_t := 0.0

# local shrine menu (host-local or client)
var _menu_open := false
var _menu_row := 0
var _menu_partner := 0
var _menu_give := 0
var _menu_get := 0
var _menu_lines: Array[String] = []

func _ready() -> void:
	name = "GameWorld"
	# GameWorld itself keeps processing while the tree is paused (so it can
	# unpause); players/slimes stay pausable children.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if client_mode:
		_setup_client()
	else:
		_setup_host()

# ── construction (both sides) ──────────────────────────────────────────────

func _build_room() -> void:
	room = Room.from_map(room_path)
	add_child(room)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)
	for o_v in room.objects_of("gate"):
		var o: Dictionary = o_v
		var g := Gate.new()
		g.tag = str(o.props.get("tag", o.name))
		g.is_simulated = not client_mode
		g.position = Vector2(o.x, o.y)
		entities.add_child(g)
		gates[str(o.name)] = g
	for o_v in room.objects_of("switch"):
		var o2: Dictionary = o_v
		var pl := PressurePlate.new()
		pl.tag = str(o2.props.get("tag", o2.name))
		pl.position = Vector2(o2.x, o2.y)
		entities.add_child(pl)
		plates[str(o2.name)] = pl
	for o_v in room.objects_of("shrine"):
		var o3: Dictionary = o_v
		var sh := Shrine.new()
		sh.shrine_id = str(o3.props.get("id", o3.name))
		sh.position = Vector2(o3.x, o3.y)
		entities.add_child(sh)
		shrines.append(Vector2(o3.x, o3.y))
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(room.size_px.x)
	camera.limit_bottom = int(room.size_px.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	add_child(camera)
	camera.make_current()
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)

func _refresh_hud() -> void:
	if hud != null:
		hud.refresh(Net.roster, players, Net.local_peer_id, points, Balance.revive_cost(revives_done))

func _near_shrine(pos: Vector2) -> bool:
	var radius := Config.num("player", "shrine_radius", 26.0)
	for s in shrines:
		if pos.distance_to(s) <= radius:
			return true
	return false

# ── host ───────────────────────────────────────────────────────────────────

func _setup_host() -> void:
	points = Balance.start_points()
	_build_room()
	_collect_spawns()
	for i in _base_enemy_count:
		_spawn_slime(Vector2(_slime_spawns[i]))
	_start_quest_for_room()
	Net.roster_changed.connect(_sync_roster)
	Net.peer_left.connect(_on_peer_left)
	Net.intent_received.connect(_on_intent)
	_sync_roster()

func _collect_spawns() -> void:
	_slime_spawns.clear()
	for o_v in room.objects_of("enemy"):
		var o: Dictionary = o_v
		if str(o.props.get("kind", "core:slime")) == "core:slime":
			_slime_spawns.append(Vector2(float(o.x), float(o.y)))
	_base_enemy_count = _slime_spawns.size()

func _party_size() -> int:
	return maxi(1, Net.roster.size())

func _spawn_slime(pos: Vector2) -> Slime:
	var s := Slime.new()
	s.eid = _eid_next
	_eid_next += 1
	s.kind = "core:slime"
	s.is_simulated = true
	s.max_hp = Balance.enemy_hp(_slime_hp_base, _party_size())
	s.hp = s.max_hp
	s.position = pos
	entities.add_child(s)
	slimes.append(s)
	slimes_by_id[s.eid] = s
	return s

## Host: keep the enemy count in line with the party-size scaling.
func _scale_slime_population() -> void:
	if _slime_spawns.is_empty():
		return
	var target := Balance.enemy_count(_base_enemy_count, _party_size())
	while slimes.size() < target:
		var base: Vector2 = _slime_spawns[slimes.size() % _slime_spawns.size()]
		var offset := Vector2.ZERO
		if slimes.size() >= _base_enemy_count:
			offset = Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
		_spawn_slime(base + offset)

func _sync_roster() -> void:
	for pid in players.keys():
		if not Net.roster.has(pid):
			var gone: Player = players[pid]
			players.erase(pid)
			gone.queue_free()
	for pid_v in Net.roster.keys():
		var pid := int(pid_v)
		if not players.has(pid):
			var info: Dictionary = Net.roster[pid]
			var slot := int(info.get("slot", 0))
			var p := Player.new()
			p.is_simulated = true
			p.setup(pid, slot, str(info.get("name", "Hero")), Net.color_for_slot(slot))
			p.max_hp = int(Config.num("player", "max_hp", 3))
			p.hp = p.max_hp
			p.spawn_point = room.spawn_for_slot(slot)
			p.position = p.spawn_point
			p.died.connect(_on_player_died)
			p.swung.connect(_on_player_swung)
			p.pinged.connect(_on_player_pinged)
			entities.add_child(p)
			players[pid] = p
		if pid != 1 and not _notified.has(pid) and multiplayer.get_peers().has(pid):
			_notified[pid] = true
			Net.send_command_to(pid, {"t": "start", "room": room_path})
	# party size drives the toolkit split and enemy scaling
	var party := _party_size()
	if party != _last_party_size:
		_last_party_size = party
		_assign_toolkits(party)
		_scale_slime_population()
	_refresh_hud()

func _assign_toolkits(party: int) -> void:
	for pid in players:
		var p: Player = players[pid]
		var t := Toolkit.tools_for(party, p.slot)
		Toolkit.sort_tools(t)
		p.tools = t

func _start_quest_for_room() -> void:
	var qid := Quests.quest_starting_at(room_path)
	if qid == "":
		return
	director = QuestDirector.new()
	director.name = "QuestDirector"
	add_child(director)
	director.state_changed.connect(_refresh_quest_tracker)
	if not director.start_quest(qid, self):
		director = null
		return
	Events.map_entered.emit(Quests.map_id_for_room(qid, room_path))
	_refresh_quest_tracker()

## QuestDirector callbacks (host).
func quest_toast(text: String) -> void:
	if hud != null:
		hud.toast(text)

func award_quest_points(amount: int) -> void:
	points += maxi(0, amount)

func _refresh_quest_tracker() -> void:
	if hud == null:
		return
	var st: Array = []
	if client_mode:
		st = _client_quest_state
	elif director != null:
		st = director.snapshot_state()
	hud.set_quest(Quests.tracker_lines(st))

func _on_peer_left(pid: int) -> void:
	_notified.erase(pid)

func _on_intent(peer_id: int, intent: Dictionary) -> void:
	var p: Player = players.get(peer_id)
	if p == null:
		return
	var m: Variant = intent.get("m", null)
	if typeof(m) == TYPE_ARRAY and (m as Array).size() == 2:
		p.intent_move = Vector2(float(m[0]), float(m[1]))
	if bool(intent.get("a", false)):
		p.intent_attack = true
	p.intent_interact = bool(intent.get("i", false))
	var sw: Variant = intent.get("swap", null)
	if typeof(sw) == TYPE_DICTIONARY:
		_try_swap(peer_id, sw)

## Host: validate + apply a shrine tool swap requested by `requester`.
## Rules: both alive, requester standing at a shrine, both really hold the
## tools they name.
func _try_swap(requester: int, d: Dictionary) -> void:
	var a: Player = players.get(requester)
	var b: Player = players.get(int(d.get("to", 0)))
	if a == null or b == null or a == b or a.dead or b.dead:
		return
	if not _near_shrine(a.position):
		return
	var give := str(d.get("give", ""))
	var get := str(d.get("get", ""))
	if Toolkit.apply_swap(a.tools, b.tools, give, get):
		Toolkit.sort_tools(a.tools)
		Toolkit.sort_tools(b.tools)
		hud.toast("%s and %s swapped tools" % [a.display_name, b.display_name])

func _on_player_died(p: Player) -> void:
	hud.toast("%s is down — hold E near their ghost (%d PTS)" % [p.display_name, Balance.revive_cost(revives_done)])

func _on_player_pinged(_p: Player) -> void:
	pass

func _on_player_swung(p: Player, _facing: int) -> void:
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead or not s.is_simulated:
			continue
		if p.swing_hits(s.position):
			if s.take_hit(1):
				var gain := Balance.earn("slime")
				points += gain
				hud.toast("Slime defeated  +%d PTS" % gain)
				Events.enemy_defeated.emit("core:slime", "")

func _spawn_pickup(kind: String, pos: Vector2) -> Pickup:
	var pk := Pickup.new()
	pk.uid = _uid_next
	_uid_next += 1
	pk.kind = kind
	pk.position = pos
	entities.add_child(pk)
	pickups[pk.uid] = pk
	return pk

func _update_plates() -> void:
	var active_by_tag := {}
	for pname in plates:
		var plate: PressurePlate = plates[pname]
		var on := false
		for pid in players:
			var p: Player = players[pid]
			if p.dead:
				continue
			if p.position.distance_to(plate.position) <= PLATE_RADIUS:
				on = true
				break
		var was_on := plate.active
		plate.set_active(on)
		if on and not was_on:
			Events.switch_activated.emit(plate.tag)
		if on:
			active_by_tag[plate.tag] = true
	for gname in gates:
		var g: Gate = gates[gname]
		g.set_open(bool(active_by_tag.get(g.tag, false)))

func _update_pickups() -> void:
	var heal := int(Config.num("drops", "heart_heal", 1))
	for uid in pickups.keys():
		var pk: Pickup = pickups.get(uid)
		if pk == null:
			continue
		for pid in players:
			var p: Player = players[pid]
			if p.dead or p.hp >= p.max_hp:
				continue
			if p.position.distance_to(pk.position) <= PICKUP_RADIUS:
				p.hp = mini(p.max_hp, p.hp + heal)
				pickups.erase(uid)
				pk.queue_free()
				break

func _update_revives(delta: float, alive: Array) -> void:
	var hold := Config.num("player", "revive_hold_time", 1.0)
	var radius := Config.num("player", "revive_radius", 28.0)
	var cost := Balance.revive_cost(revives_done)
	for pid in players:
		var g: Player = players[pid]
		if not g.dead:
			g.revive_progress = 0.0
			continue
		var helper: Player = null
		for h_v in alive:
			var h: Player = h_v
			if h.dead or not h.intent_interact:
				continue
			if h.position.distance_to(g.position) <= radius:
				helper = h
				break
		if helper == null or points < cost:
			g.revive_progress = maxf(0.0, g.revive_progress - delta * 1.5)
			if g.revive_progress < 0.005:
				g.revive_progress = 0.0
			continue
		g.revive_progress = minf(1.0, g.revive_progress + delta / hold)
		if g.revive_progress >= 1.0:
			points -= cost
			revives_done += 1
			g.revive()
			hud.toast("%s revived!  -%d PTS" % [g.display_name, cost])

## Dev sandbox: the dev room re-spawns a wave a few seconds after it is cleared.
func _maybe_sandbox_respawn(delta: float) -> void:
	if room_path != Core.DEV_ROOM:
		return
	if not slimes.is_empty():
		_sandbox_respawn_t = 0.0
		return
	_sandbox_respawn_t += delta
	if _sandbox_respawn_t >= Config.num("sandbox", "respawn_after_s", 5.0):
		_sandbox_respawn_t = 0.0
		for i in _base_enemy_count:
			var base: Vector2 = _slime_spawns[i % _slime_spawns.size()]
			_spawn_slime(base + Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0)))

func _host_local_input() -> void:
	if Net.dedicated:
		return
	var p: Player = players.get(1)
	if p == null:
		return
	if _menu_open:
		p.intent_move = Vector2.ZERO
		p.intent_interact = false
		return
	p.intent_move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack"):
		p.intent_attack = true
	p.intent_interact = Input.is_action_pressed("interact")

func _host_snapshot() -> Dictionary:
	var ps: Array = []
	for pid in players:
		ps.append(SnapCodec.encode_player(players[pid] as Player))
	var es: Array = []
	for s_v in slimes:
		es.append(SnapCodec.encode_slime(s_v as Slime))
	var gd := {}
	for gname in gates:
		gd[gname] = 1 if (gates[gname] as Gate).open else 0
	var pd := {}
	for pname in plates:
		pd[pname] = 1 if (plates[pname] as PressurePlate).active else 0
	var pu: Array = []
	for uid in pickups:
		pu.append(SnapCodec.encode_pickup(pickups[uid] as Pickup))
	return {
		"f": _frame, "room": room_path, "pl": ps, "sl": es,
		"ga": gd, "pt": pd, "pk": pu,
		"pts": points, "rv": revives_done,
		"q": director.snapshot_state() if director != null else [],
	}

func _host_tick(delta: float) -> void:
	_host_local_input()
	var alive: Array = []
	for pid in players:
		var p: Player = players[pid]
		if not p.dead:
			alive.append(p)
	for s_v in slimes:
		var s: Slime = s_v
		if not s.dead:
			s.step(delta, alive)
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead:
			continue
		for p_v in alive:
			var p: Player = p_v
			if p.dead or p.invuln > 0.0:
				continue
			if p.position.distance_to(s.position) < CONTACT_DIST:
				p.take_damage(1)
	for s_v in slimes.duplicate():
		var s: Slime = s_v
		if s.dead:
			slimes.erase(s)
			slimes_by_id.erase(s.eid)
			if str(Config.section("drops").get("slime", "")) != "":
				_spawn_pickup("heart", s.position)
			s.queue_free()
	_update_plates()
	_update_pickups()
	_update_revives(delta, alive)
	_maybe_sandbox_respawn(delta)
	_frame += 1
	_snap_tick += 1
	if Net.has_clients() and _snap_tick >= SNAPSHOT_EVERY:
		_snap_tick = 0
		Net.send_snapshot(_host_snapshot())
	_refresh_hud()

# ── client ─────────────────────────────────────────────────────────────────

func _setup_client() -> void:
	Net.snapshot_received.connect(_on_snapshot)
	Net.roster_changed.connect(_on_client_roster)
	Net.disconnected.connect(_on_disconnected)
	if room_path != "":
		_build_room()
		_refresh_hud()
		_refresh_quest_tracker()

func _on_client_roster() -> void:
	for pid in players.keys():
		var node: Player = players[pid]
		if Net.roster.has(pid):
			var info: Dictionary = Net.roster[pid]
			node.set_display_name(str(info.get("name", node.display_name)))
			var slot := int(info.get("slot", node.slot))
			node.slot = slot
			node.color = Net.color_for_slot(slot)
	_refresh_hud()

func _on_disconnected(reason: String) -> void:
	if hud != null:
		hud.toast("Disconnected: " + reason)

func _make_player_replica(pid: int) -> Player:
	var node := Player.new()
	node.is_simulated = false
	var info: Dictionary = Net.roster.get(pid, {"name": "Hero", "slot": 0})
	var slot := int(info.get("slot", 0))
	node.setup(pid, slot, str(info.get("name", "Hero")), Net.color_for_slot(slot))
	node.position = room.spawns.get("start", room.size_px * 0.5)
	node.net_target = node.position
	entities.add_child(node)
	players[pid] = node
	return node

func _on_snapshot(snap: Dictionary) -> void:
	if room == null:
		return
	var seen_p := {}
	for pd_v in snap.get("pl", []):
		var pd: Dictionary = SnapCodec.decode_player(pd_v as Array)
		var pid := int(pd.get("p", 0))
		seen_p[pid] = true
		var node: Player = players.get(pid)
		if node == null:
			node = _make_player_replica(pid)
		node.net_apply(pd)
	for pid in players.keys():
		if not seen_p.has(pid):
			(players[pid] as Player).queue_free()
			players.erase(pid)
	var seen_s := {}
	for sd_v in snap.get("sl", []):
		var sd: Dictionary = SnapCodec.decode_slime(sd_v as Array)
		var eid := int(sd.get("e", 0))
		seen_s[eid] = true
		var sn: Slime = slimes_by_id.get(eid)
		if sn == null:
			sn = Slime.new()
			sn.eid = eid
			sn.kind = str(sd.get("k", "core:slime"))
			sn.is_simulated = false
			sn.position = Vector2(float(sd.get("x", 0.0)), float(sd.get("y", 0.0)))
			sn.net_target = sn.position
			entities.add_child(sn)
			slimes_by_id[eid] = sn
		sn.net_apply(sd)
	for eid in slimes_by_id.keys():
		if not seen_s.has(eid):
			(slimes_by_id[eid] as Slime).queue_free()
			slimes_by_id.erase(eid)
	points = int(snap.get("pts", points))
	revives_done = int(snap.get("rv", revives_done))
	var q_v: Variant = snap.get("q", [])
	_client_quest_state = q_v if typeof(q_v) == TYPE_ARRAY else []
	_refresh_quest_tracker()
	var gd: Variant = snap.get("ga", {})
	if typeof(gd) == TYPE_DICTIONARY:
		for gname in (gd as Dictionary):
			var g: Gate = gates.get(gname)
			if g != null:
				g.set_open(bool(int((gd as Dictionary)[gname])))
	var pld: Variant = snap.get("pt", {})
	if typeof(pld) == TYPE_DICTIONARY:
		for pname in (pld as Dictionary):
			var pl: PressurePlate = plates.get(pname)
			if pl != null:
				pl.set_active(bool(int((pld as Dictionary)[pname])))
	var seen_u := {}
	for pk_v in snap.get("pk", []):
		var pkd: Dictionary = SnapCodec.decode_pickup(pk_v as Array)
		var uid := int(pkd.get("u", 0))
		seen_u[uid] = true
		var pk: Pickup = pickups.get(uid)
		if pk == null:
			pk = Pickup.new()
			pk.uid = uid
			pk.kind = str(pkd.get("k", "heart"))
			pk.position = Vector2(float(pkd.get("x", 0.0)), float(pkd.get("y", 0.0)))
			entities.add_child(pk)
			pickups[uid] = pk
	for uid in pickups.keys():
		if not seen_u.has(uid):
			(pickups[uid] as Pickup).queue_free()
			pickups.erase(uid)
	_refresh_hud()
	if not _client_first_snap:
		_client_first_snap = true
		print("EMBER_CLIENT_SNAPSHOT players=%d slimes=%d" % [seen_p.size(), seen_s.size()])

func _client_input() -> void:
	if _menu_open:
		if _last_client_mv.length() > 0.01 or _last_client_i:
			Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})
			_last_client_mv = Vector2.ZERO
			_last_client_i = false
		return
	var mv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var atk := Input.is_action_just_pressed("attack")
	var itr := Input.is_action_pressed("interact")
	var changed := mv.distance_to(_last_client_mv) > 0.05 \
		or (mv.length() < 0.05 and _last_client_mv.length() >= 0.05) \
		or itr != _last_client_i
	if changed or atk:
		Net.send_intent({"m": [mv.x, mv.y], "a": atk, "i": itr})
		_last_client_mv = mv
		_last_client_i = itr

# ── local UI: shrine menu + prompt (host-local & client) ───────────────────

func _local_player() -> Player:
	if Net.dedicated and not client_mode:
		return null
	return players.get(Net.local_peer_id)

func _other_members(me: Player) -> Array:
	var out: Array = []
	var ids: Array = Net.roster.keys()
	ids.sort_custom(func(a, b): return int(Net.roster[a].slot) < int(Net.roster[b].slot))
	for pid in ids:
		if int(pid) == me.peer_id:
			continue
		var p: Player = players.get(pid)
		if p != null:
			out.append(p)
	return out

func _local_menu_and_prompt() -> void:
	var me := _local_player()
	if me == null or hud == null:
		_menu_open = false
		hud.set_shrine_menu(false, [])
		hud.set_prompt("")
		return
	if not _menu_open and not me.dead and Input.is_action_just_pressed("interact") and _near_shrine(me.position):
		_menu_open = true
		_menu_row = 0
		_menu_partner = 0
		_menu_give = 0
		_menu_get = 0
	if _menu_open:
		if me.dead or not _near_shrine(me.position):
			_menu_open = false
		else:
			_menu_input(me)
	_rebuild_menu_lines(me)
	hud.set_shrine_menu(_menu_open, _menu_lines)
	hud.set_prompt(_make_prompt(me))

func _menu_input(me: Player) -> void:
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("pause"):
		_menu_open = false
		return
	var others := _other_members(me)
	if others.is_empty():
		return
	if Input.is_action_just_pressed("move_up"):
		_menu_row = wrapi(_menu_row - 1, 0, 3)
	if Input.is_action_just_pressed("move_down"):
		_menu_row = wrapi(_menu_row + 1, 0, 3)
	_menu_partner = clampi(_menu_partner, 0, others.size() - 1)
	var partner: Player = others[_menu_partner]
	var left := Input.is_action_just_pressed("move_left")
	var right := Input.is_action_just_pressed("move_right")
	match _menu_row:
		0:
			if left:
				_menu_partner = wrapi(_menu_partner - 1, 0, others.size())
			if right:
				_menu_partner = wrapi(_menu_partner + 1, 0, others.size())
		1:
			if not me.tools.is_empty():
				if left:
					_menu_give = wrapi(_menu_give - 1, 0, me.tools.size())
				if right:
					_menu_give = wrapi(_menu_give + 1, 0, me.tools.size())
		2:
			if not partner.tools.is_empty():
				if left:
					_menu_get = wrapi(_menu_get - 1, 0, partner.tools.size())
				if right:
					_menu_get = wrapi(_menu_get + 1, 0, partner.tools.size())
	_menu_give = clampi(_menu_give, 0, maxi(0, me.tools.size() - 1))
	_menu_get = clampi(_menu_get, 0, maxi(0, partner.tools.size() - 1))
	if Input.is_action_just_pressed("attack"):
		if not me.tools.is_empty() and not partner.tools.is_empty():
			var give: String = me.tools[_menu_give]
			var get: String = partner.tools[_menu_get]
			if client_mode:
				Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false,
					"swap": {"to": partner.peer_id, "give": give, "get": get}})
			else:
				_try_swap(me.peer_id, {"to": partner.peer_id, "give": give, "get": get})

func _rebuild_menu_lines(me: Player) -> void:
	_menu_lines.clear()
	if not _menu_open:
		return
	var others := _other_members(me)
	_menu_lines.append("SHRINE — swap tools with a teammate")
	if others.is_empty():
		_menu_lines.append("Nobody else is here to swap with.")
		_menu_lines.append("")
		_menu_lines.append("Interact = close")
		return
	_menu_partner = clampi(_menu_partner, 0, others.size() - 1)
	_menu_give = clampi(_menu_give, 0, maxi(0, me.tools.size() - 1))
	var partner: Player = others[_menu_partner]
	_menu_get = clampi(_menu_get, 0, maxi(0, partner.tools.size() - 1))
	var give_t: String = me.tools[_menu_give] if not me.tools.is_empty() else "-"
	var get_t: String = partner.tools[_menu_get] if not partner.tools.is_empty() else "-"
	_menu_lines.append("%s Partner :  %s" % [">" if _menu_row == 0 else " ", partner.display_name])
	_menu_lines.append("%s You give:  %s" % [">" if _menu_row == 1 else " ", give_t])
	_menu_lines.append("%s You get :  %s" % [">" if _menu_row == 2 else " ", get_t])
	_menu_lines.append("Up/Down row · Left/Right choose · Attack swap · Interact close")

func _make_prompt(me: Player) -> String:
	if _menu_open:
		return ""
	if me.dead:
		return "You are down — a teammate holds E next to you to revive · Attack pings"
	var cost := Balance.revive_cost(revives_done)
	var radius := Config.num("player", "revive_radius", 28.0)
	for pid in players:
		var g: Player = players[pid]
		if g == me or not g.dead:
			continue
		if g.position.distance_to(me.position) <= radius:
			if points >= cost:
				return "Hold E to revive %s — %d PTS (%d%%)" % [g.display_name, cost, roundi(g.revive_progress * 100.0)]
			return "Need %d PTS to revive %s (party has %d)" % [cost, g.display_name, points]
	if _near_shrine(me.position):
		return "Press E at the shrine to swap tools"
	return ""

# ── per-frame ──────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if client_mode:
		_client_input()
		_refresh_hud()
		return
	if _paused:
		return
	_host_tick(delta)

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_local_menu_and_prompt()
	if not client_mode:
		if _paused:
			if Input.is_action_just_pressed("pause"):
				_toggle_pause()
			return
		if not _menu_open and Input.is_action_just_pressed("pause"):
			if Net.roster.size() <= 1 and not Net.dedicated:
				_toggle_pause()
			else:
				hud.toast("can't pause while others are connected")
	if camera != null:
		camera.position = _camera_target()

func _camera_target() -> Vector2:
	var me: Player = players.get(Net.local_peer_id)
	if me != null:
		return me.position
	if players.size() > 0:
		var sum := Vector2.ZERO
		for pid in players:
			sum += (players[pid] as Player).position
		return sum / float(players.size())
	if room != null:
		return room.size_px * 0.5
	return Vector2.ZERO

func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	hud.set_paused(_paused)
