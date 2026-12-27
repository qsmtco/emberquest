class_name Gate
extends StaticBody2D
## A barrier linked to switches by tag: open while any switch with the same tag
## is active. Host drives set_open(); clients apply it from snapshots.

const TEX := "res://assets/sprites/world/gate.png"

var tag: String = ""
var open: bool = false
var is_simulated: bool = true
## "plate" = driven by switches sharing `tag`; "key" = opened once by consuming
## a party key (stays open).
var mode: String = "plate"

var _sprite: Sprite2D
var _shape: CollisionShape2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	add_child(_sprite)
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32, 32)
	_shape.shape = rect
	add_child(_shape)

func set_open(v: bool) -> void:
	if open == v:
		return
	open = v
	visible = not open
	_shape.set_deferred("disabled", open)

## Painted rooms: align the sprite with the painted gate opening
## (collision stays at the entity origin).
func set_visual_offset(off: Vector2) -> void:
	_sprite.position = off

## Collision shape is only meaningful on the host (clients render only).
func set_collision_enabled(enabled: bool) -> void:
	_shape.set_deferred("disabled", not enabled or open)
