class_name GameShell
extends Control
## Root scene while a game runs (M7 revamp + M8 frame): the 640×360 game lives
## in a SubViewport at (120, 28) and EVERYTHING else is a themed frame around
## it — nothing is overlaid on the game view:
##   top bar  (928×28)   logo · prompt · gems + revive cost      (Hud)
##   left     (120×456)  PARTY cards + YOUR KIT slots            (Hud)
##   right    (168×456)  QUEST scroll with checkbox checklist    (Hud)
##   bottom   (640×96)   chat strip + toasts + modal panels      (ChatBox)
##   overlay  (full)     pause menu (M8)                         (PausePanel)
## Canvas 928×484, window 2× = 1856×968 (game area 1280×720).

const CANVAS_W := 928.0
const CANVAS_H := 484.0
const TOP_H := 28.0
const GAME_X := 120.0
const GAME_Y := 28.0
const GAME_W := 640.0
const GAME_H := 360.0
const LEFT_W := 120.0
const RIGHT_W := 168.0
const RIGHT_X := 760.0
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
