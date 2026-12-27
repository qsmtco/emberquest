extends GdUnitTestSuite
## M7 HUD revamp: the HUD is a frame around the game (top bar, party/kit left,
## quest scroll right, chat strip below) — no HUD control may overlap the
## 640×360 game rect; the quest checklist renders checkboxes; modals (dialogue,
## shrine, pause, victory) are routed into the chat strip; toasts become gold
## system lines there.

const GAME_RECT := Rect2(120, 28, 640, 360)

func _setup_shell() -> GameShell:
	Net.leave_game()
	var sh := GameShell.new()
	sh.build(null)
	add_child(sh)
	await get_tree().process_frame
	return sh

func _rect_of(c: Control) -> Rect2:
	return Rect2(c.global_position, c.size)

func test_hud_controls_never_overlap_the_game_view() -> void:
	var sh := await _setup_shell()
	var hud := Hud.new()
	sh.add_child(hud)
	await get_tree().process_frame
	var top: Control = hud._root.get_node("TopBar")
	assert_bool(_rect_of(top).intersects(GAME_RECT)).is_false()
	assert_float(_rect_of(top).size.y).is_equal(28.0)
	# left panel content stays left of the game, right panel stays right of it
	hud.refresh({"1": {"name": "Hostie", "slot": 0}}, {}, 1, 30, 40, 0)
	await get_tree().process_frame
	for c in (hud._cards.get_children() as Array):
		var card := c as Control
		assert_float(card.global_position.x + card.size.x).is_less_equal(GameShell.GAME_X)
	for c in (hud._slots.get_children() as Array):
		var slot := c as Control
		assert_float(slot.global_position.x + slot.size.x).is_less_equal(GameShell.GAME_X)
	var qtitle: Control = hud._quest_title
	assert_float(qtitle.global_position.x).is_greater_equal(GameShell.GAME_X + GameShell.GAME_W)
	var qitems: Control = hud._quest_items
	assert_float(qitems.global_position.x).is_greater_equal(GameShell.GAME_X + GameShell.GAME_W)
	# the chat strip sits below the game rect
	assert_bool(Rect2(sh.chat.position, sh.chat.size).intersects(GAME_RECT)).is_false()
	assert_float(sh.chat.position.y).is_greater_equal(GameShell.GAME_Y + GameShell.GAME_H)
	sh.free()

func test_quest_checklist_renders_checkboxes() -> void:
	var sh := await _setup_shell()
	var hud := Hud.new()
	sh.add_child(hud)
	await get_tree().process_frame
	hud.set_quest(["QUEST: Save the Baby Dragon", "[ ] Enter the cliff dungeon",
		"[x] Light the crystal with an arrow", "[ ] Blast the cracked wall with a bomb"])
	await get_tree().process_frame
	assert_str(hud._quest_title.text).is_equal("Save the Baby Dragon")
	var boxes: Array = []
	for c in (hud._quest_items.get_children() as Array):
		if c is TextureRect:
			boxes.append(c)
	assert_int(boxes.size()).is_equal(3)
	var on := 0
	for b in boxes:
		if (b as TextureRect).texture == hud._tex_check_on:
			on += 1
	assert_int(on).is_equal(1)
	assert_bool(hud._quest_done.visible).is_false()
	# completed quest flags the title line
	hud.set_quest(["QUEST COMPLETE: Save the Baby Dragon", "[x] Enter the cliff dungeon"])
	assert_str(hud._quest_title.text).is_equal("Save the Baby Dragon")
	assert_bool(hud._quest_done.visible).is_true()
	sh.free()

func test_modals_route_into_the_chat_strip_and_toasts_become_system_lines() -> void:
	var sh := await _setup_shell()
	var hud := Hud.new()
	sh.add_child(hud)
	await get_tree().process_frame
	hud.attach_chat(sh.chat)
	assert_str(sh.chat._modal).is_equal("")
	hud.set_dialogue("Elder: [urgent] news from the cave!")
	assert_bool(sh.chat._modal.contains("DIALOGUE")).is_true()
	assert_bool(sh.chat._modal.contains("[lb]urgent]")).is_true()
	hud.set_dialogue("")
	assert_str(sh.chat._modal).is_equal("")
	hud.set_shrine_menu(true, ["SHRINE — swap tools with a teammate", "> Partner :  Guest"])
	assert_bool(sh.chat._modal.contains("SHRINE")).is_true()
	hud.set_shrine_menu(false, [])
	assert_str(sh.chat._modal).is_equal("")
	hud.set_paused(true)
	assert_bool(sh.chat._modal.contains("PAUSED")).is_true()
	hud.set_paused(false)
	hud.show_victory("Save the Baby Dragon")
	assert_bool(hud.is_victory_visible()).is_true()
	assert_bool(sh.chat._modal.contains("QUEST COMPLETE")).is_true()
	assert_bool(sh.chat._modal.contains("Save the Baby Dragon")).is_true()
	hud.hide_victory()
	assert_str(sh.chat._modal).is_equal("")
	# toasts → transient gold system lines in the strip (not over the game)
	hud.toast("Found a key!")
	await get_tree().process_frame
	assert_int(sh.chat._sys.size()).is_equal(1)
	var log_text: String = (sh.chat.get_node("Log") as RichTextLabel).text
	assert_bool(log_text.contains("Found a key!")).is_true()
	sh.chat._sys.clear()
	sh.free()

func test_top_bar_shows_prompt_points_and_revive_cost() -> void:
	var sh := await _setup_shell()
	var hud := Hud.new()
	sh.add_child(hud)
	await get_tree().process_frame
	hud.refresh({"1": {"name": "Hostie", "slot": 0}}, {}, 1, 45, 50, 1)
	hud.set_prompt("Press E to talk to Elder")
	await get_tree().process_frame
	assert_str(hud._points.text).is_equal("45 embers")
	assert_str(hud._revive_lbl.text).is_equal("revive 50 embers")
	assert_str(hud._prompt.text).is_equal("Press E to talk to Elder")
	assert_int(hud._cards.get_child_count()).is_equal(1)
	sh.free()

func after_test() -> void:
	Core.ui_typing = false
	Core.typing_guard_frame = -1
	Net.leave_game()
