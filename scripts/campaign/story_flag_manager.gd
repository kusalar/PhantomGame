class_name StoryFlagManager
extends RefCounted
## Tracks narrative story flags and consequential player decisions across the campaign.

var flags: Dictionary = {}
var decisions: Dictionary = {}


func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func get_flag(flag_name: String, default_val: Variant = false) -> Variant:
	return flags.get(flag_name, default_val)


func has_flag(flag_name: String) -> bool:
	return flags.has(flag_name) and bool(flags[flag_name])


func set_decision(decision_key: String, choice_value: String) -> void:
	decisions[decision_key] = choice_value


func get_decision(decision_key: String, default_val: String = "") -> String:
	return str(decisions.get(decision_key, default_val))


func clear() -> void:
	flags.clear()
	decisions.clear()


func to_dict() -> Dictionary:
	return {
		"flags": flags.duplicate(true),
		"decisions": decisions.duplicate(true),
	}


func from_dict(data: Variant) -> void:
	clear()
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if d.get("flags") is Dictionary:
		flags = (d["flags"] as Dictionary).duplicate(true)
	if d.get("decisions") is Dictionary:
		decisions = (d["decisions"] as Dictionary).duplicate(true)
