class_name Config
extends RefCounted
## Read-only access to src/core/config.json (all tunables live there).

const PATH := "res://src/core/config.json"

static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_data = parsed
	return _data

static func section(name: String) -> Dictionary:
	var s: Variant = data().get(name, {})
	return s if typeof(s) == TYPE_DICTIONARY else {}

static func num(section_name: String, key: String, fallback: float = 0.0) -> float:
	var s := section(section_name)
	if s.has(key):
		return float(s[key])
	return fallback
