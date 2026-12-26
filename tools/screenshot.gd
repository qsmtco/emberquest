extends SceneTree
## Dev/CI helper: boot the main scene, render some frames, save a PNG.
## Usage: xvfb-run -a godot --path . -s res://tools/screenshot.gd -- <out.png> [frames]

var _out := "screenshot.png"
var _frames := 12

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_frames = int(args[1])
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(main)
	root.add_child(packed.instantiate())

func _process(_delta: float) -> bool:
	_frames -= 1
	if _frames > 0:
		return false
	var img := root.get_texture().get_image()
	var err := img.save_png(_out)
	print("screenshot: %s (%dx%d) err=%d" % [_out, img.get_width(), img.get_height(), err])
	return true
