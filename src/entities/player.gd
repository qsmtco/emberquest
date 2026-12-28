class_name Player
extends CharacterBody2D
## One hero. On the host it is simulated (reads intent_move / intent_attack /
## intent_interact and runs the rules); on clients it is a replica fed by
## snapshots. Dead players become ghosts: they drift around, can ping, take no
## damage, and are revived in place when a living teammate holds interact
## next to them (the host charges the party's shared points).

const SPEED := 92.0
const ATTACK_TIME := 0.18
const ATTACK_COOLDOWN := 0.34
const ATTACK_REACH := 22.0
const ATTACK_HIT_RADIUS := 22.0
const PING_FPS := 30.0

# M10 cast sheets: 1024x1024, 4x4 cells of 256 (rows down/up/left/right).
# Sliced in-engine via CastSheets; figures ~200 cell px tall at scale
# 0.16 render ~32 world px — the legacy hero frame height.
const CAST_TEX_SLOT := "res://assets/sprites/cast/hero-%s.png"
const CAST_COLORS: Array[String] = ["green", "red", "blue", "purple"]
const CAST_FEET := 228.0
const CAST_SCALE := 0.16
const PING_TEX := "res://assets/sprites/world/ping.png"
const LIGHT_TEX := "res://assets/sprites/fx/light.png"

var peer_id: int = 0
var slot: int = 0
var display_name: String = "Hero"
var color: Color = Color.WHITE
var max_hp: int = 3
var hp: int = 3
var facing: int = 0            # 0 down, 1 left, 2 right, 3 up
var state: String = "idle"     # idle | walk | attack  (dead players: "ghost")
var attack_t: float = 0.0
var attack_cd: float = 0.0
var invuln: float = 0.0
var dead: bool = false
var is_simulated: bool = true
var intent_move: Vector2 = Vector2.ZERO
var intent_attack: bool = false    # edge: consumed on the next physics frame
var intent_interact: bool = false  # held state
var intent_use: bool = false          # edge: use the active tool
var intent_cycle: bool = false        # edge: cycle the active tool
var intent_interact_edge: bool = false  # edge: tap interact (talk / open)
var tools: Array[String] = []
var active_tool: String = ""
## Host-set: true while the party holds a key, so "key" joins the Q cycle.
var key_available: bool = false
var revive_progress: float = 0.0   # 0..1 while a teammate revives this ghost
var ping_t: float = 0.0            # seconds left on this ghost's ping marker
var spawn_point: Vector2 = Vector2.ZERO
var walk_t: float = 0.0
var net_target: Vector2 = Vector2.ZERO  # replica interpolation target

var _sprite: Sprite2D
var _cast_frames: Array = []
var _label: Label
var _ping: Sprite2D
var _light: PointLight2D

signal died(player: Player)
signal swung(player: Player, facing: int)
signal pinged(player: Player)

static func facing_from_move(mv: Vector2) -> int:
	if absf(mv.x) > absf(mv.y):
		return 2 if mv.x > 0.0 else 1
	return 0 if mv.y > 0.0 else 3

static func facing_to_vec(f: int) -> Vector2:
	match f:
		1: return Vector2.LEFT
		2: return Vector2.RIGHT
		3: return Vector2.UP
		_: return Vector2.DOWN

func _init() -> void:
	# Players live on their own layer (2) and only collide with world bodies
	# (layer 1): heroes never block each other — two overlapping players would
	# otherwise be push-launched by CharacterBody2D depenetration.
	collision_layer = 2
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	add_child(shape)

	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)

	_label = Label.new()
	_label.name = "NameTag"
	_label.position = Vector2(-40, -48)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 8)
	_label.visible = false  # no floating name tags
	add_child(_label)

	_ping = Sprite2D.new()
	_ping.texture = load(PING_TEX) as Texture2D
	_ping.position = Vector2(0, -52)
	_ping.visible = false
	add_child(_ping)

	_light = PointLight2D.new()
	_light.texture = load(LIGHT_TEX) as Texture2D
	_light.texture_scale = 2.4
	_light.energy = 1.25
	_light.position = Vector2(0, -14)
	_light.visible = false
	add_child(_light)

func setup(p_peer_id: int, p_slot: int, p_name: String, p_color: Color) -> void:
	peer_id = p_peer_id
	slot = p_slot
	color = p_color
	set_display_name(p_name)
	apply_hero_sheet()
	update_visual()

## Each slot has its own recoloured cast sheet (green / red / blue /
## purple); frames are sliced by CastSheets and drawn in update_visual.
func apply_hero_sheet() -> void:
	if _sprite == null:
		return
	var p := CAST_TEX_SLOT % CAST_COLORS[slot % CAST_COLORS.size()]
	if ResourceLoader.exists(p):
		_cast_frames = CastSheets.frames_for(p)

func set_display_name(n: String) -> void:
	display_name = n
	if _label != null:
		_label.text = n

## Advance the active tool through this player's tools + the party key while
## one is held ("" = sword only).
func cycle_tool() -> void:
	var list := _cycle_list()
	if list.is_empty():
		active_tool = ""
		return
	var i := list.find(active_tool)
	active_tool = str(list[(i + 1) % list.size()]) if i >= 0 else str(list[0])

## Tools the player can select: the assigned toolkit, then "key" when the
## party holds one (keys are a party resource, everyone may select/use it).
func _cycle_list() -> Array:
	var list: Array = []
	for t in tools:
		list.append(t)
	if key_available:
		list.append("key")
	return list

## Host: keep the active tool valid after a (re)assignment of the toolkit or
## after the party's last key is used.
func fix_active_tool() -> void:
	var list := _cycle_list()
	if active_tool != "" and not (active_tool in list):
		active_tool = ""
	if active_tool == "" and not list.is_empty():
		active_tool = str(list[0])

## Lantern light (dark rooms) — purely visual, both host and clients.
func set_lantern_light(on: bool) -> void:
	if _light != null:
		_light.visible = on

## Runtime audio lookup (the Audio autoload identifier is not resolvable when
## this script is compiled from a -s tool script before autoloads exist).
var _audio_cache: Node = null

func _play_sfx(sfx_name: String) -> void:
	if _audio_cache == null:
		_audio_cache = get_node_or_null("/root/Audio")
	if _audio_cache != null:
		_audio_cache.play_sfx(sfx_name)

func age_timers(delta: float) -> void:
	if attack_cd > 0.0:
		attack_cd = maxf(0.0, attack_cd - delta)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if ping_t > 0.0:
		ping_t = maxf(0.0, ping_t - delta)

func _physics_process(delta: float) -> void:
	age_timers(delta)

	if dead:
		_process_ghost(delta)
		return

	if attack_t > 0.0:
		attack_t -= delta
		if attack_t <= 0.0:
			state = "idle"

	# Replicas on clients: smooth toward the last snapshot position.
	if not is_simulated:
		position = position.lerp(net_target, minf(1.0, Config.num("net", "interp_rate", 14.0) * delta))
		update_visual()
		return

	if intent_attack:
		intent_attack = false
		if attack_cd <= 0.0 and attack_t <= 0.0:
			_start_attack()
	var mv := intent_move
	var in_attack := attack_t > 0.0
	velocity = mv * (SPEED * (0.4 if in_attack else 1.0))
	if mv.length() > 0.05:
		facing = facing_from_move(mv)
	move_and_slide()
	walk_t += delta
	if state != "attack":
		state = "walk" if mv.length() > 0.05 else "idle"
	update_visual()

func _process_ghost(_delta: float) -> void:
	state = "ghost"
	if is_simulated:
		var gmv := intent_move
		var speed := SPEED * Config.num("player", "ghost_speed_mult", 0.7)
		velocity = gmv * speed
		if gmv.length() > 0.05:
			facing = facing_from_move(gmv)
		move_and_slide()
		if intent_attack:
			intent_attack = false
			ping_t = Config.num("player", "ping_frames", 90.0) / PING_FPS
			pinged.emit(self)
	else:
		position = position.lerp(net_target, minf(1.0, 14.0 * _delta))
	update_visual()

func _start_attack() -> void:
	attack_t = ATTACK_TIME
	attack_cd = ATTACK_COOLDOWN
	state = "attack"
	velocity = Vector2.ZERO
	if is_simulated:
		_play_sfx("swing")
	swung.emit(self, facing)

## Sword hit test helper (host): returns true if a point is inside the swing.
func swing_hits(point: Vector2) -> bool:
	var centre := position + facing_to_vec(facing) * ATTACK_REACH
	return centre.distance_to(point) <= ATTACK_HIT_RADIUS

func take_damage(amount: int) -> bool:
	if dead or invuln > 0.0 or not is_simulated:
		return false
	hp = maxi(0, hp - amount)
	invuln = Config.num("player", "invuln_time", 1.0)
	_play_sfx("hurt")
	if hp == 0:
		_play_sfx("death")
		dead = true
		state = "ghost"
		attack_t = 0.0
		revive_progress = 0.0
		velocity = Vector2.ZERO
		died.emit(self)
	return true

## Host: bring the ghost back in place (paid for by GameWorld).
func revive() -> void:
	dead = false
	hp = max_hp
	invuln = Config.num("player", "revive_invuln", 2.0)
	state = "idle"
	attack_t = 0.0
	attack_cd = 0.0
	revive_progress = 0.0
	velocity = Vector2.ZERO

func update_visual() -> void:
	if _sprite == null:
		return
	var col := 0
	if state == "attack" or attack_t > 0.0:
		col = 1  # cast sheets have no attack row; mid-stride frame reads as the lunge
	elif state == "walk" and not dead:
		col = int(walk_t * 6.0) % 4
	if not _cast_frames.is_empty():
		CastSheets.draw(_sprite, _cast_frames, CastSheets.row_for_facing(facing), col, CAST_FEET, CAST_SCALE)
	# the hero sheets are pre-coloured per slot — no modulate tint
	var mod := Color(1, 1, 1, 1)
	if dead:
		mod.a = 0.4
	elif invuln > 0.0 and int(invuln * 14.0) % 2 == 0:
		mod = Color(1, 1, 1, 0.75)
	_sprite.modulate = mod
	_ping.visible = dead and ping_t > 0.0
	if _label != null:
		_label.modulate = Color(1, 1, 1, 0.45 if dead else 1.0)

## Host -> client state packet.
func snapshot() -> Dictionary:
	return {
		"p": peer_id, "x": position.x, "y": position.y, "d": facing,
		"s": state, "hp": hp, "mhp": max_hp, "dead": dead,
		"t": tools.duplicate(), "rv": snappedf(revive_progress, 0.01),
		"pg": snappedf(ping_t, 0.1),
	}

## Client replica: apply an authoritative packet.
func net_apply(d: Dictionary) -> void:
	net_target = Vector2(float(d.get("x", position.x)), float(d.get("y", position.y)))
	if position.distance_to(net_target) > 64.0:
		position = net_target  # hard snap after a revive/teleport
	facing = int(d.get("d", facing))
	state = str(d.get("s", state))
	hp = int(d.get("hp", hp))
	max_hp = int(d.get("mhp", max_hp))
	dead = bool(d.get("dead", dead))
	revive_progress = float(d.get("rv", revive_progress))
	ping_t = float(d.get("pg", ping_t))
	active_tool = str(d.get("at", active_tool))
	var t_v: Variant = d.get("t", null)
	if typeof(t_v) == TYPE_ARRAY:
		tools.clear()
		for x in (t_v as Array):
			tools.append(str(x))
