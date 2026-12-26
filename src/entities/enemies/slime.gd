class_name Slime
extends CharacterBody2D
## Core enemy (slime / skeleton / pig). Stats + texture come from
## config.json → enemies[kind]. Host simulates it (step() called by
## GameWorld); clients hold replicas fed by snapshots.

const TEX := {
	"core:slime": "res://assets/sprites/enemies/slime.png",
	"core:skeleton": "res://assets/sprites/enemies/skeleton.png",
	"core:pig": "res://assets/sprites/enemies/pig.png",
}

var eid: int = 0
var kind: String = "core:slime"
var max_hp: int = 1
var hp: int = 1
var is_simulated: bool = true
var dead: bool = false
var net_target: Vector2 = Vector2.ZERO

var _stats: Dictionary = {}
var _dir: Vector2 = Vector2.ZERO
var _think: float = 0.0
var _anim: float = 0.0

var _sprite: Sprite2D

func _init() -> void:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 10)
	shape.shape = rect
	shape.position = Vector2(0, -5)
	add_child(shape)

	_sprite = Sprite2D.new()
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.position = Vector2(0, -14)
	add_child(_sprite)

	_think = randf_range(0.3, 1.0)
	_apply_kind()

## Call after setting `kind`.
func setup_kind(k: String) -> void:
	kind = k
	_apply_kind()

func _apply_kind() -> void:
	var sec := Config.section("enemies")
	var s: Variant = sec.get(kind, null)
	_stats = s if typeof(s) == TYPE_DICTIONARY else {}
	_sprite.texture = load(str(TEX.get(kind, TEX["core:slime"]))) as Texture2D
	_sprite.frame = 0

func base_hp() -> int:
	return int(_stats.get("hp", 1))

func damage() -> int:
	return int(_stats.get("damage", 1))

func drop() -> String:
	return str(_stats.get("drop", ""))

func points_kind() -> String:
	return str(_stats.get("points", "slime"))

## Host: advance AI + movement one physics step. `targets` = alive players.
func step(delta: float, targets: Array) -> void:
	if dead or not is_simulated:
		return
	var chase_radius := float(_stats.get("chase_radius", 110.0))
	var speed := float(_stats.get("speed", 30.0))
	var hop := float(_stats.get("hop_speed", 54.0))
	var chase_speed := hop if hop > 0.0 else speed
	_think -= delta
	var target: Player = _nearest(targets)
	var chasing := chase_radius > 0.0 and target != null and position.distance_to(target.position) <= chase_radius
	if chasing:
		_dir = (target.position - position).normalized()
	elif _think <= 0.0:
		_think = randf_range(0.7, 1.6)
		if randf() < 0.5:
			var a := randf() * TAU
			_dir = Vector2(cos(a), sin(a)) * 0.5
		else:
			_dir = Vector2.ZERO
	velocity = _dir * (chase_speed if chasing else speed)
	move_and_slide()
	_anim += delta
	_sprite.frame = (int(_anim * 6.0) % 2) if (_dir.length() > 0.05 or chasing) else 0

func _nearest(targets: Array) -> Player:
	var best: Player = null
	var best_d := INF
	for p_v in targets:
		var p: Player = p_v
		if p == null or p.dead:
			continue
		var d := position.distance_to(p.position)
		if d < best_d:
			best_d = d
			best = p
	return best

## Host: damage. Returns true when the enemy died.
func take_hit(amount: int) -> bool:
	if dead:
		return false
	hp -= amount
	if hp <= 0:
		hp = 0
		dead = true
		hide()
		return true
	return false

func net_apply(d: Dictionary) -> void:
	net_target = Vector2(float(d.get("x", position.x)), float(d.get("y", position.y)))
	if position.distance_to(net_target) > 64.0:
		position = net_target
	hp = int(d.get("hp", hp))
	dead = bool(d.get("dead", dead))
	visible = not dead
	var k := str(d.get("k", kind))
	if _sprite.texture == null or k != kind:
		kind = k
		_apply_kind()

func _process(delta: float) -> void:
	if not is_simulated:
		position = position.lerp(net_target, minf(1.0, Config.num("net", "interp_rate", 14.0) * delta))
