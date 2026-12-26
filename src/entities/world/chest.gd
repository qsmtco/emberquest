class_name Chest
extends Node2D
## Treasure chest. Opened with interact (E) on the host; contents are given via
## Events.item_collected (content "key" -> party keys, anything else -> item id).

const TEX := "res://assets/sprites/world/chest.png"

var chest_name: String = ""
var tag: String = ""
var content: String = ""
var is_open: bool = false

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.frame = 0
	add_child(_sprite)

func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	_sprite.frame = 1 if is_open else 0
