extends GdUnitTestSuite
## M7 chat: geometry (chat strip sits BELOW the 640×360 game view without
## shrinking it), text sanitising, log cap, bbcode escaping, typing state.

func test_chat_strip_lives_below_the_unchanged_game_view() -> void:
	# M8c resize: game view is 832×500 (was 640×360) so a 640×384 room
	# fits entirely at zoom 1.3×; chat strip below it; canvas 1120×624.
	assert_float(GameShell.GAME_W).is_equal(832.0)
	assert_float(GameShell.GAME_H).is_equal(500.0)
	assert_float(GameShell.CHAT_H).is_equal(ChatBox.CHAT_H)
	assert_float(GameShell.GAME_X).is_equal(GameShell.LEFT_W)
	assert_float(GameShell.RIGHT_X).is_equal(GameShell.GAME_X + GameShell.GAME_W)
	assert_float(GameShell.RIGHT_X + GameShell.RIGHT_W).is_equal(GameShell.CANVAS_W)
	assert_float(GameShell.GAME_Y + GameShell.GAME_H + GameShell.CHAT_H).is_equal(GameShell.CANVAS_H)
	assert_int(int(ProjectSettings.get_setting("display/window/size/viewport_width"))).is_equal(int(GameShell.CANVAS_W))
	assert_int(int(ProjectSettings.get_setting("display/window/size/viewport_height"))).is_equal(int(GameShell.CANVAS_H))
	var sh := GameShell.new()
	sh.build(null)
	add_child(sh)
	await get_tree().process_frame
	assert_vector(sh.game_container.position).is_equal(Vector2(120, 28))
	assert_vector(sh.game_container.size).is_equal(Vector2(832, 500))
	assert_int(sh.viewport.size.x).is_equal(832)
	assert_int(sh.viewport.size.y).is_equal(500)
	assert_vector(sh.chat.position).is_equal(Vector2(120, 528))
	assert_vector(sh.chat.size).is_equal(Vector2(832, ChatBox.CHAT_H))
	assert_str(sh.chat.get_class()).is_equal("Control")
	sh.free()
	Core.ui_typing = false

func test_sanitise_chat() -> void:
	assert_str(Net.sanitise_chat("  hello  ")).is_equal("hello")
	assert_str(Net.sanitise_chat("a\nb\tc\r")).is_equal("a b c")
	assert_str(Net.sanitise_chat("")).is_equal("")
	assert_str(Net.sanitise_chat("   \n\t ")).is_equal("")
	assert_int(Net.sanitise_chat("x".repeat(500)).length()).is_equal(Net.CHAT_MAX_LEN)
	assert_str(Net.sanitise_chat("ctrl\u0007bell")).is_equal("ctrlbell")
	assert_str(Net.sanitise_chat("[team] hi")).is_equal("[team] hi")

func test_chat_append_caps_the_log_and_emits() -> void:
	var got: Array = []
	var cb := func(e): got.append(e)
	Net.chat_received.connect(cb)
	Net.chat_log.clear()
	for i in Net.CHAT_MAX + 7:
		Net._chat_append("P%d" % i, "msg %d" % i, i % 4)
	Net.chat_received.disconnect(cb)
	assert_int(Net.chat_log.size()).is_equal(Net.CHAT_MAX)
	assert_str(str((Net.chat_log[0] as Dictionary).get("text", ""))).is_equal("msg 7")
	assert_str(str((Net.chat_log[Net.CHAT_MAX - 1] as Dictionary).get("text", ""))).is_equal("msg %d" % (Net.CHAT_MAX + 6))
	assert_int(got.size()).is_equal(Net.CHAT_MAX + 7)
	Net.chat_log.clear()

func test_send_chat_is_a_noop_without_a_session() -> void:
	Net.leave_game()
	Net.send_chat("nobody hears this")
	assert_int(Net.chat_log.size()).is_equal(0)

func test_chat_box_escapes_bbcode_and_toggles_typing() -> void:
	Net.leave_game()
	var box := ChatBox.new()
	add_child(box)
	await get_tree().process_frame
	Core.ui_typing = false
	Netchat_append("[team]", "hi [b]there[/b]")
	box._redraw()
	var rtl := box.get_node("Log") as RichTextLabel
	var txt: String = rtl.text                      # raw bbcode source
	assert_bool(txt.contains("[lb]team]")).is_true()          # user '[' escaped
	assert_bool(txt.contains("[lb]b]there[lb]/b]")).is_true() # both brackets escaped
	assert_bool(txt.contains("[color=#")).is_true()           # sender name coloured
	# opening the chat blocks gameplay input; closing releases it
	box._open()
	assert_bool(Core.ui_typing).is_true()
	assert_bool(Core.input_blocked()).is_true()
	box._close()
	assert_bool(Core.ui_typing).is_false()
	assert_bool(Core.input_blocked()).is_true()      # same frame as the closing key
	Core.typing_guard_frame = -1
	assert_bool(Core.input_blocked()).is_false()
	assert_bool((box.get_node("Input") as LineEdit).visible).is_false()
	# submitting sends (no session → no-op) and closes the input
	box._open()
	box._on_submitted("hello party")
	assert_bool(Core.ui_typing).is_false()
	Core.typing_guard_frame = -1
	Net.chat_log.clear()
	box.free()

func Netchat_append(from_name: String, text: String) -> void:
	Net._chat_append(from_name, text, 1)

func after_test() -> void:
	Core.ui_typing = false
	Core.typing_guard_frame = -1
	Net.chat_log.clear()
