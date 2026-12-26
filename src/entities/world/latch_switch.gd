class_name LatchSwitch
extends Node2D
## Latched remote switch: hit with the right tool once and it stays active.
##   kind "crystal" -> arrow / boomerang
##   kind "hook"    -> hookshot
## Activating emits switch_activated(tag) on the host (like a plate).

const TEX := {
	"crystal": "res://assets/sprites/world/crystal.png",
	"hook": "res://assets/sprites/world/hook_target.png",
}

var kind: String = "crystal"
var tag: String = ""
var active: bool = false

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.frame = 0
	add_child(_sprite)

func setup(k: String, p_tag: String) -> void:
	kind = k
	tag = p_tag
	_sprite.texture = load(str(TEX.get(kind, TEX["crystal"]))) as Texture2D

func set_active(v: bool) -> void:
	if active == v:
		return
	active = v
	if _sprite.texture != null:
		_sprite.frame = 1 if active else 0
