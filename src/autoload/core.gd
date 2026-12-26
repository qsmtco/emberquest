extends Node
## Core autoload — game-wide constants, input map, scene flow.

const GAME_NAME := "EmberQuest"
const TAGLINE := "A shared-campaign top-down adventure for 1–4 heroes"
const VERSION := "0.1.0"

## Where quests live (each quest is one folder with a quest.json manifest).
const QUESTS_DIR := "res://quests"
## M1 sandbox room (replaced by quest 01's maps in M3/M4).
const DEV_ROOM := "res://src/world/dev-room.tmj"

var world: Node = null

func _ready() -> void:
	_setup_input_map()

func _setup_input_map() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A])
	_add_action("move_right", [KEY_RIGHT, KEY_D])
	_add_action("move_up", [KEY_UP, KEY_W])
	_add_action("move_down", [KEY_DOWN, KEY_S])
	_add_action("attack", [KEY_SPACE, KEY_Z, KEY_J])
	_add_action("pause", [KEY_ESCAPE, KEY_P])
	_add_action("interact", [KEY_E, KEY_X])
	_add_action("tool_use", [KEY_F, KEY_C])
	_add_action("tool_cycle", [KEY_Q, KEY_R])
	_add_action("toggle_mute", [KEY_M])

func _add_action(action: StringName, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.3)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)

## Switch from the boot/lobby scene to a running GameWorld.
## Deferred: it is often called from a _ready() while the root is still
## setting up the boot scene.
func enter_game(room_path: String, as_client: bool) -> void:
	call_deferred("_enter_game_now", room_path, as_client)

func _enter_game_now(room_path: String, as_client: bool) -> void:
	if world != null and is_instance_valid(world):
		world.queue_free()
	var w := GameWorld.new()
	w.name = "GameWorld"
	w.room_path = room_path
	w.client_mode = as_client
	world = w
	var tree := get_tree()
	tree.root.add_child(w)
	tree.current_scene = w
