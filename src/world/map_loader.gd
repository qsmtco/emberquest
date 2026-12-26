class_name MapLoader
extends RefCounted
## Loads EmberQuest maps from Tiled JSON (.tmj) into runtime TileMapLayers and
## plain object dictionaries. No Tiled importer addon is used.
##
## Conventions (docs/IMPLEMENTATION-PLAN.md §5): tile layers named ground,
## detail, walls, overhead; object layers world/triggers whose objects carry a
## `type` plus properties. Tile gids index the shared core tileset.

const TILESET_JSON := "res://assets/tilesets/core.json"
const TILESET_PNG := "res://assets/tilesets/core.png"
const TILE := 32

const TILE_LAYER_ORDER := ["ground", "detail", "walls", "overhead"]
const GID_MASK := 0x1FFFFFFF

static var _tileset: TileSet
static var _meta: Dictionary = {}

static func tileset_meta() -> Dictionary:
	if _meta.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TILESET_JSON))
		if typeof(parsed) == TYPE_DICTIONARY:
			_meta = parsed
	return _meta

## Builds (once) the shared core TileSet: atlas source + collision on the
## tiles listed in core.json "collide".
static func tileset() -> TileSet:
	if _tileset != null:
		return _tileset
	var meta := tileset_meta()
	var cols := int(meta.get("columns", 8))
	var collide: Array = []
	for c in meta.get("collide", []):
		collide.append(int(c))

	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)

	var src := TileSetAtlasSource.new()
	src.texture = load(TILESET_PNG) as Texture2D
	src.texture_region_size = Vector2i(TILE, TILE)
	# the source must be attached before tile data exists — collision polygons
	# are written into the TileSet's physics layer 0
	ts.add_source(src, 0)
	var total := int(meta.get("tiles", 0))
	if total <= 0 and src.texture != null:
		total = cols * (src.texture.get_height() / TILE)
	var half := TILE / 2.0
	for i in total:
		var coords := Vector2i(i % cols, i / cols)
		src.create_tile(coords)
		if i in collide:
			var td := src.get_tile_data(coords, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, PackedVector2Array([
				Vector2(-half, -half), Vector2(half, -half),
				Vector2(half, half), Vector2(-half, half),
			]))
	_tileset = ts
	return ts

## Parses a .tmj map into:
##   {path, width, height, tile, layers: {name: TileMapLayer}, objects: Array}
## Each object dict: {type, name, x, y, w, h, props, layer}.
static func load_map(path: String) -> Dictionary:
	var out := {"path": path, "width": 0, "height": 0, "tile": TILE, "layers": {}, "objects": [], "layer_names": []}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("MapLoader: cannot read %s" % path)
		return out
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapLoader: %s is not a JSON object" % path)
		return out
	var data: Dictionary = parsed
	var w := int(data.get("width", 0))
	var h := int(data.get("height", 0))
	out.width = w
	out.height = h

	var ts := tileset()
	var cols := int(tileset_meta().get("columns", 8))
	var layers: Dictionary = {}
	var objects: Array = []

	for layer_v in data.get("layers", []):
		if typeof(layer_v) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = layer_v
		var lname := str(layer.get("name", ""))
		var ltype := str(layer.get("type", ""))
		(out.layer_names as Array).append(lname)
		if ltype == "tilelayer":
			var tml := TileMapLayer.new()
			tml.name = lname
			tml.tile_set = ts
			var arr: Array = layer.get("data", [])
			var n := mini(arr.size(), w * h)
			for i in n:
				var gid := int(arr[i]) & GID_MASK
				if gid <= 0:
					continue
				var idx := gid - 1
				tml.set_cell(Vector2i(i % w, i / w), 0, Vector2i(idx % cols, idx / cols))
			layers[lname] = tml
		elif ltype == "objectgroup":
			for o_v in layer.get("objects", []):
				if typeof(o_v) != TYPE_DICTIONARY:
					continue
				var o: Dictionary = o_v
				var otype := str(o.get("type", o.get("class", "")))
				objects.append({
					"type": otype,
					"name": str(o.get("name", "")),
					"x": float(o.get("x", 0.0)),
					"y": float(o.get("y", 0.0)),
					"w": float(o.get("width", 0.0)),
					"h": float(o.get("height", 0.0)),
					"props": _object_props(o),
					"layer": lname,
				})

	out.layers = layers
	out.objects = objects
	return out

static func _object_props(o: Dictionary) -> Dictionary:
	var out := {}
	var p: Variant = o.get("properties", null)
	if typeof(p) == TYPE_ARRAY:
		for e_v in p:
			if typeof(e_v) == TYPE_DICTIONARY:
				var e: Dictionary = e_v
				out[str(e.get("name", ""))] = e.get("value", null)
	elif typeof(p) == TYPE_DICTIONARY:
		out = p
	return out
