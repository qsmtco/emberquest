extends GdUnitTestSuite
## M3: quest logic — registry lookups + QuestDirector evaluating the demo
## quest's objectives through the real Events bus (world == null, no tree).

var director: QuestDirector

func before_test() -> void:
	director = QuestDirector.new()
	assert_bool(director.start_quest("00-demo-quest", null)).is_true()

func after_test() -> void:
	if director != null:
		director.free()
		director = null

func test_registry_knows_the_demo_quest() -> void:
	assert_bool(Quests.manifests.has("00-demo-quest")).is_true()
	# quest 01 has order 1, the demo quest 100 → first_room is quest 01's clearing
	assert_str(Quests.first_room()).is_equal("res://quests/01-save-the-baby-dragon/maps/overworld-clearing.paint.json")
	assert_str(Quests.quest_starting_at("res://quests/00-demo-quest/maps/clearing.tmj")).is_equal("00-demo-quest")
	assert_str(Quests.map_id_for_room("00-demo-quest", "res://quests/00-demo-quest/maps/clearing.tmj")).is_equal("clearing")
	assert_str(Quests.quest_starting_at("res://src/world/dev-room.tmj")).is_equal("")
	var ids := Quests.all_ids()
	assert_bool(ids.has("00-demo-quest")).is_true()

func test_started_state() -> void:
	assert_int(director.obj_done.size()).is_equal(3)
	assert_bool(director.completed).is_false()
	assert_bool(director.script != null).is_true()
	assert_object(director.ctx).is_not_null()

func test_objectives_complete_through_events() -> void:
	# two slimes: the count-3 objective is not done yet
	Events.enemy_defeated.emit("core:slime", "")
	Events.enemy_defeated.emit("core:slime", "")
	assert_bool(director.obj_done[0]).is_false()
	# third slime completes "slay-slimes"
	Events.enemy_defeated.emit("core:slime", "")
	assert_bool(director.obj_done[0]).is_true()
	assert_bool(director.obj_done[1]).is_false()
	assert_bool(director.obj_done[2]).is_false()
	assert_bool(director.completed).is_false()
	# the plate event completes "open-gate"; quest.gd then sets the flag which
	# completes "blessing" and finishes the quest
	Events.switch_activated.emit("gate-a")
	assert_bool(director.obj_done[1]).is_true()
	assert_bool(director.get_flag("gate-opened")).is_true()
	assert_bool(director.obj_done[2]).is_true()
	assert_bool(director.completed).is_true()

func test_unrelated_events_do_not_complete_anything() -> void:
	Events.switch_activated.emit("some-other-tag")
	Events.enemy_defeated.emit("core:skeleton", "")
	Events.map_entered.emit("other-map")
	for d in director.obj_done:
		assert_bool(d).is_false()
	assert_bool(director.completed).is_false()

func test_snapshot_state_and_tracker_lines() -> void:
	# 3 slimes complete the first objective; snapshot state shows 1 of 3 done
	for i in 3:
		Events.enemy_defeated.emit("core:slime", "")
	var st: Array = director.snapshot_state()
	assert_int(st.size()).is_equal(4)
	assert_str(str(st[0])).is_equal("00-demo-quest")
	assert_int((st[1] as Array).size()).is_equal(3)
	assert_int(int((st[1] as Array)[0])).is_equal(1)
	assert_int(int((st[1] as Array)[1])).is_equal(0)
	assert_int(int(st[2])).is_equal(0)
	var lines: Array[String] = Quests.tracker_lines(st)
	assert_int(lines.size()).is_equal(4)
	assert_bool(lines[0].contains("Demo: Clear the Clearing")).is_true()
	assert_bool(lines[1].begins_with("[x] Defeat 3 slimes")).is_true()
	assert_bool(lines[2].begins_with("[ ] ")).is_true()
	# after completion the header changes
	Events.switch_activated.emit("gate-a")
	var st2: Array = director.snapshot_state()
	assert_int(int(st2[2])).is_equal(1)
	var lines2: Array[String] = Quests.tracker_lines(st2)
	assert_bool(lines2[0].begins_with("QUEST COMPLETE:")).is_true()
	# empty / unknown state -> no lines
	assert_int(Quests.tracker_lines([]).size()).is_equal(0)
	assert_int(Quests.tracker_lines(["nope", [], 0, []]).size()).is_equal(0)

func test_completed_quest_ignores_further_events() -> void:
	Events.enemy_defeated.emit("core:slime", "")
	Events.enemy_defeated.emit("core:slime", "")
	Events.enemy_defeated.emit("core:slime", "")
	Events.switch_activated.emit("gate-a")
	assert_bool(director.completed).is_true()
	var before := director.snapshot_state()
	Events.enemy_defeated.emit("core:slime", "")
	Events.flag_set.emit("anything")
	assert_str(JSON.stringify(director.snapshot_state())).is_equal(JSON.stringify(before))
