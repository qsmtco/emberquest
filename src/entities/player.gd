class_name Player
extends CharacterBody2D
## One hero. On the host it is simulated (reads intent_move / intent_attack and
## runs the rules); on clients it is a replica fed by snapshots.

const SPEED := 92.0
const ATTACK_TIME := 0.18
const ATTACK_COOLDOWN := 0.34
const INVULN_TIME := 1.0
const RESPAWN_TIME := 1.5
const ATTACK_REACH := 22.0
const ATTACK_HIT_RADIUS := 22.0
const SWORD_ROW := 3  # attack column in the hero sheet

const HERO_TEX := "res://assets/sprites/heroes/hero.png"

var peer_id: int = 0
var slot: int = 0
var display_name: String = "Hero"
var color: Color = Color.WHITE
var max_hp: int = 3
var hp: int = 3
var facing: int = 0            # 0 down, 1 left, 2 right, 3 up
var state: String = "idle"     # idle | walk | attack
var attack_t: float = 0.0
var attack_cd: float = 0.0
var invuln: float = 0.0
var dead: bool = false
var respawn_t: float = 0.0
var is_simulated: bool = true
var intent_move: Vector2 = Vector2.ZERO
var intent_attack: bool = false  # edge: consumed on the next physics frame
var spawn_point: Vector2 = Vector2.ZERO
var walk_t: float = 0.0
var net_target: Vector2 = Vector2.ZERO  # replica interpolation target

var _sprite: Sprite2D
var _label: Label

signal died(player: Player)
signal swung(player: Player, facing: int)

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
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	add_child(shape)

	_sprite = Sprite2D.new()
	_sprite.texture = load(HERO_TEX) as Texture2D
	_sprite.hframes = 4
	_sprite.vframes = 4
	_sprite.position = Vector2(0, -16)
	add_child(_sprite)

	_label = Label.new()
	_label.name = "NameTag"
	_label.position = Vector2(-40, -40)
	_label.size = Vector2(80, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 8)
	add_child(_label)

func setup(p_peer_id: int, p_slot: int, p_name: String, p_color: Color) -> void:
	peer_id = p_peer_id
	slot = p_slot
	color = p_color
	set_display_name(p_name)
	update_visual()

func set_display_name(n: String) -> void:
	display_name = n
	if _label != null:
		_label.text = n

func _physics_process(delta: float) -> void:
	if attack_cd > 0.0:
		attack_cd = maxf(0.0, attack_cd - delta)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if dead:
		respawn_t -= delta
		if respawn_t <= 0.0:
			revive()
		else:
			velocity = Vector2.ZERO
		update_visual()
		return

	if attack_t > 0.0:
		attack_t -= delta
		if attack_t <= 0.0:
			state = "idle"

	# Replicas on clients: smooth toward the last snapshot position.
	if not is_simulated:
		position = position.lerp(net_target, minf(1.0, 14.0 * delta))
		update_visual()
		return

	if is_simulated:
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

func _start_attack() -> void:
	attack_t = ATTACK_TIME
	attack_cd = ATTACK_COOLDOWN
	state = "attack"
	velocity = Vector2.ZERO
	swung.emit(self, facing)

## Sword hit test helper (host): returns true if a point is inside the swing.
func swing_hits(point: Vector2) -> bool:
	var centre := position + facing_to_vec(facing) * ATTACK_REACH
	return centre.distance_to(point) <= ATTACK_HIT_RADIUS

func take_damage(amount: int) -> bool:
	if dead or invuln > 0.0 or not is_simulated:
		return false
	hp = maxi(0, hp - amount)
	invuln = INVULN_TIME
	if hp == 0:
		dead = true
		state = "idle"
		attack_t = 0.0
		velocity = Vector2.ZERO
		respawn_t = RESPAWN_TIME
		died.emit(self)
	return true

func revive() -> void:
	dead = false
	hp = max_hp
	invuln = 1.0
	state = "idle"
	attack_t = 0.0
	attack_cd = 0.0
	velocity = Vector2.ZERO
	position = spawn_point

func update_visual() -> void:
	if _sprite == null:
		return
	var col := 0
	if state == "attack" or attack_t > 0.0:
		col = SWORD_ROW
	elif state == "walk" and not dead:
		col = 1 if int(walk_t * 7.0) % 2 == 0 else 2
	_sprite.frame = facing * 4 + col
	_sprite.flip_h = false
	var mod := color
	if dead:
		mod.a = 0.35
	elif invuln > 0.0 and int(invuln * 14.0) % 2 == 0:
		mod = Color(1, 1, 1, 0.9)
	_sprite.modulate = mod

## Host → client state packet.
func snapshot() -> Dictionary:
	return {
		"p": peer_id, "x": position.x, "y": position.y, "d": facing,
		"s": state, "hp": hp, "mhp": max_hp, "dead": dead,
	}

## Client replica: apply an authoritative packet.
func net_apply(d: Dictionary) -> void:
	net_target = Vector2(float(d.get("x", position.x)), float(d.get("y", position.y)))
	if position.distance_to(net_target) > 64.0:
		position = net_target  # hard snap after a teleport/respawn
	facing = int(d.get("d", facing))
	state = str(d.get("s", state))
	hp = int(d.get("hp", hp))
	max_hp = int(d.get("mhp", max_hp))
	dead = bool(d.get("dead", dead))
