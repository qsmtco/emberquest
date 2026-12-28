class_name Chest
extends Node2D
## Treasure chest. Opened with interact (E) on the host; contents are given via
## Events.item_collected (content "key" -> party keys, anything else -> item id).

const TEX := "res://assets/sprites/world/chest.png"
const TEX_OPEN := "res://assets/sprites/world/chest-open.png"
const SCALE := 0.1366
# anchor offsets (texture px): fig center-x, fig bottom per state texture
const OFF_CLOSED := Vector2(-89.0, -165.0)
const OFF_OPEN := Vector2(-98.0, -205.0)

var chest_name: String = ""
var tag: String = ""
var content: String = ""
var is_open: bool = false

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.centered = false
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.offset = OFF_CLOSED
	add_child(_sprite)

func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	if is_open:
		_sprite.texture = load(TEX_OPEN) as Texture2D
		_sprite.offset = OFF_OPEN
	else:
		_sprite.texture = load(TEX) as Texture2D
		_sprite.offset = OFF_CLOSED
