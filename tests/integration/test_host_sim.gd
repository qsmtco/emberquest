extends GdUnitTestSuite
## M2 integration (in-process host): runs a real host GameWorld in the test
## process and drives extra party members through Net's roster + intent signals
## (no sockets needed) to exercise toolkit split, plates→gates, revives,
## shrine swaps and pickups.

const PORT := 7955

var world: GameWorld
var _pid_next := 201

func before_test() -> void:
	Net.host_game(PORT, "Hostie", false)
	Core.enter_game(Core.DEV_ROOM, false)
	for i in 60:
		await get_tree().process_frame
		if Core.world != null and is_instance_valid(Core.world):
			world = Core.world as GameWorld
			if world != null and world.room != null:
				break
	assert_object(world).is_not_null()
	await _wait_physics(3)

func after_test() -> void:
	Net.leave_game()
	get_tree().paused = false
	if world != null and is_instance_valid(world):
		if get_tree().current_scene == world:
			get_tree().current_scene = null
		world.queue_free()
	world = null
	Core.world = null
	await get_tree().process_frame

func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

## Add a fake party member to the host roster and drive its intents directly.
func _fake_join(pname: String) -> Player:
	var pid := _pid_next
	_pid_next += 1
	Net.roster[pid] = {"name": pname, "slot": Net.free_slot(Net.roster)}
	Net.roster_changed.emit()
	var p: Player = world.players.get(pid)
	assert_object(p).is_not_null()
	return p

func _intent(pid: int, d: Dictionary) -> void:
	var base := {"m": [0.0, 0.0], "a": false, "i": false}
	for k in d:
		base[k] = d[k]
	Net.intent_received.emit(pid, base)

func test_toolkit_rebalances_when_the_party_grows() -> void:
	var p1: Player = world.players.get(1)
	assert_object(p1).is_not_null()
	assert_int(p1.tools.size()).is_equal(6)     # solo: full kit
	var p2 := await _fake_join("Ace")
	assert_int(p1.tools.size()).is_equal(3)     # 2 players: split 3/3
	assert_int(p2.tools.size()).is_equal(3)
	var union := {}
	for t in p1.tools:
		union[t] = true
	for t in p2.tools:
		union[t] = true
	assert_int(union.size()).is_equal(6)
	var p3 := await _fake_join("Blaze")
	var p4 := await _fake_join("Cyra")
	assert_int(p3.tools.size()).is_equal(1)     # 4 players: one tool each
	assert_int(p4.tools.size()).is_equal(1)
	assert_bool(Toolkit.valid_distribution({1: p1.tools, 2: p2.tools, 3: p3.tools, 4: p4.tools})).is_true()

func test_enemy_count_scales_with_party() -> void:
	assert_int(world.slimes.size()).is_equal(3)   # 1 player
	var _p2 := await _fake_join("Ace")
	await _wait_physics(2)
	assert_int(world.slimes.size()).is_equal(4)   # 2 players -> enemy_count(3,2) = 4
	var _p3 := await _fake_join("Blaze")
	await _wait_physics(2)
	assert_int(world.slimes.size()).is_equal(5)

func test_pressure_plate_opens_and_closes_gate() -> void:
	var p2 := await _fake_join("Ace")
	var gate: Gate = world.gates.get("gate-a")
	var plate: PressurePlate = world.plates.get("plate-a")
	assert_object(gate).is_not_null()
	assert_object(plate).is_not_null()
	await _wait_physics(3)
	assert_bool(gate.open).is_false()
	assert_bool(plate.active).is_false()
	# Ace walks onto the plate
	p2.position = plate.position
	await _wait_physics(3)
	assert_bool(plate.active).is_true()
	assert_bool(gate.open).is_true()
	# steps off → gate closes again
	p2.position = plate.position + Vector2(90, 0)
	await _wait_physics(3)
	assert_bool(plate.active).is_false()
	assert_bool(gate.open).is_false()

func test_ghost_is_revived_by_a_teammate_for_points() -> void:
	var ghost := await _fake_join("Ghostie")
	var saver := await _fake_join("Saver")
	world.points = 100
	ghost.invuln = 0.0
	ghost.take_damage(10)
	assert_bool(ghost.dead).is_true()
	assert_str(ghost.state).is_equal("ghost")
	# Saver stands next to the ghost and holds interact
	saver.position = ghost.position + Vector2(8, 0)
	_intent(saver.peer_id, {"i": true})
	await _wait_physics(8)
	assert_bool(ghost.dead).is_true()          # still mid-revive (1.0 s hold)
	assert_float(ghost.revive_progress).is_greater(0.0)
	await _wait_physics(62)
	assert_bool(ghost.dead).is_false()
	assert_int(ghost.hp).is_equal(ghost.max_hp)
	assert_float(ghost.invuln).is_greater(0.0)
	assert_int(world.points).is_equal(100 - Balance.revive_cost(0))
	assert_int(world.revives_done).is_equal(1)

func test_revive_refused_when_the_party_cannot_pay() -> void:
	var ghost := await _fake_join("Ghostie")
	var saver := await _fake_join("Saver")
	world.points = 10
	ghost.invuln = 0.0
	ghost.take_damage(10)
	saver.position = ghost.position + Vector2(8, 0)
	_intent(saver.peer_id, {"i": true})
	await _wait_physics(75)
	assert_bool(ghost.dead).is_true()           # not enough points → still down
	assert_int(world.points).is_equal(10)
	assert_float(ghost.revive_progress).is_less(1.0)

func test_ghost_ping_sets_marker() -> void:
	var ghost := await _fake_join("Ghostie")
	ghost.invuln = 0.0
	ghost.take_damage(10)
	assert_bool(ghost.dead).is_true()
	_intent(ghost.peer_id, {"a": true})
	await _wait_physics(2)
	assert_float(ghost.ping_t).is_greater(0.0)
	assert_bool(ghost.snapshot().get("pg", 0.0) > 0.0).is_true()

func test_shrine_swap_only_works_at_the_shrine() -> void:
	var ace := await _fake_join("Ace")
	var hostie: Player = world.players.get(1)
	var give: String = ace.tools[0]
	var get: String = hostie.tools[0]
	# far from the shrine: refused
	ace.position = Vector2(40, 40)
	_intent(ace.peer_id, {"swap": {"to": 1, "give": give, "get": get}})
	await _wait_physics(2)
	assert_bool(ace.tools.has(give)).is_true()
	assert_bool(hostie.tools.has(get)).is_true()
	# at the shrine: applied
	ace.position = world.shrines[0] + Vector2(4, 0)
	_intent(ace.peer_id, {"swap": {"to": 1, "give": give, "get": get}})
	await _wait_physics(2)
	assert_bool(ace.tools.has(get)).is_true()
	assert_bool(ace.tools.has(give)).is_false()
	assert_bool(hostie.tools.has(give)).is_true()
	assert_bool(Toolkit.valid_distribution({1: hostie.tools, ace.peer_id: ace.tools})).is_true()
	# swapping a tool nobody holds is refused
	_intent(ace.peer_id, {"swap": {"to": 1, "give": "hammer" if not ace.tools.has("hammer") else "hookshot", "get": "bow" if hostie.tools.has("bow") else "lantern"}})
	await _wait_physics(2)
	assert_bool(Toolkit.valid_distribution({1: hostie.tools, ace.peer_id: ace.tools})).is_true()

func test_slime_drops_a_heart_that_heals_a_hurt_hero() -> void:
	var ace := await _fake_join("Ace")
	var s: Slime = world.slimes[0]
	# park the other slimes far away (a scaling-spawned one lands next to this
	# slime and would hurt the test player)
	for other_v in world.slimes:
		var other: Slime = other_v
		if other != s:
			other.position = Vector2(40, 40) + Vector2(randf_range(-6, 6), randf_range(-6, 6))
	var drop_pos: Vector2 = s.position
	s.take_hit(99)
	await _wait_physics(3)
	assert_int(world.pickups.size()).is_equal(1)
	var pk: Pickup = world.pickups.values()[0]
	assert_vector(pk.position).is_equal(drop_pos)
	ace.hp = 1
	ace.position = pk.position
	await _wait_physics(3)
	assert_int(ace.hp).is_equal(2)
	assert_int(world.pickups.size()).is_equal(0)
