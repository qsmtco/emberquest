class_name CrackedWall
extends StaticBody2D
## Bombable cracked wall (one tile). Blocks until a bomb explosion destroys it.

const TEX := "res://assets/sprites/world/cracked-wall.png"
const TEX_BROKEN := "res://assets/sprites/world/cracked-wall-broken.png"
const SCALE := 0.1799
const OFF_CLOSED := Vector2(-96.5, -193.0)
const OFF_BROKEN := Vector2(-112.5, -181.0)

var wall_name: String = ""
var tag: String = ""
var destroyed: bool = false

var _sprite: Sprite2D
var _shape: CollisionShape2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.centered = false
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.offset = OFF_CLOSED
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
	# M16: swap to the rubble sprite (stays visible, walkable) instead of vanishing
	if destroyed:
		_sprite.texture = load(TEX_BROKEN) as Texture2D
		_sprite.offset = OFF_BROKEN
	else:
		_sprite.texture = load(TEX) as Texture2D
		_sprite.offset = OFF_CLOSED
	_shape.set_deferred("disabled", destroyed)
