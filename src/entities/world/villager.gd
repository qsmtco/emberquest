class_name Villager
extends Node2D
## M15: a Cinderville villager. Host-simulated wander/patrol/chase/spar
## behaviours (step_host driven by GameWorld); clients render replicas
## fed by packed snapshot positions and lerp in _physics_process.
## Cast-sheet walk animation sliced by CastSheets, feet-anchored.

var vid: String = ""
var kind: String = ""
var display_name: String = ""
var dialogue_id: String = ""
var mode: String = "wander"  # wander | patrol | chase | spar | sit
var anchor: Vector2 = Vector2.ZERO
var wander_r: float = 60.0
var speed: float = 26.0
var waypoints: Array = []
var is_simulated: bool = true

var facing: int = 0
var moving: bool = false
var target: Vector2 = Vector2.ZERO
var has_target: bool = false
var follow_pos: Vector2 = Vector2.INF
var follow_t: float = 0.0

var _sprite: Sprite2D
var _label: Label
var _base_label: String = ""
var _frames: Array = []
var _scale: float = 0.15
var _feet_rows: Array = [230.0, 234.0, 228.0, 226.0]
var _walk_t: float = 0.0
var _t: float = 0.0
var _idle_t: float = 0.0
var _wp_i: int = 0
var _orbit_a: float = 0.0
var _chase_run_t: float = 0.0
var _chase_paused: bool = false
var _spar_t: float = 0.0
var _spar_role: int = 0
var _pose_col: int = 0
var _emote_t: float = 0.0
var _net_target: Vector2 = Vector2.ZERO
var _net_moving: bool = false
var _prev_pos: Vector2 = Vector2.ZERO

const FEET_DOG := [222.0, 232.0, 212.0, 206.0]
const FEET_BIG := [232.0, 236.0, 224.0, 216.0]


func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)
	_label = Label.new()
	_label.position = Vector2(-40, -48)
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_color_override("font_color", Color("#e8dfc8"))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 3)
	_label.visible = false  # name tags off; quest marker still shows
	add_child(_label)
	_t = randf() * 10.0
	_idle_t = randf_range(0.5, 2.5)


func setup(cfg: Dictionary) -> void:
	vid = str(cfg.get("name", ""))
	kind = str(cfg.get("kind", ""))
	display_name = str(cfg.get("display", vid.capitalize()))
	dialogue_id = str(cfg.get("dialogue", ""))
	mode = str(cfg.get("mode", "wander"))
	anchor = cfg.get("anchor", Vector2.ZERO) as Vector2
	wander_r = float(cfg.get("wander_r", 60.0))
	speed = float(cfg.get("speed", 26.0))
	waypoints = cfg.get("waypoints", []) as Array
	_scale = float(cfg.get("scale", 0.15))
	if kind == "dog":
		_feet_rows = FEET_DOG.duplicate()
	_frames = CastSheets.frames_for(str(cfg.get("sheet", "res://assets/sprites/cast/elder.png")))
	_base_label = display_name
	_label.text = display_name
	if mode == "chase":
		_orbit_a = float(cfg.get("orbit_a", 0.0))
		_chase_run_t = randf_range(1.5, 3.0)
	if mode == "spar":
		_spar_role = 1 if vid.ends_with("2") else 0
	position = anchor
	_net_target = anchor
	_prev_pos = anchor


func set_marker(on: bool) -> void:
	_label.text = "(!)"
	_label.visible = on


func pet() -> void:
	_emote_t = 0.5


## Client replica feed: packed snapshot position + moving bit.
func net_apply_data(pos: Vector2, was_moving: bool) -> void:
	_net_target = pos
	_net_moving = was_moving


func pack_pos() -> int:
	var x10 := clampi(int(round(position.x * 10.0)), 0, 8191)
	var y10 := clampi(int(round(position.y * 10.0)), 0, 8191)
	return (x10 << 14) | (y10 << 1) | (1 if moving else 0)


static func unpack_pos(packed: int) -> Array:
	return [Vector2(float((packed >> 14) & 8191) / 10.0, float((packed >> 1) & 8191) / 10.0), (packed & 1) == 1]


func _physics_process(delta: float) -> void:
	_t += delta
	if _emote_t > 0.0:
		_emote_t -= delta
	if not is_simulated:
		var d := _net_target - position
		if d.length() > 1.0:
			position = position.move_toward(_net_target, 120.0 * delta)
	var moved := position - _prev_pos
	_prev_pos = position
	if moved.length() > 0.3:
		facing = Player.facing_from_move(moved)
		_walk_t += delta
		moving = true
	elif not is_simulated:
		moving = _net_moving and position.distance_to(_net_target) > 2.0
	else:
		moving = false
	var col := 0
	if mode == "spar" and _pose_col > 0:
		col = _pose_col
	elif moving:
		col = int(_walk_t * 6.0) % 4
	var row := CastSheets.row_for_facing(facing)
	var feet := float(_feet_rows[mini(row, _feet_rows.size() - 1)])
	CastSheets.draw(_sprite, _frames, row, col, feet, _scale)
	if _emote_t > 0.0:
		var hop := sin(clampf(_emote_t / 0.5, 0.0, 1.0) * PI) * 8.0
		_sprite.offset.y -= hop / maxf(_scale, 0.01)


func _nearest_player(player_positions: Array) -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	for pv in player_positions:
		var pp := pv as Vector2
		var d := position.distance_to(pp)
		if d < best_d:
			best_d = d
			best = pp
	return best


func _move_toward(tgt: Vector2, delta: float, blocked: Callable) -> bool:
	var to := tgt - position
	var dist := to.length()
	if dist < 4.0:
		return true
	var step := to.normalized() * minf(speed * delta, dist)
	var cand := position + step
	if not bool(blocked.call(cand)):
		position = cand
		return false
	if not bool(blocked.call(position + Vector2(step.x, 0))):
		position += Vector2(step.x, 0)
		return false
	if not bool(blocked.call(position + Vector2(0, step.y))):
		position += Vector2(0, step.y)
		return false
	return false


## Host simulation step. extras: {"kids": Array of Vector2, "opponent": Vector2}.
func step_host(delta: float, player_positions: Array, blocked: Callable, extras: Dictionary) -> void:
	if follow_t > 0.0:
		follow_t -= delta
		if _move_toward(follow_pos, delta, blocked):
			follow_t = 0.0
		return
	var near_p := _nearest_player(player_positions)
	var near_d := position.distance_to(near_p) if near_p != Vector2.INF else INF
	match mode:
		"patrol":
			if _idle_t > 0.0:
				_idle_t -= delta
			elif not waypoints.is_empty():
				if _move_toward(waypoints[_wp_i % waypoints.size()] as Vector2, delta, blocked):
					_wp_i += 1
					_idle_t = 0.8
		"chase":
			_chase_run_t -= delta
			if _chase_run_t <= 0.0:
				_chase_paused = not _chase_paused
				_chase_run_t = randf_range(0.7, 1.4) if _chase_paused else randf_range(2.2, 3.5)
			if not _chase_paused:
				_orbit_a += (speed / 78.0) * delta
				var tgt := anchor + Vector2(cos(_orbit_a), sin(_orbit_a)) * 78.0
				_move_toward(tgt, delta, blocked)
		"spar":
			var opp: Vector2 = extras.get("opponent", anchor)
			if opp != Vector2.INF and opp != anchor:
				facing = Player.facing_from_move(opp - position)
			_spar_t += delta
			var cycle := fmod(_spar_t, 2.8)
			var my_phase := (int(_spar_t / 2.8) % 2) == _spar_role
			_pose_col = 1 if (my_phase and cycle < 0.45) else 0
			position = anchor + Vector2(0, sin(_t * 2.2 + float(_spar_role)) * 1.5)
		"sit":
			if near_d < 60.0:
				facing = Player.facing_from_move(near_p - position)
		"dog":
			_step_wander(delta, blocked, extras)
		_:
			# wander (default) and anything else: stop + face heroes nearby
			if near_d < 36.0 and not has_target:
				facing = Player.facing_from_move(near_p - position)
			else:
				_step_wander(delta, blocked, extras)


func _step_wander(delta: float, blocked: Callable, extras: Dictionary) -> void:
	if kind == "dog":
		var kids: Array = extras.get("kids", [])
		for kv in kids:
			var kp := kv as Vector2
			if position.distance_to(kp) < 120.0 and randf() < 0.4:
				follow_pos = kp + Vector2(16, 10)
				follow_t = 2.0
				_move_toward(follow_pos, delta, blocked)
				return
	if _idle_t > 0.0:
		_idle_t -= delta
		has_target = false
		return
	if not has_target:
		for attempt in 6:
			var cand := anchor + Vector2(randf_range(-wander_r, wander_r), randf_range(-wander_r, wander_r))
			if not bool(blocked.call(cand)):
				target = cand
				has_target = true
				break
	if has_target and _move_toward(target, delta, blocked):
		has_target = false
		_idle_t = randf_range(1.0, 3.0)
