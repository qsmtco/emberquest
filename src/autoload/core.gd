extends Node
## Core autoload — game-wide constants and boot hooks.
## M0 skeleton; scene flow / session state / net bring-up arrive in M1+.

const GAME_NAME := "EmberQuest"
const TAGLINE := "A shared-campaign top-down adventure for 1–4 heroes"
const VERSION := "0.1.0"

## Where quests live (each quest is one folder with a quest.json manifest).
const QUESTS_DIR := "res://quests"
