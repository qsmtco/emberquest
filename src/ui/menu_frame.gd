class_name MenuFrame
extends Control
## Reusable themed frame for the title/lobby chrome and the pause panel — the
## same wood-plank panel + gold border + ember flourish as the game HUD.
## Usage:
##     var f := MenuFrame.new(); add_child(f)
##     f.fit_to(parent_or_rect, "title" | "panel" | "dialog")
## or set `frame_kind` and call `fit_to_screen()` for a full-bleed background.

const ICON_DIR := "res://assets/sprites/hud/"
const GOLD := Color("#ffcf6b")
const FRAME := Color("#6b4a26")
const FRAME_DARK := Color("#5a4020")
const EMBER := Color("#ff9c4a")

enum Kind { TITLE, PANEL, DIALOG }

@export var frame_kind: int = Kind.PANEL

var _panel: TextureRect
var _top: ColorRect
var _bot: ColorRect
var _left: ColorRect
var _right: ColorRect
var _corner_tl: TextureRect
var _corner_tr: TextureRect
var _corner_bl: TextureRect
var _corner_br: TextureRect
var _ember: TextureRect
var _label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_redraw()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	_panel = _tex(ICON_DIR + "panel_tex.png")
	_panel.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.stretch_mode = TextureRect.STRETCH_TILE
	add_child(_panel)
	_top = _rect_line(0, 0, 0, 1, FRAME)
	_bot = _rect_line(0, 0, 0, 1, FRAME_DARK)
	_left = _rect_line(0, 0, 1, 0, FRAME)
	_right = _rect_line(0, 0, 1, 0, FRAME_DARK)
	# corner ornaments — using flame icon as the ember motif
	var flame: Texture2D = load(ICON_DIR + "icon_flame.png") if ResourceLoader.exists(ICON_DIR + "icon_flame.png") else null
	_corner_tl = _icon_node(flame, 4, 4, 14, 22)
	_corner_tr = _icon_node(flame, 0, 4, 14, 22); _corner_tr.flip_h = true
	_corner_bl = _icon_node(flame, 4, 0, 14, 22); _corner_bl.flip_v = true
	_corner_br = _icon_node(flame, 0, 0, 14, 22); _corner_br.flip_h = true; _corner_br.flip_v = true
	_ember = _icon_node(flame, 0, 0, 14, 22)
	_ember.visible = false
	_label = Label.new()
	_label.text = ""
	_label.add_theme_color_override("font_color", GOLD)
	_label.add_theme_font_size_override("font_size", 12)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

func _rect_line(x: float, y: float, w: float, h: float, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _tex(path: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path) as Texture2D
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _icon_node(tex: Texture2D, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.position = Vector2(x, y)
	t.size = Vector2(w, h)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	return t

## Stretch the frame to `rect` (PixelRect). Use the `frame_kind` to pick the
## border weight and corner placement.
func fit_to_rect(rect: Rect2) -> void:
	position = rect.position
	size = rect.size
	_redraw()

## Convenience: full-bleed for the parent at default canvas size.
func fit_to_screen(canvas_w: float = 928.0, canvas_h: float = 484.0) -> void:
	position = Vector2.ZERO
	size = Vector2(canvas_w, canvas_h)
	_redraw()

func set_title(text: String) -> void:
	if _label == null:
		return
	_label.text = text
	_redraw()

func _redraw() -> void:
	if _panel == null or _top == null:
		return
	_panel.position = Vector2.ZERO
	_panel.size = size
	var bw := 1.0
	_top.position = Vector2.ZERO; _top.size = Vector2(size.x, bw)
	_bot.position = Vector2(0, size.y - bw); _bot.size = Vector2(size.x, bw)
	_left.position = Vector2.ZERO; _left.size = Vector2(bw, size.y)
	_right.position = Vector2(size.x - bw, 0); _right.size = Vector2(bw, size.y)
	match frame_kind:
		Kind.TITLE:
			_corner_tl.position = Vector2(6, 6)
			_corner_tr.position = Vector2(size.x - 20, 6)
			_corner_bl.position = Vector2(6, size.y - 28)
			_corner_br.position = Vector2(size.x - 20, size.y - 28)
			_label.position = Vector2(40, 8)
			_label.size = Vector2(size.x - 80, 16)
			_label.add_theme_font_size_override("font_size", 16)
		Kind.PANEL:
			_corner_tl.position = Vector2(4, 4)
			_corner_tr.position = Vector2(size.x - 18, 4)
			_corner_bl.position = Vector2(4, size.y - 26)
			_corner_br.position = Vector2(size.x - 18, size.y - 26)
			_label.position = Vector2(28, 8)
			_label.size = Vector2(size.x - 56, 12)
			_label.add_theme_font_size_override("font_size", 10)
		Kind.DIALOG:
			_corner_tl.visible = false
			_corner_tr.visible = false
			_corner_bl.visible = false
			_corner_br.visible = false
			_label.position = Vector2(12, 6)
			_label.size = Vector2(size.x - 24, 14)
			_label.add_theme_font_size_override("font_size", 11)
