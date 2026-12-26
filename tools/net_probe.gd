extends SceneTree
## Dev/CI probe: join a hosted game headlessly, walk right for a few seconds,
## print what the server sent, stay connected until the host goes away.
## Usage: godot --headless --path . -s res://tools/net_probe.gd -- <ip[:port]> [name] [hold_seconds]
##
## NB: `--script` SceneTree scripts compile before autoloads exist, so `Net`
## is fetched at runtime (root.get_node("Net")) and only used after the first
## frame.

var _net: Node
var _addr := "127.0.0.1:7930"
var _name := "Probe"
var _hold_s := 3.0
var _started := false
var _t0 := 0
var _joined := false
var _snaps := 0
var _moved_from := Vector2.ZERO
var _moved_to := Vector2.ZERO
var _sent_move := false
var _stopped := false
var _quit := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_addr = args[0]
	if args.size() > 1:
		_name = args[1]
	if args.size() > 2:
		_hold_s = float(args[2])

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
	call_deferred("_reconnect")

func _reconnect() -> void:
	_connect()

func _on_disconnected(reason: String) -> void:
	print("PROBE_DISCONNECTED %s" % reason)
	_quit = true

func _on_snap(snap: Dictionary) -> void:
	_snaps += 1
	if _snaps == 1:
		print("PROBE_SNAPSHOT players=%d slimes=%d room=%s" % [
			(snap.get("players", []) as Array).size(),
			(snap.get("slimes", []) as Array).size(),
			str(snap.get("room", ""))])
	for pd_v in snap.get("players", []):
		var pd: Dictionary = pd_v
		if int(pd.get("p", 0)) == int(_net.local_peer_id):
			var pos := Vector2(float(pd.get("x", 0.0)), float(pd.get("y", 0.0)))
			if _moved_from == Vector2.ZERO:
				_moved_from = pos
			_moved_to = pos

func _process(_delta: float) -> bool:
	if not _started:
		_start()
		return false
	var t := (Time.get_ticks_msec() - _t0) / 1000.0
	if _joined and not _sent_move and t >= 0.5:
		_net.send_intent({"m": [1.0, 0.0], "a": false})
		_sent_move = true
	if _joined and _sent_move and not _stopped and t >= _hold_s:
		_net.send_intent({"m": [0.0, 0.0], "a": false})
		_stopped = true
		print("PROBE_MOVED dx=%.1f dy=%.1f snaps=%d" % [_moved_to.x - _moved_from.x, _moved_to.y - _moved_from.y, _snaps])
	if _quit:
		_net.leave_game()
		return true
	return false
