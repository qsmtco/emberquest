class_name GameWorld
extends Node2D
## One running session: a room + party + slimes. Host-authoritative: the host
## (or dedicated server) simulates players and slimes and streams snapshots at
## ~30 Hz; clients send input intents and render replicas.

const SNAPSHOT_EVERY := 2      # physics frames between snapshots (~30 Hz)
const CONTACT_DIST := 14.0

var room_path: String = ""
var client_mode: bool = false

var room: Room
var entities: Node2D
var camera: Camera2D
var hud: Hud

var players: Dictionary = {}       # peer_id -> Player
var slimes: Array = []             # host: simulated Slimes
var slimes_by_id: Dictionary = {}  # host: eid -> Slime; client: replicas

var _frame := 0
var _snap_tick := 0
var _eid_next := 1
var _notified: Dictionary = {}     # host: peer ids already sent the start command
var _paused := false
var _last_client_mv := Vector2.ZERO
var _client_first_snap := false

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
		hud.refresh(Net.roster, players, Net.local_peer_id)

# ── host ───────────────────────────────────────────────────────────────────

func _setup_host() -> void:
	_build_room()
	_spawn_slimes()
	Net.roster_changed.connect(_sync_roster)
	Net.peer_left.connect(_on_peer_left)
	Net.intent_received.connect(_on_intent)
	_sync_roster()

func _spawn_slimes() -> void:
	for o_v in room.objects_of("enemy"):
		var o: Dictionary = o_v
		var props: Dictionary = o.props
		var kind := str(props.get("kind", "core:slime"))
		if kind != "core:slime":
			continue
		var s := Slime.new()
		s.eid = _eid_next
		_eid_next += 1
		s.kind = kind
		s.is_simulated = true
		s.position = Vector2(float(o.x), float(o.y))
		entities.add_child(s)
		slimes.append(s)
		slimes_by_id[s.eid] = s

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
			p.spawn_point = room.spawn_for_slot(slot)
			p.position = p.spawn_point
			p.died.connect(_on_player_died)
			p.swung.connect(_on_player_swung)
			entities.add_child(p)
			players[pid] = p
		if pid != 1 and not _notified.has(pid):
			_notified[pid] = true
			Net.send_command_to(pid, {"t": "start", "room": room_path})
	_refresh_hud()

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

func _on_player_died(p: Player) -> void:
	hud.toast("%s is down — respawning…" % p.display_name)

func _on_player_swung(p: Player, _facing: int) -> void:
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead or not s.is_simulated:
			continue
		if p.swing_hits(s.position):
			if s.take_hit(1):
				hud.toast("Slime defeated")

func _host_local_input() -> void:
	if Net.dedicated:
		return
	var p: Player = players.get(1)
	if p == null:
		return
	p.intent_move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack"):
		p.intent_attack = true

func _host_snapshot() -> Dictionary:
	var ps: Array = []
	for pid in players:
		ps.append((players[pid] as Player).snapshot())
	var es: Array = []
	for s_v in slimes:
		es.append((s_v as Slime).snapshot())
	return {"f": _frame, "room": room_path, "players": ps, "slimes": es}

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
			s.queue_free()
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
	for pd_v in snap.get("players", []):
		var pd: Dictionary = pd_v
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
	for sd_v in snap.get("slimes", []):
		var sd: Dictionary = sd_v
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
	_refresh_hud()
	if not _client_first_snap:
		_client_first_snap = true
		print("EMBER_CLIENT_SNAPSHOT players=%d slimes=%d" % [seen_p.size(), seen_s.size()])

func _client_input() -> void:
	var mv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var atk := Input.is_action_just_pressed("attack")
	var changed := mv.distance_to(_last_client_mv) > 0.05 or mv.length() < 0.05 and _last_client_mv.length() >= 0.05
	if changed or atk:
		Net.send_intent({"m": [mv.x, mv.y], "a": atk})
	_last_client_mv = mv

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
	if _paused and not client_mode and Input.is_action_just_pressed("pause"):
		_toggle_pause()
		return
	if not client_mode and Input.is_action_just_pressed("pause"):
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
