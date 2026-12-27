extends GdUnitTestSuite
## M1 integration: spawn a real dedicated server process, join it with the Net
## autoload, and verify handshake → roster → snapshots → movement.

const PORT := 7951

var _srv_pid := -1

func after_test() -> void:
	Net.leave_game()
	if _srv_pid > 0:
		OS.kill(_srv_pid)
		_srv_pid = -1


func test_server_accepts_client_and_sends_snapshots() -> void:
	var exe := OS.get_executable_path()
	var proj := ProjectSettings.globalize_path("res://")
	var pid := OS.create_process(exe, ["--headless", "--path", proj, "--", "--server", "--port", str(PORT)])
	_srv_pid = pid
	assert_int(pid).is_greater(0)

	var state := {"joined": false, "failed": "", "last": null, "me_snap": null, "snaps": 0}
	var on_joined := func(): state.joined = true
	var on_failed := func(reason): state.failed = reason
	var on_snap := func(snap):
		state.snaps += 1
		state.last = snap
		if state.me_snap == null:
			for raw in (snap.get("pl", []) as Array):
				var pd: Dictionary = SnapCodec.decode_player(raw as Array)
				if int(pd.get("p", 0)) == Net.local_peer_id:
					state.me_snap = snap
	var on_disc := func(_reason): state.failed = "disconnected"
	Net.joined.connect(on_joined)
	Net.join_failed.connect(on_failed)
	Net.snapshot_received.connect(on_snap)
	Net.disconnected.connect(on_disc)

	# connect (retry until the server subprocess is listening)
	var deadline := Time.get_ticks_msec() + 20000
	while not state.joined and Time.get_ticks_msec() < deadline:
		state.failed = ""
		var err := Net.join_game("127.0.0.1", PORT, "Tester")
		if err != OK:
			await get_tree().create_timer(0.2).timeout
			continue
		var sub_deadline := Time.get_ticks_msec() + 2500
		while not state.joined and state.failed == "" and Time.get_ticks_msec() < sub_deadline:
			await get_tree().process_frame
		if state.joined:
			break
		Net.leave_game()
		await get_tree().create_timer(0.2).timeout
	assert_bool(state.joined).is_true()

	# dedicated server has no local player: the roster is just us
	assert_int(Net.roster.size()).is_equal(1)
	var my_pid := int(Net.roster.keys()[0])
	assert_str(str(Net.roster[my_pid].name)).is_equal("Tester")
	assert_int(Net.local_peer_id).is_equal(my_pid)

	# first snapshot that includes us: dev room, 1 player, 3 slimes
	var sd := Time.get_ticks_msec() + 6000
	while state.me_snap == null and Time.get_ticks_msec() < sd:
		await get_tree().process_frame
	assert_object(state.me_snap).is_not_null()
	var snap: Dictionary = state.me_snap
	# the dedicated server boots the first quest (quest 01, order 1)
	assert_str(str(snap.get("room", ""))).is_equal("res://quests/01-save-the-baby-dragon/maps/overworld-clearing.paint.json")
	assert_int((snap.get("pl", []) as Array).size()).is_equal(1)
	# 2 slimes + 2 pigs in the overworld clearing
	assert_int((snap.get("sl", []) as Array).size()).is_equal(4)
	var me: Dictionary = SnapCodec.decode_player((snap.get("pl", []) as Array)[0] as Array)
	assert_int(int(me.get("p", 0))).is_equal(my_pid)
	# quest state is replicated: [id, [done...], completed, [flags]]
	var q: Variant = snap.get("q", [])
	assert_int((q as Array).size()).is_equal(4)
	assert_str(str((q as Array)[0])).is_equal("01-save-the-baby-dragon")
	assert_int(((q as Array)[1] as Array).size()).is_equal(6)
	assert_int(int((q as Array)[2])).is_equal(0)

	# move right: the host must simulate us and report a larger x
	var x0 := float(me.get("x", 0.0))
	Net.send_intent({"m": [1.0, 0.0], "a": false})
	var x1 := x0
	sd = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < sd and x1 <= x0 + 8.0:
		await get_tree().process_frame
		if state.last != null:
			for raw in (state.last.get("pl", []) as Array):
				var pd: Dictionary = SnapCodec.decode_player(raw as Array)
				if int(pd.get("p", 0)) == my_pid:
					x1 = float(pd.get("x", x1))
	assert_float(x1).is_greater(x0 + 8.0)

	Net.leave_game()
