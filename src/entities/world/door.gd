class_name Door
extends Node2D
## Room transition door (also used for the cliff-face dungeon entrance).
## Stepping onto it moves the whole party to to_map at to_spawn (host-side).

const TEX := "res://assets/sprites/world/door.png"

var door_name: String = ""
var to_map: String = ""
var to_spawn: String = ""

func _init() -> void:
	var s := Sprite2D.new()
	s.texture = load(TEX) as Texture2D
	add_child(s)
