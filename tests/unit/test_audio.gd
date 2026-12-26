extends GdUnitTestSuite
## M5: audio assets + the Audio autoload (buses, SFX loads, looping music).

func test_buses_exist() -> void:
	assert_int(AudioServer.get_bus_index("Music")).is_greater(-1)
	assert_int(AudioServer.get_bus_index("SFX")).is_greater(-1)

func test_manifest_and_all_sfx_load() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/manifest.json"))
	assert_object(parsed).is_not_null()
	var man: Dictionary = parsed
	var sfx_list: Array = man.get("sfx", [])
	assert_bool(sfx_list.size() >= 20).is_true()
	for n_v in sfx_list:
		var sfx_name := str(n_v)
		assert_bool(FileAccess.file_exists("res://assets/audio/sfx/%s.wav" % sfx_name)).is_true()
		assert_bool(Audio.has_sfx(sfx_name)).is_true()
		var st: Variant = load("res://assets/audio/sfx/%s.wav" % sfx_name)
		assert_object(st).is_not_null()

func test_music_tracks_loop() -> void:
	for n in ["overworld", "dungeon", "menu"]:
		assert_bool(Audio.has_music(n)).is_true()
		var st: Variant = load("res://assets/audio/music/%s.wav" % n)
		assert_object(st).is_not_null()
		var w := st as AudioStreamWAV
		assert_object(w).is_not_null()
		assert_float(w.get_length()).is_greater(5.0)
		assert_int(w.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
		assert_int(w.loop_end).is_equal(int(round(w.get_length() * float(w.mix_rate))))

func test_mute_toggle_persists() -> void:
	Audio.set_muted(false)
	assert_bool(Audio.is_muted()).is_false()
	assert_bool(AudioServer.is_bus_mute(0)).is_false()
	assert_bool(Audio.toggle_mute()).is_true()
	assert_bool(Audio.is_muted()).is_true()
	assert_bool(AudioServer.is_bus_mute(0)).is_true()
	var cf := ConfigFile.new()
	assert_int(cf.load("user://settings.cfg")).is_equal(OK)
	assert_bool(bool(cf.get_value("audio", "muted", false))).is_true()
	assert_bool(Audio.toggle_mute()).is_false()
	assert_bool(AudioServer.is_bus_mute(0)).is_false()

func test_play_music_and_sfx_switch() -> void:
	Audio.stop_music()
	assert_str(Audio.current_music).is_equal("")
	Audio.play_music("overworld")
	assert_str(Audio.current_music).is_equal("overworld")
	Audio.play_music("dungeon")
	assert_str(Audio.current_music).is_equal("dungeon")
	Audio.play_sfx("swing")
	Audio.play_sfx("quest_complete")
	Audio.play_sfx("nonexistent-sfx")   # ignored, no error
	Audio.stop_music()
	assert_str(Audio.current_music).is_equal("")
	Audio.play_music("overworld")
