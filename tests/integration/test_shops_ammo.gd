extends GdUnitTestSuite
## M13: embers rename, shared finite ammo + emergency cache, shop buys
## (host-validated intent {"shop": {...}}), food/inn/armory effects,
## ammo pickup restock, HUD embers/ammo display. Durability wear is M14.

const QUEST_ID := "01-save-the-baby-dragon"
const PORT := 7989

var world: GameWorld
var _player: Player

func _cleanup() -> void:
	Net.leave_game()
	get_tree().paused = false
	Core.clear_game()
	world = null
	_player = null

func after_test() -> void:
	_cleanup()

func _wait_physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _intent(d: Dictionary) -> void:
	var base := {"m": [0.0, 0.0], "a": false, "i": false}
	for k in d:
		base[k] = d[k]
	Net.intent_received.emit(_player.peer_id, base)

func _buy(shop: String, item: String) -> void:
	_intent({"shop": {"shop": shop, "item": item}})
	await _wait_physics(3)

func _goto_room(map_id: String, suffix: String) -> void:
	world._change_room(map_id, "from-village")
	for i in 240:
		if world.room_path.ends_with(suffix):
			break
		await get_tree().physics_frame
	assert_bool(world.room_path.ends_with(suffix)).is_true()
	await _wait_physics(2)

func _cycle_to(tool: String) -> void:
	for i in 12:
		if _player.active_tool == tool:
			return
		_intent({"c": true})
		await _wait_physics(3)
	assert_str(_player.active_tool).is_equal(tool)

func test_shops_ammo_and_embers() -> void:
	Net.host_game(PORT, "", true)
	Core.enter_game(Quests.room_for_quest(QUEST_ID), false)
	for i in 120:
		await get_tree().process_frame
		if Core.world != null and is_instance_valid(Core.world):
			world = Core.world as GameWorld
			if world != null and world.room != null:
				break
	assert_object(world).is_not_null()
	await _wait_physics(3)
	Net.roster[301] = {"name": "P1", "slot": Net.free_slot(Net.roster)}
	Net.roster_changed.emit()
	await _wait_physics(2)
	_player = world.players.get(301)
	assert_object(_player).is_not_null()
	_player.invuln = 99999.0
	# starting state: shared ammo stock + tier 1 sword
	assert_int(world.ammo_arrows).is_equal(10)
	assert_int(world.ammo_bombs).is_equal(4)
	assert_int(world.sword_tier).is_equal(1)
	assert_int(world.points).is_equal(Balance.start_points())
	# HUD shows embers, not points
	await _wait_physics(5)
	var pts_lbl := world.hud.find_child("Points", true, false) as Label
	assert_object(pts_lbl).is_not_null()
	assert_bool(pts_lbl.text.contains("embers")).is_true()

	# ── weapon shop purchases ──
	await _goto_room("weapon-shop", "weapon-shop.paint.json")
	_player.position = Vector2(300, 200)  # south of counter, keeper (300,96)
	world.points = 100
	await _buy("weapon-shop", "arrows")
	assert_int(world.ammo_arrows).is_equal(15)
	assert_int(world.points).is_equal(95)
	await _buy("weapon-shop", "sword2")
	assert_int(world.sword_tier).is_equal(2)
	assert_int(world.points).is_equal(55)
	await _buy("weapon-shop", "sword2")  # already owned: no-op
	assert_int(world.sword_tier).is_equal(2)
	assert_int(world.points).is_equal(55)
	world.points = 150
	await _buy("weapon-shop", "sword3")
	assert_int(world.sword_tier).is_equal(3)
	assert_int(world.points).is_equal(50)
	# too far from the keeper: refused
	_player.position = Vector2(100, 300)
	await _buy("weapon-shop", "arrows")
	assert_int(world.ammo_arrows).is_equal(15)
	assert_int(world.points).is_equal(50)
	# not enough embers: refused
	_player.position = Vector2(300, 200)
	world.points = 3
	await _buy("weapon-shop", "bombs")
	assert_int(world.ammo_bombs).is_equal(4)
	assert_int(world.points).is_equal(3)

	# ── finite ammo + emergency cache ──
	await _cycle_to("bow")
	world.ammo_arrows = 0
	world.points = 3  # below the 5-ember pack price
	_intent({"u": true})
	await _wait_physics(5)
	assert_int(world.ammo_arrows).is_equal(4)  # cache +5, shot spends 1
	assert_int(world.projectiles.size()).is_greater(0)
	_intent({"u": true})
	await _wait_physics(5)
	assert_int(world.ammo_arrows).is_equal(3)
	await _cycle_to("bombs")
	world.ammo_bombs = 0
	world.points = 50  # can afford restock: no emergency cache, shot refused
	var bombs_before := 0
	for pj_v in world.projectiles:
		if str((pj_v as Dictionary).get("kind", "")) == "bomb":
			bombs_before += 1
	_intent({"u": true})
	await _wait_physics(5)
	assert_int(world.ammo_bombs).is_equal(0)
	var bombs_after := 0
	for pj_v in world.projectiles:
		if str((pj_v as Dictionary).get("kind", "")) == "bomb":
			bombs_after += 1
	assert_int(bombs_after).is_equal(bombs_before)

	# ── food shop ──
	await _goto_room("food-shop", "food-shop.paint.json")
	_player.position = Vector2(320, 220)
	_player.hp = 1
	world.points = 20
	await _buy("food-shop", "bread")
	assert_int(_player.hp).is_equal(2)
	assert_int(world.points).is_equal(17)
	world.points = 30
	await _buy("food-shop", "feast")
	assert_int(_player.hp).is_equal(3)  # capped at max
	assert_int(world.points).is_equal(10)

	# ── inn rest = full heal + save point ──
	await _goto_room("inn", "inn.paint.json")
	_player.position = Vector2(380, 200)
	_player.hp = 1
	world.points = 20
	await _buy("inn", "rest")
	assert_int(_player.hp).is_equal(_player.max_hp)
	assert_int(world.points).is_equal(10)
	assert_str(str(world._inn_save.get("room", ""))).is_equal("village")

	# ── armory tiers (wear/durability is M14) ──
	await _goto_room("armory", "armory.paint.json")
	_player.position = Vector2(512, 200)
	world.points = 100
	await _buy("armory", "leather")
	assert_int(world.armor_tier).is_equal(1)
	await _buy("armory", "leather")  # owned: no-op
	assert_int(world.armor_tier).is_equal(1)
	await _buy("armory", "chain")
	assert_int(world.armor_tier).is_equal(2)
	world.points = 10
	await _buy("armory", "shield")  # 40 > 10: refused
	assert_int(world.shield_tier).is_equal(0)

	# ── ammo pickup restocks the shared pool ──
	var arrows_before := world.ammo_arrows
	world._spawn_pickup("arrow", _player.position)
	await _wait_physics(6)
	assert_int(world.ammo_arrows).is_equal(arrows_before + 1)
	_cleanup()
