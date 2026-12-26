extends QuestBase
## Demo quest script. Talks to the game only through ctx (checked by the
## quest linter in tools/validate_quests.gd).

func on_start() -> void:
	ctx.say("Demo quest started — clear the clearing!")

func on_objective_completed(id: String) -> void:
	if id == "open-gate":
		ctx.set_flag("gate-opened")
