extends QuestBase
## 01-save-the-baby-dragon — quest script.
## Objectives are declarative (quest.json); the script adds the flavour beats:
## the opening line, the "met the elder" flag and the rescue flag.

func on_start() -> void:
	ctx.say("Quest: Save the Baby Dragon — talk to the Elder in the clearing")

func on_event(ev: String, payload: Dictionary) -> void:
	if ev == "npc_talked" and str(payload.get("id", "")) == "elder":
		ctx.set_flag("met-elder")
	elif ev == "object_used" and str(payload.get("tag", "")) == "dragon-cage":
		if not ctx.get_flag("dragon-freed"):
			ctx.set_flag("dragon-freed")
			ctx.award_points(10)

func on_complete() -> void:
	ctx.say("The baby dragon is safe! The village cheers.")
