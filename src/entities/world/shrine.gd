class_name Shrine
extends Node2D
## Save shrine visual (tool swapping point). Interaction logic lives in
## GameWorld (distance check + swap intent); this is the prop + its light.

const TEX := "res://assets/sprites/world/shrine.png"

var shrine_id: String = ""

func _init() -> void:
	var s := Sprite2D.new()
	s.texture = load(TEX) as Texture2D
	add_child(s)
