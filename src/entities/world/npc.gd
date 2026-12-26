class_name Npc
extends Node2D
## Friendly NPC prop (talk with interact / E).

const TEX := "res://assets/sprites/world/npc.png"

var npc_id: String = ""
var dialogue_id: String = ""
var npc_name: String = ""

var _label: Label

func _init() -> void:
	var s := Sprite2D.new()
	s.texture = load(TEX) as Texture2D
	add_child(s)
	_label = Label.new()
	_label.position = Vector2(-40, -36)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color("#e8dfc8"))
	add_child(_label)

func setup(p_id: String, p_name: String, p_dialogue: String) -> void:
	npc_id = p_id
	npc_name = p_name
	dialogue_id = p_dialogue
	_label.text = p_name
