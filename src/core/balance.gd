class_name Balance
extends RefCounted
## Point economy + difficulty scaling rules (numbers from config.json).

## Points earned for an event kind ("slime", "skeleton", "secret", ...).
static func earn(kind: String) -> int:
	var earn_map: Variant = Config.section("points").get("earn", {})
	if typeof(earn_map) == TYPE_DICTIONARY:
		return int((earn_map as Dictionary).get(kind, 0))
	return 0

static func start_points() -> int:
	return int(Config.num("points", "start", 0))

## Revive cost escalates with each revive performed in the session.
static func revive_cost(revives_done: int) -> int:
	var base := int(Config.num("points", "revive_base", 40))
	var step := int(Config.num("points", "revive_step", 10))
	return base + step * maxi(0, revives_done)

## Enemy count scales with party size (base count at 1 player).
static func enemy_count(base_count: int, party_size: int) -> int:
	var per := Config.num("enemy_scaling", "count_per_extra_player", 0.35)
	var n := float(base_count) * (1.0 + per * float(maxi(party_size, 1) - 1))
	return maxi(1, roundi(n))

## Enemy max HP scales with party size (base HP at 1 player, min 1).
static func enemy_hp(base_hp: int, party_size: int) -> int:
	var per := Config.num("enemy_scaling", "hp_per_extra_player", 0.25)
	var n := float(base_hp) * (1.0 + per * float(maxi(party_size, 1) - 1))
	return maxi(1, roundi(n))
