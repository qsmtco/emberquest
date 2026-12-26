class_name QuestBase
extends Node
## Base class for quest scripts (quests/<id>/quest.gd). A quest script only
## talks to the game through `ctx` (QuestCtx) — enforced by the quest linter.
##
## Override what you need:
##   on_start()                         quest activated
##   on_event(ev, payload)              every core event while active
##   on_objective_completed(id)         a declared objective completed
##   on_complete()                      all objectives done (before rewards)

var quest_id: String = ""
var ctx: QuestCtx

func attach(p_ctx: QuestCtx) -> void:
	ctx = p_ctx

func on_start() -> void:
	pass

func on_event(_ev: String, _payload: Dictionary) -> void:
	pass

func on_objective_completed(_objective_id: String) -> void:
	pass

func on_complete() -> void:
	pass
