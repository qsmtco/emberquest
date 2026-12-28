class_name SnapCodec
extends RefCounted
## Compact wire format for world snapshots. Arrays of 32-bit ints keep even a
## full 4-player + 6-enemy snapshot well under the ENet MTU (~1392 B), so
## unreliable_ordered snapshots are not fragmented.
##
## Snapshot dict:
##   {"f": frame, "room": path,
##    "pl": [[pid, x10, y10, dir, state, hp, max_hp, dead, [tools], rv_pct, pg10], ...],
##    "sl": [[eid, x10, y10, hp, dead], ...],
##    "ga": {gate_name: 0|1}, "pt": {plate_name: 0|1},
##    "pk": [[uid, x10, y10, kind_id], ...],
##    "pts": points, "rv": revives_done}

const STATE_NAMES: Array[String] = ["idle", "walk", "attack", "ghost"]
const PICKUP_KINDS: Array[String] = ["heart"]
const ENEMY_KINDS: Array[String] = ["core:slime", "core:skeleton", "core:pig", "core:bat", "core:mushroom", "core:spider", "core:ghost", "core:goblin", "core:mimic", "core:stone-golem"]
const TOOL_NAMES: Array[String] = ["", "bow", "bombs", "hookshot", "boomerang", "hammer", "lantern"]
const PROJ_KINDS: Array[String] = ["arrow", "bomb", "boomerang"]

static func state_id(s: String) -> int:
	var i := STATE_NAMES.find(s)
	return i if i >= 0 else 0

static func state_name(id: int) -> String:
	return STATE_NAMES[clampi(id, 0, STATE_NAMES.size() - 1)]

static func i10(v: float) -> int:
	return roundi(v * 10.0)

static func f10(i: int) -> float:
	return float(i) / 10.0

static func encode_player(p: Player) -> Array:
	return [
		p.peer_id, i10(p.position.x), i10(p.position.y), p.facing,
		state_id(p.state), p.hp, p.max_hp, 1 if p.dead else 0,
		p.tools.duplicate(), roundi(p.revive_progress * 100.0), roundi(p.ping_t * 10.0),
		p.active_tool,
	]

static func decode_player(a: Array) -> Dictionary:
	return {
		"p": int(a[0]), "x": f10(int(a[1])), "y": f10(int(a[2])), "d": int(a[3]),
		"s": state_name(int(a[4])), "hp": int(a[5]), "mhp": int(a[6]),
		"dead": bool(int(a[7])), "t": a[8],
		"rv": float(int(a[9])) / 100.0, "pg": f10(int(a[10])),
		"at": str(a[11]) if a.size() > 11 else "",
	}

static func kind_id(kind: String, table: Array) -> int:
	var i := table.find(kind)
	return i if i >= 0 else 0

static func encode_slime(s: Slime) -> Array:
	return [s.eid, i10(s.position.x), i10(s.position.y), s.hp, 1 if s.dead else 0,
		kind_id(s.kind, ENEMY_KINDS)]

static func decode_slime(a: Array) -> Dictionary:
	var kt := clampi(int(a[5]) if a.size() > 5 else 0, 0, ENEMY_KINDS.size() - 1)
	return {
		"e": int(a[0]), "x": f10(int(a[1])), "y": f10(int(a[2])),
		"hp": int(a[3]), "dead": bool(int(a[4])), "k": ENEMY_KINDS[kt],
	}

static func encode_projectile(p: Dictionary) -> Array:
	var kind := str(p.get("kind", "arrow"))
	var pos: Vector2 = p.get("pos", Vector2.ZERO)
	var dir: Vector2 = p.get("dir", Vector2.ZERO)
	return [int(p.get("id", 0)), i10(pos.x), i10(pos.y), kind_id(kind, PROJ_KINDS), i10(dir.x), i10(dir.y)]

static func decode_projectile(a: Array) -> Dictionary:
	var pos := Vector2(f10(int(a[1])), f10(int(a[2])))
	var kt := clampi(int(a[3]) if a.size() > 3 else 0, 0, PROJ_KINDS.size() - 1)
	var dir := Vector2.ZERO
	if a.size() > 5:
		dir = Vector2(f10(int(a[4])), f10(int(a[5])))
	return {"id": int(a[0]), "x": pos.x, "y": pos.y, "k": PROJ_KINDS[kt], "dx": dir.x, "dy": dir.y}

static func encode_pickup(pk: Pickup) -> Array:
	var kind_id := maxi(0, PICKUP_KINDS.find(pk.kind))
	return [pk.uid, i10(pk.position.x), i10(pk.position.y), kind_id]

static func decode_pickup(a: Array) -> Dictionary:
	return {
		"u": int(a[0]), "x": f10(int(a[1])), "y": f10(int(a[2])),
		"k": PICKUP_KINDS[clampi(int(a[3]), 0, PICKUP_KINDS.size() - 1)],
	}
