class_name Gate
extends StaticBody2D
## A barrier linked to switches by tag: open while any switch with the same tag
## is active. Host drives set_open(); clients apply it from snapshots.

const TEX := "res://assets/sprites/world/gate.png"
const TEX_OPEN := "res://assets/sprites/world/gate-open.png"
const SCALE := 0.2105
const OFF_CLOSED := Vector2(-89.0, -194.0)
const OFF_OPEN := Vector2(-85.5, -215.0)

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
	_sprite.centered = false
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.offset = OFF_CLOSED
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
	# M16: swap to the open-leaf sprite instead of vanishing (collision
	# still toggles exactly as before).
	if open:
		_sprite.texture = load(TEX_OPEN) as Texture2D
		_sprite.offset = OFF_OPEN
	else:
		_sprite.texture = load(TEX) as Texture2D
		_sprite.offset = OFF_CLOSED
	_shape.set_deferred("disabled", open)

## Painted rooms: align the sprite with the painted gate opening
## (collision stays at the entity origin).
func set_visual_offset(off: Vector2) -> void:
	_sprite.position = off

## Collision shape is only meaningful on the host (clients render only).
func set_collision_enabled(enabled: bool) -> void:
	_shape.set_deferred("disabled", not enabled or open)
