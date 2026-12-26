extends SceneTree
## Dev/CI helper: enter one room in host mode, render some frames, save a PNG.
## Usage: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##          -s res://tools/shoot_maps.gd -- <room_res_path> <out.png> [frames]

var _room := ""
var _out := "map.png"
var _frames := 40
var _extra := ""
var _started := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_room = args[0]
	if args.size() > 1:
		_out = args[1]
	if args.size() > 2:
		_frames = int(args[2])
	if args.size() > 3:
		_extra = args[3]   # "victory" -> show the end-of-quest overlay for the shot

func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		var net: Node = root.get_node("Net")
		var core: Node = root.get_node("Core")
		net.host_game(7911, "Cam", false)
		core.enter_game(_room, false)
		return false
	if _extra == "victory" and _frames == 20:
		var core: Node = root.get_node("Core")
		var w: Variant = core.world
		if w != null and w.hud != null:
			w.hud.show_victory("Save the Baby Dragon")
	_frames -= 1
	if _frames > 0:
		return false
	var img := root.get_texture().get_image()
	var err := img.save_png(_out)
	print("shoot_maps: %s -> %s (%dx%d) err=%d" % [_room.get_file(), _out, img.get_width(), img.get_height(), err])
	return true
