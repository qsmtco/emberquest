extends SceneTree
## Dev/CI helper: enter one room in host mode, render some frames, save a PNG.
## Usage: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##          -s res://tools/shoot_maps.gd -- <room_res_path> <out.png> [frames]

var _room := ""
var _out := "map.png"
var _frames := 40
var _extra := ""
var _started := false
var _cs_started := false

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
	if _extra == "cutscene":
		# _frames now means target cutscene time x10: wait until reached
		var core4: Node = root.get_node("Core")
		var w4: Variant = core4.world
		if not _cs_started and w4 != null:
			_cs_started = true
			w4.set("_cutscene_stage", 1)
			w4.call("_start_cutscene")
		elif _cs_started and w4 != null and float(w4.get("_cutscene_t")) * 10.0 >= float(_frames):
			var img2 := root.get_texture().get_image()
			var err2 := img2.save_png(_out)
			print("shoot_maps: %s -> %s (%dx%d) err=%d" % [_room.get_file(), _out, img2.get_width(), img2.get_height(), err2])
			return true
		return false
	if _extra == "shop" and _frames == 20:
		var core2: Node = root.get_node("Core")
		var w2: Variant = core2.world
		if w2 != null:
			var players_d: Dictionary = w2.get("players")
			var npcs_d: Dictionary = w2.get("npcs")
			var keeper2: Dictionary = {}
			for nk in npcs_d:
				if str((npcs_d[nk] as Dictionary).get("shop", "")) != "":
					keeper2 = npcs_d[nk]
					break
			if not players_d.is_empty() and not keeper2.is_empty():
				var me: Variant = players_d.values()[0]
				me.position = (keeper2.get("pos") as Vector2) + Vector2(0, 80)
				w2.set("points", 60)
				w2.set("_shop_id", str(keeper2.get("shop", "")))
				w2.set("_shop_keeper", keeper2)
				w2.set("_shop_sel", 0)
				w2.set("_shop_open", true)
				if _room.contains("armory"):
					w2.set("sword_dur", 40)
					w2.set("boomerang_dur", 3)
	_frames -= 1
	if _frames > 0:
		return false
	var img := root.get_texture().get_image()
	var err := img.save_png(_out)
	print("shoot_maps: %s -> %s (%dx%d) err=%d" % [_room.get_file(), _out, img.get_width(), img.get_height(), err])
	return true
