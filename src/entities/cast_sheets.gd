class_name CastSheets
extends RefCounted
## M10: in-engine slicing for the cast sprite sheets
## (`assets/sprites/cast/*.png`, quest baby-dragon sheet): transparent
## 1024x1024, 4x4 grid of 256x256 cells. Rows top-to-bottom are
## DOWN, UP, LEFT, RIGHT with 4 walk frames each — NOT the legacy hero
## sheet order (down/left/right/up), so facings are remapped here.
##
## Sheets are sliced into AtlasTextures (cached per sheet) and drawn
## feet-anchored: `draw()` sets centered=false, a uniform scale and an
## offset of (-128, -feet_y) in cell pixels, so the figure's feet stay
## planted at the entity origin (the Y-sort / trigger point) while the
## head/squash height varies per frame. Filtering is linear with mipmaps so the painterly figures blend
## into the painted backgrounds instead of reading as jagged cutouts,
## and draw() adds a soft ellipse shadow under the feet.
##
## Display scales are chosen per entity so each figure lands near its
## legacy on-screen size against the 768x512 painted clearing and the
## 32px-tile dungeon doors: hero/elder figures ~200 cell px tall at
## scale 0.16 -> ~32 world px (elder now matches hero height — the old
## NPC sheet rendered ~1.5x taller), slime 0.14, pig 0.145.

const CELL := 256
const GRID := 4

static var _cache: Dictionary = {}

## Gameplay facing ints (0 down, 1 left, 2 right, 3 up) -> cast sheet row.
static func row_for_facing(facing: int) -> int:
	match facing:
		1:
			return 2  # left
		2:
			return 3  # right
		3:
			return 1  # up
		_:
			return 0  # down

## Movement direction -> cast sheet row (dominant axis).
static func row_for_dir(dir: Vector2) -> int:
	if absf(dir.x) > absf(dir.y):
		return 2 if dir.x < 0.0 else 3
	return 1 if dir.y < 0.0 else 0

static func frames_for(path: String) -> Array:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = load(path) as Texture2D
	var frames := frames_for_texture(tex)
	_cache[path] = frames
	return frames

## frames[row][col] of AtlasTexture cells for a loaded sheet texture.
static func frames_for_texture(tex: Texture2D) -> Array:
	if tex == null:
		return []
	var key := tex.resource_path
	if key == "":
		key = "id%d" % tex.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var rows: Array = []
	for r in GRID:
		var cols: Array = []
		for c in GRID:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(c * CELL, r * CELL, CELL, CELL)
			cols.append(at)
		rows.append(cols)
	_cache[key] = rows
	return rows

## Draw one cell feet-anchored: feet at the sprite's origin, centred
## horizontally on the origin, uniform `scl` in world px per cell px.
static func draw(sprite: Sprite2D, frames: Array, row: int, col: int, feet_y: float, scl: float) -> void:
	if sprite == null or frames.is_empty():
		return
	var r := clampi(row, 0, frames.size() - 1)
	var cols: Array = frames[r]
	var c := clampi(col, 0, cols.size() - 1)
	sprite.texture = cols[c] as Texture2D
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.centered = false
	sprite.scale = Vector2(scl, scl)
	sprite.offset = Vector2(-CELL * 0.5, -feet_y)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ensure_shadow(sprite)

## Soft ground shadow so figures sit in the painted scene. Child of the
## sprite (inherits its scale; offset is draw-only), ellipse centred on
## the feet origin, drawn behind the figure.
static func _ensure_shadow(sprite: Sprite2D) -> void:
	if sprite.has_meta("cast_shadow"):
		return
	sprite.set_meta("cast_shadow", true)
	var shadow := Polygon2D.new()
	shadow.name = "CastShadow"
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 58.0, sin(a) * 15.0))
	shadow.polygon = pts
	shadow.color = Color(0.05, 0.08, 0.04, 0.35)
	shadow.z_index = -1
	sprite.add_child(shadow)
