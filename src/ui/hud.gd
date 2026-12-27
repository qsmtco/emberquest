class_name Hud
extends CanvasLayer
## M7 HUD revamp — a themed FRAME around the game view instead of overlays:
##   top bar   (928×28):  ember logo + EMBERQUEST | contextual prompt | gems + revive cost
##   left      (120×456): PARTY cards (portrait, name, slot-coloured hearts, DOWN/revive)
##                        + YOUR KIT slot grid (active tool gold-framed, key with count)
##   right     (168×456): QUEST scroll (title + checkbox checklist)
##   below     (chat strip, owned by ChatBox): chat + transient system toasts +
##                        modal panels (dialogue / shrine swap / pause / victory)
## Nothing is drawn over the 640×360 game view: GameShell puts the game in a
## SubViewport at (120, 28) and reparents this HUD next to it.

const ICON_DIR := "res://assets/sprites/hud/"
const GOLD := Color("#ffcf6b")
const CREAM := Color("#f2e6cf")
const SOFT := Color("#ffe9b8")
const MUTED := Color("#8a7767")
const FRAME := Color("#6b4a26")
const FRAME_DARK := Color("#5a4020")
const DONE_GREEN := Color("#9fd08a")
const DOWN_RED := Color("#ff6a5c")

var _root: Control
var _prompt: Label
var _prompt_raw: String = ""
var _place: String = ""
var _kit_box: Control
var _points: Label
var _ammo_arrows: int = -1
var _ammo_bombs: int = -1
var _dur_boomerang: int = -1
var _dur_hookshot: int = -1
var _dur_oil: int = -1
var _revive_lbl: Label
var _cards: VBoxContainer
var _slots: GridContainer
var _tool: Label
var _quest_title: Label
var _quest_items: Control
var _quest_done: Label
var _chat: ChatBox = null

var _sig: String = ""
var _quest_sig: String = ""
var _dlg_text: String = ""
var _shrine_open: bool = false
var _shrine_lines: Array = []
var _shrine_sig: String = ""
var _paused: bool = false
var _victory_title: String = ""
var _modal_bb: String = ""

var _tex_hearts: Array = []
var _tex_empties: Array = []
var _icons: Dictionary = {}
var _tex_panel: Texture2D
var _tex_scroll: Texture2D
var _tex_party: Texture2D
var _tex_skull: Texture2D
var _tex_check_off: Texture2D
var _tex_check_on: Texture2D

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tex_panel = _ld(ICON_DIR + "panel_tex.png")
	_tex_scroll = _ld(ICON_DIR + "hud_scroll.png")
	_tex_party = _ld(ICON_DIR + "hud_party.png")
	_tex_skull = _ld(ICON_DIR + "hud_skull.png")
	_tex_check_off = _ld(ICON_DIR + "check_off.png")
	_tex_check_on = _ld(ICON_DIR + "check_on.png")
	for i in 4:
		var hp := ICON_DIR + "heart_s%d.png" % i
		_tex_hearts.append(_ld(hp) if ResourceLoader.exists(hp) else _ld(ICON_DIR + "heart_full.png"))
		var ep := ICON_DIR + "heart_empty_s%d.png" % i
		_tex_empties.append(_ld(ep) if ResourceLoader.exists(ep) else _ld(ICON_DIR + "heart_empty.png"))
	for n in ["bow", "bombs", "hookshot", "boomerang", "hammer", "lantern", "key", "gem", "flame", "coin"]:
		var ip := ICON_DIR + "icon_%s.png" % n
		if ResourceLoader.exists(ip):
			_icons[n] = _ld(ip)
	_root = Control.new()
	_root.name = "Root"
	_root.size = Vector2(GameShell.CANVAS_W, GameShell.CANVAS_H)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_top_bar()
	_build_left_panel()
	_build_right_panel()

func _ld(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

# ── small builders ─────────────────────────────────────────────────────────

func _rect(parent: Node, x: float, y: float, w: float, h: float, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func _label(parent: Node, text: String, x: float, y: float, w: float, h: float, fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, h)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _icon(parent: Node, tex: Texture2D, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = Vector2(x, y)
	t.size = Vector2(w, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## Tiled wood/leather panel background.
func _panel(x: float, y: float, w: float, h: float) -> void:
	var t := TextureRect.new()
	t.texture = _tex_panel
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	t.position = Vector2(x, y)
	t.size = Vector2(w, h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(t)

func _section_header(icon_tex: Texture2D, title: String, y: float) -> void:
	_icon(_root, icon_tex, 6.0, y - 2.0, 16.0, 18.0)
	_label(_root, title, 26.0, y + 2.0, 92.0, 12.0, 8, GOLD)
	_rect(_root, 6, y + 21, 108, 1, FRAME_DARK)

# ── top bar ────────────────────────────────────────────────────────────────

func _build_top_bar() -> void:
	_panel(0, 0, GameShell.CANVAS_W, GameShell.TOP_H)   # bg first: it must sit UNDER the wrapper
	var top := Control.new()
	top.name = "TopBar"
	top.size = Vector2(GameShell.CANVAS_W, GameShell.TOP_H)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	_rect(top, 0, 0, GameShell.CANVAS_W, 1, Color("#3a2a1a"))
	_rect(top, 0, GameShell.TOP_H - 1, GameShell.CANVAS_W, 1, FRAME)
	_icon(top, _icons.get("flame", null) as Texture2D, 8, 4, 14, 20)
	_label(top, "EMBERQUEST", 28, 9, 120, 12, 10, GOLD)
	_prompt = _label(top, "", 150, 9, 520, 14, 9, SOFT)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.name = "Prompt"
	_icon(top, _icons.get("gem", null) as Texture2D, 692, 6, 14, 14)
	_points = _label(top, "0 embers", 708, 10, 74, 12, 9, GOLD)
	_points.name = "Points"
	_icon(top, _tex_hearts[1] if _tex_hearts.size() > 1 else null, 780, 8, 12, 12)
	_revive_lbl = _label(top, "revive 0", 796, 10, 120, 12, 8, MUTED)
	_revive_lbl.name = "Revive"
	_rect(top, 4, 4, 2, 2, FRAME)
	_rect(top, GameShell.CANVAS_W - 6, 4, 2, 2, FRAME)

# ── left panel: party + kit ────────────────────────────────────────────────

func _build_left_panel() -> void:
	var y := GameShell.TOP_H
	var h := GameShell.CANVAS_H - GameShell.TOP_H
	_panel(0, y, GameShell.LEFT_W, h)                    # bg first, wrapper on top
	var left := Control.new()
	left.name = "PartyPanel"
	left.position = Vector2.ZERO
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	_rect(left, GameShell.LEFT_W - 1, y, 1, h, FRAME)
	_rect(left, 0, y + h - 1, GameShell.LEFT_W, 1, FRAME_DARK)
	_section_header(_tex_party, "PARTY", y + 6)
	_cards = VBoxContainer.new()
	_cards.name = "Cards"
	_cards.position = Vector2(6, y + 32)
	_cards.size = Vector2(108, 230)
	_cards.add_theme_constant_override("separation", 4)
	left.add_child(_cards)

	_kit_box = Control.new()
	_kit_box.name = "KitBox"
	_kit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(_kit_box)
	_icon(_kit_box, _icons.get("key", null) as Texture2D, 1.0, 4.0, 13.0, 18.0)
	_label(_kit_box, "YOUR KIT", 18.0, 8.0, 96.0, 12.0, 8, GOLD)
	_rect(_kit_box, 0, 27, 108, 1, FRAME_DARK)
	_slots = GridContainer.new()
	_slots.name = "KitSlots"
	_slots.columns = 4
	_slots.position = Vector2(1, 33)
	_slots.add_theme_constant_override("h_separation", 3)
	_slots.add_theme_constant_override("v_separation", 3)
	_kit_box.add_child(_slots)
	_tool = _label(_kit_box, "", 0, 94, 108, 28, 7, MUTED)
	_tool.name = "ToolHint"
	_tool.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_icon(left, _icons.get("flame", null) as Texture2D, 44, h - 30, 16, 22)
	_layout_kit()

## Keep YOUR KIT right under the party cards so 1-2 player parties don't leave
## a big hole in the left column (the kit slides down as more cards appear).
func _layout_kit() -> void:
	if _kit_box == null or _cards == null:
		return
	_kit_box.position = Vector2(6.0, _cards.position.y + _cards.get_combined_minimum_size().y + 14.0)

func _make_card(pid: int, info: Dictionary, p: Player, local_peer_id: int) -> Control:
	var slot := int(info.get("slot", 0))
	var hp := p.hp if p != null else 0
	var mhp := p.max_hp if p != null else 3
	var dead := p.dead if p != null else false
	var card := Control.new()
	card.custom_minimum_size = Vector2(108, 52)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(card, 0, 0, 108, 52, Color(0.10, 0.068, 0.048, 0.94))
	_rect(card, 0, 0, 2, 52, Net.color_for_slot(slot))
	if int(pid) == local_peer_id:
		_rect(card, 2, 0, 105, 1, Color(0.85, 0.65, 0.3, 0.5))
	# hero portrait = front frame of this slot's cast sheet (M10)
	var atlas := AtlasTexture.new()
	atlas.atlas = _ld("res://assets/sprites/cast/hero-%s.png" % ["green", "red", "blue", "purple"][slot % 4])
	atlas.region = Rect2(0, 0, 256, 256)
	var port := _icon(card, atlas, 5, 10, 32, 32)
	port.name = "Portrait"
	if dead:
		port.modulate = Color(0.55, 0.55, 0.62, 0.5)
	var nm := str(info.get("name", "?")) + (" (you)" if int(pid) == local_peer_id else "")
	var name_l := _label(card, nm, 40, 5, 65, 12, 8, MUTED if dead else CREAM)
	name_l.clip_text = true
	name_l.name = "Name"
	if dead:
		_icon(card, _tex_skull, 40, 20, 13, 13)
		_label(card, "DOWN", 55, 22, 50, 10, 7, DOWN_RED)
		if p != null and p.revive_progress > 0.0:
			_rect(card, 40, 37, 64, 4, Color(0.16, 0.11, 0.08))
			_rect(card, 40, 37, 64.0 * clampf(p.revive_progress, 0.0, 1.0), 4, GOLD)
	else:
		var row := HBoxContainer.new()
		row.position = Vector2(40, 21)
		row.add_theme_constant_override("separation", 1)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)
		for i in mhp:
			var htex: Texture2D = (_tex_hearts[slot % _tex_hearts.size()] if i < hp else _tex_empties[slot % _tex_empties.size()]) as Texture2D
			var h := TextureRect.new()
			h.texture = htex
			h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			h.custom_minimum_size = Vector2(12, 12)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(h)
	return card

func _make_slot(tex: Texture2D, active: bool, count: int) -> Control:
	var root := Control.new()
	root.custom_minimum_size = Vector2(24, 24)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect(root, 0, 0, 24, 24, Color(1.0, 0.82, 0.30, 1.0) if active else Color("#5b4326"))
	_rect(root, 1, 1, 22, 22, Color(0.055, 0.04, 0.032, 0.95))
	if tex != null:
		_icon(root, tex, 4, 4, 16, 16)
	if count > 0:
		var lbl := Label.new()
		lbl.text = "x%d" % count
		lbl.position = Vector2(11, 11)
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", GOLD)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lbl)
	return root

# ── right panel: quest scroll ──────────────────────────────────────────────

func _build_right_panel() -> void:
	var x := GameShell.RIGHT_X
	var y := GameShell.TOP_H
	var w := GameShell.RIGHT_W
	var h := GameShell.CANVAS_H - GameShell.TOP_H
	_panel(x, y, w, h)                                   # bg first, wrapper on top
	var rp := Control.new()
	rp.name = "QuestPanel"
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(rp)
	_rect(rp, x, y, 1, h, FRAME)
	_rect(rp, x, y + 1, w, 1, Color("#3a2a1a"))
	_rect(rp, x, y + h - 1, w, 1, FRAME_DARK)
	_icon(rp, _tex_scroll, x + 8, y + 5, 16, 20)
	_label(rp, "QUEST", x + 30, y + 10, 110, 12, 8, GOLD)
	_rect(rp, x + 6, y + 27, w - 12, 1, FRAME_DARK)
	_quest_title = _label(rp, "", x + 8, y + 32, w - 16, 34, 10, SOFT)
	_quest_title.name = "QuestTitle"
	_quest_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_items = Control.new()
	_quest_items.name = "QuestItems"
	_quest_items.position = Vector2(x + 8, y + 70)
	_quest_items.size = Vector2(w - 16, h - 104)
	_quest_items.clip_contents = true
	_quest_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rp.add_child(_quest_items)
	_quest_done = _label(rp, "", x + 8, y + h - 26, w - 16, 14, 8, GOLD)
	_quest_done.name = "QuestDone"
	_quest_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_done.visible = false
	_icon(rp, _icons.get("flame", null) as Texture2D, x + w * 0.5 - 7, y + h - 22, 14, 18)

# ── public API (same surface the GameWorld already calls) ──────────────────

func attach_chat(chat: ChatBox) -> void:
	_chat = chat
	_modal_bb = "<unset>"
	_resolve_modal()

func refresh(roster: Dictionary, players: Dictionary, local_peer_id: int, points: int = 0, cost: int = 0, keys: int = 0) -> void:
	var ids: Array = roster.keys()
	ids.sort_custom(func(a, b): return int(roster[a].slot) < int(roster[b].slot))
	var me: Player = players.get(local_peer_id)
	var me_tools := ",".join(me.tools) if me != null else ""
	var me_active := me.active_tool if me != null else ""
	var sig := "w%d:%d:k%d:a%d:%d:d%d:%d:%d|%s|%s;" % [points, cost, keys, _ammo_arrows, _ammo_bombs, _dur_boomerang, _dur_hookshot, _dur_oil, me_tools, me_active]
	for pid in ids:
		var info: Dictionary = roster[pid]
		var p: Player = players.get(pid)
		var hp := p.hp if p != null else 0
		var mhp := p.max_hp if p != null else 3
		var dead := p.dead if p != null else false
		var rv := roundi((p.revive_progress if p != null else 0.0) * 20.0)
		sig += "%d:%s:%d:%d:%d:%s:%d:%d;" % [int(pid), str(info.name), int(info.get("slot", 0)), hp, mhp, str(dead), rv, mhp]
	if sig == _sig:
		return
	_sig = sig
	_points.text = "%d embers" % points
	_revive_lbl.text = "revive %d embers" % cost
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	for pid in ids:
		var info2: Dictionary = roster[pid]
		_cards.add_child(_make_card(int(pid), info2, players.get(pid), local_peer_id))
	_layout_kit()
	for c in _slots.get_children():
		_slots.remove_child(c)
		c.queue_free()
	if me != null:
		var list: Array = []
		for t_v in me.tools:
			list.append(str(t_v))
		if keys > 0:
			list.append("key")
		for t_v in list:
			var t := str(t_v)
			var cnt := keys if t == "key" else (_ammo_arrows if t == "bow" else (_ammo_bombs if t == "bombs" else (_dur_boomerang if t == "boomerang" else (_dur_hookshot if t == "hookshot" else (_dur_oil if t == "lantern" else 0)))))
			_slots.add_child(_make_slot(_icons.get(t, null) as Texture2D, t == me.active_tool, cnt))

## M13: shared ammo counts shown as kit-slot badges (bow/bombs).
func set_ammo(a: int, b: int) -> void:
	if a != _ammo_arrows or b != _ammo_bombs:
		_ammo_arrows = a
		_ammo_bombs = b
		_sig = ""


## M14: durability badges for boomerang throws, hookshot uses, lantern oil.
func set_durability(bm: int, hs: int, oil: int) -> void:
	if bm != _dur_boomerang or hs != _dur_hookshot or oil != _dur_oil:
		_dur_boomerang = bm
		_dur_hookshot = hs
		_dur_oil = oil
		_sig = ""


func set_quest(lines: Array) -> void:
	var key := "\n".join(lines)
	if key == _quest_sig:
		return
	_quest_sig = key
	for c in _quest_items.get_children():
		_quest_items.remove_child(c)
		c.queue_free()
	var title := ""
	var items: Array = []
	var done_flag := false
	for ln_v in lines:
		var ln := str(ln_v).strip_edges()
		if ln == "":
			continue
		if ln.begins_with("QUEST COMPLETE:"):
			done_flag = true
			title = ln.substr("QUEST COMPLETE:".length()).strip_edges()
		elif ln.begins_with("QUEST:"):
			title = ln.substr("QUEST:".length()).strip_edges()
		elif ln.begins_with("[x]") or ln.begins_with("[X]"):
			items.append({"done": true, "text": ln.substr(3).strip_edges()})
		elif ln.begins_with("[ ]"):
			items.append({"done": false, "text": ln.substr(3).strip_edges()})
		else:
			items.append({"done": false, "text": ln, "plain": true})
	if title == "" and not items.is_empty() and not (items[0] as Dictionary).has("plain"):
		title = str((items[0] as Dictionary).text)
		items.pop_front()
	_quest_title.text = title
	_quest_title.visible = title != ""
	if items.is_empty():
		var l := Label.new()
		l.text = "Nothing to do — wander, explore,\nhelp a dragon maybe."
		l.add_theme_font_size_override("font_size", 8)
		l.add_theme_color_override("font_color", MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size = Vector2(GameShell.RIGHT_W - 16, 30)
		_quest_items.add_child(l)
	else:
		var y := 0.0
		for it_v in items:
			var it: Dictionary = it_v
			var txt := str(it.text)
			var done := bool(it.done)
			var plain := bool(it.get("plain", false))
			# ~29 chars per line at font 8 in the 136 px text column
			var nlines: int = maxi(1, int(ceil(float(txt.length()) / 29.0)))
			if not plain:
				var cb := TextureRect.new()
				cb.texture = _tex_check_on if done else _tex_check_off
				cb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				cb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				cb.position = Vector2(0, y + 1)
				cb.size = Vector2(12, 12)
				cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_quest_items.add_child(cb)
			var l := Label.new()
			l.text = txt
			l.position = Vector2(16 if not plain else 0, y)
			l.size = Vector2(GameShell.RIGHT_W - 32 if not plain else GameShell.RIGHT_W - 16, nlines * 12 + 2)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 8)
			l.add_theme_color_override("font_color", DONE_GREEN if done else CREAM)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_quest_items.add_child(l)
			y += nlines * 11.5 + 4.0
	_quest_done.visible = done_flag
	_quest_done.text = "★  QUEST COMPLETE  ★" if done_flag else ""

func set_tool(text: String) -> void:
	if _tool != null and _tool.text != text:
		_tool.text = text

func set_prompt(text: String) -> void:
	_prompt_raw = text
	_apply_prompt()

## Current room name shown in the top bar when no contextual prompt is active.
func set_place(text: String) -> void:
	_place = text
	_apply_prompt()

func _apply_prompt() -> void:
	if _prompt == null:
		return
	var txt := _prompt_raw if _prompt_raw != "" else _place
	if _prompt.text == txt:
		return
	_prompt.text = txt
	_prompt.add_theme_color_override("font_color", SOFT if _prompt_raw != "" else MUTED)

func set_dialogue(text: String) -> void:
	if text == _dlg_text:
		return
	_dlg_text = text
	_resolve_modal()

func set_shrine_menu(open: bool, lines: Array) -> void:
	var key := ("1|" + "|".join(lines)) if open else "0"
	if key == _shrine_sig:
		return
	_shrine_sig = key
	_shrine_open = open
	_shrine_lines = lines.duplicate()
	_resolve_modal()

func set_paused(p: bool) -> void:
	if p == _paused:
		return
	_paused = p
	_resolve_modal()

func show_victory(title: String) -> void:
	if title == "" or title == _victory_title:
		return
	_victory_title = title
	_resolve_modal()

func hide_victory() -> void:
	if _victory_title == "":
		return
	_victory_title = ""
	_resolve_modal()

func is_victory_visible() -> bool:
	return _victory_title != ""

## Transient notice → gold "◆ …" line at the bottom of the chat strip.
func toast(text: String) -> void:
	if _chat != null:
		_chat.push_system(text)

# ── modal routing: dialogue / shrine / pause / victory live in the chat strip ──

func _esc(s: String) -> String:
	return s.replace("[", "[lb]")

func _resolve_modal() -> void:
	var bb := ""
	if _victory_title != "":
		bb = "[center][color=#ffcf6b][font_size=13]★  QUEST COMPLETE  ★[/font_size][/color]\n[color=#ffe9b8]%s[/color]\n[color=#8a7767]Press E or Space to continue[/color][/center]" % _esc(_victory_title)
	elif _dlg_text != "":
		bb = "[color=#ffcf6b]DIALOGUE[/color]   [color=#8a7767]E / Space — continue[/color]\n[color=#f2e6cf]%s[/color]" % _esc(_dlg_text)
	elif _shrine_open:
		var parts: Array = []
		for i in _shrine_lines.size():
			var ln := _esc(str(_shrine_lines[i]))
			if i == 0:
				parts.append("[color=#ffcf6b]%s[/color]" % ln)
			elif ln != "":
				parts.append("[color=#f2e6cf]%s[/color]" % ln)
		bb = "[color=#ffcf6b]★[/color] " + "\n".join(parts)
	elif _paused:
		bb = "[center][color=#ffcf6b][font_size=12]PAUSED[/font_size][/color]\n[color=#8a7767]Esc — resume[/color][/center]"
	if bb == _modal_bb:
		return
	_modal_bb = bb
	if _chat != null:
		_chat.set_modal(bb)
