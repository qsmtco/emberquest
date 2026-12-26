extends GdUnitTestSuite
## M2 integration: a dedicated server + TWO headless clients in one room.
## The gdUnit process plays client "Mover"; a probe subprocess plays "Bot".
## Checks: both clients move, the 2-player toolkit split arrives, and standing
## on the pressure plate opens the gate for both (Bot's summary file records
## that it saw the plate and the open gate).

const PORT := 7956

var _srv_pid := -1
var _probe_pid := -1
var _out_path := ""

func after_test() -> void:
	Net.leave_game()
	if _probe_pid > 0:
		OS.kill(_probe_pid)
		_probe_pid = -1
	if _srv_pid > 0:
		OS.kill(_srv_pid)
		_srv_pid = -1

func _player_in(snap: Dictionary, want_self: bool) -> Dictionary:
	if snap == null:
		return {}
	for raw in (snap.get("pl", []) as Array):
		var pd: Dictionary = SnapCodec.decode_player(raw as Array)
		var is_me := int(pd.get("p", 0)) == Net.local_peer_id
		if is_me == want_self:
			return pd
	return {}

func _gate(snap: Dictionary, name: String) -> int:
	return int((snap.get("ga", {}) as Dictionary).get(name, 0))

func _plate(snap: Dictionary, name: String) -> int:
	return int((snap.get("pt", {}) as Dictionary).get(name, 0))

func test_two_clients_move_and_share_the_plate_gate() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	_out_path = ProjectSettings.globalize_path("user://probe_m2_summary.json")
	if FileAccess.file_exists(_out_path):
		DirAccess.remove_absolute(_out_path)

	_srv_pid = OS.create_process(exe, ["--headless", "--path", proj, "--", "--server", "--port", str(PORT),
		"--quest", "00-demo-quest"])
	assert_int(_srv_pid).is_greater(0)

	var state := {"joined": false, "failed": "", "last": null}
	var on_joined := func(): state.joined = true
	var on_failed := func(reason): state.failed = reason
	var on_disc := func(_r): state.failed = "disconnected"
	var on_snap := func(snap): state.last = snap
	Net.joined.connect(on_joined)
	Net.join_failed.connect(on_failed)
	Net.disconnected.connect(on_disc)
	Net.snapshot_received.connect(on_snap)

	# retry-connect until the server is listening
	var deadline := Time.get_ticks_msec() + 20000
	while not state.joined and Time.get_ticks_msec() < deadline:
		state.failed = ""
		var err := Net.join_game("127.0.0.1", PORT, "Mover")
		if err != OK:
			await get_tree().create_timer(0.2).timeout
			continue
		var sub := Time.get_ticks_msec() + 2500
		while not state.joined and state.failed == "" and Time.get_ticks_msec() < sub:
			await get_tree().process_frame
		if state.joined:
			break
		Net.leave_game()
		await get_tree().create_timer(0.2).timeout
	assert_bool(state.joined).is_true()

	# second client: Bot (walks right 1.5 s, exits at 10 s writing the summary)
	_probe_pid = OS.create_process(exe, ["--headless", "--path", proj,
		"-s", "res://tools/net_probe.gd", "--",
		"127.0.0.1:%d" % PORT, "Bot", "1.5", "10", _out_path])
	assert_int(_probe_pid).is_greater(0)

	# wait for a snapshot containing both players
	var sd := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < sd:
		if state.last != null and (state.last.get("pl", []) as Array).size() == 2:
			break
		await get_tree().process_frame
	assert_object(state.last).is_not_null()
	assert_int((state.last.get("pl", []) as Array).size()).is_equal(2)

	# toolkit split for 2 players: 3 tools each, all six across the party
	var me := _player_in(state.last, true)
	var bot := _player_in(state.last, false)
	var my_tools: Array = me.get("t", [])
	var bot_tools: Array = bot.get("t", [])
	assert_int(my_tools.size()).is_equal(3)
	assert_int(bot_tools.size()).is_equal(3)
	var union := {}
	for t in my_tools:
		union[str(t)] = true
	for t in bot_tools:
		union[str(t)] = true
	assert_int(union.size()).is_equal(6)

	# both move: I step down the path, Bot walks right (probe)
	var y0 := float(me.get("y", 0.0))
	var bot_x0 := float(bot.get("x", 0.0))
	Net.send_intent({"m": [0.0, 1.0], "a": false, "i": false})
	var y1 := y0
	var bot_x1 := bot_x0
	sd = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < sd:
		var m := _player_in(state.last, true)
		var b := _player_in(state.last, false)
		y1 = maxf(y1, float(m.get("y", y1)))
		bot_x1 = maxf(bot_x1, float(b.get("x", bot_x1)))
		if y1 > y0 + 15.0 and bot_x1 > bot_x0 + 8.0:
			break
		await get_tree().process_frame
	assert_float(y1).is_greater(y0 + 15.0)
	assert_float(bot_x1).is_greater(bot_x0 + 8.0)

	# walk onto the pressure plate at tile (10,5) -> (336,176) and keep still
	var plate_pos := Vector2(336, 176)
	sd = Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < sd:
		var m := _player_in(state.last, true)
		if m.is_empty():
			await get_tree().process_frame
			continue
		var pos := Vector2(float(m.get("x", 0.0)), float(m.get("y", 0.0)))
		var d := plate_pos - pos
		if _plate(state.last, "plate-a") == 1 and _gate(state.last, "gate-a") == 1:
			break
		if d.length() <= 4.0:
			Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})
		else:
			var dir := Vector2(0.0, signf(d.y) if absf(d.y) > 3.0 else 0.0)
			if absf(d.x) > 3.0:
				dir.x = signf(d.x)
			Net.send_intent({"m": [dir.x, dir.y], "a": false, "i": false})
		await get_tree().process_frame
	# settle: stand on the plate centre for 0.5 s continuously, re-steering if
	# the break happened early while still walking (and re-sending "stay" every
	# frame so a dropped unreliable intent can't leave a stale move behind)
	var stable_until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < stable_until:
		var m2 := _player_in(state.last, true)
		if not m2.is_empty():
			var pos2 := Vector2(float(m2.get("x", 0.0)), float(m2.get("y", 0.0)))
			var d2 := plate_pos - pos2
			if d2.length() > 4.0:
				var dir2 := Vector2(
					signf(d2.x) if absf(d2.x) > 3.0 else 0.0,
					signf(d2.y) if absf(d2.y) > 3.0 else 0.0)
				Net.send_intent({"m": [dir2.x, dir2.y], "a": false, "i": false})
				stable_until = Time.get_ticks_msec() + 500
			else:
				Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})
			if _plate(state.last, "plate-a") != 1 or _gate(state.last, "gate-a") != 1:
				stable_until = Time.get_ticks_msec() + 500
		await get_tree().process_frame
	assert_int(_plate(state.last, "plate-a")).is_equal(1)
	assert_int(_gate(state.last, "gate-a")).is_equal(1)

	# Bot's summary: it saw both players, the plate and the open gate
	sd = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < sd and not FileAccess.file_exists(_out_path):
		await get_tree().process_frame
	assert_bool(FileAccess.file_exists(_out_path)).is_true()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_out_path))
	assert_object(parsed).is_not_null()
	var summary: Dictionary = parsed
	assert_bool(bool(summary.get("joined", false))).is_true()
	assert_int(int(summary.get("max_players", 0))).is_equal(2)
	assert_bool(bool(summary.get("plate_on_seen", false))).is_true()
	assert_bool(bool(summary.get("door_open_seen", false))).is_true()
	var names: Array = summary.get("names", [])
	assert_bool("Mover" in names).is_true()
	assert_bool("Bot" in names).is_true()
	var peak: Dictionary = summary.get("peak_move_by_name", {})
	assert_float(float(peak.get("Mover", 0.0))).is_greater(15.0)
	assert_float(float(peak.get("Bot", 0.0))).is_greater(8.0)
	var tools: Dictionary = summary.get("tools_by_name", {})
	assert_int((tools.get("Mover", []) as Array).size()).is_equal(3)
	assert_int((tools.get("Bot", []) as Array).size()).is_equal(3)
	# the demo quest state reached the other client too
	assert_str(str(summary.get("quest_seen", ""))).is_equal("00-demo-quest")
	assert_bool(int(summary.get("quest_objectives_done_max", 0)) >= 0).is_true()
