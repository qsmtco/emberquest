extends SceneTree
## Dev/CI probe: join a hosted game headlessly, optionally walk right for a
## while, record what the server sent, optionally write a JSON summary.
## Usage: godot --headless --path . -s res://tools/net_probe.gd -- \
##          <ip[:port]> [name] [walk_s] [total_s] [out_file]
##   walk_s   how long to hold "move right" after joining (default 3.0)
##   total_s  exit after this many seconds (0 = run until disconnected;
##            forced to 12 when an out_file is given)
##   out_file JSON summary written on exit
##
## NB: `--script` SceneTree scripts compile before autoloads exist, so `Net`
## is fetched at runtime (root.get_node("Net")) after the first frame.

var _net: Node
var _addr := "127.0.0.1:7930"
var _name := "Probe"
var _walk_s := 3.0
var _total_s := 0.0
var _out_file := ""
var _started := false
var _t0 := 0
var _joined := false
var _snaps := 0
var _moved_from := Vector2.ZERO
var _moved_to := Vector2.ZERO
var _sent_move := false
var _stopped := false
var _quit := false
var _summary_written := false

# observations
var _names := {}
var _max_players := 0
var _door_open_seen := false
var _plate_on_seen := false
var _ghost_seen := false
var _points_max := 0
var _tools_by_name := {}
var _quest_seen := ""
var _quest_done_max := 0
var _quest_completed := false
var _peer_first := {}
var _peer_last := {}
var _peer_peak := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_addr = args[0]
	if args.size() > 1:
		_name = args[1]
	if args.size() > 2:
		_walk_s = float(args[2])
	if args.size() > 3:
		_total_s = float(args[3])
	if args.size() > 4:
		_out_file = args[4]
	if _out_file != "" and _total_s <= 0.0:
		_total_s = 12.0

func _start() -> void:
	_started = true
	_net = root.get_node("Net")
	_net.joined.connect(_on_joined)
	_net.snapshot_received.connect(_on_snap)
	_net.join_failed.connect(_on_failed)
	_net.disconnected.connect(_on_disconnected)
	_t0 = Time.get_ticks_msec()
	_connect()

func _connect() -> void:
	var ip := _addr
	var port := 7930
	if _addr.contains(":"):
		var parts := _addr.split(":")
		ip = parts[0]
		port = int(parts[1])
	_net.join_game(ip, port, _name)

func _on_joined() -> void:
	_joined = true
	print("PROBE_JOINED roster=%d my_id=%d" % [_net.roster.size(), _net.local_peer_id])

func _on_failed(reason: String) -> void:
	if _joined:
		return
	print("PROBE_JOIN_FAILED %s (retrying)" % reason)
	call_deferred("_connect")

func _on_disconnected(reason: String) -> void:
	print("PROBE_DISCONNECTED %s" % reason)
	_write_summary()
	_quit = true

func _on_snap(snap: Dictionary) -> void:
	_snaps += 1
	if _snaps == 1:
		print("PROBE_SNAPSHOT players=%d slimes=%d room=%s" % [
			(snap.get("pl", []) as Array).size(),
			(snap.get("sl", []) as Array).size(),
			str(snap.get("room", ""))])
	var players: Array = snap.get("pl", [])
	_max_players = maxi(_max_players, players.size())
	_points_max = maxi(_points_max, int(snap.get("pts", 0)))
	var gd: Variant = snap.get("ga", {})
	if typeof(gd) == TYPE_DICTIONARY:
		for gname in (gd as Dictionary):
			if int((gd as Dictionary)[gname]) == 1:
				_door_open_seen = true
	var pd: Variant = snap.get("pt", {})
	if typeof(pd) == TYPE_DICTIONARY:
		for pname in (pd as Dictionary):
			if int((pd as Dictionary)[pname]) == 1:
				_plate_on_seen = true
	var q_v: Variant = snap.get("q", [])
	if typeof(q_v) == TYPE_ARRAY and (q_v as Array).size() >= 3:
		var qa: Array = q_v
		_quest_seen = str(qa[0])
		var done_n := 0
		if typeof(qa[1]) == TYPE_ARRAY:
			for d in (qa[1] as Array):
				if int(d) == 1:
					done_n += 1
		_quest_done_max = maxi(_quest_done_max, done_n)
		if int(qa[2]) == 1:
			_quest_completed = true
	var me_id := int(_net.local_peer_id)
	for pd_v in players:
		var p: Dictionary = SnapCodec.decode_player(pd_v as Array)
		var pid := int(p.get("p", 0))
		var nm := str((_net.roster.get(pid, {}) as Dictionary).get("name", "pid%d" % pid))
		_names[nm] = true
		if bool(p.get("dead", false)):
			_ghost_seen = true
		var t: Variant = p.get("t", null)
		if typeof(t) == TYPE_ARRAY:
			_tools_by_name[nm] = t
		var pos := Vector2(float(p.get("x", 0.0)), float(p.get("y", 0.0)))
		if not _peer_first.has(nm):
			_peer_first[nm] = pos
		_peer_last[nm] = pos
		var peak: float = pos.distance_to(_peer_first[nm])
		if peak > float(_peer_peak.get(nm, 0.0)):
			_peer_peak[nm] = peak
		if pid == me_id:
			if _moved_from == Vector2.ZERO:
				_moved_from = pos
			_moved_to = pos

func _summary() -> Dictionary:
	var dx := {}
	var peak := {}
	for nm in _peer_first:
		dx[nm] = snappedf((_peer_last[nm] as Vector2).x - (_peer_first[nm] as Vector2).x, 0.1)
		peak[nm] = snappedf(float(_peer_peak.get(nm, 0.0)), 0.1)
	return {
		"joined": _joined,
		"my_id": int(_net.local_peer_id) if _net != null else 0,
		"roster": _net.roster.size() if _net != null else 0,
		"snaps": _snaps,
		"max_players": _max_players,
		"names": _names.keys(),
		"max_points": _points_max,
		"door_open_seen": _door_open_seen,
		"plate_on_seen": _plate_on_seen,
		"ghost_seen": _ghost_seen,
		"dx_by_name": dx,
		"peak_move_by_name": peak,
		"tools_by_name": _tools_by_name,
		"quest_seen": _quest_seen,
		"quest_objectives_done_max": _quest_done_max,
		"quest_completed_seen": _quest_completed,
	}

func _write_summary() -> void:
	if _out_file == "" or _summary_written:
		return
	_summary_written = true
	var f := FileAccess.open(_out_file, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_summary()))
		f.close()
		print("PROBE_SUMMARY %s" % _out_file)

func _process(_delta: float) -> bool:
	if not _started:
		_start()
		return false
	var t := (Time.get_ticks_msec() - _t0) / 1000.0
	if _joined and not _sent_move and t >= 0.5:
		_net.send_intent({"m": [1.0, 0.0], "a": false, "i": false})
		_sent_move = true
	if _joined and _sent_move and not _stopped and t >= _walk_s:
		_net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})
		_stopped = true
		print("PROBE_MOVED dx=%.1f dy=%.1f snaps=%d" % [_moved_to.x - _moved_from.x, _moved_to.y - _moved_from.y, _snaps])
	if _total_s > 0.0 and t >= _total_s:
		_write_summary()
		_quit = true
	if _quit:
		_net.leave_game()
		return true
	return false
