class_name Toolkit
extends RefCounted
## The divided toolkit: signature tools are split among party slots by party
## size (config.json → toolkit.by_party_size). Everyone always keeps the sword.
## Tools may only change hands at shrines (apply_swap).

const SWORD := "sword"

## Raw split table for a party size: Array of tool arrays indexed by slot.
static func split(party_size: int) -> Array:
	var by_size: Dictionary = Config.section("toolkit").get("by_party_size", {})
	var n := clampi(party_size, 1, 4)
	var groups: Variant = by_size.get(str(n), null)
	if typeof(groups) == TYPE_ARRAY and (groups as Array).size() > 0:
		return groups
	return []

static func tools_for(party_size: int, slot: int) -> Array[String]:
	var groups := split(party_size)
	var out: Array[String] = []
	if groups.is_empty():
		return out
	var group: Array = groups[slot % groups.size()]
	for t in group:
		out.append(str(t))
	return out

static func has_tool(tools: Array[String], tool: String) -> bool:
	return tool in tools

## Every configured tool is held by exactly one slot and nothing is duplicated
## for this party size.
static func covers_all_tools(party_size: int) -> bool:
	var groups := split(party_size)
	if groups.is_empty():
		return false
	var seen := {}
	for g in groups:
		if (g as Array).is_empty():
			return false
		for t in g:
			if seen.has(str(t)):
				return false
			seen[str(t)] = true
	var all_tools: Array = Config.section("toolkit").get("tools", [])
	if seen.size() != all_tools.size():
		return false
	for t in all_tools:
		if not seen.has(str(t)):
			return false
	return true

## Exchange `give` (held by A) with `get` (held by B). Mutates both lists in
## place. Returns true when the swap happened.
static func apply_swap(tools_a: Array[String], tools_b: Array[String], give: String, get: String) -> bool:
	if give == get:
		return false
	if not (give in tools_a) or not (get in tools_b):
		return false
	tools_a.erase(give)
	tools_a.append(get)
	tools_b.erase(get)
	tools_b.append(give)
	return true

## True when no tool is held twice across the party (list duplicates included).
static func valid_distribution(tools_by_peer: Dictionary) -> bool:
	var seen := {}
	for pid in tools_by_peer:
		for t_v in (tools_by_peer[pid] as Array):
			var t := str(t_v)
			if seen.has(t):
				return false
			seen[t] = true
	return true

## Sorted for stable display (follows config tool order).
static func sort_tools(tools: Array[String]) -> void:
	var order: Array = Config.section("toolkit").get("tools", [])
	tools.sort_custom(func(a: String, b: String) -> bool:
		var ia := order.find(a) if order.has(a) else 999
		var ib := order.find(b) if order.has(b) else 999
		return ia < ib)
