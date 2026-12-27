extends GdUnitTestSuite
## M6 integration (real ENet): late join + reconnect.
## A dedicated-server subprocess hosts quest 01; the gdUnit process is a client
## ("Late") and a probe subprocess is a second, stationary player ("Stayer").
## Flow: the client walks from the overworld start through the cliff door into
## dungeon-entry (the room change moves the whole party), opens the key chest,
## bumps the locked gate open, then DROPS the connection and joins again.
## The rejoin must be a late join: room command for dungeon-entry, party state
## restored from the snapshot (open chest, open gate, keys spent), the dropped
## player gone (exactly 2 players), the 2-player toolkit split re-assigned and
## the newcomer spawned next to the living teammate (no "start" spawn exists in
## dungeon-entry).

const PORT := 7958

var _srv_pid := -1
var _probe_pid := -1
var _out_path := ""
var _state := {}
var _cb_joined := Callable()
var _cb_failed := Callable()
var _cb_disc := Callable()
var _cb_snap := Callable()
var _cb_cmd := Callable()
var _cb_chat := Callable()

func _unwire() -> void:
	var pairs := [[Net.joined, _cb_joined], [Net.join_failed, _cb_failed], [Net.disconnected, _cb_disc],
		[Net.snapshot_received, _cb_snap], [Net.command_received, _cb_cmd], [Net.chat_received, _cb_chat]]
	for p in pairs:
		var sig: Signal = p[0]
		var cb: Callable = p[1]
		if cb.is_valid() and sig.is_connected(cb):
			sig.disconnect(cb)
	_cb_joined = Callable()
	_cb_failed = Callable()
	_cb_disc = Callable()
	_cb_snap = Callable()
	_cb_cmd = Callable()
	_cb_chat = Callable()

func after_test() -> void:
	_unwire()
	Net.leave_game()
	if _probe_pid > 0:
		OS.kill(_probe_pid)
		_probe_pid = -1
	if _srv_pid > 0:
		OS.kill(_srv_pid)
		_srv_pid = -1

func _wire() -> void:
	_unwire()
	_state = {"joined": false, "failed": "", "last": null, "cmd": {}, "chat": []}
	_cb_joined = func(): _state.joined = true
	_cb_failed = func(r): _state.failed = r
	_cb_disc = func(r): _state.failed = "disconnected: " + r
	_cb_snap = func(s): _state.last = s
	_cb_cmd = func(c): _state.cmd = c
	_cb_chat = func(e): (_state.chat as Array).append(e)
	Net.joined.connect(_cb_joined)
	Net.join_failed.connect(_cb_failed)
	Net.disconnected.connect(_cb_disc)
	Net.snapshot_received.connect(_cb_snap)
	Net.command_received.connect(_cb_cmd)
	Net.chat_received.connect(_cb_chat)

func _connect_as(tag: String) -> void:
	var deadline := Time.get_ticks_msec() + 20000
	while not _state.joined and Time.get_ticks_msec() < deadline:
		_state.failed = ""
		var err := Net.join_game("127.0.0.1", PORT, tag)
		if err != OK:
			await get_tree().create_timer(0.2).timeout
			continue
		var sub := Time.get_ticks_msec() + 2500
		while not _state.joined and _state.failed == "" and Time.get_ticks_msec() < sub:
			await get_tree().process_frame
		if _state.joined:
			break
		Net.leave_game()
		await get_tree().create_timer(0.2).timeout
	assert_bool(_state.joined).is_true()

func _snap() -> Dictionary:
	var s: Variant = _state.get("last")
	return s if typeof(s) == TYPE_DICTIONARY else {}

func _room() -> String:
	return str(_snap().get("room", ""))

func _players() -> Dictionary:
	var out := {}
	for raw in (_snap().get("pl", []) as Array):
		var pd: Dictionary = SnapCodec.decode_player(raw as Array)
		out[int(pd.get("p", 0))] = pd
	return out

func _me() -> Dictionary:
	return _players().get(Net.local_peer_id, {})

func _ther() -> Dictionary:
	for pid in _players():
		if int(pid) != Net.local_peer_id:
			return _players()[pid]
	return {}

func _pos(pd: Dictionary) -> Vector2:
	return Vector2(float(pd.get("x", 0.0)), float(pd.get("y", 0.0)))

func _stop() -> void:
	Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})

## Steer toward `target` from the snapshot position until `until` returns true
## (keeps pushing while not met, e.g. against the locked gate) or, when no
## `until` is given, until we stand within 5 px of it.
func _walk_to(target: Vector2, timeout_s: float, until: Callable = Callable()) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if until.is_valid() and bool(until.call()):
			_stop()
			return true
		var me := _me()
		if me.is_empty():
			await get_tree().process_frame
			continue
		var d := target - _pos(me)
		if not until.is_valid() and d.length() <= 5.0:
			_stop()
			return true
		var mv := Vector2(signf(d.x) if absf(d.x) > 3.0 else 0.0, signf(d.y) if absf(d.y) > 3.0 else 0.0)
		Net.send_intent({"m": [mv.x, mv.y], "a": false, "i": false})
		await get_tree().process_frame
	_stop()
	var final_me := _me()
	print("WALK_TIMEOUT target=", target, " me=", _pos(final_me), " hp=", final_me.get("h", -1),
		" dead=", final_me.get("dead", "?"), " room=", _room())
	return false

func _wait_for(cond: Callable, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if bool(cond.call()):
			return true
		await get_tree().process_frame
	return false

func _gate_open() -> bool:
	return int((_snap().get("ga", {}) as Dictionary).get("d1-gate", 0)) == 1

func test_late_join_and_reconnect_mid_quest() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_out_path = ProjectSettings.globalize_path("user://probe_m6_summary.json")
	if FileAccess.file_exists(_out_path):
		DirAccess.remove_absolute(_out_path)

	_srv_pid = OS.create_process(exe, ["--headless", "--path", proj, "--", "--server", "--port", str(PORT),
		"--quest", "01-save-the-baby-dragon"])
	assert_int(_srv_pid).is_greater(0)

	# ── 1. join as the quest starts at the overworld clearing ──
	_wire()
	await _connect_as("Late")
	assert_bool(await _wait_for(func(): return _snap().size() > 0 and not _me().is_empty(), 8000)).is_true()
	assert_str(str(_state.cmd.get("t", ""))).is_equal("start")
	assert_str(str(_state.cmd.get("room", ""))).ends_with("overworld-clearing.paint.json")
	assert_str(_room()).ends_with("overworld-clearing.paint.json")

	# ── 1b. chat: the host relays a client line back to the sender (and keeps it) ──
	Net.send_chat("  hello [team]  ")
	assert_bool(await _wait_for(func(): return (_state.chat as Array).size() == 1, 3000)).is_true()
	var ce: Dictionary = (_state.chat as Array)[0]
	assert_str(str(ce.get("from", ""))).is_equal("Late")
	assert_str(str(ce.get("text", ""))).is_equal("hello [team]")   # sanitised: trimmed
	Net.send_chat("   \n	 ")                                     # blank → ignored
	await get_tree().create_timer(0.4).timeout
	assert_int((_state.chat as Array).size()).is_equal(1)

	# second, stationary player so the party is 2 during the run
	_probe_pid = OS.create_process(exe, ["--headless", "--path", proj, "-s", "res://tools/net_probe.gd", "--",
		"127.0.0.1:%d" % PORT, "Stayer", "0.0", "60", _out_path])
	assert_int(_probe_pid).is_greater(0)
	assert_bool(await _wait_for(func(): return _players().size() == 2, 8000)).is_true()
	assert_int((_me().get("t", []) as Array).size()).is_equal(3)   # 2-player split

	# ── 2. walk up the path through the cliff door (room change moves everyone) ──
	# M9b: the painted clearing's cliff doorway sits at (390,91) on the north
	# path; walk the N-S path from the crossing spawns straight up to it.
	var crossed := await _walk_to(Vector2(390, 104), 16.0, func(): return _room().ends_with("dungeon-entry.paint.json"))
	assert_bool(crossed).is_true()
	assert_bool(await _wait_for(func(): return _room().ends_with("dungeon-entry.paint.json") and not _me().is_empty(), 4000)).is_true()
	assert_str(str(_snap().get("room", ""))).ends_with("dungeon-entry.paint.json")
	await get_tree().create_timer(0.6).timeout   # door cooldown

	# ── 3. walk to the key chest (waypoints avoid the pillar at col 4/row 7) ──
	assert_bool(await _walk_to(Vector2(112, 336), 10.0)).is_true()
	assert_bool(await _walk_to(Vector2(112, 152), 10.0)).is_true()
	assert_bool(await _walk_to(Vector2(144, 152), 8.0)).is_true()
	var chest_deadline := Time.get_ticks_msec() + 6000
	while Time.get_ticks_msec() < chest_deadline and int((_snap().get("ch", {}) as Dictionary).get("d1-chest", 0)) != 1:
		Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false, "e": true})
		await get_tree().create_timer(0.25).timeout
	assert_int(int((_snap().get("ch", {}) as Dictionary).get("d1-chest", 0))).is_equal(1)
	assert_int(int(_snap().get("ky", 0))).is_equal(1)

	# ── 4. walk to the locked gate: bumping into it unlocks it and spends the key ──
	var opened := await _walk_to(Vector2(336, 70), 16.0, func(): return _gate_open())
	assert_bool(opened).is_true()
	assert_int(int(_snap().get("ky", 9))).is_equal(0)
	_stop()
	await get_tree().create_timer(0.3).timeout

	# ── 5. drop the connection, then rejoin: late join into dungeon-entry ──
	Net.leave_game()
	_unwire()
	await get_tree().create_timer(1.6).timeout
	_wire()
	await _connect_as("Late")
	assert_bool(await _wait_for(func(): return str(_state.cmd.get("t", "")) == "start" and not _me().is_empty(), 8000)).is_true()
	# the room command names the room the host is in now, not the quest start
	assert_str(str(_state.cmd.get("room", ""))).ends_with("dungeon-entry.paint.json")
	assert_str(_room()).ends_with("dungeon-entry.paint.json")

	# party state survived the reconnect
	var snap := _snap()
	assert_int(int((snap.get("ga", {}) as Dictionary).get("d1-gate", 0))).is_equal(1)
	assert_int(int((snap.get("ch", {}) as Dictionary).get("d1-chest", 0))).is_equal(1)
	assert_int(int(snap.get("ky", -1))).is_equal(0)
	# exactly two players: the dropped peer is gone, no ghost replica
	var pls := _players()
	assert_int(pls.size()).is_equal(2)
	assert_bool(pls.has(Net.local_peer_id)).is_true()
	# 2-player toolkit split re-assigned to the newcomer
	var me := _me()
	var other := _ther()
	assert_int((me.get("t", []) as Array).size()).is_equal(3)
	var union := {}
	for t in (me.get("t", []) as Array):
		union[str(t)] = true
	for t in (other.get("t", []) as Array):
		union[str(t)] = true
	assert_int(union.size()).is_equal(6)
	# chat history is replayed to the reconnecting player (late join)
	assert_bool(await _wait_for(func(): return Net.chat_log.size() >= 1, 4000)).is_true()
	assert_str(str((Net.chat_log[0] as Dictionary).get("text", ""))).is_equal("hello [team]")
	assert_str(str((Net.chat_log[0] as Dictionary).get("from", ""))).is_equal("Late")

	# late join spawned next to the living teammate — not at the room centre
	var mine := _pos(me)
	var theirs := _pos(other)
	assert_float(mine.distance_to(theirs)).is_less(40.0)
	assert_float(mine.distance_to(Vector2(320, 192))).is_greater(30.0)
	assert_float(mine.distance_to(theirs)).is_greater(1.0)   # not stacked on top
