class_name PausePanel
extends Control
## Themed pause panel that overlays the game when the player hits Esc.
## Lives in the GameShell alongside the HUD (CanvasLayer, above the game).
## Uses the same MenuFrame recipe (wood + gold + ember) as the HUD chrome.
## Buttons: Resume · Mute · Leave to lobby.

const ICON_DIR := "res://assets/sprites/hud/"
const GOLD := Color("#ffcf6b")
const CREAM := Color("#f2e6cf")
const MUTED := Color("#8a7767")

signal resume_pressed
signal leave_pressed
signal mute_pressed(muted_now: bool)

var _frame: MenuFrame
var _title: Label
var _resume: Button
var _mute: Button
var _leave: Button
var _hint: Label
var _muted_now: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()

func _build() -> void:
	_frame = MenuFrame.new()
	_frame.frame_kind = MenuFrame.Kind.PANEL
	add_child(_frame)

	_title = Label.new()
	_title.text = "PAUSED"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", GOLD)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_resume = _make_btn("Resume  (Esc)", _on_resume)
	_mute = _make_btn("Mute  (M)", _on_mute)
	_leave = _make_btn("Leave to lobby", _on_leave)
	add_child(_resume); add_child(_mute); add_child(_leave)

	_hint = Label.new()
	_hint.text = "Esc — resume  ·  M — sound  ·  Leave — return to the lobby"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 8)
	_hint.add_theme_color_override("font_color", MUTED)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	# First layout pass — _notification fires before _ready so the initial
	# layout must run from here.
	_layout()

func _make_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, 34)
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(cb)
	return b

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_THEME_CHANGED:
		_layout()

func _layout() -> void:
	if _frame == null:
		return
	var sz := size
	var fw := 280.0
	var fh := 260.0
	_frame.fit_to_rect(Rect2((sz.x - fw) * 0.5, (sz.y - fh) * 0.5, fw, fh))
	var cx := sz.x * 0.5
	_title.position = Vector2(cx - 200, _frame.position.y + 18)
	_title.size = Vector2(400, 26)
	_resume.position = Vector2(cx - 110, _frame.position.y + 70)
	_mute.position = Vector2(cx - 110, _frame.position.y + 120)
	_leave.position = Vector2(cx - 110, _frame.position.y + 170)
	_hint.position = Vector2(cx - 220, _frame.position.y + fh - 30)
	_hint.size = Vector2(440, 12)

func show_panel(muted: bool) -> void:
	_muted_now = muted
	_mute.text = "Unmute  (M)" if muted else "Mute  (M)"
	visible = true
	_layout()
	grab_focus() if _resume != null else null
	if _resume != null:
		_resume.grab_focus()

func hide_panel() -> void:
	visible = false

func _on_resume() -> void:
	emit_signal("resume_pressed")

func _on_mute() -> void:
	_muted_now = not _muted_now
	_mute.text = "Unmute  (M)" if _muted_now else "Mute  (M)"
	emit_signal("mute_pressed", _muted_now)

func _on_leave() -> void:
	emit_signal("leave_pressed")

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_ESCAPE:
			_on_resume()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_M:
			_on_mute()
			get_viewport().set_input_as_handled()
