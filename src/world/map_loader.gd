class_name MapLoader
extends RefCounted
## Loads EmberQuest maps from Tiled JSON (.tmj) into runtime TileMapLayers and
## plain object dictionaries. No Tiled importer addon is used.
##
## Conventions (docs/IMPLEMENTATION-PLAN.md §5): tile layers named ground,
## detail, walls, overhead; object layers world/triggers whose objects carry a
## `type` plus properties. Tile gids index the tileset chosen by `kind`
## (overworld | dungeon) so the same TMJ renders with a different strip per
## biome without any gid remapping.

const TILESET_JSON := "res://assets/tilesets/core.json"
const TILESET_PNG := "res://assets/tilesets/core.png"
const DUNGEON_JSON := "res://assets/tilesets/dungeon.json"
const DUNGEON_PNG := "res://assets/tilesets/dungeon.png"
const TILE := 32

const TILE_LAYER_ORDER := ["ground", "detail", "walls", "overhead"]
const GID_MASK := 0x1FFFFFFF

static var _tilesets: Dictionary = {}   # json_path -> TileSet
static var _meta: Dictionary = {}       # json_path -> Dictionary

static func _meta_of(json_path: String) -> Dictionary:
	if not _meta.has(json_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			_meta[json_path] = parsed
		else:
			_meta[json_path] = {}
	return _meta[json_path]

static func tileset_meta() -> Dictionary:
	return _meta_of(TILESET_JSON)

## Picks (and caches) the TileSet for the given map kind. The two tilesets
## share the same 8-cell layout, so TMJ gids don't need to change between
## biomes.
static func tileset_for_kind(kind: String) -> TileSet:
	var json_path: String
	var png_path: String
	if kind == "dungeon":
		json_path = DUNGEON_JSON
		png_path = DUNGEON_PNG
	else:
		json_path = TILESET_JSON
		png_path = TILESET_PNG
	if _tilesets.has(json_path):
		return _tilesets[json_path]
	var meta := _meta_of(json_path)
	var cols := int(meta.get("columns", 8))
	var collide: Array = []
	for c in meta.get("collide", []):
		collide.append(int(c))

	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1)

	var src := TileSetAtlasSource.new()
	src.texture = load(png_path) as Texture2D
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
	_tilesets[json_path] = ts
	return ts

## Legacy single-tileset accessor (always overworld core) — kept for tools
## that need a tileset without knowing the map kind.
static func tileset() -> TileSet:
	return tileset_for_kind("overworld")

## Optional parallax background sprite paths + scroll factors keyed by map
## `kind`. Each entry becomes a Sprite2D child of the room that the camera
## script scrolls by `factor * -camera_offset` each frame.
static func parallax_for(kind: String) -> Array:
	if kind == "dungeon":
		return [
			{"path": "res://art_src/parallax_dungeon_far.png",  "factor": 0.15, "z": -200},
			{"path": "res://art_src/parallax_dungeon_near.png", "factor": 0.40, "z": -100},
		]
	return [
		{"path": "res://art_src/parallax_overworld_far.png",  "factor": 0.15, "z": -200},
		{"path": "res://art_src/parallax_overworld_near.png", "factor": 0.40, "z": -100},
	]

## Parses a .tmj map into:
##   {path, width, height, tile, layers: {name: TileMapLayer}, objects: Array, kind}
## Each object dict: {type, name, x, y, w, h, props, layer}.
## `kind` selects the tileset so the same TMJ can render with different visuals
## per biome (overworld core vs dungeon).
static func load_map(path: String, kind: String = "overworld") -> Dictionary:
	var out := {"path": path, "width": 0, "height": 0, "tile": TILE,
		"layers": {}, "objects": [], "layer_names": [], "kind": kind}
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

	var ts := tileset_for_kind(kind)
	var cols := int(_meta_of(DUNGEON_JSON if kind == "dungeon" else TILESET_JSON).get("columns", 8))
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
