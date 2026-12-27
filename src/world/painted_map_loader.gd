class_name PaintedMapLoader
extends RefCounted
## M9: loader for painted-background rooms (`.paint.json`) — a SEPARATE path
## from the 32px tile loader (MapLoader), which still serves the dungeon and
## every tile map.
##
## A painted room is one finished background image plus authored collision
## and gameplay objects in the image's own pixel coordinates (origin
## top-left). The world is NOT squashed to fit one screen: the shipped
## clearing is 768x512 (the pack's painting at uniform 0.5x — M9b moved
## from native 1536x1024 because hero/enemy sprites read ~2x too small
## against the landmarks there), still larger than the ~640x385 world px
## visible at the M8 1.3x camera zoom in the 832x500 game view, so the
## camera scrolls and follows the party.
##
## The returned dict mirrors MapLoader.load_map's shape (path / width /
## height / tile / layers / objects / layer_names / kind) so GameWorld and
## the quest validator can consume either loader, with width/height counted
## in 32px grid cells for the host projectile/spawn grid (24x16 cells cover
## 768x512 exactly). Extra keys: painted, width_px, height_px, background,
## collision_polygons (name -> PackedVector2Array), tree_circles.

const CELL := 32

static func is_painted_path(path: String) -> bool:
	return path.ends_with(".paint.json")


static func load_map(path: String) -> Dictionary:
	var out := {
		"path": path, "width": 0, "height": 0, "tile": CELL,
		"width_px": 0, "height_px": 0,
		"layers": {}, "objects": [], "layer_names": ["painted", "world"],
		"kind": "painted", "painted": true, "background": "",
		"collision_polygons": {}, "movement_polygons": {}, "debug_polygons": {},
		"tree_circles": [],
	}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("PaintedMapLoader: cannot read %s" % path)
		return out
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("PaintedMapLoader: %s is not a JSON object" % path)
		return out
	var data: Dictionary = parsed
	var wpx := int(data.get("width_px", 0))
	var hpx := int(data.get("height_px", 0))
	out.width_px = wpx
	out.height_px = hpx
	out.width = int(round(float(wpx) / float(CELL)))
	out.height = int(round(float(hpx) / float(CELL)))
	out.background = str(data.get("background", ""))
	out.collision_polygons = _polys_of(data, "collision_polygons")
	# Movement-only shapes (painted pits/chasm): solid for walking bodies
	# (PaintedRoom) but excluded from point_blocked/rasterize, so arrows
	# and the hookshot still fly over them — matching tile-map semantics
	# where pit tiles never blocked projectiles.
	out.movement_polygons = _polys_of(data, "movement_polygons")
	# Informational rects (gates, cracked centre, cage, chest...) whose
	# entities already carry/toggle their own collision: debug overlays
	# only, never physics, never the raster grid.
	out.debug_polygons = _polys_of(data, "debug_polygons")
	var circles: Array = []
	for c_v in (data.get("tree_trunk_circles", []) as Array):
		var c: Dictionary = c_v
		circles.append({
			"x": float(c.get("x", 0)), "y": float(c.get("y", 0)),
			"radius": float(c.get("radius", 0)),
		})
	out.tree_circles = circles
	var objects: Array = []
	for o_v in (data.get("objects", []) as Array):
		var o: Dictionary = o_v
		var props := {}
		for pk_v in (o.get("props", {}) as Dictionary):
			props[str(pk_v)] = (o["props"] as Dictionary)[pk_v]
		objects.append({
			"type": str(o.get("type", "")), "name": str(o.get("name", "")),
			"x": float(o.get("x", 0)), "y": float(o.get("y", 0)),
			"w": float(o.get("w", 0)), "h": float(o.get("h", 0)),
			"props": props, "layer": "world",
		})
	out.objects = objects
	return out


static func _polys_of(data: Dictionary, key: String) -> Dictionary:
	var polys := {}
	for name_v in (data.get(key, {}) as Dictionary):
		var pts := PackedVector2Array()
		for p_v in (data[key][name_v] as Array):
			var pair: Array = p_v
			pts.append(Vector2(float(pair[0]), float(pair[1])))
		polys[str(name_v)] = pts
	return polys


## True when `pt` (painted pixel coords) is inside any collision polygon or
## tree circle of a loaded painted map dict.
static func point_blocked(pt: Vector2, map: Dictionary) -> bool:
	var polys: Dictionary = map.get("collision_polygons", {})
	for name_v in polys:
		if Geometry2D.is_point_in_polygon(pt, polys[name_v] as PackedVector2Array):
			return true
	for c_v in (map.get("tree_circles", []) as Array):
		var c: Dictionary = c_v
		var dx := pt.x - float(c.x)
		var dy := pt.y - float(c.y)
		var r := float(c.radius)
		if dx * dx + dy * dy <= r * r:
			return true
	return false


## Rasterize painted collision into the host's 32px-cell blocked grid
## (projectile rays / spawn nudging / validator reachability). Cell centres
## are tested, matching the tile maps' coarse grid semantics; real movement
## collision comes from PaintedRoom's physics shapes.
static func rasterize_blocked(map: Dictionary, w: int, h: int) -> PackedByteArray:
	var blocked := PackedByteArray()
	blocked.resize(w * h)
	blocked.fill(0)
	for cy in h:
		for cx in w:
			var centre := Vector2(cx * CELL + CELL * 0.5, cy * CELL + CELL * 0.5)
			if point_blocked(centre, map):
				blocked[cy * w + cx] = 1
	return blocked
