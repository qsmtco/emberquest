class_name Hud
extends CanvasLayer
## HUD: one row per party member (colour dot, name, hearts, tools), the party
## wallet (points + current revive cost) top-right, a toast line, a bottom
## prompt, the shrine swap menu and the pause overlay.

const HEART_FULL := "res://assets/sprites/hud/heart_full.png"
const HEART_EMPTY := "res://assets/sprites/hud/heart_empty.png"

var _rows: VBoxContainer
var _toast: Label
var _prompt: Label
var _points: Label
var _shrine_bg: ColorRect
var _shrine_label: Label
var _pause: ColorRect
var _quest: Label
var _tool: Label
var _dialogue_bg: ColorRect
var _dialogue_label: Label
var _dialogue_sig: String = ""
var _sig: String = ""
var _shrine_sig: String = ""
var _quest_sig: String = ""
var _prompt_text: String = ""
var _tex_full: Texture2D
var _tex_empty: Texture2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tex_full = load(HEART_FULL) as Texture2D
	_tex_empty = load(HEART_EMPTY) as Texture2D

	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.position = Vector2(8, 6)
	_rows.add_theme_constant_override("separation", 2)
	add_child(_rows)

	_points = Label.new()
	_points.name = "Points"
	_points.position = Vector2(432, 8)
	_points.size = Vector2(200, 12)
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_points.add_theme_font_size_override("font_size", 10)
	_points.add_theme_color_override("font_color", Color("#ffe066"))
	add_child(_points)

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
	_quest.text = key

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
func refresh(roster: Dictionary, players: Dictionary, local_peer_id: int, points: int = 0, cost: int = 0) -> void:
	var ids: Array = roster.keys()
	ids.sort_custom(func(a, b): return int(roster[a].slot) < int(roster[b].slot))
	var sig := "w%d:%d;" % [points, cost]
	for pid in ids:
		var info: Dictionary = roster[pid]
		var p: Player = players.get(pid)
		var hp := p.hp if p != null else 0
		var mhp := p.max_hp if p != null else 3
		var dead := p.dead if p != null else false
		var tools := ""
		if p != null:
			tools = ",".join(p.tools)
		sig += "%d:%s:%d:%d:%s:%s;" % [int(pid), str(info.name), hp, mhp, str(dead), tools]
	if sig == _sig:
		return
	_sig = sig

	_points.text = "PTS %d   revive %d" % [points, cost]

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
			h.texture = _tex_full if i < hp else _tex_empty
			h.custom_minimum_size = Vector2(11, 11)
			h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(h)
		var tl := Label.new()
		if dead:
			tl.text = "down"
			tl.add_theme_color_override("font_color", Color("#ff6a5c"))
		else:
			tl.text = " ".join(p.tools) if p != null else ""
			tl.add_theme_color_override("font_color", Color("#8f9a90"))
		tl.add_theme_font_size_override("font_size", 7)
		row.add_child(tl)
		_rows.add_child(row)
