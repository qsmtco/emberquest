extends Node
## Net autoload — ENet sessions for 1–4 online players (host-authoritative).
##
## M1 protocol (all RPCs live on this autoload, path /root/Net):
##   client → host  _hello_rpc(name)            reliable   join request
##   host → client  _welcome_rpc(roster)        reliable   join accepted + roster
##   host → all     _roster_rpc(roster)         reliable   roster changes
##   host → client  _kick_rpc(reason)           reliable   lobby full
##   host → client  _cmd_rpc(cmd)               reliable   {"t":"start","room":...}
##   client → host  _intent_rpc(intent)         unreliable {"m":[x,y],"a":bool}
##   host → all     _snap_rpc(snap)             unreliable world state @ ~30 Hz

const DEFAULT_PORT := 7930
const MAX_CLIENTS := 4   # ENet peers the server accepts
const MAX_PARTY := 4     # total players incl. a non-dedicated host
const COLORS: Array[Color] = [
	Color("#5ce15c"), Color("#ff6a5c"), Color("#5c9cff"), Color("#c86bff"),
]
## M7 chat: party chat relayed by the host (reliable), last CHAT_MAX lines kept
## for this session + the last 20 sent to late joiners.
const CHAT_MAX := 50
const CHAT_MAX_LEN := 120

enum Mode { NONE, HOST, CLIENT }

var mode: int = Mode.NONE
var dedicated: bool = false
var local_peer_id: int = 0
var roster: Dictionary = {}  # peer_id -> {"name": String, "slot": int}
var chat_log: Array = []     # [{from: String, text: String, slot: int}]
var _pending_name := "Hero"

signal hosted
signal joined
signal join_failed(reason: String)
signal disconnected(reason: String)
signal roster_changed
signal peer_left(peer_id: int)
signal intent_received(peer_id: int, intent: Dictionary)
signal snapshot_received(snap: Dictionary)
signal command_received(cmd: Dictionary)
signal chat_received(entry: Dictionary)
signal chat_restored

static func color_for_slot(slot: int) -> Color:
	return COLORS[slot % COLORS.size()]

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

# ── lifecycle ──────────────────────────────────────────────────────────────

func host_game(port: int = DEFAULT_PORT, player_name: String = "Hero", p_dedicated: bool = false) -> int:
	leave_game()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	dedicated = p_dedicated
	local_peer_id = 1
	roster = {}
	if not p_dedicated:
		roster[1] = {"name": _clean_name(player_name), "slot": 0}
	hosted.emit()
	roster_changed.emit()
	return OK

func join_game(ip: String, port: int = DEFAULT_PORT, player_name: String = "Hero") -> int:
	leave_game()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		join_failed.emit("could not reach %s:%d (error %d)" % [ip, port, err])
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_pending_name = _clean_name(player_name)
	local_peer_id = 0
	return OK

func leave_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = Mode.NONE
	dedicated = false
	local_peer_id = 0
	roster = {}
	chat_log.clear()

func has_clients() -> bool:
	return mode == Mode.HOST and multiplayer.get_peers().size() > 0

# ── multiplayer signal handlers ────────────────────────────────────────────

func _on_peer_connected(_id: int) -> void:
	# The client greets us with _hello_rpc right after connecting.
	pass

func _on_peer_disconnected(id: int) -> void:
	if mode == Mode.HOST and roster.has(id):
		roster.erase(id)
		peer_left.emit(id)
		roster_changed.emit()
		_broadcast_roster()

func _on_connected_to_server() -> void:
	_hello_rpc.rpc_id(1, _pending_name)

func _on_connection_failed() -> void:
	if mode == Mode.CLIENT:
		call_deferred("leave_game")
		join_failed.emit("connection failed")

func _on_server_disconnected() -> void:
	if mode == Mode.CLIENT:
		call_deferred("leave_game")
		disconnected.emit("server closed the connection")

# ── RPCs ───────────────────────────────────────────────────────────────────

@rpc("any_peer", "call_remote", "reliable")
func _hello_rpc(player_name: String) -> void:
	if mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if roster.size() >= MAX_PARTY:
		_kick_rpc.rpc_id(id, "lobby full")
		return
	roster[id] = {"name": _clean_name(player_name), "slot": _free_slot()}
	_welcome_rpc.rpc_id(id, roster)
	_broadcast_roster()
	roster_changed.emit()
	if not chat_log.is_empty():
		_chat_history_rpc.rpc_id(id, chat_log.slice(maxi(0, chat_log.size() - 20)))

@rpc("authority", "call_remote", "reliable")
func _welcome_rpc(new_roster: Dictionary) -> void:
	roster = new_roster
	local_peer_id = multiplayer.get_unique_id()
	joined.emit()
	roster_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _roster_rpc(new_roster: Dictionary) -> void:
	roster = new_roster
	roster_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _kick_rpc(reason: String) -> void:
	join_failed.emit(reason)
	call_deferred("leave_game")

@rpc("authority", "call_remote", "reliable")
func _cmd_rpc(cmd: Dictionary) -> void:
	command_received.emit(cmd)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _intent_rpc(intent: Dictionary) -> void:
	if mode != Mode.HOST:
		return
	intent_received.emit(multiplayer.get_remote_sender_id(), intent)

@rpc("authority", "call_remote", "unreliable_ordered")
func _snap_rpc(snap: Dictionary) -> void:
	snapshot_received.emit(snap)

# ── chat (M7) ──────────────────────────────────────────────────────────────

@rpc("any_peer", "call_remote", "reliable")
func _chat_rpc(text: String) -> void:
	if mode != Mode.HOST:
		return
	var id := multiplayer.get_remote_sender_id()
	if not roster.has(id):
		return
	var t := sanitise_chat(text)
	if t == "":
		return
	var info: Dictionary = roster[id]
	var nm := str(info.get("name", "Hero"))
	var sl := int(info.get("slot", 0))
	_chat_append(nm, t, sl)
	if has_clients():
		_chat_broadcast_rpc.rpc(nm, t, sl)

@rpc("authority", "call_remote", "reliable")
func _chat_broadcast_rpc(from_name: String, text: String, slot: int) -> void:
	_chat_append(from_name, text, slot)

@rpc("authority", "call_remote", "reliable")
func _chat_history_rpc(lines: Array) -> void:
	chat_log = lines.duplicate()
	chat_restored.emit()

## Strip control characters, collapse newlines/tabs to spaces, trim and cap the
## length. Pure — unit tested.
static func sanitise_chat(text: String) -> String:
	var s := text.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	var out := ""
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 32 and c != 127:
			out += String.chr(c)
	out = out.strip_edges()
	if out.length() > CHAT_MAX_LEN:
		out = out.substr(0, CHAT_MAX_LEN).strip_edges()
	return out

func _chat_append(from_name: String, text: String, slot: int) -> Dictionary:
	var e := {"from": from_name, "text": text, "slot": slot}
	chat_log.append(e)
	while chat_log.size() > CHAT_MAX:
		chat_log.pop_front()
	chat_received.emit(e)
	return e

## Local chat send: the host shows the line at once (own name, own slot) and
## relays it to every client; a client asks the host, which validates the text
## against the roster and broadcasts it.
func send_chat(text: String) -> void:
	var t := sanitise_chat(text)
	if t == "":
		return
	if mode == Mode.HOST:
		var info: Dictionary = roster.get(1, {"name": "Host", "slot": 0})
		var nm := str(info.get("name", "Hero"))
		var sl := int(info.get("slot", 0))
		_chat_append(nm, t, sl)
		if has_clients():
			_chat_broadcast_rpc.rpc(nm, t, sl)
	elif mode == Mode.CLIENT:
		_chat_rpc.rpc_id(1, t)

# ── send helpers ───────────────────────────────────────────────────────────

func _broadcast_roster() -> void:
	if has_clients():
		_roster_rpc.rpc(roster)

func send_command_to(peer_id: int, cmd: Dictionary) -> void:
	if mode == Mode.HOST:
		_cmd_rpc.rpc_id(peer_id, cmd)

func send_intent(intent: Dictionary) -> void:
	if mode == Mode.CLIENT:
		_intent_rpc.rpc_id(1, intent)

func send_snapshot(snap: Dictionary) -> void:
	# Only peers that finished the hello handshake (they are in the roster);
	# a peer that merely connected at the ENet level has no player yet.
	if mode != Mode.HOST:
		return
	for pid in roster.keys():
		if int(pid) != 1:
			_snap_rpc.rpc_id(int(pid), snap)

# ── helpers ────────────────────────────────────────────────────────────────

static func _clean_name(n: String) -> String:
	var s := n.strip_edges().replace("\n", " ").replace("\t", " ")
	if s.is_empty():
		s = "Hero"
	return s.substr(0, 16)

## Lowest unused slot in 0..MAX_CLIENTS (pure — unit tested).
static func free_slot(p_roster: Dictionary) -> int:
	var used := {}
	for pid in p_roster:
		used[int(p_roster[pid].slot)] = true
	for i in MAX_PARTY:
		if not used.has(i):
			return i
	return p_roster.size() % COLORS.size()

func _free_slot() -> int:
	return free_slot(roster)
