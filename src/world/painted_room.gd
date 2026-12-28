class_name PaintedRoom
extends Room
## M9: a painted-background room — one finished background sprite plus
## invisible StaticBody2D collision authored in the image's pixel
## coordinates (PaintedMapLoader). This is the painted overworld's own
## scene path; tile maps keep using Room + MapLoader. (Shipped clearing
## world: 768x512 — the pack painting at uniform 0.5x, M9b.)
##
## Heroes/NPCs/enemies are ordinary entities placed on top by GameWorld.
## Limitation (accepted for a flat painting): actors always draw over the
## baked canopy/roof art — there is no true pass-behind for painted trees.


## M15: swap the background painting (big-dragon crash -> smashed cage room).
func set_background(path: String) -> void:
	var bg := get_node_or_null("PaintedBackground") as Sprite2D
	if bg != null and ResourceLoader.exists(path):
		bg.texture = load(path) as Texture2D

static func from_painted(path: String) -> PaintedRoom:
	var r := PaintedRoom.new()
	r.name = "Room"
	r.map_path = path
	r.kind = "painted"
	r.build(PaintedMapLoader.load_map(path))
	return r


func build(map: Dictionary) -> void:
	map_data = map
	layers = {}
	objects = map.get("objects", [])
	size_px = Vector2(float(map.get("width_px", 0)), float(map.get("height_px", 0)))
	for o_v in objects:
		var o: Dictionary = o_v
		if str(o.type) == "spawn":
			var props: Dictionary = o.props
			var tag := str(props.get("tag", o.name))
			spawns[tag] = Vector2(float(o.x), float(o.y))
	_build_background(map)
	_build_collision(map)


func _build_background(map: Dictionary) -> void:
	var bg_path := str(map.get("background", ""))
	if not ResourceLoader.exists(bg_path):
		push_error("PaintedRoom: background missing: " + bg_path)
		return
	var sprite := Sprite2D.new()
	sprite.name = "PaintedBackground"
	sprite.texture = load(bg_path) as Texture2D
	sprite.centered = false
	sprite.position = Vector2.ZERO
	sprite.z_index = -100
	add_child(sprite)


func _build_collision(map: Dictionary) -> void:
	var body := StaticBody2D.new()
	body.name = "PaintedCollision"
	add_child(body)
	var polys: Dictionary = map.get("collision_polygons", {})
	for name_v in polys:
		var shape := CollisionPolygon2D.new()
		shape.name = "Poly_" + str(name_v)
		shape.polygon = polys[name_v] as PackedVector2Array
		body.add_child(shape)
	var move_polys: Dictionary = map.get("movement_polygons", {})
	for name_v in move_polys:
		var shape := CollisionPolygon2D.new()
		shape.name = "Move_" + str(name_v)
		shape.polygon = move_polys[name_v] as PackedVector2Array
		body.add_child(shape)
	for c_v in (map.get("tree_circles", []) as Array):
		var c: Dictionary = c_v
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = float(c.radius)
		shape.shape = circle
		shape.position = Vector2(float(c.x), float(c.y))
		body.add_child(shape)
	# Border walls just OUTSIDE the painting so nobody walks off the edge
	# into the void (tile maps get this from their wall border tiles).
	var w := size_px.x
	var h := size_px.y
	var t := 32.0
	var borders := [
		PackedVector2Array([Vector2(-t, -t), Vector2(w + t, -t), Vector2(w + t, 0), Vector2(-t, 0)]),
		PackedVector2Array([Vector2(-t, h), Vector2(w + t, h), Vector2(w + t, h + t), Vector2(-t, h + t)]),
		PackedVector2Array([Vector2(-t, 0), Vector2(0, 0), Vector2(0, h), Vector2(-t, h)]),
		PackedVector2Array([Vector2(w, 0), Vector2(w + t, 0), Vector2(w + t, h), Vector2(w, h)]),
	]
	for i in borders.size():
		var shape := CollisionPolygon2D.new()
		shape.name = "Border_%d" % i
		shape.polygon = borders[i]
		body.add_child(shape)
