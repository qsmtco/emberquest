class_name Cage
extends Node2D
## The baby dragon's cage (dungeon-06). Closed: bars with the dragon inside.
## Opened: bars gone; the quest's baby-dragon sprite stands in its place.

const TEX := "res://assets/sprites/world/cage.png"
const TEX_OPEN := "res://assets/sprites/world/cage-open.png"
const SCALE := 0.2473
const OFF_CLOSED := Vector2(-79.0, -190.0)
const OFF_OPEN := Vector2(-88.0, -189.0)

var cage_id: String = ""
var is_open: bool = false
var dragon_tex: Texture2D = null

var _sprite: Sprite2D
var _dragon: Sprite2D
var _dragon_frames: Array = []
var _dragon_hidden: bool = false

func _init() -> void:
	# Dragon drawn FIRST (behind the cage bars sprite, added second).
	_dragon = Sprite2D.new()
	_dragon.visible = false
	add_child(_dragon)
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.centered = false
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.offset = OFF_CLOSED
	add_child(_sprite)

func set_dragon_texture(tex: Texture2D) -> void:
	dragon_tex = tex
	_dragon_frames = []
	if tex != null and tex.get_width() >= 1024:
		# M10 cast sheet: slice in-engine, feet-anchored inside the cage.
		_dragon_frames = CastSheets.frames_for_texture(tex)
		_dragon.position = Vector2(0, -6)  # feet inside the cage near its base (M16 anchoring)
		CastSheets.draw(_dragon, _dragon_frames, 0, 0, 231.0, 0.15)
	else:
		_dragon.texture = tex
		_dragon.centered = true
		_dragon.scale = Vector2.ONE
		_dragon.offset = Vector2.ZERO
		_dragon.position = Vector2.ZERO
	_refresh()

## M15: hide/show the baby dragon sprite inside the cage (the cutscene
## takes it away; it must not reappear in the smashed room).
func set_dragon_visible(v: bool) -> void:
	_dragon_hidden = not v
	_dragon.visible = v and dragon_tex != null


func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	_refresh()

func _refresh() -> void:
	# M16: painted cage art (empty bars; the cast baby dragon draws behind
	# the bars when closed and stands in the open cage when freed). The
	# M15 hidden flag survives refreshes so the baby cannot reappear in
	# the smashed room after the cutscene.
	_sprite.visible = true
	if is_open:
		_sprite.texture = load(TEX_OPEN) as Texture2D
		_sprite.offset = OFF_OPEN
	else:
		_sprite.texture = load(TEX) as Texture2D
		_sprite.offset = OFF_CLOSED
	_dragon.visible = dragon_tex != null and not _dragon_hidden
