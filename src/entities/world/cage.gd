class_name Cage
extends Node2D
## The baby dragon's cage (dungeon-06). Closed: bars with the dragon inside.
## Opened: bars gone; the quest's baby-dragon sprite stands in its place.

const TEX := "res://assets/sprites/world/cage.png"

var cage_id: String = ""
var is_open: bool = false
var dragon_tex: Texture2D = null

var _sprite: Sprite2D
var _dragon: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.frame = 0
	add_child(_sprite)
	_dragon = Sprite2D.new()
	_dragon.visible = false
	add_child(_dragon)

func set_dragon_texture(tex: Texture2D) -> void:
	dragon_tex = tex
	_dragon.texture = tex
	_refresh()

func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	_refresh()

func _refresh() -> void:
	if is_open and dragon_tex != null:
		_sprite.visible = false
		_dragon.visible = true
	else:
		_sprite.visible = true
		_sprite.frame = 1 if is_open else 0
		_dragon.visible = false
