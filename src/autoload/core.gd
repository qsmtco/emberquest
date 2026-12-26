extends Node
## Core autoload — game-wide constants, input map, scene flow.

const GAME_NAME := "EmberQuest"
const TAGLINE := "A shared-campaign top-down adventure for 1–4 heroes"
const VERSION := "1.0.0"

## Where quests live (each quest is one folder with a quest.json manifest).
const QUESTS_DIR := "res://quests"
## M1 sandbox room (replaced by quest 01's maps in M3/M4).
const DEV_ROOM := "res://src/world/dev-room.tmj"

var world: Node = null
## M6: lobby/resume state — set before returning to the boot scene.
var boot_message: String = ""
var last_name: String = ""
var last_addr: String = ""
## M7 chat: true while the chat input has keyboard focus; the frame guard keeps
## the closing key (Esc/Enter) from also triggering a gameplay action.
var ui_typing: bool = false
var typing_guard_frame: int = -1
## Root of the running game (GameShell: game viewport + chat strip below).
var shell: Node = null

## Should the game ignore gameplay keys this frame?
func input_blocked() -> bool:
	return ui_typing or typing_guard_frame == Engine.get_process_frames()

## Free the running game scene (shell + world) and detach it as current scene.
func clear_game() -> void:
	ui_typing = false
	if shell != null and is_instance_valid(shell):
		if get_tree().current_scene == shell:
			get_tree().current_scene = null
		shell.queue_free()
	elif world != null and is_instance_valid(world):
		if get_tree().current_scene == world:
			get_tree().current_scene = null
		world.queue_free()
	shell = null
	world = null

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
	clear_game()
	var w := GameWorld.new()
	w.name = "GameWorld"
	w.room_path = room_path
	w.client_mode = as_client
	world = w
	var sh := GameShell.new()
	shell = sh
	var tree := get_tree()
	tree.root.add_child(sh)
	sh.build(w)
	tree.current_scene = sh

## Leave the world and go back to the lobby (client disconnected / host gone).
## `message` is shown as the lobby status; the name + address are prefilled so
## the player can press Join again to reconnect.
func return_to_boot(message: String = "") -> void:
	call_deferred("_return_to_boot_now", message)

func _return_to_boot_now(message: String) -> void:
	boot_message = message
	clear_game()
	var main_path: String = str(ProjectSettings.get_setting("application/run/main_scene"))
	var packed: PackedScene = load(main_path) as PackedScene
	if packed == null:
		return
	var tree := get_tree()
	var b := packed.instantiate()
	tree.root.add_child(b)
	tree.current_scene = b
