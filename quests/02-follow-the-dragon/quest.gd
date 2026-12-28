extends QuestBase
## 02-follow-the-dragon — STUB (M15).
## The homeless man in Cinderville starts this quest's objective
## ("Follow the dragon") via the quest-01 hook in GameWorld; the
## folders/manifest/script exist and validate so quest 02 content can
## land later as its own plugin. The director is not auto-started for
## this quest (GameWorld never replaces a running quest, and the stub
## objective is tracked through the quest-01 hook banner).

func on_start() -> void:
	ctx.say("Quest: Follow the Dragon — head east to the mountains")

func on_event(_ev: String, _payload: Dictionary) -> void:
	pass

func on_complete() -> void:
	ctx.say("The little dragon is safe.")
