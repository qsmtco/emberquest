class_name Slime
extends CharacterBody2D
## Core slime enemy. Host simulates it (step() called by GameWorld); clients
## hold replicas fed by snapshots.

const SPEED := 30.0
const HOP_SPEED := 54.0
const CHASE_RADIUS := 110.0
const FLEE_TIME_MIN := 0.7
const FLEE_TIME_MAX := 1.6
const SLIME_TEX := "res://assets/sprites/enemies/slime.png"

var eid: int = 0
var kind: String = "core:slime"
var max_hp: int = 1
var hp: int = 1
var is_simulated: bool = true
var dead: bool = false
var net_target: Vector2 = Vector2.ZERO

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
	_sprite.texture = load(SLIME_TEX) as Texture2D
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.position = Vector2(0, -14)
	add_child(_sprite)

	_think = randf_range(0.3, 1.0)

## Host: advance AI + movement one physics step. `targets` = alive players.
func step(delta: float, targets: Array) -> void:
	if dead or not is_simulated:
		return
	_think -= delta
	var target: Player = _nearest(targets)
	var chasing := target != null and position.distance_to(target.position) <= CHASE_RADIUS
	if chasing:
		_dir = (target.position - position).normalized()
	elif _think <= 0.0:
		_think = randf_range(FLEE_TIME_MIN, FLEE_TIME_MAX)
		var a := randf() * TAU
		_dir = Vector2(cos(a), sin(a)) * (0.5 if randf() < 0.5 else 0.0)
	velocity = _dir * (HOP_SPEED if chasing else SPEED)
	move_and_slide()
	_anim += delta
	_sprite.frame = (int(_anim * 6.0) % 2) if chasing else 0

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

## Host: damage. Returns true when the slime died.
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

func snapshot() -> Dictionary:
	return {"e": eid, "k": kind, "x": position.x, "y": position.y, "hp": hp, "dead": dead}

func net_apply(d: Dictionary) -> void:
	net_target = Vector2(float(d.get("x", position.x)), float(d.get("y", position.y)))
	if position.distance_to(net_target) > 64.0:
		position = net_target
	hp = int(d.get("hp", hp))
	visible = not bool(d.get("dead", dead))

func _process(delta: float) -> void:
	if not is_simulated:
		position = position.lerp(net_target, minf(1.0, 14.0 * delta))
