class_name Bridge
extends StaticBody2D
## A bridge over a pit. Closed = invisible + solid (part of the pit); opened by
## its switch tag: planks appear and the collider turns off. The host also
## frees the pit cells it covers.

const TEX := "res://assets/sprites/world/bridge.png"

var bridge_name: String = ""
var switch_tag: String = ""
var is_open: bool = false
var tiles: Array = []  # world tiles covered (filled by GameWorld)

var _shape: CollisionShape2D

func setup(rect_px: Vector2, center_pos: Vector2) -> void:
	position = center_pos
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = rect_px
	_shape.shape = r
	add_child(_shape)
	var cols := int(round(rect_px.x / 32.0))
	var rows := int(round(rect_px.y / 32.0))
	for ty in rows:
		for tx in cols:
			var s := Sprite2D.new()
			s.texture = load(TEX) as Texture2D
			s.position = Vector2((tx + 0.5) * 32.0 - rect_px.x * 0.5, (ty + 0.5) * 32.0 - rect_px.y * 0.5)
			s.visible = false
			add_child(s)

func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	_shape.set_deferred("disabled", is_open)
	for c in get_children():
		if c is Sprite2D:
			(c as Sprite2D).visible = is_open
