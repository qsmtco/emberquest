class_name ChatBox
extends Control
## In-game chat strip shown BELOW the 640×360 game view (see GameShell). It is
## not part of the game viewport: the window is taller by CHAT_H, the game keeps
## its full 1280×720 area.
##
## Enter opens the input (Core.ui_typing / Core.input_blocked() make the game
## ignore gameplay keys while typing), Enter sends, Esc cancels, clicking the
## strip opens it as well. Messages come from the Net autoload: host-relayed,
## party-wide, last 50 kept + history sent to late joiners.

const CHAT_H := 104.0
const WIDTH := 640.0
const MAX_CLOSED := 5
const MAX_OPEN := 3

var _log: RichTextLabel
var _edit: LineEdit
var _hint: Label

func _ready() -> void:
	name = "ChatBox"
	custom_minimum_size = Vector2(WIDTH, CHAT_H)
	size = Vector2(WIDTH, CHAT_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.045, 0.035, 0.032, 0.97)
	bg.position = Vector2.ZERO
	bg.size = Vector2(WIDTH, CHAT_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var line := ColorRect.new()
	line.color = Color(0.62, 0.45, 0.24, 0.9)
	line.position = Vector2.ZERO
	line.size = Vector2(WIDTH, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

	_log = RichTextLabel.new()
	_log.name = "Log"
	_log.bbcode_enabled = true
	_log.scroll_active = false
	_log.fit_content = false
	_log.position = Vector2(8, 5)
	_log.size = Vector2(WIDTH - 16, 84)
	_log.add_theme_font_size_override("normal_font_size", 8)
	_log.add_theme_constant_override("line_separation", -3)
	_log.add_theme_color_override("default_color", Color("#f2e6cf"))
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)

	_hint = Label.new()
	_hint.name = "Hint"
	_hint.text = "Enter — chat"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.position = Vector2(WIDTH - 120, CHAT_H - 17)
	_hint.size = Vector2(112, 12)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color("#7a6a5c"))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

	_edit = LineEdit.new()
	_edit.name = "Input"
	_edit.position = Vector2(8, CHAT_H - 34)
	_edit.size = Vector2(WIDTH - 16, 26)
	_edit.max_length = Net.CHAT_MAX_LEN
	_edit.placeholder_text = "Say something…   (Enter — send   ·   Esc — cancel)"
	_edit.add_theme_font_size_override("font_size", 11)
	_edit.visible = false
	_edit.text_submitted.connect(_on_submitted)
	_edit.focus_exited.connect(_on_focus_lost)
	add_child(_edit)

	Net.chat_received.connect(_on_chat)
	Net.chat_restored.connect(_redraw)
	_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if not Core.ui_typing and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
			_open()
			get_viewport().set_input_as_handled()
		elif Core.ui_typing and event.is_action_pressed("ui_cancel"):
			_close()
			get_viewport().set_input_as_handled()

func _gui_input(event: InputEvent) -> void:
	# clicking the strip opens the chat input
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not Core.ui_typing:
		_open()
		accept_event()

func _open() -> void:
	_edit.visible = true
	_edit.text = ""
	_edit.grab_focus()
	Core.ui_typing = true
	_hint.visible = false
	_redraw()

func _close() -> void:
	Core.ui_typing = false
	Core.typing_guard_frame = Engine.get_process_frames()
	_edit.visible = false
	_edit.release_focus()
	_hint.visible = true
	_redraw()

func _on_submitted(text: String) -> void:
	var t := Net.sanitise_chat(text)
	if t != "":
		Net.send_chat(t)
	_close()

func _on_focus_lost() -> void:
	# clicking elsewhere cancels typing — never leave gameplay keys blocked
	if Core.ui_typing:
		Core.ui_typing = false
		Core.typing_guard_frame = Engine.get_process_frames()
		_edit.visible = false
		_hint.visible = true
		_redraw()

func _on_chat(_entry: Dictionary) -> void:
	_redraw()

func _redraw() -> void:
	if _log == null:
		return
	var lines: Array = Net.chat_log
	var max_lines := MAX_OPEN if Core.ui_typing else MAX_CLOSED
	var start := maxi(0, lines.size() - max_lines)
	var out := ""
	for i in range(start, lines.size()):
		var e: Dictionary = lines[i]
		var col: String = Net.color_for_slot(int(e.get("slot", 0))).to_html(false)
		var nm := str(e.get("from", "?")).replace("[", "[lb]")
		var tx := str(e.get("text", "")).replace("[", "[lb]")
		out += "[color=#%s]%s[/color]: %s\n" % [col, nm, tx]
	if out == "":
		out = "[color=#6f6157]No messages yet — press Enter to chat with your party.[/color]"
	_log.text = out
	_log.size = Vector2(WIDTH - 16, CHAT_H - 16 if not Core.ui_typing else CHAT_H - 44)
