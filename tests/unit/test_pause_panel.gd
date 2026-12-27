extends GdUnitTestSuite
## M8 pause menu: Resume / Mute / Leave-to-lobby buttons + Esc binding.

func test_pause_panel_has_resume_mute_leave_buttons() -> void:
	var p := PausePanel.new()
	p.size = Vector2(1120, 624)
	add_child(p)
	await get_tree().process_frame
	assert_object(p._resume).is_not_null()
	assert_object(p._mute).is_not_null()
	assert_object(p._leave).is_not_null()
	assert_str(p._resume.text).contains("Resume")
	assert_str(p._leave.text).contains("Leave")
	p.free()

func test_pause_panel_visibility_toggle() -> void:
	var p := PausePanel.new()
	p.size = Vector2(1120, 624)
	add_child(p)
	await get_tree().process_frame
	assert_bool(p.visible).is_false()
	p.show_panel(false)
	assert_bool(p.visible).is_true()
	p.hide_panel()
	assert_bool(p.visible).is_false()
	p.free()

func test_pause_panel_mute_button_toggles_label() -> void:
	var p := PausePanel.new()
	p.size = Vector2(1120, 624)
	add_child(p)
	await get_tree().process_frame
	p.show_panel(false)
	var s0 := p._mute.text
	p._on_mute()
	var s1 := p._mute.text
	assert_str(s0).is_not_equal(s1)
	assert_bool(s1.contains("Unmute")).is_true()
	p.free()

func test_pause_panel_emits_signals_on_button_press() -> void:
	var p := PausePanel.new()
	p.size = Vector2(1120, 624)
	add_child(p)
	await get_tree().process_frame
	var got_resume := [false]
	var got_mute := [false]
	var got_leave := [false]
	p.resume_pressed.connect(func(): got_resume[0] = true)
	p.mute_pressed.connect(func(_m): got_mute[0] = true)
	p.leave_pressed.connect(func(): got_leave[0] = true)
	p._on_resume()
	p._on_mute()
	p._on_leave()
	assert_bool(got_resume[0]).is_true()
	assert_bool(got_mute[0]).is_true()
	assert_bool(got_leave[0]).is_true()
	p.free()

func test_pause_panel_layout_keeps_buttons_centre() -> void:
	var p := PausePanel.new()
	p.size = Vector2(1120, 624)
	add_child(p)
	await get_tree().process_frame
	var cx := p.size.x * 0.5
	var resume_cx := p._resume.position.x + p._resume.size.x * 0.5
	assert_float(resume_cx).is_equal_approx(cx, 2.0)
	p.free()

func after_test() -> void:
	Audio.set_muted(false)
	Core.ui_typing = false
