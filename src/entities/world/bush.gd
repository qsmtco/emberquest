class_name Bush
extends StaticBody2D
## Cuttable bush: blocks the tile until the sword cuts it.

const TEX := "res://assets/sprites/world/bush.png"

var bush_name: String = ""
var is_cut: bool = false

var _sprite: Sprite2D
var _shape: CollisionShape2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	add_child(_sprite)
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(20, 14)
	_shape.shape = r
	add_child(_shape)

func set_cut(v: bool) -> void:
	if is_cut == v:
		return
	is_cut = v
	visible = not is_cut
	_shape.set_deferred("disabled", is_cut)
