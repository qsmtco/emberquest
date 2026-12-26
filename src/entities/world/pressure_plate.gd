class_name PressurePlate
extends Node2D
## Floor pressure plate: active while a living player stands on it.
## The host computes `active` each tick; clients apply it from snapshots.

const TEX := "res://assets/sprites/world/plate.png"

var tag: String = ""
var active: bool = false

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX) as Texture2D
	_sprite.hframes = 2
	_sprite.vframes = 1
	_sprite.frame = 0
	add_child(_sprite)

func set_active(v: bool) -> void:
	if active == v:
		return
	active = v
	_sprite.frame = 1 if active else 0
