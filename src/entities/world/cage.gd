class_name Cage
extends Node2D
## The baby dragon's cage (dungeon-06). Closed: bars with the dragon inside.
## Opened: bars gone; the quest's baby-dragon sprite stands in its place.

const TEX := "res://assets/sprites/world/cage.png"

var cage_id: String = ""
var is_open: bool = false
var dragon_tex: Texture2D = null

var _sprite: Sprite2D
var _dragon: Sprite2D
var _dragon_frames: Array = []

func _init() -> void:
	# Dragon drawn FIRST (behind the cage bars sprite, added second).
	_dragon = Sprite2D.new()
	_dragon.visible = false
	add_child(_dragon)
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.frame = 0
	add_child(_sprite)

func set_dragon_texture(tex: Texture2D) -> void:
	dragon_tex = tex
	_dragon_frames = []
	if tex != null and tex.get_width() >= 1024:
		# M10 cast sheet: slice in-engine, feet-anchored inside the cage.
		_dragon_frames = CastSheets.frames_for_texture(tex)
		_dragon.position = Vector2(0, 15)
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
	_dragon.visible = v and dragon_tex != null


func set_open(v: bool) -> void:
	if is_open == v:
		return
	is_open = v
	_refresh()

func _refresh() -> void:
	# cage.png is now BARS ONLY (M10 bake: the legacy orange dragon was
	# erased from both frames), so the dragon sprite shows through/behind
	# the bars when closed and stands in the broken frame when open.
	_sprite.visible = true
	_sprite.frame = 1 if is_open else 0
	_dragon.visible = dragon_tex != null
