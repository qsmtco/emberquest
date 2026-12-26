extends Control
## EmberQuest boot screen (M0).
## Proves the project boots (windowed and headless), the Core autoload is
## alive and the scaling settings apply. The real title -> lobby -> game
## flow arrives in M1+.

func _ready() -> void:
	name = "Boot"

	var bg := ColorRect.new()
	bg.color = Color("#120c0a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)

	var title := Label.new()
	title.name = "Title"
	title.text = Core.GAME_NAME
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color("#ffb347"))
	box.add_child(title)

	var sub := Label.new()
	sub.name = "Tagline"
	sub.text = Core.TAGLINE
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color("#c9b8a6"))
	box.add_child(sub)

	var ver := Label.new()
	ver.name = "Version"
	ver.text = "v%s  ·  M0 skeleton" % Core.VERSION
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 8)
	ver.add_theme_color_override("font_color", Color("#7a6a5c"))
	box.add_child(ver)

	print("%s %s boot ok" % [Core.GAME_NAME, Core.VERSION])
