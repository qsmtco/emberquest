class_name CrackedWall
extends StaticBody2D
## Bombable cracked wall (one tile). Blocks until a bomb explosion destroys it.

const TEX := "res://assets/sprites/world/cracked_wall.png"

var wall_name: String = ""
var tag: String = ""
var destroyed: bool = false

var _sprite: Sprite2D
var _shape: CollisionShape2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	add_child(_sprite)
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(32, 32)
	_shape.shape = r
	add_child(_shape)

func set_destroyed(v: bool) -> void:
	if destroyed == v:
		return
	destroyed = v
	visible = not destroyed
	_shape.set_deferred("disabled", destroyed)
