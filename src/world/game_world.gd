class_name GameWorld
extends Node2D
## One running session: a room + party + enemies + world props.
## Host-authoritative: the host (or dedicated server) simulates everything and
## streams compact snapshots at ~30 Hz; clients send input intents and render
## replicas.
##
## M2: divided toolkit + shrine swap, party points, ghost death + revive, plates → gates.
## M3: quest runtime (QuestDirector + Events bus), HUD quest tracker.
## M4: room transitions (doors), chests/keys/locked gates, crystal + hook latch
##     switches, cracked walls (bombs), pits + bridges, darkness + lantern,
##     NPC dialogue, cages, cuttable bushes, bow/boomerang/bomb/hookshot tools,
##     skeleton + pig enemies.

const SNAPSHOT_EVERY := 2      # physics frames between snapshots (~30 Hz)
const CONTACT_DIST := 14.0
const PLATE_RADIUS := 13.0
const PICKUP_RADIUS := 13.0

var room_path: String = ""
var client_mode: bool = false

var room: Room
var entities: Node2D
var camera: Camera2D
var hud: Hud
## Optional PausePanel reference (set by GameShell when the world is reparented
## into the shell — the pause menu lives as a full-canvas Control above the
## game + HUD so the user gets real buttons instead of a one-line chat modal).
var pause_panel: PausePanel = null

var players: Dictionary = {}       # peer_id -> Player (host: simulated; client: replicas)
var slimes: Array = []             # host: simulated Slime/Skeleton/Pig nodes
var slimes_by_id: Dictionary = {}  # host: eid -> Slime; client: replicas
var gates: Dictionary = {}         # object name -> Gate (plate gates + locked gates)
var plates: Dictionary = {}        # object name -> PressurePlate
var crystals: Dictionary = {}      # object name -> LatchSwitch (crystal / hook targets)
var chests: Dictionary = {}        # object name -> Chest
var cracked: Dictionary = {}       # object name -> CrackedWall
var bushes: Dictionary = {}        # object name -> Bush
var cages: Dictionary = {}         # object name -> Cage
var npcs: Dictionary = {}          # object name -> {node, id, name, dialogue, pos}
var doors: Array = []              # [{name, to_map, to_spawn, pos}]
var pits: Array = []               # Array[Pit]
var bridges: Dictionary = {}       # object name -> Bridge
var shrines: Array = []            # Array[Vector2]
var pickups: Dictionary = {}       # host: uid -> Pickup; client: replicas

# party wallet (host authoritative; clients mirror from snapshots)
var points: int = 0
# M13: party-shared finite ammo + upgrade tiers (host-authoritative,
# synced in snapshots; durability wear arrives in M14).
var ammo_arrows: int = 10
var ammo_bombs: int = 4
var sword_tier: int = 1
var armor_tier: int = 0
var shield_tier: int = 0
var _inn_save: Dictionary = {}

const SHOP_DEFS := {
	"weapon-shop": [
		{"id": "arrows", "name": "Arrows x5", "price": 5},
		{"id": "bombs", "name": "Bombs x2", "price": 8},
		{"id": "sword2", "name": "Iron Sword (tier 2)", "price": 40},
		{"id": "sword3", "name": "Steel Sword (tier 3)", "price": 100},
	],
	"food-shop": [
		{"id": "bread", "name": "Bread (+1 HP)", "price": 3},
		{"id": "stew", "name": "Stew (+3 HP)", "price": 8},
		{"id": "feast", "name": "Feast (party +2 HP)", "price": 20},
	],
	"inn": [
		{"id": "rest", "name": "Rest (full heal + save)", "price": 10},
	],
	"armory": [
		{"id": "leather", "name": "Leather Armor", "price": 25},
		{"id": "chain", "name": "Chain Armor", "price": 60},
		{"id": "shield", "name": "Shield", "price": 40},
		{"id": "oil", "name": "Lantern Oil (full refill)", "price": 5},
		{"id": "repair", "name": "Repair All", "price": 0},
	],
}
const ARROW_PACK_PRICE := 5
const BOMB_PACK_PRICE := 8

# M14: party-shared durability pools (snapshot field "du"). Wear: sword
# per enemy hit landed, boomerang per throw, hookshot per use, armor/
# shield per damage instance reaching them, lantern oil per 2s in the
# dark. Repair cost per pool: ceil(missing/max * full_price * 0.5).
const SWORD_MAX := [100, 200, 400]
const SWORD_REPAIR_FULL := [25, 40, 100]
const BOOMERANG_MAX := 30
const BOOMERANG_REPAIR_FULL := 15
const HOOKSHOT_MAX := 50
const HOOKSHOT_REPAIR_FULL := 30
const ARMOR_MAX := [0, 50, 100]
const ARMOR_REPAIR_FULL := [0, 25, 60]
const SHIELD_MAX := 40
const SHIELD_REPAIR_FULL := 40
const OIL_MAX := 100
const OIL_PRICE := 5
var sword_dur: int = 100
var boomerang_dur: int = 30
var hookshot_dur: int = 50
var armor_dur: int = 0
var shield_dur: int = 0
var lantern_oil: int = 100
var _oil_t: float = 0.0
var _warned: Dictionary = {}
var revives_done: int = 0
var keys: int = 0

# M3: quest runtime (host) / last quest state seen in a snapshot (client)
var director: QuestDirector = null
var _client_quest_state: Array = []

# M5: audio + victory bookkeeping
var _q_last_done := -1
var _q_last_completed := false
var _victory_shown_for := ""
var _prev_ga: Dictionary = {}
var _prev_ch: Dictionary = {}
var _prev_lt: Dictionary = {}
var _prev_cw: Dictionary = {}
var _prev_cg: Dictionary = {}
var _prev_dead: Dictionary = {}
var _prev_proj: Dictionary = {}
# M5: projectile spin clock + tiny one-shot FX (explosion flashes)
## Locked (key) gates: bump radius (touching the gate unlocks it) and the
## reach of the explicit key action (E interact or Q-select + F use).
const KEY_GATE_TOUCH := 36.0
## (worst-case corner contact is ~31 px: gate half-diagonal 22.6 + hero collider ~8)
const KEY_GATE_USE := 44.0
var _proj_time: float = 0.0
var _fx_nodes: Array = []
var _explosion_frames: Array = []
var _returning_to_lobby: bool = false
var _prev_keys := 0
var _prev_own_hp := -1
var _prev_own_dead := false
var _prev_dlg := ""
var _prev_q_done := -1
var _prev_q_comp := false

# M4: room state
var _prop_nodes: Array = []
var _puff_texture: Texture2D = null  # shared soft round particle texture (smoke/spray)
var _glow_nodes: Array = []  # [{node, phase}] flickering lamp glows
var _room_dark := false
var _darkness_node: CanvasModulate = null
var _door_cd := 0
var _enemy_spawns: Array = []      # [{pos: Vector2, kind: String}]
var _base_enemy_count := 0
var _last_party_size := 0
var _sandbox_respawn_t := 0.0

# M4: host projectiles (dicts) + client replicas
var projectiles: Array = []
var _proj_nodes: Dictionary = {}
var _pj_next := 1

# M4: host wall-collision grid for projectile rays
var _blocked := PackedByteArray()
var _bw := 0
var _bh := 0

# M4: dialogue
var _dialogues: Dictionary = {}    # dialogue id -> {speaker, lines}
var _dialogue: Dictionary = {}     # active {id, speaker, lines, i}

var _frame := 0
var _snap_tick := 0
var _eid_next := 1
var _uid_next := 1
var _notified: Dictionary = {}
var _paused := false
var _last_client_mv := Vector2.ZERO
var _last_client_i := false
var _client_first_snap := false

# local shrine menu (host-local or client)
var _menu_open := false
var _menu_row := 0
var _menu_partner := 0
var _menu_give := 0
var _menu_get := 0
var _menu_lines: Array[String] = []

# local shop menu (M13; host-local or client, buys validated by host)
var _shop_open := false
var _shop_id := ""
var _shop_sel := 0
var _shop_keeper: Dictionary = {}
var _shop_lines: Array[String] = []

# M15: villagers + big-dragon cutscene + quest-02 stub hook
var villagers: Array = []
var _homeless_villager: Villager = null
var _quest02_started: bool = false
var _cutscene_stage: int = 0  # 0 none, 1 playing, 2 done (smashed room)
var _cutscene_active: bool = false
var _cutscene_t: float = 0.0
var _cs_swapped: bool = false
var _cs_knocked: bool = false
var _dragon_node: Sprite2D = null
var _baby_node: Sprite2D = null
var _big_dragon_frames: Array = []
var _baby_frames: Array = []
const SMASHED_BG := "res://assets/painted/dungeon-cage-smashed.png"
const BIG_DRAGON_TEX := "res://assets/sprites/cast/big-dragon.png"
const BIG_FEET := [232.0, 236.0, 224.0, 216.0]

func _ready() -> void:
	name = "GameWorld"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_world_nodes()
	if client_mode:
		_setup_client()
	else:
		_setup_host()

# ── world nodes (once) ─────────────────────────────────────────────────────

func _setup_world_nodes() -> void:
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	camera = Camera2D.new()
	camera.name = "Camera"
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	# M8: zoomed-in camera gives the heroes more visual weight per pixel.
	# Bounds are tightened so the zoomed view never peeks outside the room.
	camera.zoom = Vector2(1.3, 1.3)
	add_child(camera)
	camera.make_current()

# ── room loading ───────────────────────────────────────────────────────────

func _load_room(path: String) -> void:
	_clear_room()
	room_path = path
	var kind := _map_kind_of(path)
	if kind == "":
		# Map kind is encoded in the path: any "dungeon" file → dungeon biome.
		kind = "dungeon" if path.contains("dungeon") else "overworld"
	# M9: painted-background rooms (`.paint.json`, manifest kind "painted")
	# load through their own scene/loader at native resolution — the tile
	# loader below is untouched and still serves every tile map.
	if PaintedMapLoader.is_painted_path(path) or kind == "painted":
		room = PaintedRoom.from_painted(path)
	else:
		room = Room.from_map(path, kind)
	add_child(room)
	move_child(room, 0)
	if camera != null:
		# Camera2D limits are VIEW-EDGE bounds in world coordinates, not
		# centre bounds: left=0/right=room_w keeps the whole view inside
		# the room while the centre clamps to [vis/2, room-vis/2] — this is
		# what makes the camera scroll on rooms larger than the view (the
		# M9 painted 1536x1024). The old vis/2 formula only ever appeared
		# to work on 640x384 dungeon rooms, where inverted limits happen
		# to centre the view on the room. Rooms smaller than the view in
		# an axis (dungeon height 384 < 385px visible) centre automatically.
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(room.size_px.x)
		camera.limit_bottom = int(room.size_px.y)
	_build_props()
	if _cutscene_stage == 2:
		_swap_smashed_bg()
	if client_mode:
		_apply_lighting()
	else:
		_scan_blocked()
	_update_music()
	_update_parallax()

## Visible world-space size at the current camera zoom, derived from the
## LIVE game viewport (the 832x500 SubViewport since M8c) — never a literal:
## a stale 640x360 here silently loosened camera limits and mis-anchored
## parallax after the M8c resize. Falls back to the shell size when the
## viewport has no size yet (direct instantiation outside the shell).
func _visible_world_size() -> Vector2:
	if camera == null:
		return Vector2(832, 500)
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(832, 500)
	return vp / camera.zoom

func _map_kind_of(path: String) -> String:
	for qid in Quests.manifests:
		var m: Dictionary = Quests.manifests[qid]
		var dir := str(m.get("_dir", ""))
		for mv_v in (m.get("maps", []) as Array):
			var mv: Dictionary = mv_v
			if dir + "/" + str(mv.get("file", "")) == path:
				return str(mv.get("kind", ""))
	return ""

## "overworld-clearing" → "Overworld Clearing"
func _nice_place(id: String) -> String:
	var words := id.replace("_", "-").split("-", false)
	var out: Array = []
	for w in words:
		out.append(str(w).capitalize())
	return " ".join(out)

func _update_music() -> void:
	if hud != null:
		hud.set_place(_nice_place(_map_id_of(room_path)))
	var a := get_node_or_null("/root/Audio")
	if a == null:
		return
	var kind := _map_kind_of(room_path)
	if kind == "":
		kind = "dungeon" if room_path.contains("dungeon") else "overworld"
	elif kind == "painted" and room_path.contains("dungeon"):
		kind = "dungeon"  # M11: painted dungeon rooms keep dungeon music
	a.play_music("dungeon" if kind == "dungeon" else "overworld")

## Runtime SFX lookup (see Player._play_sfx — keeps -s tools compiling).
func _play_sfx(sfx_name: String) -> void:
	var a := get_node_or_null("/root/Audio")
	if a != null:
		a.play_sfx(sfx_name)

func _free_now(node: Variant) -> void:
	if node == null or not is_instance_valid(node):
		return
	var n := node as Node
	if n == null:
		return
	var parent := n.get_parent()
	if parent != null:
		parent.remove_child(n)
	n.free()


func _clear_room() -> void:
	if _cutscene_active:
		_finish_cutscene(false)
	villagers.clear()
	_homeless_villager = null
	if room != null and is_instance_valid(room):
		# Free the old room NOW, not via queue_free: a pending-free room's
		# collision stays live until end of frame, and _change_room loads
		# the new room + teleports the party in the same tick — with the M9
		# painted overworld, its cottage polygon overlaps the dungeon-entry
		# spawn in raw coordinates and depenetration launched heroes into
		# the return door. Removing/freeing here is safe: _update_doors
		# runs at the end of the host tick, outside any physics flush.
		if room.is_inside_tree():
			remove_child(room)
		room.free()
	room = null
	# Prop/enemy nodes get the same immediate free: a pending-free gate
	# from the previous room is still solid during the transition tick
	# and depenetrates the party at the arrival spawn when the two
	# rooms share coordinates there (M11: pit exit gate (336,48) vs
	# bombwall return spawn (336,48)).
	for n in _prop_nodes:
		_free_now(n)
	_prop_nodes.clear()
	_glow_nodes.clear()
	gates.clear()
	plates.clear()
	crystals.clear()
	chests.clear()
	cracked.clear()
	bushes.clear()
	cages.clear()
	npcs.clear()
	doors.clear()
	pits.clear()
	bridges.clear()
	shrines.clear()
	for s_v in slimes:
		_free_now(s_v)
	slimes.clear()
	for eid in slimes_by_id.keys():
		var sn: Variant = slimes_by_id[eid]
		_free_now(sn)
	slimes_by_id.clear()
	for uid in pickups.keys():
		var pkv: Variant = pickups[uid]
		_free_now(pkv)
	pickups.clear()
	for uid in _proj_nodes.keys():
		var pn: Variant = _proj_nodes[uid]
		_free_now(pn)
	_proj_nodes.clear()
	projectiles.clear()
	_fx_nodes.clear()
	_dialogue = {}
	_room_dark = false
	_enemy_spawns.clear()
	_base_enemy_count = 0

func _add_prop(node: Node, pos: Vector2) -> void:
	node.position = pos
	entities.add_child(node)
	_prop_nodes.append(node)

## Ambient fx from object props: smoke="dx,dy" (light chimney smoke,
## building/decor) or smoke="dx,dy,dark" (heavy black coal smoke, e.g.
## the armory), spray="dx,dy" (fountain droplets, decor/building),
## glow="dx,dy" (flickering warm lamp glow, decor/building).
## Offsets are world px from the object pos (bottom-center anchor).
func _add_fx_from_props(props: Dictionary, base: Vector2) -> void:
	for key in ["smoke", "spray", "glow"]:
		var s := str(props.get(key, ""))
		if not s.contains(","):
			continue
		var parts := s.split(",")
		var at := base + Vector2(float(parts[0]), float(parts[1]))
		if key == "smoke":
			_add_smoke(at, parts.size() >= 3 and parts[2].strip_edges() == "dark")
		elif key == "spray":
			_add_spray(at)
		else:
			_add_glow(at)


func _soft_puff_texture() -> Texture2D:
	if _puff_texture != null:
		return _puff_texture
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.55, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_puff_texture = tex
	return tex


func _fx_ramp(points: Array) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.set_color(0, points[0][1])
	grad.set_color(1, points[points.size() - 1][1])
	for i in range(1, points.size() - 1):
		grad.add_point(points[i][0], points[i][1])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


## Chimney smoke: slow puffs that rise, drift, grow and fade. The dark
## variant is heavy black coal smoke: more, bigger, darker puffs.
func _add_smoke(pos: Vector2, dark: bool = false) -> void:
	var p := GPUParticles2D.new()
	p.amount = 64 if dark else 24
	p.lifetime = 4.5 if dark else 3.5
	p.preprocess = p.lifetime
	p.local_coords = false
	p.texture = _soft_puff_texture()
	p.z_index = 1
	p.visibility_rect = Rect2(-110, -220, 220, 240) if dark else Rect2(-90, -170, 180, 190)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 3.0 if dark else 2.0
	m.direction = Vector3(0.25, -1, 0)
	m.spread = 16.0 if dark else 12.0
	m.gravity = Vector3(0, -9, 0) if dark else Vector3(0, -6, 0)
	m.initial_velocity_min = 13.0 if dark else 9.0
	m.initial_velocity_max = 20.0 if dark else 14.0
	m.scale_min = 0.16 if dark else 0.10
	m.scale_max = 0.26 if dark else 0.16
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.6))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	if dark:
		m.color_ramp = _fx_ramp([[0.0, Color(0.05, 0.05, 0.06, 0.0)],
			[0.15, Color(0.08, 0.08, 0.09, 0.78)],
			[0.6, Color(0.16, 0.16, 0.17, 0.55)],
			[1.0, Color(0.25, 0.25, 0.26, 0.0)]])
	else:
		m.color_ramp = _fx_ramp([[0.0, Color(0.92, 0.90, 0.88, 0.0)],
			[0.18, Color(0.92, 0.90, 0.88, 0.5)],
			[1.0, Color(0.95, 0.94, 0.93, 0.0)]])
	p.process_material = m
	_add_prop(p, pos)


## Fountain spray: blue-white droplets arcing up, falling back to the basin.
func _add_spray(pos: Vector2) -> void:
	var p := GPUParticles2D.new()
	p.amount = 70
	p.lifetime = 0.75
	p.preprocess = 0.75
	p.local_coords = false
	p.texture = _soft_puff_texture()
	p.z_index = 1
	p.visibility_rect = Rect2(-60, -80, 120, 100)
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 1.5
	m.direction = Vector3(0, -1, 0)
	m.spread = 16.0
	m.gravity = Vector3(0, 220, 0)
	m.initial_velocity_min = 68.0
	m.initial_velocity_max = 86.0
	m.scale_min = 0.025
	m.scale_max = 0.045
	m.color_ramp = _fx_ramp([[0.0, Color(0.85, 0.95, 1.0, 0.95)],
		[0.7, Color(0.75, 0.90, 1.0, 0.8)],
		[1.0, Color(0.75, 0.90, 1.0, 0.0)]])
	p.process_material = m
	_add_prop(p, pos)

## Flickering warm lamp glow: additive soft halo, subtle random flicker
## (stepped in _process via _step_glows). No PointLight2D: the village has
## no light occluders / darkness modulate in daytime, so an additive halo
## reads as glow without lighting the whole scene.
func _add_glow(pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.texture = _soft_puff_texture()
	sp.modulate = Color(1.0, 0.72, 0.35, 0.55)
	sp.scale = Vector2(1.15, 1.15)  # 64px texture -> ~74px halo
	sp.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	sp.material = mat
	_add_prop(sp, pos)
	_glow_nodes.append({"node": sp, "phase": randf() * TAU, "seed": randf() * 100.0})


func _step_glows() -> void:
	if _glow_nodes.is_empty():
		return
	var t := _proj_time
	for g in _glow_nodes:
		var node: Sprite2D = g.node
		if not is_instance_valid(node):
			continue
		# Layered sines + small hash jitter = candle-like, never strobing.
		var f := 0.86 + 0.08 * sin(t * 7.3 + g.phase) + 0.05 * sin(t * 13.7 + g.seed) \
			+ 0.03 * sin(t * 29.0 + g.phase * 2.0)
		node.modulate.a = 0.55 * f
		var sc := 1.15 * (0.96 + 0.05 * f)
		node.scale = Vector2(sc, sc)


func _build_props() -> void:
	for o_v in room.objects_of("gate"):
		var o: Dictionary = o_v
		var g := Gate.new()
		g.tag = str(o.props.get("tag", o.name))
		g.mode = "plate"
		g.is_simulated = not client_mode
		_add_prop(g, Vector2(o.x, o.y))
		if bool(room.map_data.get("painted", false)):
			g.set_visual_offset(Vector2(-16, 24))
		gates[str(o.name)] = g
	for o_v in room.objects_of("locked_gate"):
		var o: Dictionary = o_v
		var g := Gate.new()
		g.tag = str(o.props.get("tag", o.name))
		g.mode = "key"
		g.is_simulated = not client_mode
		_add_prop(g, Vector2(o.x, o.y))
		if bool(room.map_data.get("painted", false)):
			g.set_visual_offset(Vector2(-16, 24))
		gates[str(o.name)] = g
	for o_v in room.objects_of("switch"):
		var o2: Dictionary = o_v
		var kind := str(o2.props.get("kind", "floor"))
		if kind == "floor":
			var pl := PressurePlate.new()
			pl.tag = str(o2.props.get("tag", o2.name))
			_add_prop(pl, Vector2(o2.x, o2.y))
			plates[str(o2.name)] = pl
		elif kind == "crystal" or kind == "hook":
			var c := LatchSwitch.new()
			c.setup(kind, str(o2.props.get("tag", o2.name)))
			_add_prop(c, Vector2(o2.x, o2.y))
			crystals[str(o2.name)] = c
	for o_v in room.objects_of("shrine"):
		var o3: Dictionary = o_v
		var sh := Shrine.new()
		sh.shrine_id = str(o3.props.get("id", o3.name))
		_add_prop(sh, Vector2(o3.x, o3.y))
		shrines.append(Vector2(o3.x, o3.y))
	for o_v in room.objects_of("chest"):
		var o4: Dictionary = o_v
		var ch := Chest.new()
		ch.chest_name = str(o4.name)
		ch.tag = str(o4.props.get("tag", o4.name))
		ch.content = str(o4.props.get("content", ""))
		_add_prop(ch, Vector2(o4.x, o4.y))
		chests[ch.chest_name] = ch
	for o_v in room.objects_of("cracked_wall"):
		var o5: Dictionary = o_v
		var cw := CrackedWall.new()
		cw.wall_name = str(o5.name)
		cw.tag = str(o5.props.get("tag", o5.name))
		_add_prop(cw, Vector2(o5.x, o5.y))
		cracked[cw.wall_name] = cw
	for o_v in room.objects_of("bush"):
		var o6: Dictionary = o_v
		var b := Bush.new()
		b.bush_name = str(o6.name)
		_add_prop(b, Vector2(o6.x, o6.y))
		bushes[b.bush_name] = b
	# M8a: dungeon-only decor (torches, cobwebs, rune altars, moss patches).
	# Each entry has a "kind" property pointing to a sprite in
	# assets/sprites/dungeon_decor/ — ignored on overworld maps.
	for o_v in room.objects_of("dungeon_decor"):
		var od: Dictionary = o_v
		var kind := str(od.props.get("kind", "torch"))
		var path := "res://assets/sprites/dungeon_decor/%s.png" % kind
		var tex_d: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if tex_d == null:
			continue
		var dd := Decor.new()
		dd.setup(tex_d)
		_add_prop(dd, Vector2(od.x, od.y))
	for o_v in room.objects_of("cage"):
		var o7: Dictionary = o_v
		var cg := Cage.new()
		cg.cage_id = str(o7.props.get("id", o7.name))
		var tex := _quest_sprite("baby-dragon")
		if tex != null:
			cg.set_dragon_texture(tex)
			if _cutscene_stage >= 1:
				cg.set_dragon_visible(false)  # M15: baby was taken by the big dragon
		_add_prop(cg, Vector2(o7.x, o7.y))
		cages[str(o7.name)] = cg
	for o_v in room.objects_of("villager"):
		var ov: Dictionary = o_v
		var vprops: Dictionary = ov.props
		var vkind := str(vprops.get("kind", ""))
		var wps: Array = []
		for part_v in str(vprops.get("waypoints", "")).split(";"):
			var part := str(part_v)
			if part == "":
				continue
			var xy := part.split(",")
			if xy.size() == 2:
				wps.append(Vector2(float(xy[0]), float(xy[1])))
		var sc_str := str(vprops.get("scale", ""))
		var vsc := float(sc_str) if sc_str != "" else (0.085 if vkind == "dog" else (0.11 if vkind.begins_with("kid") else 0.15))
		var v := Villager.new()
		v.setup({
			"name": str(ov.name), "kind": vkind,
			"display": str(vprops.get("name", str(ov.name).capitalize())),
			"dialogue": str(vprops.get("dialogue", "")),
			"sheet": str(vprops.get("sheet", "res://assets/sprites/cast/villager-%s.png" % vkind)),
			"mode": str(vprops.get("mode", "wander")),
			"anchor": Vector2(ov.x, ov.y),
			"wander_r": float(str(vprops.get("wander_r", "60"))),
			"speed": float(str(vprops.get("speed", "26"))),
			"waypoints": wps,
			"scale": vsc,
			"orbit_a": float(str(vprops.get("orbit_a", "0"))),
		})
		v.is_simulated = not client_mode
		_add_prop(v, Vector2(ov.x, ov.y))
		villagers.append(v)
		if vkind == "homeless":
			_homeless_villager = v
	for o_v in room.objects_of("npc"):
		var o8: Dictionary = o_v
		var npc := Npc.new()
		var nid := str(o8.props.get("id", o8.name))
		var dlg := str(o8.props.get("dialogue", ""))
		if nid == "elder" and _cutscene_stage == 2:
			dlg = "elder-after"  # M15: post-dragon elder sends the party east to town
		npc.setup(nid, str(o8.props.get("name", nid.capitalize())), dlg,
			str(o8.props.get("sheet", "res://assets/sprites/cast/elder.png")))
		_add_prop(npc, Vector2(o8.x, o8.y))
		npcs[str(o8.name)] = {
			"node": npc, "id": nid, "name": npc.npc_name, "dialogue": npc.dialogue_id,
			"pos": Vector2(o8.x, o8.y),
			"radius": float(str(o8.props.get("radius", "24"))),
			"shop": str(o8.props.get("shop", "")),
		}
	for o_v in room.objects_of("door"):
		var o9: Dictionary = o_v
		if str(o9.props.get("hidden", "")) == "1" or bool(room.map_data.get("painted", false)):
			# invisible transition: painted rooms already draw their arch in
			# the background, so a Door sprite would double-draw at the
			# threshold (M11). The doors list entry is all logic needs.
			doors.append({"name": str(o9.name), "to_map": str(o9.props.get("to_map", "")),
				"to_spawn": str(o9.props.get("to_spawn", "start")), "pos": Vector2(o9.x, o9.y),
				"interact": str(o9.props.get("interact", "")) == "1"})
			continue
		var dr := Door.new()
		dr.door_name = str(o9.name)
		dr.to_map = str(o9.props.get("to_map", ""))
		dr.to_spawn = str(o9.props.get("to_spawn", "start"))
		_add_prop(dr, Vector2(o9.x, o9.y))
		doors.append({"name": dr.door_name, "to_map": dr.to_map, "to_spawn": dr.to_spawn, "pos": Vector2(o9.x, o9.y),
			"interact": str(o9.props.get("interact", "")) == "1"})
	for o_v in room.objects_of("decor"):
		var od: Dictionary = o_v
		var sp := str(od.props.get("sprite", ""))
		var path := sp if sp.begins_with("res://") else "res://" + sp
		if not ResourceLoader.exists(path):
			push_warning("decor sprite missing: " + path)
			continue
		var solid := str(od.props.get("solid", ""))
		var sw := 0.0
		var sh := 0.0
		var sy := 0.0
		if solid.contains(","):
			var parts := solid.split(",")
			if parts.size() >= 2:
				sw = float(parts[0])
				sh = float(parts[1])
			if parts.size() >= 3:
				sy = float(parts[2])
		var dec := Decor.new()
		var sc_str := str(od.props.get("scale", ""))
		if sc_str != "":
			dec.setup_scaled(load(path) as Texture2D, float(sc_str), sw, sh, sy)
		else:
			dec.setup(load(path) as Texture2D, sw, sh, sy, str(od.props.get("sway", "")) == "1")
		_add_prop(dec, Vector2(od.x, od.y))
		_add_fx_from_props(od.props, Vector2(od.x, od.y))
	# Building sprites (inn proof): picture + solid base + transition door
	# in one placeable object. props: sprite, scale, solid "w,h,yoff",
	# to_map, to_spawn, door_dx/door_dy (offset from object pos), interact,
# smoke="dx,dy" chimney-smoke offset, or "dx,dy,dark" for heavy black
# coal smoke (see _add_fx_from_props).
	for o_v in room.objects_of("building"):
		var ob: Dictionary = o_v
		var bsp := str(ob.props.get("sprite", ""))
		var bpath := bsp if bsp.begins_with("res://") else "res://" + bsp
		if not ResourceLoader.exists(bpath):
			push_warning("building sprite missing: " + bpath)
			continue
		var bsolid := str(ob.props.get("solid", ""))
		var bw := 0.0
		var bh := 0.0
		var by := 0.0
		if bsolid.contains(","):
			var bparts := bsolid.split(",")
			if bparts.size() >= 2:
				bw = float(bparts[0])
				bh = float(bparts[1])
			if bparts.size() >= 3:
				by = float(bparts[2])
		var bdec := Decor.new()
		bdec.setup_scaled(load(bpath) as Texture2D, float(str(ob.props.get("scale", "1"))), bw, bh, by)
		_add_prop(bdec, Vector2(ob.x, ob.y))
		_add_fx_from_props(ob.props, Vector2(ob.x, ob.y))
		if str(ob.props.get("to_map", "")) != "":
			doors.append({"name": str(ob.name), "to_map": str(ob.props.get("to_map", "")),
				"to_spawn": str(ob.props.get("to_spawn", "start")),
				"pos": Vector2(float(ob.x) + float(str(ob.props.get("door_dx", "0"))),
					float(ob.y) + float(str(ob.props.get("door_dy", "0")))),
				"interact": str(ob.props.get("interact", "")) == "1"})
	for o_v in room.objects_of("pit"):
		var o10: Dictionary = o_v
		var w := float(o10.w)
		var h := float(o10.h)
		if w <= 0.0 or h <= 0.0:
			continue
		var pit := Pit.new()
		pit.setup(Vector2(w, h), Vector2(float(o10.x) + w * 0.5, float(o10.y) + h * 0.5))
		entities.add_child(pit)
		_prop_nodes.append(pit)
		pits.append(pit)
	for o_v in room.objects_of("bridge"):
		var o11: Dictionary = o_v
		var w2 := float(o11.w)
		var h2 := float(o11.h)
		if w2 <= 0.0 or h2 <= 0.0:
			continue
		var br := Bridge.new()
		br.bridge_name = str(o11.name)
		br.switch_tag = str(o11.props.get("switch", o11.props.get("tag", o11.name)))
		var cx := float(o11.x) + w2 * 0.5
		var cy := float(o11.y) + h2 * 0.5
		br.setup(Vector2(w2, h2), Vector2(cx, cy))
		var cols := int(round(w2 / 32.0))
		var rows := int(round(h2 / 32.0))
		var tx0 := int(round((float(o11.x)) / 32.0))
		var ty0 := int(round((float(o11.y)) / 32.0))
		for ty in rows:
			for tx in cols:
				br.tiles.append(Vector2i(tx0 + tx, ty0 + ty))
		_add_prop(br, Vector2(cx, cy))
		bridges[br.bridge_name] = br
	for o_v in room.objects_of("darkness"):
		_room_dark = true
		# M14 anti-softlock: entering the dark with no oil and no way to
		# pay for a refill grants a starter amount (host only).
		if not client_mode and lantern_oil == 0 and points < OIL_PRICE:
			lantern_oil = 20
			hud.toast("The elder left oil by the door: +20 lantern oil")

func _quest_sprite(needle: String) -> Texture2D:
	for qid in Quests.manifests:
		var m: Dictionary = Quests.manifests[qid]
		for sp_v in (m.get("sprites", []) as Array):
			if str(sp_v).contains(needle):
				var p := str(m.get("_dir", "")) + "/" + str(sp_v)
				if ResourceLoader.exists(p):
					return load(p) as Texture2D
	return null

func _apply_lighting() -> void:
	if _darkness_node == null:
		_darkness_node = CanvasModulate.new()
		_darkness_node.name = "Darkness"
		add_child(_darkness_node)
	_darkness_node.visible = _room_dark
	_darkness_node.color = Color(0.13, 0.15, 0.27) if _room_dark else Color(1, 1, 1)
	for pid in players:
		var p: Player = players[pid]
		p.set_lantern_light(_room_dark and lantern_oil > 0 and ("lantern" in p.tools))

## Host: cached wall-collision grid for projectile rays / line checks.
func _scan_blocked() -> void:
	_bw = int(room.map_data.get("width", 0))
	_bh = int(room.map_data.get("height", 0))
	if bool(room.map_data.get("painted", false)):
		# M9: rasterize the painted polygons/circles into the same 32px-cell
		# grid (24x16 cells over the 768x512 painting) the tile maps use.
		_blocked = PaintedMapLoader.rasterize_blocked(room.map_data, _bw, _bh)
		return
	var meta := MapLoader.tileset_meta()
	var cols := int(meta.get("columns", 8))
	var collide: Array = []
	for c in meta.get("collide", []):
		collide.append(int(c))
	_bw = int(room.map_data.get("width", 0))
	_bh = int(room.map_data.get("height", 0))
	_blocked = PackedByteArray()
	_blocked.resize(_bw * _bh)
	_blocked.fill(0)
	var layers: Dictionary = room.layers
	for lname in ["ground", "detail", "walls", "overhead"]:
		if not layers.has(lname):
			continue
		var l: TileMapLayer = layers[lname]
		for cell_v in l.get_used_cells():
			var cell: Vector2i = cell_v
			if cell.x < 0 or cell.y < 0 or cell.x >= _bw or cell.y >= _bh:
				continue
			var ac := l.get_cell_atlas_coords(cell)
			var idx := ac.y * cols + ac.x
			if idx in collide:
				_blocked[cell.y * _bw + cell.x] = 1

func _tile_blocked(pos: Vector2) -> bool:
	var tx := int(floor(pos.x / 32.0))
	var ty := int(floor(pos.y / 32.0))
	if tx < 0 or ty < 0 or tx >= _bw or ty >= _bh:
		return true
	return _blocked[ty * _bw + tx] == 1

func _ray_blocked(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var dist := d.length()
	if dist < 1.0:
		return false
	var step := d / dist
	var t := 8.0
	while t < dist - 4.0:
		if _tile_blocked(a + step * t):
			return true
		t += 8.0
	return false

func _resolve_map_path(to_map: String) -> String:
	if to_map.begins_with("res://"):
		return to_map
	if director != null:
		var files: Variant = director.manifest.get("_map_files", {})
		if typeof(files) == TYPE_DICTIONARY and (files as Dictionary).has(to_map):
			return str((files as Dictionary)[to_map])
	for qid in Quests.manifests:
		var files2: Variant = (Quests.manifests[qid] as Dictionary).get("_map_files", {})
		if typeof(files2) == TYPE_DICTIONARY and (files2 as Dictionary).has(to_map):
			return str((files2 as Dictionary)[to_map])
	return ""

func _map_id_of(path: String) -> String:
	if director != null:
		var mid := Quests.map_id_for_room(director.quest_id, path)
		if mid != "":
			return mid
	for qid in Quests.manifests:
		var mid2 := Quests.map_id_for_room(str(qid), path)
		if mid2 != "":
			return mid2
	return path.get_file().get_basename()

# ── HUD helpers ────────────────────────────────────────────────────────────

func _refresh_hud() -> void:
	if hud != null:
		if _homeless_villager != null and is_instance_valid(_homeless_villager):
			_homeless_villager.set_marker(_cutscene_stage == 2 and not _quest02_started)
		hud.set_ammo(ammo_arrows, ammo_bombs)
		hud.set_durability(boomerang_dur, hookshot_dur, lantern_oil)
		hud.refresh(Net.roster, players, Net.local_peer_id, points, Balance.revive_cost(revives_done), keys)
		if not client_mode:
			hud.set_dialogue(dialogue_text())

func _near_shrine(pos: Vector2) -> bool:
	var radius := Config.num("player", "shrine_radius", 26.0)
	for s in shrines:
		if pos.distance_to(s) <= radius:
			return true
	return false

# ── host ───────────────────────────────────────────────────────────────────

func _setup_host() -> void:
	points = Balance.start_points()
	ammo_arrows = 10
	ammo_bombs = 4
	sword_tier = 1
	armor_tier = 0
	shield_tier = 0
	sword_dur = SWORD_MAX[0]
	boomerang_dur = BOOMERANG_MAX
	hookshot_dur = HOOKSHOT_MAX
	armor_dur = 0
	shield_dur = 0
	lantern_oil = OIL_MAX
	_oil_t = 0.0
	_warned = {}
	_inn_save = {}
	_load_room(room_path)
	_collect_enemy_spawns()
	_spawn_room_enemies()
	_start_quest_for_room()
	Net.roster_changed.connect(_sync_roster)
	Net.peer_left.connect(_on_peer_left)
	Net.intent_received.connect(_on_intent)
	Events.dialogue_finished.connect(_on_dialogue_finished)
	_sync_roster()

func _collect_enemy_spawns() -> void:
	_enemy_spawns.clear()
	for o_v in room.objects_of("enemy"):
		var o: Dictionary = o_v
		var kind := str(o.props.get("kind", "core:slime"))
		if not (kind in SnapCodec.ENEMY_KINDS):
			continue
		_enemy_spawns.append({"pos": Vector2(float(o.x), float(o.y)), "kind": kind})
	_base_enemy_count = _enemy_spawns.size()

func _spawn_room_enemies() -> void:
	for sp_v in _enemy_spawns:
		var sp: Dictionary = sp_v
		_spawn_enemy(sp.pos as Vector2, str(sp.kind))

func _party_size() -> int:
	return maxi(1, Net.roster.size())

func _spawn_enemy(pos: Vector2, kind: String) -> Slime:
	var s := Slime.new()
	s.eid = _eid_next
	_eid_next += 1
	s.setup_kind(kind)
	s.is_simulated = true
	s.max_hp = Balance.enemy_hp(s.base_hp(), _party_size())
	s.hp = s.max_hp
	s.position = pos
	entities.add_child(s)
	slimes.append(s)
	slimes_by_id[s.eid] = s
	return s

## Host: keep the enemy count in line with the party-size scaling.
func _scale_enemy_population() -> void:
	if _enemy_spawns.is_empty():
		return
	var target := Balance.enemy_count(_base_enemy_count, _party_size())
	while slimes.size() < target:
		var idx := slimes.size() % _enemy_spawns.size()
		var base: Dictionary = _enemy_spawns[idx]
		var pos: Vector2 = base.pos
		if slimes.size() >= _base_enemy_count:
			pos += Vector2(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0))
		_spawn_enemy(pos, str(base.kind))

func _sync_roster() -> void:
	for pid in players.keys():
		if not Net.roster.has(pid):
			var gone: Player = players[pid]
			players.erase(pid)
			gone.queue_free()
	for pid_v in Net.roster.keys():
		var pid := int(pid_v)
		if not players.has(pid):
			var info: Dictionary = Net.roster[pid]
			var slot := int(info.get("slot", 0))
			var p := Player.new()
			p.is_simulated = true
			p.setup(pid, slot, str(info.get("name", "Hero")), Net.color_for_slot(slot))
			p.max_hp = int(Config.num("player", "max_hp", 3))
			p.hp = p.max_hp
			p.spawn_point = _spawn_for_join(slot)
			p.position = p.spawn_point
			p.died.connect(_on_player_died)
			p.swung.connect(_on_player_swung)
			p.pinged.connect(_on_player_pinged)
			entities.add_child(p)
			players[pid] = p
		if pid != 1 and not _notified.has(pid) and multiplayer.get_peers().has(pid):
			_notified[pid] = true
			Net.send_command_to(pid, {"t": "start", "room": room_path})
	var party := _party_size()
	var party_changed := party != _last_party_size
	if party_changed:
		_last_party_size = party
	# always re-assign: a new peer can join without changing the party size
	# (dedicated host: 0 -> 1 players both map to party size 1)
	_assign_toolkits(party)
	if party_changed:
		_scale_enemy_population()
	_refresh_hud()

## Host: where a joining player starts. Late joiners (room already running)
## drop in next to a living hero — dungeon rooms have no "start" spawn and the
## room centre can be a pit or a wall. Fresh rooms use the authored spawn,
## falling back to the nearest walkable tile.
func _spawn_for_join(slot: int) -> Vector2:
	if _frame > 0 and players.size() > 0:
		var lp := _late_join_spawn()
		if lp != Vector2.INF:
			return lp
	var sp := room.spawn_for_slot(slot)
	var chosen := sp
	if _tile_blocked(sp):
		chosen = _nearest_open_tile(sp)
	print("EMBER_SPAWN_JOIN slot=", slot, " frame=", _frame, " players=", players.size(), " chosen=", chosen)
	return chosen

func _late_join_spawn() -> Vector2:
	# Prefer a living hero; fall back to any (dead/ghost) teammate's spot —
	# spawning by the party's ghost beats the room-centre fallback.
	var anchor: Player = null
	for pass_i in 2:
		for pid in players:
			var p: Player = players[pid]
			if pass_i == 0 and p.dead:
				continue
			anchor = p
			break
		if anchor != null:
			break
	if anchor == null:
		# M13: inn rest set a save point — prefer it over the room-centre fallback
		if not _inn_save.is_empty() and str(_inn_save.get("room", "")) == room_path:
			print("EMBER_LATE_JOIN inn save point ", _inn_save.get("pos"))
			return _inn_save.get("pos") as Vector2
		print("EMBER_LATE_JOIN no living anchor (players=", players.size(), ")")
		return Vector2.INF
	for o_v in [Vector2(14, 8), Vector2(-14, 8), Vector2(0, 16), Vector2(14, -8), Vector2(-14, -8)]:
		var cand: Vector2 = anchor.position + (o_v as Vector2)
		if not _tile_blocked(cand):
			print("EMBER_LATE_JOIN anchor=", anchor.position, " cand=", cand)
			return cand
	print("EMBER_LATE_JOIN anchor=", anchor.position, " all candidates blocked")
	return anchor.position

## Spiral out from `pos` for the first walkable tile centre (host collision grid).
func _nearest_open_tile(pos: Vector2) -> Vector2:
	var cx := int(pos.x / 32.0)
	var cy := int(pos.y / 32.0)
	var max_x := int(room.size_px.x / 32.0) - 1
	var max_y := int(room.size_px.y / 32.0) - 1
	for r in range(0, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var tx := cx + dx
				var ty := cy + dy
				if tx < 1 or ty < 1 or tx >= max_x or ty >= max_y:
					continue
				var c := Vector2(tx * 32 + 16, ty * 32 + 16)
				if not _tile_blocked(c):
					return c
	return pos

func _assign_toolkits(party: int) -> void:
	for pid in players:
		var p: Player = players[pid]
		var t := Toolkit.tools_for(party, p.slot)
		Toolkit.sort_tools(t)
		p.tools = t
		p.fix_active_tool()
	_apply_lighting()

func _start_quest_for_room() -> void:
	var qid := Quests.quest_starting_at(room_path)
	if qid == "":
		return
	if director != null and not director.completed:
		return  # M15: never replace a running quest (quest-02 stub guard)
	director = QuestDirector.new()
	director.name = "QuestDirector"
	add_child(director)
	_q_last_done = -1
	_q_last_completed = false
	director.state_changed.connect(_on_quest_state_changed)
	if not director.start_quest(qid, self):
		director = null
		return
	_load_dialogues()
	Events.map_entered.emit(Quests.map_id_for_room(qid, room_path))
	_refresh_quest_tracker()

func _load_dialogues() -> void:
	_dialogues.clear()
	if director == null:
		return
	for dv_v in (director.manifest.get("dialogue", []) as Array):
		var dv: Dictionary = dv_v
		var did := str(dv.get("id", ""))
		var path := str(director.manifest.get("_dir", "")) + "/" + str(dv.get("file", ""))
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(parsed) == TYPE_DICTIONARY:
				_dialogues[did] = parsed

func quest_toast(text: String) -> void:
	if hud != null:
		hud.toast(text)

func award_quest_points(amount: int) -> void:
	points += maxi(0, amount)

func _refresh_quest_tracker() -> void:
	if hud == null:
		return
	var st: Array = []
	if client_mode:
		st = _client_quest_state
	elif director != null:
		st = director.snapshot_state()
	var lines := Quests.tracker_lines(st)
	if _quest02_started:
		lines.append("QUEST: Follow the Dragon")
		lines.append("[ ] Follow the dragon")
	hud.set_quest(lines)

func _on_quest_state_changed() -> void:
	_refresh_quest_tracker()
	if director != null and not client_mode:
		_host_quest_audio(director.snapshot_state())

func _host_quest_audio(st: Array) -> void:
	if st.size() < 3:
		return
	var done := 0
	for d in (st[1] as Array):
		if int(d) == 1:
			done += 1
	var comp := int(st[2]) == 1
	if _q_last_done >= 0 and done > _q_last_done and not comp:
		_play_sfx("objective")
	if comp and not _q_last_completed:
		_play_sfx("quest_complete")
		_show_victory(str(director.manifest.get("title", "")) if director != null else "")
	_q_last_done = done
	_q_last_completed = comp

func _show_victory(title: String) -> void:
	if title == "" or title == _victory_shown_for:
		return
	_victory_shown_for = title
	if hud != null:
		hud.show_victory(title)

func _on_peer_left(pid: int) -> void:
	_notified.erase(pid)

func _on_intent(peer_id: int, intent: Dictionary) -> void:
	# Cutscene cannot be skipped by intent either; it plays through.
	var p: Player = players.get(peer_id)
	if p == null:
		return
	var m: Variant = intent.get("m", null)
	if typeof(m) == TYPE_ARRAY and (m as Array).size() == 2:
		p.intent_move = Vector2(float(m[0]), float(m[1]))
	if bool(intent.get("a", false)):
		p.intent_attack = true
	p.intent_interact = bool(intent.get("i", false))
	if bool(intent.get("u", false)):
		p.intent_use = true
	if bool(intent.get("c", false)):
		p.intent_cycle = true
	if bool(intent.get("e", false)):
		p.intent_interact_edge = true
	var sw: Variant = intent.get("swap", null)
	if typeof(sw) == TYPE_DICTIONARY:
		_try_swap(peer_id, sw)
	var sh: Variant = intent.get("shop", null)
	if typeof(sh) == TYPE_DICTIONARY:
		_host_shop_buy(peer_id, str((sh as Dictionary).get("shop", "")), str((sh as Dictionary).get("item", "")))

## Host: validate + apply a shrine tool swap requested by `requester`.
func _try_swap(requester: int, d: Dictionary) -> void:
	var a: Player = players.get(requester)
	var b: Player = players.get(int(d.get("to", 0)))
	if a == null or b == null or a == b or a.dead or b.dead:
		return
	if not _near_shrine(a.position):
		return
	var give := str(d.get("give", ""))
	var get := str(d.get("get", ""))
	if Toolkit.apply_swap(a.tools, b.tools, give, get):
		Toolkit.sort_tools(a.tools)
		Toolkit.sort_tools(b.tools)
		a.fix_active_tool()
		b.fix_active_tool()
		hud.toast("%s and %s swapped tools" % [a.display_name, b.display_name])

## Host: validate + apply a shop purchase (intent {"shop": {shop, item}}).
## All-or-nothing: proximity to that shop's keeper, item owned-tier rules,
## and ember balance are checked before anything changes.
func _host_shop_buy(peer_id: int, shop: String, item: String) -> void:
	if client_mode:
		return
	var p: Player = players.get(peer_id)
	if p == null or p.dead:
		return
	var defs: Variant = SHOP_DEFS.get(shop, null)
	if typeof(defs) != TYPE_ARRAY:
		return
	var item_def: Dictionary = {}
	for it_v in (defs as Array):
		if str((it_v as Dictionary).get("id", "")) == item:
			item_def = it_v
			break
	if item_def.is_empty():
		return
	var keeper := _near_shop_keeper(p.position, shop, 20.0)
	if keeper.is_empty():
		return
	# tier ownership rules (sequential upgrades)
	match item:
		"sword2":
			if sword_tier != 1:
				return
		"sword3":
			if sword_tier != 2:
				return
		"leather":
			if armor_tier >= 1:
				return
		"chain":
			if armor_tier >= 2:
				return
		"shield":
			if shield_tier >= 1:
				return
	var price := int(item_def.get("price", 0))
	if item == "repair":
		price = _repair_cost()
		if price == 0:
			hud.toast("Nothing needs repairing")
			return
	if points < price:
		hud.toast("Not enough embers for %s" % str(item_def.get("name", item)))
		return
	points -= price
	match item:
		"arrows":
			ammo_arrows += 5
		"bombs":
			ammo_bombs += 2
		"sword2":
			sword_tier = 2
			sword_dur = int(SWORD_MAX[1])
		"sword3":
			sword_tier = 3
			sword_dur = int(SWORD_MAX[2])
		"bread":
			p.hp = mini(p.max_hp, p.hp + 1)
		"stew":
			p.hp = mini(p.max_hp, p.hp + 3)
		"feast":
			for pid2 in players:
				var p2: Player = players[pid2]
				if not p2.dead:
					p2.hp = mini(p2.max_hp, p2.hp + 2)
		"rest":
			for pid2 in players:
				var p2: Player = players[pid2]
				if not p2.dead:
					p2.hp = p2.max_hp
			_inn_save = {"room": "village", "pos": Vector2(192, 182)}
		"leather":
			armor_tier = 1
			armor_dur = int(ARMOR_MAX[1])
		"chain":
			armor_tier = 2
			armor_dur = int(ARMOR_MAX[2])
		"shield":
			shield_tier = 1
			shield_dur = SHIELD_MAX
		"oil":
			lantern_oil = OIL_MAX
			_apply_lighting()
		"repair":
			sword_dur = int(SWORD_MAX[sword_tier - 1])
			boomerang_dur = BOOMERANG_MAX
			hookshot_dur = HOOKSHOT_MAX
			if armor_tier >= 1:
				armor_dur = int(ARMOR_MAX[armor_tier])
			if shield_tier >= 1:
				shield_dur = SHIELD_MAX
	_play_sfx("pickup")
	hud.toast("Bought %s (-%d embers)" % [str(item_def.get("name", item)), price])
	if item == "rest":
		hud.toast("Rested — the inn is your save point now")


## The keeper NPC entry for `shop` within their talk radius (+ slack) of pos.
func _near_shop_keeper(pos: Vector2, shop: String, slack: float) -> Dictionary:
	for nname in npcs:
		var npc: Dictionary = npcs[nname]
		if str(npc.get("shop", "")) == shop:
			if pos.distance_to(npc.pos as Vector2) <= float(npc.get("radius", 24.0)) + slack:
				return npc
	return {}


## M15: big-dragon cutscene (deterministic local phases from _cutscene_t;
## stage synced via snapshot "cs": 0 none, 1 playing (+t), 2 done/smashed).
func _swap_smashed_bg() -> void:
	# Only the cage room gets the smashed painting. Without the room
	# check, _load_room re-applied it to every room after the cutscene,
	# so the whole walk out showed the exploded cage room.
	if room_path.contains("dungeon-cage") and room != null and room is PaintedRoom:
		(room as PaintedRoom).set_background(SMASHED_BG)


func _start_cutscene(t0: float = 0.0) -> void:
	if _cutscene_active:
		return
	_cutscene_active = true
	_cutscene_t = t0
	_cs_swapped = t0 >= 2.0
	_cs_knocked = t0 >= 2.05
	if _cs_swapped:
		_swap_smashed_bg()
	_big_dragon_frames = CastSheets.frames_for(BIG_DRAGON_TEX)
	for gname in cages:
		(cages[gname] as Cage).set_dragon_visible(false)  # cutscene baby replaces the cage's
	var baby_tex := _quest_sprite("baby-dragon")
	_baby_frames = CastSheets.frames_for_texture(baby_tex) if baby_tex != null else []
	_dragon_node = Sprite2D.new()
	_dragon_node.centered = false
	_dragon_node.visible = false
	entities.add_child(_dragon_node)
	_baby_node = Sprite2D.new()
	_baby_node.centered = false
	_baby_node.position = Vector2(336, 127)
	entities.add_child(_baby_node)


func _finish_cutscene(play_toast: bool) -> void:
	if not _cutscene_active and _dragon_node == null:
		return
	_cutscene_active = false
	_swap_smashed_bg()  # even a skipped cutscene leaves the smashed room
	if camera != null:
		camera.offset = Vector2.ZERO
	if _dragon_node != null and is_instance_valid(_dragon_node):
		_dragon_node.queue_free()
	if _baby_node != null and is_instance_valid(_baby_node):
		_baby_node.queue_free()
	_dragon_node = null
	_baby_node = null
	if not client_mode:
		_cutscene_stage = 2
		if play_toast:
			hud.toast("The big dragon snatched the baby and flew east!")
			hud.toast("New objective: Go talk to the elder")


func _cutscene_step(delta: float) -> void:
	_cutscene_t += delta
	var t := _cutscene_t
	var amp := 0.0
	if t < 2.0:
		amp = lerpf(1.0, 3.0, clampf(t / 2.0, 0.0, 1.0))
	elif t < 2.7:
		amp = 9.0
	elif t < 9.5:
		amp = 1.2
	if camera != null:
		camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp)) if amp > 0.0 else Vector2.ZERO
	if t >= 2.0 and not _cs_swapped:
		_cs_swapped = true
		_swap_smashed_bg()
		_play_sfx("explosion")
	if t >= 2.05 and not _cs_knocked:
		_cs_knocked = true
		if not client_mode:
			for pid in players:
				var p: Player = players[pid]
				if p.dead:
					continue
				for i in 3:
					var cand: Vector2 = p.position + Vector2(0, 7)
					if not _tile_blocked(cand):
						p.position = cand
					else:
						break
	if _dragon_node != null and is_instance_valid(_dragon_node):
		var dpos := Vector2(320, -30)
		var row := 0
		if t < 5.0:
			var k := clampf((t - 1.7) / 3.3, 0.0, 1.0)
			dpos = Vector2(320, lerpf(-30.0, 78.0, k * k * (3.0 - 2.0 * k)))
		elif t < 6.2:
			dpos = Vector2(320, 78)
		else:
			var k2 := clampf((t - 6.2) / 3.3, 0.0, 1.0)
			dpos = Vector2(320, 78).lerp(Vector2(440, -50), k2 * k2)
			row = 1
		_dragon_node.visible = t >= 1.7
		_dragon_node.position = dpos
		CastSheets.draw(_dragon_node, _big_dragon_frames, row, int(t * 8.0) % 4, float(BIG_FEET[row]), 0.5)
	if _baby_node != null and is_instance_valid(_baby_node):
		if t < 5.4:
			_baby_node.position = Vector2(336, 127)
			CastSheets.draw(_baby_node, _baby_frames, 0, int(t * 2.0) % 4, 231.0, 0.15)
		elif _dragon_node != null and is_instance_valid(_dragon_node):
			var wig := sin(t * 18.0) * 2.0
			_baby_node.position = _dragon_node.position + Vector2(wig - 6.0, 34)
			CastSheets.draw(_baby_node, _baby_frames, 0, int(t * 10.0) % 4, 231.0, 0.15)
	if t >= 9.5:
		_finish_cutscene(not client_mode)


func _on_dialogue_finished(did: String) -> void:
	if did == "homeless-after" and not client_mode and not _quest02_started:
		_quest02_started = true
		hud.toast("New objective: Follow the dragon")
		_refresh_quest_tracker()


func _on_player_died(p: Player) -> void:
	hud.toast("%s is down — hold E near their ghost (%d embers)" % [p.display_name, Balance.revive_cost(revives_done)])

## M14: one damage instance reaching a player — shield front-block,
## then armor chance-block (halved below half durability), minus wear.
func _apply_player_damage(p: Player, dmg: int, src_pos: Vector2) -> void:
	if p.dead or dmg <= 0:
		return
	if shield_tier >= 1 and shield_dur > 0:
		var to_src := src_pos - p.position
		if to_src.length() > 0.01 and Player.facing_to_vec(p.facing).dot(to_src.normalized()) > 0.0:
			shield_dur -= 1
			_dur_warn("shield", shield_dur, 5)
			_play_sfx("hit")
			return
	var final := dmg
	if armor_tier >= 1 and armor_dur > 0:
		var base_red := 0.25 if armor_tier == 1 else 0.5
		var mx := int(ARMOR_MAX[armor_tier])
		var red := base_red if armor_dur * 2 >= mx else base_red * 0.5
		armor_dur -= 1
		_dur_warn("armor", armor_dur, 10)
		if randf() < red:
			final = 0
	if final > 0:
		p.take_damage(final)


func _on_player_pinged(_p: Player) -> void:
	_play_sfx("ping")

func _on_player_swung(p: Player, _facing: int) -> void:
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead or not s.is_simulated:
			continue
		if p.swing_hits(s.position):
			_damage_enemy(s, sword_tier if sword_dur > 0 else 1)
			if sword_dur > 0:
				sword_dur -= 1
				if sword_dur == 0:
					hud.toast("Your sword broke! It fights like a stick — repair it at the armory")
				else:
					_dur_warn("sword", sword_dur, 20)
	for bname in bushes:
		var b: Bush = bushes[bname]
		if b.is_cut:
			continue
		if p.swing_hits(b.position):
			b.set_cut(true)
			Events.object_destroyed.emit("bush", b.bush_name)

static func _enemy_label(kind: String) -> String:
	match kind:
		"core:slime": return "Slime"
		"core:skeleton": return "Skeleton"
		"core:pig": return "Pig"
	return "Enemy"

func _damage_enemy(s: Slime, dmg: int) -> void:
	if s.dead:
		return
	if s.take_hit(dmg):
		_play_sfx("enemy_die")
		var gain := Balance.earn(s.points_kind())
		if gain > 0:
			points += gain
			hud.toast("%s defeated  +%d embers" % [_enemy_label(s.kind), gain])
		Events.enemy_defeated.emit(s.kind, "")
	else:
		_play_sfx("hit")

func _spawn_pickup(kind: String, pos: Vector2) -> Pickup:
	var pk := Pickup.new()
	pk.uid = _uid_next
	_uid_next += 1
	pk.kind = kind
	pk.set_kind(kind)
	pk.position = pos
	entities.add_child(pk)
	pickups[pk.uid] = pk
	return pk

# ── M4 tools + projectiles ─────────────────────────────────────────────────

func _tu(name: String, key: String, fallback: float) -> float:
	var sec := Config.section("tool_use")
	var d: Variant = sec.get(name, null)
	if typeof(d) == TYPE_DICTIONARY and (d as Dictionary).has(key):
		return float((d as Dictionary)[key])
	return fallback

func _use_tool(p: Player) -> void:
	if p.dead or p.active_tool == "":
		return
	if p.active_tool == "key":
		_use_key(p)
		return
	var dirv := Player.facing_to_vec(p.facing)
	match p.active_tool:
		"bow":
			if _consume_ammo("arrow"):
				_spawn_projectile("arrow", p.position + dirv * 10.0, dirv, p.peer_id)
		"boomerang":
			if _consume_tool_dur("boomerang"):
				_spawn_projectile("boomerang", p.position + dirv * 10.0, dirv, p.peer_id)
		"bombs":
			if _consume_ammo("bomb"):
				_spawn_projectile("bomb", p.position + dirv * 12.0, Vector2.ZERO, p.peer_id)
		"hookshot":
			if _consume_tool_dur("hookshot"):
				_fire_hookshot(p)
		"lantern":
			hud.toast("The lantern is lit")
		"hammer":
			hud.toast("The hammer is too heavy for now")

## M13 finite ammo: spend one shared arrow/bomb. At zero, an emergency
## cache refills one pack when the party cannot afford the shop pack
## (anti-softlock at bow/bomb gates); otherwise the shot is refused.
func _consume_ammo(kind: String) -> bool:
	if kind == "arrow":
		if ammo_arrows > 0:
			ammo_arrows -= 1
			return true
		if points < ARROW_PACK_PRICE:
			ammo_arrows += 5
			hud.toast("No arrows! The elder's emergency cache: +5 arrows")
			ammo_arrows -= 1
			return true
		hud.toast("No arrows — buy a pack at the weapon shop")
		return false
	if ammo_bombs > 0:
		ammo_bombs -= 1
		return true
	if points < BOMB_PACK_PRICE:
		ammo_bombs += 2
		hud.toast("No bombs! The elder's emergency cache: +2 bombs")
		ammo_bombs -= 1
		return true
	hud.toast("No bombs — buy a pack at the weapon shop")
	return false


## M14 tool durability: spend one boomerang throw / hookshot use. At
## zero, an emergency repair grants 10 when the party cannot afford
## that pool's full repair (anti-softlock); otherwise refused.
func _consume_tool_dur(kind: String) -> bool:
	if kind == "boomerang":
		if boomerang_dur > 0:
			boomerang_dur -= 1
			_dur_warn("boomerang", boomerang_dur, 5)
			return true
		if points < _pool_repair_cost(0, BOOMERANG_MAX, BOOMERANG_REPAIR_FULL):
			boomerang_dur += 10
			hud.toast("Boomerang broken! The elder's emergency repair: 10 throws")
			boomerang_dur -= 1
			return true
		hud.toast("Boomerang broken — repair it at the armory")
		return false
	if hookshot_dur > 0:
		hookshot_dur -= 1
		_dur_warn("hookshot", hookshot_dur, 5)
		return true
	if points < _pool_repair_cost(0, HOOKSHOT_MAX, HOOKSHOT_REPAIR_FULL):
		hookshot_dur += 10
		hud.toast("Hookshot broken! The elder's emergency repair: 10 uses")
		hookshot_dur -= 1
		return true
	hud.toast("Hookshot broken — repair it at the armory")
	return false


func _pool_repair_cost(cur: int, mx: int, full: int) -> int:
	if mx <= 0 or cur >= mx:
		return 0
	return maxi(1, int(ceil(float(mx - cur) / float(mx) * float(full) * 0.5)))


func _repair_cost() -> int:
	var c := _pool_repair_cost(sword_dur, int(SWORD_MAX[sword_tier - 1]), int(SWORD_REPAIR_FULL[sword_tier - 1]))
	c += _pool_repair_cost(boomerang_dur, BOOMERANG_MAX, BOOMERANG_REPAIR_FULL)
	c += _pool_repair_cost(hookshot_dur, HOOKSHOT_MAX, HOOKSHOT_REPAIR_FULL)
	if armor_tier >= 1:
		c += _pool_repair_cost(armor_dur, int(ARMOR_MAX[armor_tier]), int(ARMOR_REPAIR_FULL[armor_tier]))
	if shield_tier >= 1:
		c += _pool_repair_cost(shield_dur, SHIELD_MAX, SHIELD_REPAIR_FULL)
	return c


func _dur_warn(key: String, left: int, threshold: int) -> void:
	if left > threshold:
		_warned[key] = false
		return
	if left <= 0 or bool(_warned.get(key, false)):
		return
	_warned[key] = true
	match key:
		"boomerang":
			hud.toast("Boomerang is cracking! (%d throws left) — repairs at the armory" % left)
		"hookshot":
			hud.toast("Hookshot is worn (%d uses left) — repairs at the armory" % left)
		"sword":
			hud.toast("Sword durability low (%d) — repair it at the armory" % left)
		"armor":
			hud.toast("Armor is worn thin (%d) — repair it at the armory" % left)
		"shield":
			hud.toast("Shield is splintering (%d) — repair it at the armory" % left)
		"oil":
			hud.toast("Lantern oil low (%d) — buy oil at the armory" % left)


## F pressed with the key selected: unlock the locked gate you are standing at.
func _use_key(p: Player) -> void:
	var g := _nearest_key_gate(p.position, KEY_GATE_USE)
	if g == null:
		hud.toast("Stand next to a locked gate to use the key")
		return
	if keys <= 0:
		hud.toast("Locked — the party has no key")
		return
	_unlock_gate(g)

func _nearest_key_gate(pos: Vector2, max_d: float) -> Gate:
	var best: Gate = null
	var best_d := max_d
	for gname in gates:
		var g: Gate = gates[gname]
		if g.mode != "key" or g.open:
			continue
		var d := pos.distance_to(g.position)
		if d <= best_d:
			best_d = d
			best = g
	return best

func _unlock_gate(g: Gate) -> void:
	keys = maxi(0, keys - 1)
	g.set_open(true)
	_play_sfx("unlock")
	hud.toast("Unlocked the gate  (-1 key)")

## Host: every player can cycle to the party key while one is held; once the
## last key is spent a player still holding "key" falls back to their toolkit.
func _sync_key_tools() -> void:
	var have := keys > 0
	for pid in players:
		var p: Player = players[pid]
		if p.key_available != have:
			p.key_available = have
			p.fix_active_tool()

func _spawn_projectile(kind: String, pos: Vector2, dir: Vector2, owner_id: int) -> void:
	var pj := {"id": _pj_next, "kind": kind, "pos": pos, "dir": dir, "owner": owner_id, "t": 0.0, "phase": 0}
	_pj_next += 1
	match kind:
		"arrow":
			pj["t"] = _tu("arrow", "range", 250.0) / _tu("arrow", "speed", 210.0)
			_play_sfx("arrow")
		"boomerang":
			pj["t"] = 4.0
			pj["traveled"] = 0.0
			pj["range"] = _tu("boomerang", "range", 110.0)
			pj["speed"] = _tu("boomerang", "speed", 150.0)
			_play_sfx("arrow")
		"bomb":
			pj["t"] = _tu("bomb", "fuse", 1.5)
			_play_sfx("bomb_drop")
	projectiles.append(pj)

func _step_projectiles(delta: float) -> void:
	var arrow_speed := _tu("arrow", "speed", 210.0)
	for pj_v in projectiles.duplicate():
		var pj: Dictionary = pj_v
		var kind := str(pj.kind)
		var pos: Vector2 = pj.pos
		var remove := false
		match kind:
			"arrow":
				pj["t"] = float(pj.t) - delta
				pj["pos"] = pos + (pj.dir as Vector2) * arrow_speed * delta
				if float(pj.t) <= 0.0 or _tile_blocked(pj.pos):
					remove = true
				elif _projectile_hits(pj, 1):
					remove = true
			"boomerang":
				var sp := float(pj.speed)
				pj["pos"] = pos + (pj.dir as Vector2) * sp * delta
				if int(pj.phase) == 0:
					pj["traveled"] = float(pj.traveled) + sp * delta
					if float(pj.traveled) >= float(pj.range):
						pj["phase"] = 1
						pj["dir"] = -(pj.dir as Vector2)
				else:
					var owner_p: Player = players.get(int(pj.owner))
					if owner_p == null or pos.distance_to(owner_p.position) < 8.0:
						remove = true
				pj["t"] = float(pj.t) - delta
				if float(pj.t) <= 0.0:
					remove = true
				else:
					_projectile_hits(pj, 1)
			"bomb":
				pj["t"] = float(pj.t) - delta
				if float(pj.t) <= 0.0:
					_explode_bomb(pos)
					remove = true
		if remove:
			projectiles.erase(pj)

## Returns true when the projectile was consumed by a hit (enemy / crystal).
func _projectile_hits(pj: Dictionary, dmg: int) -> bool:
	var pos: Vector2 = pj.pos
	var hit_r := Config.num("touch", "enemy_hit_radius", 12.0)
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead or not s.is_simulated:
			continue
		if s.position.distance_to(pos) <= hit_r:
			_damage_enemy(s, dmg)
			return true
	var crystal_r := Config.num("touch", "crystal_radius", 18.0)
	for cname in crystals:
		var c: LatchSwitch = crystals[cname]
		if c.kind == "crystal" and not c.active and c.position.distance_to(pos) <= crystal_r:
			_activate_latch(cname)
			return true
	return false

func _explode_bomb(at: Vector2) -> void:
	_play_sfx("explosion")
	var radius := _tu("bomb", "radius", 28.0)
	_spawn_explosion(at)
	for wname in cracked.keys():
		var cw: CrackedWall = cracked[wname]
		if cw.destroyed:
			continue
		if cw.position.distance_to(at) <= radius + 8.0:
			cw.set_destroyed(true)
			Events.object_destroyed.emit("cracked_wall", cw.tag)
			hud.toast("The cracked wall crumbles!")
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead or not s.is_simulated:
			continue
		if s.position.distance_to(at) <= radius:
			_damage_enemy(s, 2)

func _fire_hookshot(p: Player) -> void:
	_play_sfx("hookshot")
	var dirv := Player.facing_to_vec(p.facing)
	var max_range := _tu("hookshot", "range", 170.0)
	var tol := _tu("hookshot", "tolerance", 16.0)
	var best_name := ""
	var best_d := INF
	for cname in crystals:
		var c: LatchSwitch = crystals[cname]
		if c.kind != "hook" or c.active:
			continue
		var to := c.position - p.position
		var dist := to.length()
		if dist > max_range or dirv.dot(to) <= 0.0:
			continue
		var lateral := absf(to.x * dirv.y - to.y * dirv.x)
		if lateral > tol:
			continue
		if _ray_blocked(p.position, c.position):
			continue
		if dist < best_d:
			best_d = dist
			best_name = cname
	if best_name != "":
		_activate_latch(best_name)
	else:
		hud.toast("The hookshot hits nothing")

func _activate_latch(cname: String) -> void:
	var c: LatchSwitch = crystals.get(cname)
	if c == null or c.active:
		return
	c.set_active(true)
	_play_sfx("crystal")
	Events.switch_activated.emit(c.tag)
	hud.toast("The crystal lights up!" if c.kind == "crystal" else "The hook catches — something moves!")

# ── switches, gates, bridges, doors ────────────────────────────────────────

func _update_switches_and_gates() -> void:
	var active_by_tag := {}
	for pname in plates:
		var plate: PressurePlate = plates[pname]
		var on := false
		for pid in players:
			var p: Player = players[pid]
			if p.dead:
				continue
			if p.position.distance_to(plate.position) <= PLATE_RADIUS:
				on = true
				break
		var was_on := plate.active
		plate.set_active(on)
		if on and not was_on:
			Events.switch_activated.emit(plate.tag)
		if on:
			active_by_tag[plate.tag] = true
	for cname in crystals:
		var c: LatchSwitch = crystals[cname]
		if c.active:
			active_by_tag[c.tag] = true
	for gname in gates:
		var g: Gate = gates[gname]
		if g.mode == "key":
			if not g.open and keys > 0:
				for pid in players:
					var p2: Player = players[pid]
					if p2.dead:
						continue
					if p2.position.distance_to(g.position) <= KEY_GATE_TOUCH:
						_unlock_gate(g)
						break
			continue
		var was_open := g.open
		g.set_open(bool(active_by_tag.get(g.tag, false)))
		if g.open and not was_open:
			_play_sfx("gate")
	for bname in bridges:
		var b: Bridge = bridges[bname]
		if not b.is_open and bool(active_by_tag.get(b.switch_tag, false)):
			b.set_open(true)
			_play_sfx("gate")
			for t_v in b.tiles:
				for pit_v in pits:
					(pit_v as Pit).free_tile(t_v as Vector2i)

func _update_doors() -> bool:
	if _door_cd > 0:
		_door_cd -= 1
		return false
	var radius := Config.num("touch", "door_radius", 14.0)
	for dv in doors:
		var d: Dictionary = dv
		if bool(d.get("interact", false)):
			continue  # M12: interact doors (food stall) fire from _try_interact, not on touch
		var dpos: Vector2 = d.pos
		for pid in players:
			var p: Player = players[pid]
			if p.dead:
				continue
			if p.position.distance_to(dpos) <= radius:
				print("EMBER_DOOR_TRIGGER door=", str(d.name), " pid=", pid, " pos=", p.position, " intent=", p.intent_move)
				_change_room(str(d.to_map), str(d.to_spawn))
				return true
	return false

func _change_room(to_map: String, to_spawn: String) -> void:
	var path := _resolve_map_path(to_map)
	print("EMBER_ROOM_CHANGE ", room_path, " -> ", path, " spawn=", to_spawn)
	if path == "" or path == room_path:
		return
	_clear_room()
	_load_room(path)
	_collect_enemy_spawns()
	_spawn_room_enemies()
	for pid in players:
		var p: Player = players[pid]
		p.position = room.spawn_for_slot(p.slot, to_spawn)
		p.spawn_point = p.position
		p.net_target = p.position
		p.velocity = Vector2.ZERO
	_door_cd = 30
	_apply_lighting()
	_play_sfx("door")
	Events.map_entered.emit(_map_id_of(path))

# ── dialogue + interacts ───────────────────────────────────────────────────

func _start_dialogue(did: String) -> void:
	if not _dialogues.has(did):
		return
	var d: Dictionary = _dialogues[did]
	var lines: Array = d.get("lines", [])
	if lines.is_empty():
		return
	_dialogue = {"id": did, "speaker": str(d.get("speaker", "")), "lines": lines, "i": 0}
	_play_sfx("dialogue")

func _advance_dialogue() -> void:
	if _dialogue.is_empty():
		return
	_dialogue["i"] = int(_dialogue.i) + 1
	if int(_dialogue.i) >= (_dialogue.lines as Array).size():
		var did := str(_dialogue.id)
		_dialogue = {}
		Events.dialogue_finished.emit(did)
	else:
		_play_sfx("dialogue")

func dialogue_text() -> String:
	if _dialogue.is_empty():
		return ""
	var lines: Array = _dialogue.lines
	var i := clampi(int(_dialogue.i), 0, lines.size() - 1)
	var sp := str(_dialogue.get("speaker", ""))
	return ("%s: %s" % [sp, str(lines[i])]) if sp != "" else str(lines[i])

func _handle_interacts() -> void:
	if not _dialogue.is_empty():
		for pid in players:
			var p: Player = players[pid]
			if p.intent_interact_edge or p.intent_attack:
				_advance_dialogue()
				break
		for pid in players:
			var p2: Player = players[pid]
			p2.intent_interact_edge = false
			p2.intent_attack = false
		return
	var radius := Config.num("touch", "interact_radius", 24.0)
	for pid in players:
		var p3: Player = players[pid]
		if not p3.intent_interact_edge:
			continue
		p3.intent_interact_edge = false
		if p3.dead:
			continue
		if _try_interact(p3, radius):
			break

func _try_interact(p: Player, radius: float) -> bool:
	for dv in doors:
		var d: Dictionary = dv
		if bool(d.get("interact", false)) and p.position.distance_to(d.pos as Vector2) <= radius:
			_change_room(str(d.to_map), str(d.to_spawn))
			return true
	for nname in npcs:
		var npc: Dictionary = npcs[nname]
		if p.position.distance_to(npc.pos as Vector2) <= float(npc.get("radius", radius)):
			if str(npc.get("shop", "")) != "":
				return true  # M13: keeper E is handled by the local shop menu
			Events.npc_talked.emit(str(npc.id))
			_start_dialogue(str(npc.dialogue))
			return true
	var vil_best: Villager = null
	var vil_best_d := 26.0
	for v_v in villagers:
		var vil_c: Villager = v_v
		var vd := p.position.distance_to(vil_c.position)
		if vd <= vil_best_d:
			vil_best_d = vd
			vil_best = vil_c
	if vil_best != null:
		var vil: Villager = vil_best
		match vil.kind:
			"priest":
				if points >= 3:
					points -= 3
					p.hp = mini(p.max_hp, p.hp + 1)
					hud.toast("The priest blesses you (+1 HP, -3 embers)")
				else:
					hud.toast("The priest needs 3 embers for a blessing")
				return true
			"dog":
				vil.follow_pos = p.position
				vil.follow_t = 3.0
				vil.pet()
				hud.toast("Woof.")
				return true
		var did := vil.dialogue_id
		if vil.kind == "homeless":
			did = "homeless-after" if (_cutscene_stage == 2 and not _quest02_started) else ("homeless-done" if _quest02_started else "homeless")
		elif vil.kind == "merchant":
			did = "merchant-after" if _quest02_started else "merchant"
		Events.npc_talked.emit(vil.vid)
		_start_dialogue(did)
		return true
	for cname in chests:
		var ch: Chest = chests[cname]
		if ch.is_open:
			continue
		if p.position.distance_to(ch.position) <= radius:
			ch.set_open(true)
			_play_sfx("chest")
			if ch.content == "key":
				keys += 1
				_play_sfx("key")
				Events.item_collected.emit("core:key")
				hud.toast("Found a key!")
			else:
				Events.item_collected.emit(ch.content)
				hud.toast("Found: %s" % ch.content)
			return true
	var kg := _nearest_key_gate(p.position, KEY_GATE_USE)
	if kg != null:
		if keys > 0:
			_unlock_gate(kg)
		else:
			hud.toast("Locked — the party needs a key")
		return true
	for gname in cages:
		var cg: Cage = cages[gname]
		if cg.is_open:
			continue
		if p.position.distance_to(cg.position) <= radius:
			cg.set_open(true)
			_play_sfx("chest")
			Events.object_used.emit(cg.cage_id)
			hud.toast("The cage opens!")
			if _cutscene_stage == 0:
				_cutscene_stage = 1
				_start_cutscene()
			return true
	return false

# ── pickups, revives, sandbox ──────────────────────────────────────────────

func _update_pickups() -> void:
	var heal := int(Config.num("drops", "heart_heal", 1))
	for uid in pickups.keys():
		var pk: Pickup = pickups.get(uid)
		if pk == null:
			continue
		for pid in players:
			var p: Player = players[pid]
			if p.dead:
				continue
			if pk.kind == "heart" and p.hp >= p.max_hp:
				continue
			if p.position.distance_to(pk.position) <= PICKUP_RADIUS:
				match pk.kind:
					"arrow":
						ammo_arrows += 1
					"bomb":
						ammo_bombs += 1
					_:
						p.hp = mini(p.max_hp, p.hp + heal)
				_play_sfx("pickup")
				pickups.erase(uid)
				pk.queue_free()
				break

func _update_revives(delta: float, alive: Array) -> void:
	var hold := Config.num("player", "revive_hold_time", 1.0)
	var radius := Config.num("player", "revive_radius", 28.0)
	var cost := Balance.revive_cost(revives_done)
	for pid in players:
		var g: Player = players[pid]
		if not g.dead:
			g.revive_progress = 0.0
			continue
		var helper: Player = null
		for h_v in alive:
			var h: Player = h_v
			if h.dead or not h.intent_interact:
				continue
			if h.position.distance_to(g.position) <= radius:
				helper = h
				break
		if helper == null or points < cost:
			g.revive_progress = maxf(0.0, g.revive_progress - delta * 1.5)
			if g.revive_progress < 0.005:
				g.revive_progress = 0.0
			continue
		g.revive_progress = minf(1.0, g.revive_progress + delta / hold)
		if g.revive_progress >= 1.0:
			points -= cost
			revives_done += 1
			g.revive()
			_play_sfx("revive")
			hud.toast("%s revived!  -%d embers" % [g.display_name, cost])

func _maybe_sandbox_respawn(delta: float) -> void:
	if room_path != Core.DEV_ROOM:
		return
	if not slimes.is_empty():
		_sandbox_respawn_t = 0.0
		return
	_sandbox_respawn_t += delta
	if _sandbox_respawn_t >= Config.num("sandbox", "respawn_after_s", 5.0):
		_sandbox_respawn_t = 0.0
		for i in _base_enemy_count:
			var base: Dictionary = _enemy_spawns[i % _enemy_spawns.size()]
			_spawn_enemy((base.pos as Vector2) + Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0)), str(base.kind))

# ── host input + snapshot + tick ───────────────────────────────────────────

func _host_local_input() -> void:
	if Net.dedicated:
		return
	var p: Player = players.get(1)
	if p == null:
		return
	if _menu_open or _shop_open or Core.input_blocked():
		p.intent_move = Vector2.ZERO
		p.intent_interact = false
		p.intent_interact_edge = false
		return
	p.intent_move = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Input.is_action_just_pressed("attack"):
		p.intent_attack = true
	p.intent_interact = Input.is_action_pressed("interact")
	if Input.is_action_just_pressed("tool_use"):
		p.intent_use = true
	if Input.is_action_just_pressed("tool_cycle"):
		p.intent_cycle = true
	if Input.is_action_just_pressed("interact"):
		p.intent_interact_edge = true

func _host_snapshot() -> Dictionary:
	var ps: Array = []
	for pid in players:
		ps.append(SnapCodec.encode_player(players[pid] as Player))
	var es: Array = []
	for s_v in slimes:
		es.append(SnapCodec.encode_slime(s_v as Slime))
	var gd := {}
	for gname in gates:
		gd[gname] = 1 if (gates[gname] as Gate).open else 0
	var pd := {}
	for pname in plates:
		pd[pname] = 1 if (plates[pname] as PressurePlate).active else 0
	var pu: Array = []
	for uid in pickups:
		pu.append(SnapCodec.encode_pickup(pickups[uid] as Pickup))
	var lt := {}
	for cname in crystals:
		lt[cname] = 1 if (crystals[cname] as LatchSwitch).active else 0
	var chm := {}
	for cname2 in chests:
		chm[cname2] = 1 if (chests[cname2] as Chest).is_open else 0
	var cwm := {}
	for wname in cracked:
		cwm[wname] = 1 if (cracked[wname] as CrackedWall).destroyed else 0
	var bum := {}
	for bname in bushes:
		if (bushes[bname] as Bush).is_cut:
			bum[bname] = 1
	var cgm := {}
	for gname2 in cages:
		cgm[gname2] = 1 if (cages[gname2] as Cage).is_open else 0
	var pj: Array = []
	for pj_v in projectiles:
		pj.append(SnapCodec.encode_projectile(pj_v as Dictionary))
	var vil_arr: Array = []
	if _frame % 3 == 0:
		for v_v in villagers:
			vil_arr.append((v_v as Villager).pack_pos())
	return {
		"f": _frame, "room": room_path, "pl": ps, "sl": es,
		"ga": gd, "pt": pd, "pk": pu,
		"lt": lt, "ch": chm, "cw": cwm, "bu": bum, "cg": cgm,
		"ky": keys, "pj": pj, "dlg": dialogue_text(),
		"pts": points, "rv": revives_done,
		"am": [ammo_arrows, ammo_bombs], "tr": [sword_tier, armor_tier, shield_tier],
		"du": [sword_dur, boomerang_dur, hookshot_dur, armor_dur, shield_dur, lantern_oil],
		"vil": vil_arr, "q2": 1 if _quest02_started else 0,
		"cs": [_cutscene_stage, int(_cutscene_t * 10.0) if _cutscene_active else 0],
		"q": director.snapshot_state() if director != null else [],
	}

func _host_tick(delta: float) -> void:
	_host_local_input()
	for pid in players:
		var pe: Player = players[pid]
		if _cutscene_active:
			pe.intent_move = Vector2.ZERO
			pe.intent_attack = false
			pe.intent_use = false
			pe.intent_cycle = false
			pe.intent_interact = false
			pe.intent_interact_edge = false
			continue
		if pe.dead:
			pe.intent_use = false
			pe.intent_cycle = false
			continue
		if pe.intent_cycle:
			pe.intent_cycle = false
			pe.cycle_tool()
		if pe.intent_use:
			pe.intent_use = false
			_use_tool(pe)
	_handle_interacts()
	var alive: Array = []
	for pid in players:
		var p: Player = players[pid]
		if not p.dead:
			alive.append(p)
	for s_v in slimes:
		var s: Slime = s_v
		if not s.dead:
			s.step(delta, alive)
	# M15: host-simulated villagers (clients mirror packed positions)
	if not villagers.is_empty():
		var ppos: Array = []
		for pid2 in players:
			ppos.append((players[pid2] as Player).position)
		var kid_pos: Array = []
		var f1_pos := Vector2.INF
		var f2_pos := Vector2.INF
		for v_v in villagers:
			var vv: Villager = v_v
			if vv.kind.begins_with("kid"):
				kid_pos.append(vv.position)
			elif vv.kind == "fighter1":
				f1_pos = vv.position
			elif vv.kind == "fighter2":
				f2_pos = vv.position
		for v_v in villagers:
			var vv2: Villager = v_v
			var opp := Vector2.INF
			if vv2.kind == "fighter1":
				opp = f2_pos
			elif vv2.kind == "fighter2":
				opp = f1_pos
			vv2.step_host(delta, ppos, Callable(self, "_tile_blocked"), {"kids": kid_pos, "opponent": opp})
	for s_v in slimes:
		var s: Slime = s_v
		if s.dead:
			continue
		var dmg := s.damage()
		if dmg <= 0:
			continue
		for p_v in alive:
			var p2: Player = p_v
			if p2.dead or p2.invuln > 0.0:
				continue
			if p2.position.distance_to(s.position) < CONTACT_DIST:
				_apply_player_damage(p2, dmg, s.position)
	for s_v in slimes.duplicate():
		var s: Slime = s_v
		if s.dead:
			slimes.erase(s)
			slimes_by_id.erase(s.eid)
			var dr := s.drop()
			if dr == "heart":
				# M13: enemies occasionally drop BONUS ammo alongside the heart
				var roll := randf()
				if roll < 0.18:
					_spawn_pickup("arrow", s.position)
				elif roll < 0.26:
					_spawn_pickup("bomb", s.position)
			if dr != "":
				_spawn_pickup(dr, s.position)
			s.queue_free()
	_step_projectiles(delta)
	# host renders its own projectiles (clients get them from the snapshot);
	# without this the host/solo player never sees arrows, boomerangs or bombs
	_apply_projectiles(_projectile_snap_list())
	_step_fx(delta)
	_update_switches_and_gates()
	_sync_key_tools()
	_update_pickups()
	_update_revives(delta, alive)
	_maybe_sandbox_respawn(delta)
	# M14: lantern oil burns only in dark rooms (1 unit per 2 s)
	if _room_dark:
		_oil_t += delta
		if _oil_t >= 2.0:
			_oil_t -= 2.0
			if lantern_oil > 0:
				lantern_oil -= 1
				if lantern_oil == 0:
					hud.toast("Lantern oil empty — buy oil at the armory")
					_apply_lighting()
				else:
					_dur_warn("oil", lantern_oil, 10)
	_frame += 1
	_snap_tick += 1
	if Net.has_clients() and _snap_tick >= SNAPSHOT_EVERY:
		_snap_tick = 0
		Net.send_snapshot(_host_snapshot())
	_refresh_hud()
	if _update_doors():
		_frame += 1
		_snap_tick = 0
		if Net.has_clients():
			Net.send_snapshot(_host_snapshot())
		_refresh_hud()

# ── client ─────────────────────────────────────────────────────────────────

func _setup_client() -> void:
	Net.snapshot_received.connect(_on_snapshot)
	Net.roster_changed.connect(_on_client_roster)
	Net.disconnected.connect(_on_disconnected)
	if room_path != "":
		_load_room(room_path)
		_refresh_hud()
		_refresh_quest_tracker()

func _on_client_roster() -> void:
	for pid in players.keys():
		var node: Player = players[pid]
		if Net.roster.has(pid):
			var info: Dictionary = Net.roster[pid]
			node.set_display_name(str(info.get("name", node.display_name)))
			var slot := int(info.get("slot", node.slot))
			node.slot = slot
			node.color = Net.color_for_slot(slot)
			node.apply_hero_sheet()
	_refresh_hud()

## Client lost the host: back to the lobby with the reason + name/address
## prefilled so pressing Join reconnects (late join restores party state).
func _on_disconnected(reason: String) -> void:
	if hud != null:
		hud.toast("Disconnected: " + reason)
	if _returning_to_lobby:
		return
	_returning_to_lobby = true
	await get_tree().create_timer(0.9).timeout
	if is_inside_tree():
		Core.return_to_boot("Disconnected: %s — press Join to reconnect" % reason)

func _make_player_replica(pid: int) -> Player:
	var node := Player.new()
	node.is_simulated = false
	var info: Dictionary = Net.roster.get(pid, {"name": "Hero", "slot": 0})
	var slot := int(info.get("slot", 0))
	node.setup(pid, slot, str(info.get("name", "Hero")), Net.color_for_slot(slot))
	var base: Vector2 = room.spawns.get("start", room.size_px * 0.5) if room != null else Vector2.ZERO
	node.position = base
	node.net_target = node.position
	entities.add_child(node)
	players[pid] = node
	return node

func _client_switch_room(path: String) -> void:
	_clear_room()
	_load_room(path)
	_refresh_quest_tracker()

func _on_snapshot(snap: Dictionary) -> void:
	var snap_room := str(snap.get("room", ""))
	if snap_room != "" and snap_room != room_path:
		_client_switch_room(snap_room)
	if room == null:
		return
	var seen_p := {}
	for pd_v in snap.get("pl", []):
		var pd: Dictionary = SnapCodec.decode_player(pd_v as Array)
		var pid := int(pd.get("p", 0))
		seen_p[pid] = true
		var node: Player = players.get(pid)
		if node == null:
			node = _make_player_replica(pid)
		node.net_apply(pd)
	for pid in players.keys():
		if not seen_p.has(pid):
			(players[pid] as Player).queue_free()
			players.erase(pid)
	var seen_s := {}
	for sd_v in snap.get("sl", []):
		var sd: Dictionary = SnapCodec.decode_slime(sd_v as Array)
		var eid := int(sd.get("e", 0))
		seen_s[eid] = true
		var sn: Slime = slimes_by_id.get(eid)
		if sn == null:
			sn = Slime.new()
			sn.eid = eid
			sn.is_simulated = false
			sn.setup_kind(str(sd.get("k", "core:slime")))
			sn.position = Vector2(float(sd.get("x", 0.0)), float(sd.get("y", 0.0)))
			sn.net_target = sn.position
			entities.add_child(sn)
			slimes_by_id[eid] = sn
		sn.net_apply(sd)
	for eid in slimes_by_id.keys():
		if not seen_s.has(eid):
			(slimes_by_id[eid] as Slime).queue_free()
			slimes_by_id.erase(eid)
	points = int(snap.get("pts", points))
	revives_done = int(snap.get("rv", revives_done))
	keys = int(snap.get("ky", keys))
	var am_v: Variant = snap.get("am", null)
	if typeof(am_v) == TYPE_ARRAY and (am_v as Array).size() == 2:
		ammo_arrows = int((am_v as Array)[0])
		ammo_bombs = int((am_v as Array)[1])
	var tr_v: Variant = snap.get("tr", null)
	if typeof(tr_v) == TYPE_ARRAY and (tr_v as Array).size() == 3:
		sword_tier = int((tr_v as Array)[0])
		armor_tier = int((tr_v as Array)[1])
		shield_tier = int((tr_v as Array)[2])
	var du_v: Variant = snap.get("du", null)
	if typeof(du_v) == TYPE_ARRAY and (du_v as Array).size() == 6:
		sword_dur = int((du_v as Array)[0])
		boomerang_dur = int((du_v as Array)[1])
		hookshot_dur = int((du_v as Array)[2])
		armor_dur = int((du_v as Array)[3])
		shield_dur = int((du_v as Array)[4])
		lantern_oil = int((du_v as Array)[5])
	var vil_v: Variant = snap.get("vil", null)
	if typeof(vil_v) == TYPE_ARRAY:
		var vil_list: Array = vil_v
		for vi in mini(vil_list.size(), villagers.size()):
			var unpacked: Array = Villager.unpack_pos(int(vil_list[vi]))
			(villagers[vi] as Villager).net_apply_data(unpacked[0] as Vector2, bool(unpacked[1]))
	_quest02_started = int(snap.get("q2", 0)) == 1
	var cs_v: Variant = snap.get("cs", null)
	if typeof(cs_v) == TYPE_ARRAY and (cs_v as Array).size() == 2:
		var cst := int((cs_v as Array)[0])
		if cst == 1 and _cutscene_stage == 0:
			_cutscene_stage = 1
			_start_cutscene(float(int((cs_v as Array)[1])) / 10.0)
		elif cst == 2 and _cutscene_stage != 2:
			_cutscene_stage = 2
			if _cutscene_active:
				_finish_cutscene(false)
			_swap_smashed_bg()
	var q_v: Variant = snap.get("q", [])
	_client_quest_state = q_v if typeof(q_v) == TYPE_ARRAY else []
	_refresh_quest_tracker()
	_apply_dict_gates(snap.get("ga", {}))
	_apply_dict_plates(snap.get("pt", {}))
	_apply_dict_latches(snap.get("lt", {}))
	_apply_dict_chests(snap.get("ch", {}))
	_apply_dict_cracked(snap.get("cw", {}))
	_apply_dict_bushes(snap.get("bu", {}))
	_apply_dict_cages(snap.get("cg", {}))
	_apply_pickups(snap.get("pk", []))
	_apply_projectiles(snap.get("pj", []))
	hud.set_dialogue(str(snap.get("dlg", "")))
	_apply_lighting()
	_client_audio(snap, _client_quest_state)
	_refresh_hud()
	if not _client_first_snap:
		_client_first_snap = true
		print("EMBER_CLIENT_SNAPSHOT players=%d slimes=%d" % [seen_p.size(), seen_s.size()])

func _apply_dict_gates(gd: Variant) -> void:
	if typeof(gd) != TYPE_DICTIONARY:
		return
	for gname in (gd as Dictionary):
		var g: Gate = gates.get(gname)
		if g != null:
			g.set_open(bool(int((gd as Dictionary)[gname])))

func _apply_dict_plates(pld: Variant) -> void:
	if typeof(pld) != TYPE_DICTIONARY:
		return
	for pname in (pld as Dictionary):
		var pl: PressurePlate = plates.get(pname)
		if pl != null:
			pl.set_active(bool(int((pld as Dictionary)[pname])))

func _apply_dict_latches(lt: Variant) -> void:
	if typeof(lt) != TYPE_DICTIONARY:
		return
	for cname in (lt as Dictionary):
		var c: LatchSwitch = crystals.get(cname)
		if c != null:
			c.set_active(bool(int((lt as Dictionary)[cname])))

func _apply_dict_chests(chm: Variant) -> void:
	if typeof(chm) != TYPE_DICTIONARY:
		return
	for cname in (chm as Dictionary):
		var c: Chest = chests.get(cname)
		if c != null:
			c.set_open(bool(int((chm as Dictionary)[cname])))

func _apply_dict_cracked(cwm: Variant) -> void:
	if typeof(cwm) != TYPE_DICTIONARY:
		return
	for wname in (cwm as Dictionary):
		var cw: CrackedWall = cracked.get(wname)
		if cw != null:
			cw.set_destroyed(bool(int((cwm as Dictionary)[wname])))

func _apply_dict_bushes(bum: Variant) -> void:
	if typeof(bum) != TYPE_DICTIONARY:
		return
	for bname in (bum as Dictionary):
		var b: Bush = bushes.get(bname)
		if b != null:
			b.set_cut(true)

func _apply_dict_cages(cgm: Variant) -> void:
	if typeof(cgm) != TYPE_DICTIONARY:
		return
	for gname in (cgm as Dictionary):
		var c: Cage = cages.get(gname)
		if c != null:
			c.set_open(bool(int((cgm as Dictionary)[gname])))

func _apply_pickups(pk_list: Variant) -> void:
	if typeof(pk_list) != TYPE_ARRAY:
		return
	var seen_u := {}
	for pk_v in (pk_list as Array):
		var pkd: Dictionary = SnapCodec.decode_pickup(pk_v as Array)
		var uid := int(pkd.get("u", 0))
		seen_u[uid] = true
		var pk: Pickup = pickups.get(uid)
		if pk == null:
			pk = Pickup.new()
			pk.uid = uid
			pk.kind = str(pkd.get("k", "heart"))
			pk.set_kind(pk.kind)
			pk.position = Vector2(float(pkd.get("x", 0.0)), float(pkd.get("y", 0.0)))
			entities.add_child(pk)
			pickups[uid] = pk
	for uid in pickups.keys():
		if not seen_u.has(uid):
			(pickups[uid] as Pickup).queue_free()
			pickups.erase(uid)

const _PROJ_TEX := {
	"arrow": "res://assets/sprites/world/arrow.png",
	"bomb": "res://assets/sprites/world/bomb.png",
	"boomerang": "res://assets/sprites/world/boomerang.png",
}

func _projectile_snap_list() -> Array:
	var out: Array = []
	for pj_v in projectiles:
		out.append(SnapCodec.encode_projectile(pj_v as Dictionary))
	return out

func _apply_projectiles(pj_list: Variant) -> void:
	if typeof(pj_list) != TYPE_ARRAY:
		return
	var seen := {}
	for pj_v in (pj_list as Array):
		var pd: Dictionary = SnapCodec.decode_projectile(pj_v as Array)
		var uid := int(pd.get("id", 0))
		seen[uid] = true
		var kind := str(pd.get("k", "arrow"))
		var spr: Sprite2D = _proj_nodes.get(uid)
		if spr == null:
			spr = Sprite2D.new()
			spr.texture = load(str(_PROJ_TEX.get(kind, _PROJ_TEX["arrow"]))) as Texture2D
			spr.set_meta("k", kind)
			entities.add_child(spr)
			_proj_nodes[uid] = spr
		spr.position = Vector2(float(pd.get("x", 0.0)), float(pd.get("y", 0.0)))
		var dir := Vector2(float(pd.get("dx", 0.0)), float(pd.get("dy", 0.0)))
		if kind == "arrow" and dir.length() > 0.01:
			spr.rotation = dir.angle()
		elif kind == "boomerang":
			spr.rotation = fmod(_proj_time * TAU * 2.5 + float(uid), TAU)
	for uid in _proj_nodes.keys():
		if not seen.has(uid):
			var old: Sprite2D = _proj_nodes[uid]
			if str(old.get_meta("k", "")) == "bomb":
				_spawn_explosion(old.position)
			old.queue_free()
			_proj_nodes.erase(uid)

## Explosion flipbook (frames 0..7 of the rd_animation__vfx fireball, 48×48):
## plays at 20 fps with a slight grow and a fade on the last three frames.
func _spawn_explosion(pos: Vector2) -> void:
	if _explosion_frames.is_empty():
		for i in 8:
			var p := "res://assets/sprites/fx/explosion_%d.png" % i
			if ResourceLoader.exists(p):
				_explosion_frames.append(load(p) as Texture2D)
	if _explosion_frames.is_empty():
		_spawn_fx(pos, Color(1.0, 0.72, 0.35, 1.0), 40.0)
		return
	var spr := Sprite2D.new()
	spr.texture = _explosion_frames[0]
	spr.position = pos
	entities.add_child(spr)
	_fx_nodes.append({"spr": spr, "t": 0.0, "life": -1.0, "frames": _explosion_frames, "fps": 20.0})

## One-shot flash fallback: expanding, fading copy of the light sprite.
func _spawn_fx(pos: Vector2, color: Color, radius: float) -> void:
	var path := "res://assets/sprites/fx/light.png"
	if not ResourceLoader.exists(path):
		return
	var spr := Sprite2D.new()
	spr.texture = load(path) as Texture2D
	spr.position = pos
	spr.modulate = Color(color.r, color.g, color.b, 0.9)
	spr.scale = Vector2(0.15, 0.15)
	entities.add_child(spr)
	_fx_nodes.append({"spr": spr, "t": 0.0, "life": 0.28, "r": radius})

func _step_fx(delta: float) -> void:
	for fx_v in _fx_nodes.duplicate():
		var fx: Dictionary = fx_v
		fx["t"] = float(fx.t) + delta
		var k: float = clampf(float(fx.t) / float(fx.life), 0.0, 1.0)
		var spr: Sprite2D = fx.spr
		if not is_instance_valid(spr):
			_fx_nodes.erase(fx)
			continue
		if fx.has("frames"):
			var frames: Array = fx.frames
			var idx := int(float(fx.t) * float(fx.fps))
			if idx >= frames.size():
				_fx_nodes.erase(fx)
				spr.queue_free()
				continue
			spr.texture = frames[idx]
			var fs := 0.85 + 0.055 * float(idx)
			spr.scale = Vector2(fs, fs)
			var n := frames.size()
			spr.modulate.a = 1.0 if idx <= n - 4 else (0.72 if idx == n - 3 else (0.45 if idx == n - 2 else 0.25))
			continue
		var target_scale := 0.5
		if spr.texture != null and spr.texture.get_width() > 0:
			target_scale = float(fx.r) / float(spr.texture.get_width())
		var sc := lerpf(target_scale * 0.3, target_scale, k)
		spr.scale = Vector2(sc, sc)
		spr.modulate.a = 0.9 * (1.0 - k)
		if k >= 1.0:
			_fx_nodes.erase(fx)
			spr.queue_free()

## Client-side audio cues derived from snapshot edges (the host plays its own
## sounds directly from the simulation).
func _client_audio(snap: Dictionary, q_state: Array) -> void:
	var ga: Variant = snap.get("ga", {})
	if typeof(ga) == TYPE_DICTIONARY:
		for k in (ga as Dictionary):
			if int((ga as Dictionary)[k]) == 1 and int(_prev_ga.get(k, 0)) == 0:
				_play_sfx("gate")
		_prev_ga = (ga as Dictionary).duplicate()
	var ch: Variant = snap.get("ch", {})
	if typeof(ch) == TYPE_DICTIONARY:
		for k in (ch as Dictionary):
			if int((ch as Dictionary)[k]) == 1 and int(_prev_ch.get(k, 0)) == 0:
				_play_sfx("chest")
		_prev_ch = (ch as Dictionary).duplicate()
	var lt: Variant = snap.get("lt", {})
	if typeof(lt) == TYPE_DICTIONARY:
		for k in (lt as Dictionary):
			if int((lt as Dictionary)[k]) == 1 and int(_prev_lt.get(k, 0)) == 0:
				_play_sfx("crystal")
		_prev_lt = (lt as Dictionary).duplicate()
	var cw: Variant = snap.get("cw", {})
	if typeof(cw) == TYPE_DICTIONARY:
		for k in (cw as Dictionary):
			if int((cw as Dictionary)[k]) == 1 and int(_prev_cw.get(k, 0)) == 0:
				_play_sfx("explosion")
		_prev_cw = (cw as Dictionary).duplicate()
	var cg: Variant = snap.get("cg", {})
	if typeof(cg) == TYPE_DICTIONARY:
		for k in (cg as Dictionary):
			if int((cg as Dictionary)[k]) == 1 and int(_prev_cg.get(k, 0)) == 0:
				_play_sfx("chest")
		_prev_cg = (cg as Dictionary).duplicate()
	var ky := int(snap.get("ky", 0))
	if ky > _prev_keys:
		_play_sfx("key")
	_prev_keys = ky
	var dead_now := {}
	var sl_list: Variant = snap.get("sl", [])
	if typeof(sl_list) == TYPE_ARRAY:
		for sd_v in (sl_list as Array):
			var sd: Array = sd_v
			var eid := int(sd[0])
			var dead := sd.size() > 4 and int(sd[4]) == 1
			dead_now[eid] = dead
			if dead and not bool(_prev_dead.get(eid, false)):
				_play_sfx("enemy_die")
	_prev_dead = dead_now
	var proj_now := {}
	var pj_list: Variant = snap.get("pj", [])
	if typeof(pj_list) == TYPE_ARRAY:
		for pj_v in (pj_list as Array):
			var pj: Array = pj_v
			var pidp := int(pj[0])
			proj_now[pidp] = true
			if not _prev_proj.has(pidp):
				var kt := clampi(int(pj[3]) if pj.size() > 3 else 0, 0, SnapCodec.PROJ_KINDS.size() - 1)
				match str(SnapCodec.PROJ_KINDS[kt]):
					"arrow":
						_play_sfx("arrow")
					"bomb":
						_play_sfx("bomb_drop")
	_prev_proj = proj_now
	var my_id := Net.local_peer_id
	var pl_list: Variant = snap.get("pl", [])
	if typeof(pl_list) == TYPE_ARRAY:
		for pd_v in (pl_list as Array):
			var pd: Array = pd_v
			if int(pd[0]) != my_id:
				continue
			var hp := int(pd[5])
			var dead2 := int(pd[7]) == 1
			if _prev_own_hp >= 0 and hp < _prev_own_hp and not dead2:
				_play_sfx("hurt")
			if dead2 and not _prev_own_dead:
				_play_sfx("death")
			if _prev_own_dead and not dead2:
				_play_sfx("revive")
			_prev_own_hp = hp
			_prev_own_dead = dead2
			break
	var dlg := str(snap.get("dlg", ""))
	if dlg != _prev_dlg and dlg != "":
		_play_sfx("dialogue")
	_prev_dlg = dlg
	if q_state.size() >= 3:
		var done := 0
		for d in (q_state[1] as Array):
			if int(d) == 1:
				done += 1
		var comp := int(q_state[2]) == 1
		if _prev_q_done >= 0 and done > _prev_q_done and not comp:
			_play_sfx("objective")
		if comp and not _prev_q_comp:
			_play_sfx("quest_complete")
			var m := Quests.get_manifest(str(q_state[0]))
			_show_victory(str(m.get("title", "")) if not m.is_empty() else str(q_state[0]))
		_prev_q_done = done
		_prev_q_comp = comp

func _client_input() -> void:
	if _menu_open or _shop_open or Core.input_blocked():
		if _last_client_mv.length() > 0.01 or _last_client_i:
			Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false})
			_last_client_mv = Vector2.ZERO
			_last_client_i = false
		return
	var mv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var atk := Input.is_action_just_pressed("attack")
	var itr := Input.is_action_pressed("interact")
	var use_e := Input.is_action_just_pressed("tool_use")
	var cyc_e := Input.is_action_just_pressed("tool_cycle")
	var int_e := Input.is_action_just_pressed("interact")
	if atk:
		_play_sfx("swing")
	if cyc_e:
		_play_sfx("tool_cycle")
	if use_e:
		var me_p: Player = players.get(Net.local_peer_id)
		var at := me_p.active_tool if me_p != null else ""
		match at:
			"bow", "boomerang":
				_play_sfx("arrow")
			"bombs":
				_play_sfx("bomb_drop")
			"hookshot":
				_play_sfx("hookshot")
			"lantern":
				_play_sfx("tool_cycle")
	var changed := mv.distance_to(_last_client_mv) > 0.05 \
		or (mv.length() < 0.05 and _last_client_mv.length() >= 0.05) \
		or itr != _last_client_i
	if changed or atk or use_e or cyc_e or int_e:
		Net.send_intent({"m": [mv.x, mv.y], "a": atk, "i": itr, "u": use_e, "c": cyc_e, "e": int_e})
		_last_client_mv = mv
		_last_client_i = itr

# ── local UI: shrine menu + prompt + tool line (host-local & client) ──────

func _local_player() -> Player:
	if Net.dedicated and not client_mode:
		return null
	return players.get(Net.local_peer_id)

func _other_members(me: Player) -> Array:
	var out: Array = []
	var ids: Array = Net.roster.keys()
	ids.sort_custom(func(a, b): return int(Net.roster[a].slot) < int(Net.roster[b].slot))
	for pid in ids:
		if int(pid) == me.peer_id:
			continue
		var p: Player = players.get(pid)
		if p != null:
			out.append(p)
	return out

func _local_menu_and_prompt() -> void:
	var me := _local_player()
	if me == null or hud == null:
		_menu_open = false
		_shop_open = false
		hud.set_shrine_menu(false, [])
		hud.set_prompt("")
		hud.set_tool("")
		return
	if Core.input_blocked():
		return
	if not _shop_open and not _menu_open and not me.dead and Input.is_action_just_pressed("interact"):
		var keeper := _near_any_keeper(me.position)
		if not keeper.is_empty():
			_shop_open = true
			_shop_id = str(keeper.get("shop", ""))
			_shop_keeper = keeper
			_shop_sel = 0
	if _shop_open:
		var kpos: Vector2 = _shop_keeper.get("pos", Vector2.INF)
		if me.dead or me.position.distance_to(kpos) > float(_shop_keeper.get("radius", 24.0)) + 60.0:
			_shop_open = false
		else:
			_shop_menu_input(me)
	if not _menu_open and not _shop_open and not me.dead and Input.is_action_just_pressed("interact") and _near_shrine(me.position):
		_menu_open = true
		_menu_row = 0
		_menu_partner = 0
		_menu_give = 0
		_menu_get = 0
	if _menu_open:
		if me.dead or not _near_shrine(me.position):
			_menu_open = false
		else:
			_menu_input(me)
	if _shop_open:
		_rebuild_shop_lines(me)
		hud.set_shrine_menu(true, _shop_lines)
	else:
		_rebuild_menu_lines(me)
		hud.set_shrine_menu(_menu_open, _menu_lines)
	hud.set_prompt(_make_prompt(me))
	if me.dead:
		hud.set_tool("")
	else:
		hud.set_tool("Q cycle  ·  F use  ·  E interact")

func _menu_input(me: Player) -> void:
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("pause"):
		_menu_open = false
		return
	var others := _other_members(me)
	if others.is_empty():
		return
	if Input.is_action_just_pressed("move_up"):
		_menu_row = wrapi(_menu_row - 1, 0, 3)
	if Input.is_action_just_pressed("move_down"):
		_menu_row = wrapi(_menu_row + 1, 0, 3)
	_menu_partner = clampi(_menu_partner, 0, others.size() - 1)
	var partner: Player = others[_menu_partner]
	var left := Input.is_action_just_pressed("move_left")
	var right := Input.is_action_just_pressed("move_right")
	match _menu_row:
		0:
			if left:
				_menu_partner = wrapi(_menu_partner - 1, 0, others.size())
			if right:
				_menu_partner = wrapi(_menu_partner + 1, 0, others.size())
		1:
			if not me.tools.is_empty():
				if left:
					_menu_give = wrapi(_menu_give - 1, 0, me.tools.size())
				if right:
					_menu_give = wrapi(_menu_give + 1, 0, me.tools.size())
		2:
			if not partner.tools.is_empty():
				if left:
					_menu_get = wrapi(_menu_get - 1, 0, partner.tools.size())
				if right:
					_menu_get = wrapi(_menu_get + 1, 0, partner.tools.size())
	_menu_give = clampi(_menu_give, 0, maxi(0, me.tools.size() - 1))
	_menu_get = clampi(_menu_get, 0, maxi(0, partner.tools.size() - 1))
	if Input.is_action_just_pressed("attack"):
		if not me.tools.is_empty() and not partner.tools.is_empty():
			var give: String = me.tools[_menu_give]
			var get: String = partner.tools[_menu_get]
			if client_mode:
				Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false,
					"swap": {"to": partner.peer_id, "give": give, "get": get}})
			else:
				_try_swap(me.peer_id, {"to": partner.peer_id, "give": give, "get": get})

## Any keeper NPC (shop != "") within their talk radius of pos, else {}.
func _near_any_keeper(pos: Vector2) -> Dictionary:
	for nname in npcs:
		var npc: Dictionary = npcs[nname]
		if str(npc.get("shop", "")) != "" and pos.distance_to(npc.pos as Vector2) <= float(npc.get("radius", 24.0)):
			return npc
	return {}


func _shop_item_owned(item: String) -> bool:
	match item:
		"sword2": return sword_tier >= 2
		"sword3": return sword_tier >= 3
		"leather": return armor_tier >= 1
		"chain": return armor_tier >= 2
		"shield": return shield_tier >= 1
	return false


func _shop_menu_input(me: Player) -> void:
	var defs: Array = SHOP_DEFS.get(_shop_id, [])
	if Input.is_action_just_pressed("pause"):
		_shop_open = false
		return
	if defs.is_empty():
		_shop_open = false
		return
	if Input.is_action_just_pressed("move_up"):
		_shop_sel = wrapi(_shop_sel - 1, 0, defs.size())
	if Input.is_action_just_pressed("move_down"):
		_shop_sel = wrapi(_shop_sel + 1, 0, defs.size())
	_shop_sel = clampi(_shop_sel, 0, defs.size() - 1)
	if Input.is_action_just_pressed("attack"):
		var item := str((defs[_shop_sel] as Dictionary).get("id", ""))
		if not _shop_item_owned(item):
			if client_mode:
				Net.send_intent({"m": [0.0, 0.0], "a": false, "i": false,
					"shop": {"shop": _shop_id, "item": item}})
			else:
				_host_shop_buy(me.peer_id, _shop_id, item)


func _rebuild_shop_lines(_me: Player) -> void:
	_shop_lines.clear()
	if not _shop_open:
		return
	var defs: Array = SHOP_DEFS.get(_shop_id, [])
	_shop_lines.append("%s — embers: %d" % [str(_shop_keeper.get("name", "SHOP")), points])
	if _shop_id == "weapon-shop":
		_shop_lines[0] += " · stock %d arrows / %d bombs" % [ammo_arrows, ammo_bombs]
	for i in defs.size():
		var d: Dictionary = defs[i]
		var item := str(d.get("id", ""))
		var cur := ">" if i == _shop_sel else " "
		var disp_price := _repair_cost() if item == "repair" else int(d.get("price", 0))
		if _shop_item_owned(item):
			_shop_lines.append("%s %s — owned (%d)" % [cur, str(d.get("name", item)), disp_price])
		else:
			_shop_lines.append("%s %s — %d embers" % [cur, str(d.get("name", item)), disp_price])
	var sel_price := 0
	if not defs.is_empty() and _shop_sel < defs.size():
		var sel_d: Dictionary = defs[_shop_sel]
		sel_price = _repair_cost() if str(sel_d.get("id", "")) == "repair" else int(sel_d.get("price", 0))
	var rcost := Balance.revive_cost(revives_done)
	if sel_price > 0 and points - sel_price < rcost:
		_shop_lines.append("Warning: a revive costs %d embers" % rcost)
	if _shop_lines.size() < 7:
		_shop_lines.append("W/S select · Attack buy · Esc leave")


func _rebuild_menu_lines(me: Player) -> void:
	_menu_lines.clear()
	if not _menu_open:
		return
	var others := _other_members(me)
	_menu_lines.append("SHRINE — swap tools with a teammate")
	if others.is_empty():
		_menu_lines.append("Nobody else is here to swap with.")
		_menu_lines.append("")
		_menu_lines.append("Interact = close")
		return
	_menu_partner = clampi(_menu_partner, 0, others.size() - 1)
	_menu_give = clampi(_menu_give, 0, maxi(0, me.tools.size() - 1))
	var partner: Player = others[_menu_partner]
	_menu_get = clampi(_menu_get, 0, maxi(0, partner.tools.size() - 1))
	var give_t: String = me.tools[_menu_give] if not me.tools.is_empty() else "-"
	var get_t: String = partner.tools[_menu_get] if not partner.tools.is_empty() else "-"
	_menu_lines.append("%s Partner :  %s" % [">" if _menu_row == 0 else " ", partner.display_name])
	_menu_lines.append("%s You give:  %s" % [">" if _menu_row == 1 else " ", give_t])
	_menu_lines.append("%s You get :  %s" % [">" if _menu_row == 2 else " ", get_t])
	_menu_lines.append("Up/Down row · Left/Right choose · Attack swap · Interact close")

func _make_prompt(me: Player) -> String:
	if _menu_open:
		return ""
	if me.dead:
		return "You are down — a teammate holds E next to you to revive · Attack pings"
	var cost := Balance.revive_cost(revives_done)
	var radius := Config.num("player", "revive_radius", 28.0)
	for pid in players:
		var g: Player = players[pid]
		if g == me or not g.dead:
			continue
		if g.position.distance_to(me.position) <= radius:
			if points >= cost:
				return "Hold E to revive %s — %d embers (%d%%)" % [g.display_name, cost, roundi(g.revive_progress * 100.0)]
			return "Need %d embers to revive %s (party has %d)" % [cost, g.display_name, points]
	if _near_shrine(me.position):
		return "Press E at the shrine to swap tools"
	var kg := _nearest_key_gate(me.position, KEY_GATE_USE)
	if kg != null:
		if keys > 0:
			return "Press E — or select the Key (Q) and use it (F) — to unlock"
		return "Locked gate — the party needs a key"
	var ir := Config.num("touch", "interact_radius", 24.0)
	for dv in doors:
		var d: Dictionary = dv
		if bool(d.get("interact", false)) and me.position.distance_to(d.pos as Vector2) <= ir:
			return "Press E to enter"
	for nname in npcs:
		if me.position.distance_to(npcs[nname].pos as Vector2) <= float(npcs[nname].get("radius", ir)):
			if str(npcs[nname].get("shop", "")) != "":
				return "Press E to shop with %s" % str(npcs[nname].name)
			return "Press E to talk to %s" % str(npcs[nname].name)
	var vil2_best: Villager = null
	var vil2_best_d := 26.0
	for v_v in villagers:
		var vil2_c: Villager = v_v
		var vd2 := me.position.distance_to(vil2_c.position)
		if vd2 <= vil2_best_d:
			vil2_best_d = vd2
			vil2_best = vil2_c
	if vil2_best != null:
		var vil2: Villager = vil2_best
		match vil2.kind:
			"priest":
				return "Press E for a blessing (3 embers)"
			"dog":
				return "Press E to pet the dog"
		if vil2.kind == "homeless" and _cutscene_stage == 2 and not _quest02_started:
			return "Press E to talk to %s (!)" % vil2.display_name
		return "Press E to talk to %s" % vil2.display_name
	for cname in chests:
		var ch: Chest = chests[cname]
		if not ch.is_open and me.position.distance_to(ch.position) <= ir:
			return "Press E to open the chest"
	for gname in cages:
		var cg: Cage = cages[gname]
		if not cg.is_open and me.position.distance_to(cg.position) <= ir:
			return "Press E to open the cage"
	return ""

# ── per-frame ──────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if client_mode:
		_client_input()
		_refresh_hud()
		return
	if _paused:
		return
	_host_tick(delta)

func _process(delta: float) -> void:
	_proj_time += delta
	_step_glows()
	if client_mode:
		_step_fx(delta)
	var typing := Core.input_blocked()
	if Input.is_action_just_pressed("toggle_mute") and not typing:
		var now_muted := Audio.toggle_mute()
		if hud != null:
			hud.toast("Sound off (press M to unmute)" if now_muted else "Sound on")
	if _cutscene_active:
		_cutscene_step(delta)
		# No skipping: the cutscene always plays through (Jason, 2026-12-27).
	if not get_tree().paused:
		_local_menu_and_prompt()
		if hud != null and hud.is_victory_visible() and not typing:
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("attack"):
				hud.hide_victory()
	if not client_mode:
		if typing:
			return
		if _paused:
			if Input.is_action_just_pressed("pause"):
				_toggle_pause()
			return
		if not _menu_open and Input.is_action_just_pressed("pause"):
			if Net.roster.size() <= 1 and not Net.dedicated:
				_toggle_pause()
			else:
				hud.toast("can't pause while others are connected")
	if camera != null:
		camera.position = _camera_target()
	_update_parallax()

func _camera_target() -> Vector2:
	var me: Player = players.get(Net.local_peer_id)
	if me != null:
		return me.position
	if players.size() > 0:
		var sum := Vector2.ZERO
		for pid in players:
			sum += (players[pid] as Player).position
		return sum / float(players.size())
	if room != null:
		return room.size_px * 0.5
	return Vector2.ZERO

## Scroll each parallax sprite opposite to the camera by `factor` so the
## background drifts slowly while gameplay stays sharp. Also re-anchors the
## sprite to the camera's top-left so a small tile covers the whole room.
func _update_parallax() -> void:
	if camera == null or room == null:
		return
	var p := camera.position
	var vis := _visible_world_size()
	var vis_w := vis.x
	var vis_h := vis.y
	for entry in room.parallax_nodes:
		var sprite: Sprite2D = entry.node
		var factor: float = entry.factor
		# anchor sprite to camera (so a small tile covers the visible area)
		sprite.position = Vector2(p.x - vis_w * 0.5 + (p.x - vis_w * 0.5) * -(1.0 - factor),
		                          p.y - vis_h * 0.5 + (p.y - vis_h * 0.5) * -(1.0 - factor))

func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	# Show the themed pause panel (CanvasLayer above the game + HUD).
	# The chat-strip modal is suppressed while paused so the user gets a
	# proper menu instead of a one-line text in the chat strip.
	if pause_panel != null and is_instance_valid(pause_panel):
		if _paused:
			var a := get_node_or_null("/root/Audio")
			pause_panel.show_panel(a.is_muted() if a != null else false)
			pause_panel.resume_pressed.connect(_on_pause_resume, CONNECT_ONE_SHOT)
			pause_panel.mute_pressed.connect(_on_pause_mute, CONNECT_ONE_SHOT)
			pause_panel.leave_pressed.connect(_on_pause_leave, CONNECT_ONE_SHOT)
		else:
			pause_panel.hide_panel()
	if hud != null:
		# Hide the chat-strip modal entirely while the pause panel is showing.
		hud.set_paused(_paused)

func _on_pause_resume() -> void:
	if _paused:
		_toggle_pause()

func _on_pause_mute(muted_now: bool) -> void:
	var a := get_node_or_null("/root/Audio")
	if a != null:
		a.set_muted(muted_now)
	if hud != null:
		hud.toast("Sound off (press M to unmute)" if muted_now else "Sound on")

func _on_pause_leave() -> void:
	Core.return_to_boot("You left the game.")
