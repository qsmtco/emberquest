class_name GameShell
extends Control
## Root scene while a game runs (M7 revamp + M8 frame + M8c resize):
## the 832×500 game lives in a SubViewport at (120, 28) so a 640×384 room
## fits entirely at camera zoom 1.3× (was 640×360 / zoom 1.3× lost 28%
## of the room vertically — option A would have shrunk the hero, option
## B underzoomed; C grows the window).
##   top bar  (1120×28)  logo · prompt · gems + revive cost     (Hud)
##   left     (120×596)  PARTY cards + YOUR KIT slots           (Hud)
##   right    (168×596)  QUEST scroll with checkbox checklist   (Hud)
##   bottom   (832×96)   chat strip + toasts + modal panels     (ChatBox)
##   overlay  (full)     pause menu (M8)                        (PausePanel)
## Canvas 1120×624, window 2× = 2240×1248 (game area 1664×1000).

const CANVAS_W := 1120.0
const CANVAS_H := 624.0
const TOP_H := 28.0
const GAME_X := 120.0
const GAME_Y := 28.0
const GAME_W := 832.0
const GAME_H := 500.0
const LEFT_W := 120.0
const RIGHT_W := 168.0
const RIGHT_X := 952.0
const CHAT_H := 96.0

var game_container: SubViewportContainer
var viewport: SubViewport
var chat: ChatBox
var hud: Hud
var pause_panel: PausePanel

func _ready() -> void:
	name = "GameShell"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = Vector2(CANVAS_W, CANVAS_H)

## Put `world` (the GameWorld) into the game viewport, add the chat strip,
## reparent the world's HUD out of the game view into the frame, and add the
## pause panel as a full-canvas overlay on top of everything.
func build(world: Node) -> void:
	var bg := ColorRect.new()
	bg.name = "Backdrop"
	bg.color = Color("#0e0906")
	bg.position = Vector2.ZERO
	bg.size = Vector2(CANVAS_W, CANVAS_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	game_container = SubViewportContainer.new()
	game_container.name = "GameView"
	game_container.position = Vector2(GAME_X, GAME_Y)
	game_container.size = Vector2(GAME_W, GAME_H)
	game_container.stretch = false
	game_container.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(game_container)
	viewport = SubViewport.new()
	viewport.name = "GameViewport"
	viewport.size = Vector2i(int(GAME_W), int(GAME_H))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game_container.add_child(viewport)
	if world != null:
		viewport.add_child(world)
	chat = ChatBox.new()
	chat.position = Vector2(GAME_X, GAME_Y + GAME_H)
	add_child(chat)
	pause_panel = PausePanel.new()
	pause_panel.name = "PausePanel"
	pause_panel.position = Vector2.ZERO
	pause_panel.size = Vector2(CANVAS_W, CANVAS_H)
	pause_panel.visible = false
	add_child(pause_panel)
	if world != null:
		var h: Variant = world.get("hud")
		if h is Node:
			var hn := h as Node
			if hn.get_parent() != null:
				hn.get_parent().remove_child(hn)
			add_child(hn)
			if hn is Hud:
				hud = hn as Hud
				hud.attach_chat(chat)
		# give the world a handle to the pause panel so _toggle_pause can show/hide it
		if world.has_method("set") and pause_panel != null:
			world.set("pause_panel", pause_panel)
