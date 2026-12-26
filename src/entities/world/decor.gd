class_name Decor
extends Node2D
## Multi-tile decorative prop (trees, cottage, cliff face, fence, ...).
## Purely visual (y-sorted with the actors); optional solid collision at the
## base and an optional gentle sway for foliage.

var _sprite: Sprite2D
var _sway: bool = false
var _t: float = 0.0

func setup(tex: Texture2D, solid_w: float = 0.0, solid_h: float = 0.0,
		solid_off_y: float = 0.0, p_sway: bool = false) -> void:
	_sway = p_sway
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	add_child(_sprite)
	if solid_w > 0.0 and solid_h > 0.0:
		var body := StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(solid_w, solid_h)
		shape.shape = rect
		shape.position = Vector2(0, solid_off_y)
		body.add_child(shape)
		add_child(body)

func _process(delta: float) -> void:
	if not _sway or _sprite == null:
		return
	_t += delta
	_sprite.position.x = sin(_t * 1.6 + float(get_instance_id() % 7)) * 0.6
