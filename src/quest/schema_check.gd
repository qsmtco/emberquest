class_name SchemaCheck
extends RefCounted
## Minimal JSON Schema (draft 2020-12 subset) validator used for quest.json.
## Supported keywords: type, required, properties, additionalProperties (bool),
## enum, const, pattern, minimum, maximum, minLength, maxLength, minItems,
## uniqueItems, items, minProperties, $ref (local "#/..." pointers), plus
## $defs storage. Anything else in the schema file is documentation only.

static func validate(value: Variant, schema: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	_check(value, schema, schema, "$", errors)
	return errors

static func _deref(schema: Dictionary, root: Dictionary) -> Dictionary:
	var s := schema
	var guard := 0
	while s.has("$ref") and guard < 8:
		guard += 1
		var ref := str(s["$ref"])
		if not ref.begins_with("#/"):
			return {}
		var target: Variant = root
		for part in ref.substr(2).split("/"):
			if typeof(target) == TYPE_DICTIONARY and (target as Dictionary).has(part):
				target = (target as Dictionary)[part]
			else:
				return {}
		if typeof(target) != TYPE_DICTIONARY:
			return {}
		s = target as Dictionary
	return s

static func _type_ok(value: Variant, t: String) -> bool:
	match t:
		"object":
			return typeof(value) == TYPE_DICTIONARY
		"array":
			return typeof(value) == TYPE_ARRAY
		"string":
			return typeof(value) == TYPE_STRING
		"integer":
			if typeof(value) == TYPE_INT:
				return true
			return typeof(value) == TYPE_FLOAT and is_equal_approx(float(value), roundf(float(value)))
		"number":
			return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
		"boolean":
			return typeof(value) == TYPE_BOOL
		"null":
			return value == null
	return true

static func _check(value: Variant, schema_in: Dictionary, root: Dictionary, path: String, errors: Array[String]) -> void:
	var schema := _deref(schema_in, root)
	if schema.is_empty():
		return
	if schema.has("type") and not _type_ok(value, str(schema["type"])):
		errors.append("%s: expected %s" % [path, str(schema["type"])])
		return
	if schema.has("const") and value != schema["const"]:
		errors.append("%s: must be %s" % [path, str(schema["const"])])
	if schema.has("enum"):
		var ok := false
		for e in (schema["enum"] as Array):
			if value == e:
				ok = true
				break
		if not ok:
			errors.append("%s: must be one of %s" % [path, str(schema["enum"])])
	if typeof(value) == TYPE_STRING:
		var s := str(value)
		if schema.has("minLength") and s.length() < int(schema["minLength"]):
			errors.append("%s: shorter than %d characters" % [path, int(schema["minLength"])])
		if schema.has("maxLength") and s.length() > int(schema["maxLength"]):
			errors.append("%s: longer than %d characters" % [path, int(schema["maxLength"])])
		if schema.has("pattern"):
			var re := RegEx.new()
			if re.compile(str(schema["pattern"])) == OK and re.search(s) == null:
				errors.append("%s: does not match pattern %s" % [path, str(schema["pattern"])])
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		if schema.has("minimum") and float(value) < float(schema["minimum"]):
			errors.append("%s: below minimum %s" % [path, str(schema["minimum"])])
		if schema.has("maximum") and float(value) > float(schema["maximum"]):
			errors.append("%s: above maximum %s" % [path, str(schema["maximum"])])
	if typeof(value) == TYPE_ARRAY:
		var arr: Array = value
		if schema.has("minItems") and arr.size() < int(schema["minItems"]):
			errors.append("%s: needs at least %d item(s)" % [path, int(schema["minItems"])])
		if schema.has("uniqueItems") and bool(schema["uniqueItems"]):
			var dup := false
			for i in arr.size():
				for j in range(i + 1, arr.size()):
					if arr[i] == arr[j]:
						dup = true
			if dup:
				errors.append("%s: items must be unique" % path)
		if schema.has("items") and typeof(schema["items"]) == TYPE_DICTIONARY:
			for i in arr.size():
				_check(arr[i], schema["items"], root, "%s[%d]" % [path, i], errors)
	if typeof(value) == TYPE_DICTIONARY:
		var d: Dictionary = value
		if schema.has("minProperties") and d.size() < int(schema["minProperties"]):
			errors.append("%s: needs at least %d property(ies)" % [path, int(schema["minProperties"])])
		var props: Dictionary = {}
		if typeof(schema.get("properties", {})) == TYPE_DICTIONARY:
			props = schema["properties"]
		if schema.has("required"):
			for r in (schema["required"] as Array):
				if not d.has(str(r)):
					errors.append("%s: missing required field '%s'" % [path, str(r)])
		if schema.has("additionalProperties") and not bool(schema["additionalProperties"]):
			for k in d:
				if not props.has(k):
					errors.append("%s: unknown field '%s'" % [path, str(k)])
		for k in d:
			if props.has(k):
				_check(d[k], props[k], root, "%s.%s" % [path, str(k)], errors)
