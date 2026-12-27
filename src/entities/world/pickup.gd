class_name Pickup
extends Node2D
## A dropped pickup (heart). The host collects it when a hurt living player
## walks over it; clients render replicas from snapshots.

const TEX := {
	"heart": "res://assets/sprites/hud/heart_full.png",
	"arrow": "res://assets/sprites/world/arrow.png",
	"bomb": "res://assets/sprites/world/bomb.png",
}

var uid: int = 0
var kind: String = "heart"

var _sprite: Sprite2D

func _init() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load(TEX["heart"]) as Texture2D
	_sprite.position = Vector2(0, -8)
	add_child(_sprite)


func set_kind(p_kind: String) -> void:
	kind = p_kind
	_sprite.texture = load(str(TEX.get(p_kind, TEX["heart"]))) as Texture2D
