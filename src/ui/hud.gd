class_name Hud
extends CanvasLayer
## HUD: one row per party member (colour dot, name, hearts, tools), the party
## wallet (points + current revive cost) top-right, a toast line, a bottom
## prompt, the shrine swap menu and the pause overlay.

const HEART_FULL := "res://assets/sprites/hud/heart_full.png"
const HEART_EMPTY := "res://assets/sprites/hud/heart_empty.png"
const ICON_DIR := "res://assets/sprites/hud/"

var _rows: VBoxContainer
var _toast: Label
var _prompt: Label
var _points: Label
var _shrine_bg: ColorRect
var _shrine_label: Label
var _pause: ColorRect
var _quest: Label
var _quest_bg: ColorRect
var _tool: Label
var _dialogue_bg: ColorRect
var _dialogue_label: Label
var _victory: ColorRect
var _victory_title: Label
var _dialogue_sig: String = ""
var _sig: String = ""
var _shrine_sig: String = ""
var _quest_sig: String = ""
var _prompt_text: String = ""
var _tex_full: Texture2D
var _tex_empty: Texture2D
var _tex_hearts: Array = []
var _tex_empties: Array = []
var _icons: Dictionary = {}
var _slots: HBoxContainer
var _gem_icon: TextureRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tex_full = load(HEART_FULL) as Texture2D
	_tex_empty = load(HEART_EMPTY) as Texture2D
	for i in 4:
		var hp := ICON_DIR + "heart_s%d.png" % i
		_tex_hearts.append((load(hp) if ResourceLoader.exists(hp) else _tex_full) as Texture2D)
		var ep := ICON_DIR + "heart_empty_s%d.png" % i
		_tex_empties.append((load(ep) if ResourceLoader.exists(ep) else _tex_empty) as Texture2D)
	for n in ["bow", "bombs", "hookshot", "boomerang", "hammer", "lantern", "key", "gem", "flame", "coin"]:
		var ip := ICON_DIR + "icon_%s.png" % n
		if ResourceLoader.exists(ip):
			_icons[n] = load(ip)

	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.position = Vector2(8, 6)
	_rows.add_theme_constant_override("separation", 2)
	add_child(_rows)

	var pts_bg := ColorRect.new()
	pts_bg.name = "PointsBg"
	pts_bg.color = Color(0, 0, 0, 0.38)
	pts_bg.position = Vector2(420, 5)
	pts_bg.size = Vector2(216, 16)
	add_child(pts_bg)

	_gem_icon = TextureRect.new()
	_gem_icon.name = "GemIcon"
	if ResourceLoader.exists(ICON_DIR + "icon_gem.png"):
		_gem_icon.texture = load(ICON_DIR + "icon_gem.png") as Texture2D
	_gem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gem_icon.position = Vector2(424, 5)
	_gem_icon.size = Vector2(14, 14)
	add_child(_gem_icon)

	_points = Label.new()
	_points.name = "Points"
	_points.position = Vector2(440, 8)
	_points.size = Vector2(196, 12)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_points.add_theme_font_size_override("font_size", 10)
	_points.add_theme_color_override("font_color", Color("#ffe066"))
	add_child(_points)

	_quest_bg = ColorRect.new()
	_quest_bg.name = "QuestBg"
	_quest_bg.color = Color(0, 0, 0, 0.42)
	_quest_bg.position = Vector2(344, 21)
	_quest_bg.size = Vector2(292, 78)
	_quest_bg.visible = false
	add_child(_quest_bg)

	_quest = Label.new()
	_quest.name = "Quest"
	_quest.position = Vector2(352, 24)
	_quest.size = Vector2(280, 72)
	_quest.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest.add_theme_font_size_override("font_size", 8)
	_quest.add_theme_color_override("font_color", Color("#f2e6cf"))
	_quest.visible = false
	add_child(_quest)

	_prompt = Label.new()
	_prompt.name = "Prompt"
	_prompt.position = Vector2(8, 328)
	_prompt.size = Vector2(624, 12)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 9)
	_prompt.add_theme_color_override("font_color", Color("#ffd9a6"))
	add_child(_prompt)

	_toast = Label.new()
	_toast.name = "Toast"
	_toast.position = Vector2(8, 344)
	_toast.add_theme_font_size_override("font_size", 9)
	_toast.add_theme_color_override("font_color", Color("#ffe066"))
	add_child(_toast)

	_tool = Label.new()
	_tool.name = "Tool"
	_tool.position = Vector2(8, 314)
	_tool.add_theme_font_size_override("font_size", 8)
	_tool.add_theme_color_override("font_color", Color("#9fd8ff"))
	add_child(_tool)

	_slots = HBoxContainer.new()
	_slots.name = "ToolSlots"
	_slots.position = Vector2(8, 286)
	_slots.add_theme_constant_override("separation", 4)
	add_child(_slots)

	_dialogue_bg = ColorRect.new()
	_dialogue_bg.name = "DialogueBox"
	_dialogue_bg.color = Color(0.05, 0.04, 0.04, 0.92)
	_dialogue_bg.position = Vector2(60, 236)
	_dialogue_bg.size = Vector2(520, 58)
	_dialogue_bg.visible = false
	add_child(_dialogue_bg)
	_dialogue_label = Label.new()
	_dialogue_label.name = "DialogueLabel"
	_dialogue_label.position = Vector2(10, 8)
	_dialogue_label.size = Vector2(500, 42)
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.add_theme_font_size_override("font_size", 10)
	_dialogue_label.add_theme_color_override("font_color", Color("#f6ecd8"))
	_dialogue_bg.add_child(_dialogue_label)

	_shrine_bg = ColorRect.new()
	_shrine_bg.name = "ShrineMenu"
	_shrine_bg.color = Color(0.06, 0.05, 0.05, 0.92)
	_shrine_bg.position = Vector2(150, 118)
	_shrine_bg.size = Vector2(340, 104)
	_shrine_bg.visible = false
	add_child(_shrine_bg)
	_shrine_label = Label.new()
	_shrine_label.name = "ShrineLabel"
	_shrine_label.position = Vector2(10, 8)
	_shrine_label.size = Vector2(320, 92)
	_shrine_label.add_theme_font_size_override("font_size", 10)
	_shrine_label.add_theme_color_override("font_color", Color("#f2e6cf"))
	_shrine_bg.add_child(_shrine_label)

	_pause = ColorRect.new()
	_pause.name = "PauseOverlay"
	_pause.color = Color(0, 0, 0, 0.55)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	add_child(_pause)
	var pl := Label.new()
	pl.text = "PAUSED  —  Esc to resume"
	pl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pl.add_theme_font_size_override("font_size", 16)
	pl.add_theme_color_override("font_color", Color("#ffb347"))
	_pause.add_child(pl)

	# end-of-quest overlay (drawn above everything else)
	_victory = ColorRect.new()
	_victory.name = "VictoryOverlay"
	_victory.color = Color(0.03, 0.02, 0.02, 0.66)
	_victory.position = Vector2.ZERO
	_victory.size = Vector2(640, 360)
	_victory.visible = false
	add_child(_victory)
	var v_border := ColorRect.new()
	v_border.color = Color(0.62, 0.44, 0.16, 1.0)
	v_border.position = Vector2(104, 92)
	v_border.size = Vector2(432, 172)
	_victory.add_child(v_border)
	var v_panel := ColorRect.new()
	v_panel.color = Color(0.085, 0.066, 0.06, 0.98)
	v_panel.position = Vector2(107, 95)
	v_panel.size = Vector2(426, 166)
	_victory.add_child(v_panel)
	var v_big := Label.new()
	v_big.name = "VictoryBig"
	v_big.text = "QUEST COMPLETE"
	v_big.position = Vector2(107, 108)
	v_big.size = Vector2(426, 32)
	v_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_big.add_theme_font_size_override("font_size", 22)
	v_big.add_theme_color_override("font_color", Color("#ffd24a"))
	_victory.add_child(v_big)
	var v_flame := ColorRect.new()
	v_flame.color = Color(0.62, 0.44, 0.16, 1.0)
	v_flame.position = Vector2(269, 146)
	v_flame.size = Vector2(102, 2)
	_victory.add_child(v_flame)
	_victory_title = Label.new()
	_victory_title.name = "VictoryTitle"
	_victory_title.position = Vector2(107, 156)
	_victory_title.size = Vector2(426, 24)
	_victory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_title.add_theme_font_size_override("font_size", 14)
	_victory_title.add_theme_color_override("font_color", Color("#f6ecd8"))
	_victory.add_child(_victory_title)
	var v_sub := Label.new()
	v_sub.name = "VictorySub"
	v_sub.text = "Thanks for playing!   Press E or Space to continue"
	v_sub.position = Vector2(107, 224)
	v_sub.size = Vector2(426, 16)
	v_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_sub.add_theme_font_size_override("font_size", 8)
	v_sub.add_theme_color_override("font_color", Color("#c9b8a6"))
	_victory.add_child(v_sub)

func show_victory(title: String) -> void:
	_victory_title.text = title
	_victory.visible = true

func hide_victory() -> void:
	_victory.visible = false

func is_victory_visible() -> bool:
	return _victory.visible

func toast(text: String) -> void:
	_toast.text = text

func set_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	_prompt.text = text

func set_shrine_menu(open: bool, lines: Array[String]) -> void:
	var key := ("1|" + "\n".join(lines)) if open else "0"
	if key == _shrine_sig:
		return
	_shrine_sig = key
	_shrine_bg.visible = open
	_shrine_label.text = "\n".join(lines)

func set_quest(lines: Array[String]) -> void:
	var key := "\n".join(lines)
	if key == _quest_sig:
		return
	_quest_sig = key
	_quest.visible = not lines.is_empty()
	_quest_bg.visible = _quest.visible
	_quest.text = key
	# auto-size the tracker panel to the longest line so it stays compact
	var max_len := 0
	for l in lines:
		max_len = max(max_len, l.length())
	var w := clampf(20.0 + float(max_len) * 4.6, 110.0, 286.0)
	var hgt := 8.0 + float(lines.size()) * 16.2
	_quest_bg.size = Vector2(w, hgt)
	_quest_bg.position = Vector2(640.0 - w - 6.0, 24.0)
	_quest.position = Vector2(640.0 - w, 28.0)
	_quest.size = Vector2(w - 8.0, hgt - 6.0)

func set_tool(text: String) -> void:
	if _tool.text != text:
		_tool.text = text

func set_dialogue(text: String) -> void:
	if text == _dialogue_sig:
		return
	_dialogue_sig = text
	_dialogue_bg.visible = text != ""
	_dialogue_label.text = text

func set_paused(p: bool) -> void:
	_pause.visible = p

## Rebuild rows when roster / hp / tools / wallet change (signature-gated so
## it can be called every frame).
func refresh(roster: Dictionary, players: Dictionary, local_peer_id: int, points: int = 0, cost: int = 0, keys: int = 0) -> void:
	var ids: Array = roster.keys()
	ids.sort_custom(func(a, b): return int(roster[a].slot) < int(roster[b].slot))
	var me: Player = players.get(local_peer_id)
	var me_tools := ",".join(me.tools) if me != null else ""
	var me_active := me.active_tool if me != null else ""
	var sig := "w%d:%d:k%d|%s|%s;" % [points, cost, keys, me_tools, me_active]
	for pid in ids:
		var info: Dictionary = roster[pid]
		var p: Player = players.get(pid)
		var hp := p.hp if p != null else 0
		var mhp := p.max_hp if p != null else 3
		var dead := p.dead if p != null else false
		sig += "%d:%s:%d:%d:%s;" % [int(pid), str(info.name), hp, mhp, str(dead)]
	if sig == _sig:
		return
	_sig = sig

	_points.text = "%d   revive %d" % [points, cost]
	_rebuild_slots(me, keys)

	for c in _rows.get_children():
		c.queue_free()
	for pid in ids:
		var info: Dictionary = roster[pid]
		var p: Player = players.get(pid)
		var hp := p.hp if p != null else 0
		var mhp := p.max_hp if p != null else 3
		var dead := p.dead if p != null else false
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(6, 6)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var slot := int(info.get("slot", 0))
		dot.color = Net.color_for_slot(slot)
		row.add_child(dot)
		var name_l := Label.new()
		name_l.text = str(info.get("name", "?")) + (" (you)" if int(pid) == local_peer_id else "")
		name_l.add_theme_font_size_override("font_size", 8)
		name_l.add_theme_color_override("font_color", Color("#7a6a5c") if dead else Color("#e8e0d0"))
		name_l.custom_minimum_size = Vector2(84, 0)
		row.add_child(name_l)
		for i in mhp:
			var h := TextureRect.new()
			h.texture = _heart_tex(slot, i < hp)
			h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			h.custom_minimum_size = Vector2(11, 11)
			h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(h)
		if dead:
			var tl := Label.new()
			tl.text = "down"
			tl.add_theme_color_override("font_color", Color("#ff6a5c"))
			tl.add_theme_font_size_override("font_size", 7)
			row.add_child(tl)
		_rows.add_child(row)

func _heart_tex(slot: int, full: bool) -> Texture2D:
	if full and slot < _tex_hearts.size():
		return _tex_hearts[slot]
	if not full and slot < _tex_empties.size():
		return _tex_empties[slot]
	return _tex_full if full else _tex_empty

## Bottom-left tool bar: one framed slot per tool the local player holds (the
## active tool is highlighted in gold) plus a key counter when the party has keys.
func _rebuild_slots(me: Player, keys: int) -> void:
	for c in _slots.get_children():
		c.queue_free()
	if me == null:
		return
	# same order as the Q cycle: the toolkit, then the party key while one is held
	var list: Array = []
	for t_v in me.tools:
		list.append(str(t_v))
	if keys > 0:
		list.append("key")
	for t_v in list:
		var t := str(t_v)
		_slots.add_child(_make_slot(_icons.get(t, null) as Texture2D, t == me.active_tool, keys if t == "key" else 0))

func _make_slot(tex: Texture2D, active: bool, count: int) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(26, 26)
	var border := ColorRect.new()
	border.color = Color(1.0, 0.82, 0.30, 1.0) if active else Color(0.36, 0.29, 0.19, 0.95)
	border.position = Vector2.ZERO
	border.size = Vector2(26, 26)
	root.add_child(border)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.05, 0.85)
	bg.position = Vector2(1, 1)
	bg.size = Vector2(24, 24)
	root.add_child(bg)
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.position = Vector2(4, 4)
		icon.size = Vector2(18, 18)
		root.add_child(icon)
	if count > 0:
		var lbl := Label.new()
		lbl.text = "x%d" % count
		lbl.position = Vector2(13, 11)
		lbl.add_theme_font_size_override("font_size", 8)
		lbl.add_theme_color_override("font_color", Color("#ffe066"))
		root.add_child(lbl)
	return root
