class_name GameShell
extends Control
## Root scene while a game is running: the 640×360 game renders inside a
## SubViewport at the top (640×360 logical = 1280×720 in the 2× window) and the
## chat strip (ChatBox, 104 px logical) sits BELOW it. The project canvas is
## 640×464 and the window 1280×928, so the game keeps its full area — the chat
## box never overlays the game and never takes height away from it.

const GAME_W := 640.0
const GAME_H := 360.0
const CHAT_H := 104.0

var game_container: SubViewportContainer
var viewport: SubViewport
var chat: ChatBox

func _ready() -> void:
	name = "GameShell"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = Vector2(GAME_W, GAME_H + CHAT_H)

## Put `world` (the GameWorld) into the game viewport and add the chat strip.
func build(world: Node) -> void:
	game_container = SubViewportContainer.new()
	game_container.name = "GameView"
	game_container.position = Vector2.ZERO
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
	chat.position = Vector2(0, GAME_H)
	add_child(chat)
