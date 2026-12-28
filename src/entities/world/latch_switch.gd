class_name LatchSwitch
extends Node2D
## Latched remote switch: hit with the right tool once and it stays active.
##   kind "crystal" -> arrow / boomerang
##   kind "hook"    -> hookshot
## Activating emits switch_activated(tag) on the host (like a plate).

const TEX := {
	"crystal": "res://assets/sprites/world/crystal-switch.png",
	"hook": "res://assets/sprites/world/hookshot-post.png",
}
const TEX_CRYSTAL_LIT := "res://assets/sprites/world/crystal-lit.png"
# per-kind anchor: [scale, off_unlit (Vector2), off_lit]
const ANCHOR := {
	"crystal": [0.1585, Vector2(-80.0, -168.0), Vector2(-82.5, -179.0)],
	"hook": [0.1563, Vector2(-64.0, -196.0), Vector2(-64.0, -196.0)],
}

var kind: String = "crystal"
var tag: String = ""
var active: bool = false

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = false
	add_child(_sprite)

func setup(k: String, p_tag: String) -> void:
	kind = k
	tag = p_tag
	_sprite.texture = load(str(TEX.get(kind, TEX["crystal"]))) as Texture2D
	var anch: Array = ANCHOR.get(kind, ANCHOR["crystal"])
	var sc := float(anch[0])
	_sprite.scale = Vector2(sc, sc)
	_sprite.offset = anch[1] as Vector2

func set_active(v: bool) -> void:
	if active == v:
		return
	active = v
	# M16: crystal swaps to its lit variant; the hookshot post stays as-is
	if kind == "crystal":
		var anch: Array = ANCHOR["crystal"]
		if active:
			_sprite.texture = load(TEX_CRYSTAL_LIT) as Texture2D
			_sprite.offset = anch[2] as Vector2
		else:
			_sprite.texture = load(TEX["crystal"]) as Texture2D
			_sprite.offset = anch[1] as Vector2
