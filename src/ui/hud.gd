class_name Hud
extends CanvasLayer
## HUD: one row per party member — colour dot, name, hearts — top-left, like
## the mockup's four heart rows. Also the pause overlay + toast line.

const HEART_FULL := "res://assets/sprites/hud/heart_full.png"
const HEART_EMPTY := "res://assets/sprites/hud/heart_empty.png"

var _rows: VBoxContainer
var _toast: Label
var _pause: ColorRect
var _sig: String = ""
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

	_toast = Label.new()
	_toast.name = "Toast"
	_toast.position = Vector2(8, 340)
	_toast.add_theme_font_size_override("font_size", 9)
	_toast.add_theme_color_override("font_color", Color("#ffe066"))
	add_child(_toast)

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

func set_paused(p: bool) -> void:
	_pause.visible = p

## Rebuild rows when roster/hp change (signature-gated so it can be called
## every frame).
func refresh(roster: Dictionary, players: Dictionary, local_peer_id: int) -> void:
	var ids: Array = roster.keys()
	ids.sort_custom(func(a, b): return int(roster[a].slot) < int(roster[b].slot))
	var sig := ""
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
	for c in _rows.get_children():
		c.queue_free()
	for pid in ids:
		var info: Dictionary = roster[pid]
		var p: Player = players.get(pid)
		var hp := p.hp if p != null else 0
		var mhp := p.max_hp if p != null else 3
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
		name_l.add_theme_color_override("font_color", Color("#e8e0d0"))
		name_l.custom_minimum_size = Vector2(84, 0)
		row.add_child(name_l)
		for i in mhp:
			var h := TextureRect.new()
			h.texture = _tex_full if i < hp else _tex_empty
			h.custom_minimum_size = Vector2(11, 11)
			h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(h)
		_rows.add_child(row)
