class_name Room
extends Node2D
## Runtime room built from a Tiled JSON map: TileMapLayers as children plus
## parsed object list and resolved spawn points. The `kind` (overworld|dungeon)
## selects which tileset and parallax background layer MapLoader produces.

var map_path: String = ""
var map_data: Dictionary = {}
var layers: Dictionary = {}     # name -> TileMapLayer
var objects: Array = []         # object dicts (see MapLoader.load_map)
var spawns: Dictionary = {}     # tag -> Vector2
var size_px: Vector2 = Vector2.ZERO
var kind: String = "overworld"

static func from_map(path: String, kind: String = "overworld") -> Room:
	var r := Room.new()
	r.name = "Room"
	r.map_path = path
	r.kind = kind
	r.build(MapLoader.load_map(path, kind))
	r._build_parallax()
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

## One or two Sprite2D layers from `art_src/parallax_*.png` that scroll slower
## than the camera (`factor = 0.15` far, `0.40` near). The GameWorld camera
## script reads `parallax_nodes` and offsets each sprite by
## `-camera.position * factor` each frame, giving a feeling of depth without
## moving the gameplay.
var parallax_nodes: Array = []

func _build_parallax() -> void:
	for info in MapLoader.parallax_for(kind):
		if not ResourceLoader.exists(info.path):
			continue
		var tex: Texture2D = load(info.path) as Texture2D
		if tex == null:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.position = Vector2.ZERO
		sprite.z_index = int(info.get("z", -100))
		sprite.modulate.a = 0.85
		add_child(sprite)
		sprite.owner = self
		parallax_nodes.append({"node": sprite, "factor": float(info.factor)})

## Objects of one type, e.g. objects_of("enemy").
func objects_of(type: String) -> Array:
	var out: Array = []
	for o_v in objects:
		var o: Dictionary = o_v
		if str(o.type) == type:
			out.append(o)
	return out

func spawn_for_slot(slot: int, fallback_tag: String = "start") -> Vector2:
	# M9 painted rooms author explicit party_spawn_N points for slots 1..3;
	# slot 0 keeps the legacy "start" tag every quest already uses.
	if slot > 0:
		var named := "party_spawn_%d" % (slot + 1)
		if spawns.has(named):
			return spawns[named]
	var base: Vector2 = spawns.get(fallback_tag, size_px * 0.5)
	var offsets := [Vector2(0, 0), Vector2(24, 0), Vector2(-24, 0), Vector2(0, 24)]
	return base + offsets[slot % offsets.size()]
