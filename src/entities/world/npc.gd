class_name Npc
extends Node2D
## Friendly NPC prop (talk with interact / E).

const TEX := "res://assets/sprites/cast/elder.png"
const CAST_FEET := 234.0
const CAST_SCALE := 0.16

var npc_id: String = ""
var dialogue_id: String = ""
var npc_name: String = ""

var _label: Label
var _sprite: Sprite2D
var _frames: Array = []
var _t := 0.0

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)
	_label = Label.new()
	_label.position = Vector2(-40, -48)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color("#e8dfc8"))
	_label.visible = false  # no floating name tags
	add_child(_label)

func setup(p_id: String, p_name: String, p_dialogue: String, p_sheet: String = TEX) -> void:
	npc_id = p_id
	npc_name = p_name
	dialogue_id = p_dialogue
	_label.text = p_name
	_frames = CastSheets.frames_for(p_sheet)
	CastSheets.draw(_sprite, _frames, 0, 0, CAST_FEET, CAST_SCALE)

func _process(delta: float) -> void:
	_t += delta
	var col := int(_t * 2.5) % 4
	CastSheets.draw(_sprite, _frames, 0, col, CAST_FEET, CAST_SCALE)
