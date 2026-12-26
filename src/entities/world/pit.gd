class_name Pit
extends StaticBody2D
## Blocking pit: one solid 32 px cell per covered tile. When a bridge opens over
## it, the covered cells are freed on the host (clients only render).

var px_w: float = 32.0
var px_h: float = 32.0
var origin_tile: Vector2i = Vector2i.ZERO
var cells: Dictionary = {}  # world tile Vector2i -> CollisionShape2D

func setup(rect_px: Vector2, center_pos: Vector2) -> void:
	px_w = rect_px.x
	px_h = rect_px.y
	position = center_pos
	var cols := int(round(px_w / 32.0))
	var rows := int(round(px_h / 32.0))
	origin_tile = Vector2i(int(floor((center_pos.x - px_w * 0.5 + 1.0) / 32.0)), int(floor((center_pos.y - px_h * 0.5 + 1.0) / 32.0)))
	for ty in rows:
		for tx in cols:
			var sh := CollisionShape2D.new()
			var r := RectangleShape2D.new()
			r.size = Vector2(32, 32)
			sh.shape = r
			sh.position = Vector2((tx + 0.5) * 32.0 - px_w * 0.5, (ty + 0.5) * 32.0 - px_h * 0.5)
			add_child(sh)
			cells[origin_tile + Vector2i(tx, ty)] = sh
	var visual := ColorRect.new()
	visual.color = Color(0.03, 0.03, 0.07, 1.0)
	visual.position = Vector2(-px_w * 0.5, -px_h * 0.5)
	visual.size = Vector2(px_w, px_h)
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)

## Free (make walkable) one world tile; returns true if this pit had a cell there.
func free_tile(world_tile: Vector2i) -> bool:
	if not cells.has(world_tile):
		return false
	(cells[world_tile] as CollisionShape2D).set_deferred("disabled", true)
	cells.erase(world_tile)
	return true
