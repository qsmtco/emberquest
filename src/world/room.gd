class_name Room
extends Node2D
## Runtime room built from a Tiled JSON map: TileMapLayers as children plus
## parsed object list and resolved spawn points.

var map_path: String = ""
var map_data: Dictionary = {}
var layers: Dictionary = {}     # name -> TileMapLayer
var objects: Array = []         # object dicts (see MapLoader.load_map)
var spawns: Dictionary = {}     # tag -> Vector2
var size_px: Vector2 = Vector2.ZERO

static func from_map(path: String) -> Room:
	var r := Room.new()
	r.name = "Room"
	r.map_path = path
	r.build(MapLoader.load_map(path))
	return r

func build(map: Dictionary) -> void:
	map_data = map
	layers = map.layers
	objects = map.objects
	size_px = Vector2(float(map.width) * MapLoader.TILE, float(map.height) * MapLoader.TILE)
	for lname in MapLoader.TILE_LAYER_ORDER:
		if layers.has(lname):
			var layer: TileMapLayer = layers[lname]
			layer.name = "Tiles_" + lname
			add_child(layer)
	for o_v in objects:
		var o: Dictionary = o_v
		if str(o.type) == "spawn":
			var props: Dictionary = o.props
			var tag := str(props.get("tag", o.name))
			spawns[tag] = Vector2(float(o.x), float(o.y))

## Objects of one type, e.g. objects_of("enemy").
func objects_of(type: String) -> Array:
	var out: Array = []
	for o_v in objects:
		var o: Dictionary = o_v
		if str(o.type) == type:
			out.append(o)
	return out

func spawn_for_slot(slot: int, fallback_tag: String = "start") -> Vector2:
	var base: Vector2 = spawns.get(fallback_tag, size_px * 0.5)
	var offsets := [Vector2(0, 0), Vector2(24, 0), Vector2(-24, 0), Vector2(0, 24)]
	return base + offsets[slot % offsets.size()]
