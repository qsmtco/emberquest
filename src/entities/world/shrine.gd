class_name Shrine
extends Node2D
## Save shrine visual (tool swapping point). Interaction logic lives in
## GameWorld (distance check + swap intent); this is the prop + its light.
## M16 (props pack): painted shrine anchored by its base; shrines are
## reusable swap points that are never consumed, so they always show
## the lit flame variant (shrine-unlit.png kept in assets for future use).

const TEX := "res://assets/sprites/world/shrine.png"
const SCALE := 0.1682
const FIG_CX := 105.5
const FIG_BOTTOM := 218.0

var shrine_id: String = ""

func _init() -> void:
	var s := Sprite2D.new()
	s.texture = load(TEX) as Texture2D
	s.centered = false
	s.scale = Vector2(SCALE, SCALE)
	s.offset = Vector2(-FIG_CX, -FIG_BOTTOM)
	add_child(s)
