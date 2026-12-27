extends Control
## EmberQuest boot / lobby screen (M1).
##
## CLI flags (after `--`):
##   --server [--port N]            dedicated headless server (no local player)
##   --host [--port N] [--name X]   host a game with a local player
##   --join <ip[:port]> [--name X]  join a hosted game
##   --quest <id>                   start that quest's first map instead of the first quest
##   --room <map-id>                dev: start on a specific map of that quest (screenshots)
## Unknown tokens are ignored (tools/screenshot.gd passes positional args).

const DEFAULT_PORT := 7930

var _args: Dictionary = {}
var _status: Label
var _name_edit: LineEdit
var _addr_edit: LineEdit
var _mute_btn: Button
var _entering := false
var _joined := false

func _ready() -> void:
	name = "Boot"
	_args = _parse_args(OS.get_cmdline_user_args())
	_build_ui()
	_apply_resume_state()
	Audio.play_music("menu")
	Net.joined.connect(_on_joined)
	Net.join_failed.connect(_on_join_failed)
	Net.command_received.connect(_on_command)
	if _args.has("server"):
		_start_server(int(_args.get("port", DEFAULT_PORT)))
	elif _args.has("host"):
		_start_host(int(_args.get("port", DEFAULT_PORT)), str(_args.get("name", "Hero")))
	elif _args.has("join"):
		_start_join(str(_args["join"]), str(_args.get("name", "Hero")))

func _parse_args(argv: PackedStringArray) -> Dictionary:
	var out := {}
	var i := 0
	while i < argv.size():
		var tok := argv[i]
		match tok:
			"--server":
				out["server"] = true
			"--host":
				out["host"] = true
			"--port":
				if i + 1 < argv.size():
					out["port"] = int(argv[i + 1])
					i += 1
			"--name":
				if i + 1 < argv.size():
					out["name"] = argv[i + 1]
					i += 1
			"--join":
				if i + 1 < argv.size():
					out["join"] = argv[i + 1]
					i += 1
			"--quest":
				if i + 1 < argv.size():
					out["quest"] = argv[i + 1]
				i += 1
			"--room":
				if i + 1 < argv.size():
					out["room"] = argv[i + 1]
				i += 1
		i += 1
	return out

func _build_ui() -> void:
	# M8: themed frame background — same wood-plank + gold border as the HUD.
	var bg := MenuFrame.new()
	bg.name = "Backdrop"
	bg.frame_kind = MenuFrame.Kind.TITLE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.size = Vector2(GameShell.CANVAS_W, GameShell.CANVAS_H)
	bg.set_title("EMBERQUEST")
	add_child(bg)

	var box := VBoxContainer.new()
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var logo_path := "res://assets/branding/logo.png"
	var logo_tex: Texture2D = null
	if ResourceLoader.exists(logo_path):
		logo_tex = load(logo_path) as Texture2D
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.name = "Logo"
		logo.texture = logo_tex
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		logo.custom_minimum_size = Vector2(float(logo_tex.get_width()), float(logo_tex.get_height()))
		logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(logo)
	else:
		var title := Label.new()
		title.name = "Title"
		title.text = Core.GAME_NAME
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 40)
		title.add_theme_color_override("font_color", Color("#ffb347"))
		box.add_child(title)

	var sub := Label.new()
	sub.text = Core.TAGLINE
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color("#c9b8a6"))
	box.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	box.add_child(spacer)

	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	form.add_theme_constant_override("separation", 6)
	box.add_child(form)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	form.add_child(name_row)
	var nl := Label.new()
	nl.text = "Name"
	nl.custom_minimum_size = Vector2(64, 0)
	nl.add_theme_font_size_override("font_size", 10)
	name_row.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.name = "NameEdit"
	_name_edit.text = str(_args.get("name", "Hero"))
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(190, 0)
	_name_edit.add_theme_font_size_override("font_size", 16)
	name_row.add_child(_name_edit)

	var addr_row := HBoxContainer.new()
	addr_row.add_theme_constant_override("separation", 8)
	form.add_child(addr_row)
	var al := Label.new()
	al.text = "Address"
	al.custom_minimum_size = Vector2(64, 0)
	al.add_theme_font_size_override("font_size", 10)
	addr_row.add_child(al)
	_addr_edit = LineEdit.new()
	_addr_edit.name = "AddrEdit"
	_addr_edit.text = "127.0.0.1:%d" % DEFAULT_PORT
	_addr_edit.custom_minimum_size = Vector2(190, 0)
	_addr_edit.add_theme_font_size_override("font_size", 16)
	addr_row.add_child(_addr_edit)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	form.add_child(buttons)
	var host_btn := Button.new()
	host_btn.name = "HostButton"
	host_btn.text = "Host game"
	host_btn.custom_minimum_size = Vector2(120, 34)
	host_btn.pressed.connect(_on_host_pressed)
	buttons.add_child(host_btn)
	var join_btn := Button.new()
	join_btn.name = "JoinButton"
	join_btn.text = "Join game"
	join_btn.custom_minimum_size = Vector2(120, 34)
	join_btn.pressed.connect(_on_join_pressed)
	buttons.add_child(join_btn)
	_mute_btn = Button.new()
	_mute_btn.name = "MuteButton"
	_mute_btn.custom_minimum_size = Vector2(96, 34)
	_mute_btn.pressed.connect(_on_mute_pressed)
	buttons.add_child(_mute_btn)
	_refresh_mute_btn()

	_status = Label.new()
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 9)
	_status.add_theme_color_override("font_color", Color("#ffe066"))
	box.add_child(_status)

	var hint := Label.new()
	hint.text = "Online co-op for 1–4 heroes ·  Host listens on UDP %d and others Join with your IP ·  M: sound on/off" % DEFAULT_PORT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color("#7a6a5c"))
	box.add_child(hint)

	var ver := Label.new()
	ver.text = "v%s" % Core.VERSION
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 8)
	ver.add_theme_color_override("font_color", Color("#7a6a5c"))
	box.add_child(ver)

const SETTINGS_PATH := "user://settings.cfg"

## Prefill name/address: CLI args win, then the last session, then the saved
## lobby prefs, then defaults. If Core carries a boot message (kicked back from
## a dropped game) show it in the status line.
func _apply_resume_state() -> void:
	var cf := ConfigFile.new()
	var have_cf := cf.load(SETTINGS_PATH) == OK
	if not _args.has("name"):
		var nm := Core.last_name if Core.last_name != "" else str(cf.get_value("lobby", "name", "")) if have_cf else ""
		if nm != "":
			_name_edit.text = nm
	if not _args.has("join"):
		var ad := Core.last_addr if Core.last_addr != "" else str(cf.get_value("lobby", "addr", "")) if have_cf else ""
		if ad != "":
			_addr_edit.text = ad
	if Core.boot_message != "":
		_set_status(Core.boot_message)
		Core.boot_message = ""
		print("EMBER_LOBBY_RETURN %s" % _status.text)

func _remember_lobby(pname: String, addr: String) -> void:
	Core.last_name = pname
	if addr != "":
		Core.last_addr = addr
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value("lobby", "name", Core.last_name)
	cf.set_value("lobby", "addr", Core.last_addr)
	cf.save(SETTINGS_PATH)

func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text

func _process(_delta: float) -> void:
	# M toggles sound on the lobby too (the game world handles it in-game)
	if Input.is_action_just_pressed("toggle_mute"):
		Audio.toggle_mute()
		_refresh_mute_btn()

func _on_mute_pressed() -> void:
	Audio.toggle_mute()
	_refresh_mute_btn()

func _refresh_mute_btn() -> void:
	if _mute_btn != null:
		_mute_btn.text = "Sound: off" if Audio.is_muted() else "Sound: on"

# ── button handlers ────────────────────────────────────────────────────────

func _parse_addr(text: String) -> Dictionary:
	var t := text.strip_edges()
	if t.is_empty():
		t = "127.0.0.1:%d" % DEFAULT_PORT
	var ip := t
	var port := DEFAULT_PORT
	if t.contains(":"):
		var parts := t.split(":")
		ip = parts[0]
		port = int(parts[1]) if parts.size() > 1 else DEFAULT_PORT
	elif t.is_valid_int():
		ip = "127.0.0.1"
		port = int(t)
	return {"ip": ip if ip != "" else "127.0.0.1", "port": port}

func _on_host_pressed() -> void:
	var addr := _parse_addr(_addr_edit.text)
	_start_host(int(addr.port), _name_edit.text)

func _on_join_pressed() -> void:
	_start_join(_addr_edit.text, _name_edit.text)

# ── flows ──────────────────────────────────────────────────────────────────

## First quest's start room, or the sandbox when no quest exists.
## `--room <map-id>` overrides it (dev/screenshot helper).
func _room_to_start() -> String:
	var qid := str(_args.get("quest", ""))
	if qid != "":
		if _args.has("room"):
			# Tile maps (`.tmj`) and M9 painted rooms (`.paint.json`) share
			# the same --room <map-id> dev override.
			for suffix in [".tmj", ".paint.json"]:
				var rp := "res://quests/%s/maps/%s%s" % [qid, str(_args["room"]), suffix]
				if FileAccess.file_exists(rp):
					return rp
		var qr := Quests.room_for_quest(qid)
		if qr != "":
			return qr
	var r := Quests.first_room()
	return r if r != "" else Core.DEV_ROOM

func _start_server(port: int) -> void:
	var err := Net.host_game(port, "", true)
	if err != OK:
		_set_status("could not listen on UDP %d (error %d)" % [port, err])
		printerr("EMBER_SERVER_FAILED port=%d err=%d" % [port, err])
		return
	print("EMBER_SERVER_READY port=%d" % port)
	_enter_game(false, _room_to_start())

func _start_host(port: int, pname: String) -> void:
	_remember_lobby(str(_name_edit.text).strip_edges() if _name_edit != null else pname, "")
	var err := Net.host_game(port, pname, false)
	if err != OK:
		_set_status("could not listen on UDP %d (error %d)" % [port, err])
		printerr("EMBER_HOST_FAILED port=%d err=%d" % [port, err])
		return
	print("EMBER_HOST_READY port=%d" % port)
	_enter_game(false, _room_to_start())

func _start_join(addr_text: String, pname: String) -> void:
	_remember_lobby(pname, addr_text.strip_edges())
	var addr := _parse_addr(addr_text)
	_set_status("connecting to %s:%d …" % [addr.ip, addr.port])
	print("EMBER_CLIENT_CONNECTING %s:%d" % [addr.ip, addr.port])
	var err := Net.join_game(str(addr.ip), int(addr.port), pname)
	if err != OK:
		_set_status("could not connect to %s:%d" % [addr.ip, addr.port])

func _on_joined() -> void:
	_joined = true
	_set_status("connected — waiting for the room…")
	print("EMBER_CLIENT_JOINED roster=%d" % Net.roster.size())

func _on_join_failed(reason: String) -> void:
	_set_status("join failed: " + reason)
	printerr("EMBER_CLIENT_FAILED %s" % reason)

func _on_command(cmd: Dictionary) -> void:
	if str(cmd.get("t", "")) == "start":
		_enter_game(true, str(cmd.get("room", Core.DEV_ROOM)))

func _enter_game(as_client: bool, room_path: String) -> void:
	if _entering:
		return
	_entering = true
	Core.enter_game(room_path, as_client)
	queue_free()
