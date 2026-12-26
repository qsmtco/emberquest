class_name ChatBox
extends Control
## Bottom strip below the game view (640×96, part of the Hud frame in
## GameShell). It doubles as the message strip, transient toast line and the
## modal panel for dialogue / shrine swap / pause / victory — so nothing ever
## overlays the game view.
##
## Enter (or a click) opens the chat input, Enter sends, Esc cancels. While
## typing, Core.input_blocked() makes the game ignore gameplay keys.

const WIDTH := 640.0
const CHAT_H := 96.0
const MAX_CLOSED := 4
const MAX_OPEN := 2
const SYS_LIFE := 6.5

var _log: RichTextLabel
var _modal_lbl: RichTextLabel
var _edit: LineEdit
var _hint: Label
var _modal: String = ""
var _sys: Array = []      # [{text: String, t: float}] transient toasts

func _ready() -> void:
	name = "ChatBox"
	custom_minimum_size = Vector2(WIDTH, CHAT_H)
	size = Vector2(WIDTH, CHAT_H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.036, 0.028, 0.98)
	bg.position = Vector2.ZERO
	bg.size = Vector2(WIDTH, CHAT_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var top := ColorRect.new()
	top.color = Color(0.42, 0.29, 0.15, 1.0)
	top.position = Vector2.ZERO
	top.size = Vector2(WIDTH, 1)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	for x in [0.0, WIDTH - 1.0]:
		var side := ColorRect.new()
		side.color = Color(0.35, 0.25, 0.15, 1.0)
		side.position = Vector2(x, 0)
		side.size = Vector2(1, CHAT_H)
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(side)

	_log = RichTextLabel.new()
	_log.name = "Log"
	_log.bbcode_enabled = true
	_log.scroll_active = false
	_log.fit_content = false
	_log.position = Vector2(8, 5)
	_log.size = Vector2(WIDTH - 16, CHAT_H - 16)
	_log.add_theme_font_size_override("normal_font_size", 8)
	_log.add_theme_constant_override("line_separation", -3)
	_log.add_theme_color_override("default_color", Color("#f2e6cf"))
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)

	_modal_lbl = RichTextLabel.new()
	_modal_lbl.name = "Modal"
	_modal_lbl.bbcode_enabled = true
	_modal_lbl.scroll_active = false
	_modal_lbl.fit_content = false
	_modal_lbl.position = Vector2(8, 5)
	_modal_lbl.size = Vector2(WIDTH - 16, CHAT_H - 10)
	_modal_lbl.add_theme_font_size_override("normal_font_size", 9)
	_modal_lbl.add_theme_constant_override("line_separation", -1)
	_modal_lbl.add_theme_color_override("default_color", Color("#ffe9b8"))
	_modal_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_lbl.visible = false
	add_child(_modal_lbl)

	_hint = Label.new()
	_hint.name = "Hint"
	_hint.text = "Enter — chat"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.position = Vector2(WIDTH - 120, CHAT_H - 17)
	_hint.size = Vector2(112, 12)
	_hint.add_theme_font_size_override("font_size", 7)
	_hint.add_theme_color_override("font_color", Color("#8a7767"))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

	_edit = LineEdit.new()
	_edit.name = "Input"
	_edit.position = Vector2(8, CHAT_H - 36)
	_edit.size = Vector2(WIDTH - 16, 28)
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

func _process(delta: float) -> void:
	if _sys.is_empty():
		return
	var changed := false
	for s_v in _sys.duplicate():
		var s: Dictionary = s_v
		s["t"] = float(s.t) + delta
		if float(s.t) > SYS_LIFE:
			_sys.erase(s)
			changed = true
	if changed:
		_redraw()

## HUD modal text (dialogue / shrine / pause / victory), bbcode. "" = none.
func set_modal(bb: String) -> void:
	if bb == _modal:
		return
	_modal = bb
	_redraw()

## Transient notice shown as a gold "◆ …" line for a few seconds.
func push_system(text: String) -> void:
	var t := text.strip_edges()
	if t == "":
		return
	_sys.append({"text": t, "t": 0.0})
	while _sys.size() > 3:
		_sys.pop_front()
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
	_redraw()

func _close() -> void:
	Core.ui_typing = false
	Core.typing_guard_frame = Engine.get_process_frames()
	_edit.visible = false
	_edit.release_focus()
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
		_redraw()

func _on_chat(_entry: Dictionary) -> void:
	_redraw()

func _redraw() -> void:
	if _log == null:
		return
	var show_modal := _modal != "" and not Core.ui_typing
	_modal_lbl.visible = show_modal
	_log.visible = not show_modal
	_hint.visible = not show_modal and not Core.ui_typing
	_edit.visible = Core.ui_typing
	if show_modal:
		_modal_lbl.text = _modal
		return
	var lines: Array = Net.chat_log
	var chat_cap := MAX_OPEN if Core.ui_typing else MAX_CLOSED
	var sys_cap := 1 if Core.ui_typing else 2
	var start := maxi(0, lines.size() - chat_cap)
	var out := ""
	for i in range(start, lines.size()):
		var e: Dictionary = lines[i]
		var col: String = Net.color_for_slot(int(e.get("slot", 0))).to_html(false)
		var nm := str(e.get("from", "?")).replace("[", "[lb]")
		var tx := str(e.get("text", "")).replace("[", "[lb]")
		out += "[color=#%s]%s[/color]: %s\n" % [col, nm, tx]
	for i in range(maxi(0, _sys.size() - sys_cap), _sys.size()):
		var s_txt := str((_sys[i] as Dictionary).get("text", "")).replace("[", "[lb]")
		out += "[color=#ffcf6b]◆ %s[/color]\n" % s_txt
	if out == "":
		out = "[color=#6f6157]No messages yet — press Enter to chat with your party.[/color]"
	_log.text = out
	_log.size = Vector2(WIDTH - 16, CHAT_H - 16 if not Core.ui_typing else CHAT_H - 44)
