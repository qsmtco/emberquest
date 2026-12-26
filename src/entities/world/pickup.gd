class_name Pickup
extends Node2D
## A dropped pickup (heart). The host collects it when a hurt living player
## walks over it; clients render replicas from snapshots.

const HEART_TEX := "res://assets/sprites/hud/heart_full.png"

var uid: int = 0
var kind: String = "heart"

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(HEART_TEX) as Texture2D
	_sprite.position = Vector2(0, -8)
	add_child(_sprite)
