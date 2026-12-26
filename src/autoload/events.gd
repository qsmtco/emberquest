extends Node
## Events autoload — thin signal bus between gameplay (GameWorld) and quest
## logic (QuestDirector). Host-side gameplay emits; QuestDirector listens.
## Do NOT add gameplay logic here; it only relays facts.

signal map_entered(map_id: String)
signal switch_activated(tag: String)
signal object_destroyed(kind: String, tag: String)
signal enemy_defeated(kind: String, tag: String)
signal item_collected(id: String)
signal npc_talked(id: String)
signal tool_used(tool: String, tag: String)
signal flag_set(name: String)
signal dialogue_finished(id: String)
signal trigger_entered(tag: String)
signal object_used(tag: String)
