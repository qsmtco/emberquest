class_name QuestCtx
extends RefCounted
## The only surface a quest script may use. Everything is scoped to the quest
## and validated by the host's QuestDirector.

var _director: QuestDirector
var _quest_id: String = ""

func _init(p_director: QuestDirector, p_quest_id: String) -> void:
	_director = p_director
	_quest_id = p_quest_id

func quest_id() -> String:
	return _quest_id

## Complete an objective declared in this quest's manifest.
func complete_objective(objective_id: String) -> void:
	_director.complete_objective(_quest_id, objective_id, true)

## Quest-local flag (survives the session; triggers {"event":"flag"} objectives).
func set_flag(name: String) -> void:
	_director.set_flag(_quest_id, name)

func get_flag(name: String) -> bool:
	return _director.get_flag(name)

## Add party points (shared wallet on the host).
func award_points(amount: int) -> void:
	_director.award_points(_quest_id, amount)

## Short message to the whole party (HUD toast).
func say(text: String) -> void:
	_director.say(_quest_id, text)
