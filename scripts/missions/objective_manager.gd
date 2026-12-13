class_name ObjectiveManager
extends RefCounted
## Dynamic mission objective manager supporting MAIN, OPTIONAL, HIDDEN, and multi-step objectives.

signal objectives_updated
signal objective_rewarded(title: String, xp: int)

enum ObjType { MAIN, OPTIONAL, HIDDEN }
enum ObjState { LOCKED, AVAILABLE, IN_PROGRESS, COMPLETED, FAILED }

var _objectives: Dictionary = {} # id -> Dictionary
var _order: Array[String] = []


func clear() -> void:
	_objectives.clear()
	_order.clear()
	emit_signal("objectives_updated")


func register_objective(
	id: String,
	title: String,
	desc: String = "",
	obj_type: ObjType = ObjType.OPTIONAL,
	xp_reward: int = 100,
	target_steps: int = 1,
	initial_state: ObjState = ObjState.AVAILABLE
) -> void:
	_objectives[id] = {
		"id": id,
		"title": title,
		"desc": desc,
		"type": obj_type,
		"xp_reward": xp_reward,
		"current_step": 0,
		"target_steps": maxi(1, target_steps),
		"state": initial_state,
	}
	if not _order.has(id):
		_order.append(id)
	emit_signal("objectives_updated")


func discover_hidden(id: String) -> void:
	if not _objectives.has(id):
		return
	var obj: Dictionary = _objectives[id]
	if int(obj["state"]) == ObjState.LOCKED:
		obj["state"] = ObjState.AVAILABLE
		emit_signal("objectives_updated")


func advance_objective(id: String, steps: int = 1, progression: Variant = null) -> void:
	if not _objectives.has(id):
		return
	var obj: Dictionary = _objectives[id]
	if int(obj["state"]) in [ObjState.COMPLETED, ObjState.FAILED]:
		return
	obj["state"] = ObjState.IN_PROGRESS
	obj["current_step"] = mini(int(obj["current_step"]) + steps, int(obj["target_steps"]))
	if int(obj["current_step"]) >= int(obj["target_steps"]):
		complete_objective(id, progression)
	else:
		emit_signal("objectives_updated")


func complete_objective(id: String, progression: Variant = null) -> void:
	if not _objectives.has(id):
		return
	var obj: Dictionary = _objectives[id]
	if int(obj["state"]) in [ObjState.COMPLETED, ObjState.FAILED]:
		return
	obj["state"] = ObjState.COMPLETED
	obj["current_step"] = int(obj["target_steps"])
	var xp := int(obj["xp_reward"])
	if progression != null and xp > 0 and progression.has_method("award_optional_xp"):
		var awarded: int = progression.award_optional_xp("obj_" + id, xp)
		if awarded > 0:
			emit_signal("objective_rewarded", str(obj["title"]), awarded)
	emit_signal("objectives_updated")


func fail_objective(id: String) -> void:
	if not _objectives.has(id):
		return
	var obj: Dictionary = _objectives[id]
	if int(obj["state"]) == ObjState.COMPLETED:
		return
	obj["state"] = ObjState.FAILED
	emit_signal("objectives_updated")


func get_objective(id: String) -> Dictionary:
	return _objectives.get(id, {})


func get_visible_objectives() -> Array:
	var out: Array = []
	for id in _order:
		var obj: Dictionary = _objectives[id]
		if int(obj["type"]) == ObjType.HIDDEN and int(obj["state"]) == ObjState.LOCKED:
			continue
		out.append(obj)
	return out


func format_hud_summary() -> String:
	var lines: Array[String] = []
	for obj in get_visible_objectives():
		var st := int(obj["state"])
		var tag := "[ ]"
		if st == ObjState.COMPLETED: tag = "[✓]"
		elif st == ObjState.FAILED: tag = "[X]"
		var prefix := "OPT: " if int(obj["type"]) != ObjType.MAIN else ""
		var step_str := ""
		if int(obj["target_steps"]) > 1:
			step_str = " (%d/%d)" % [int(obj["current_step"]), int(obj["target_steps"])]
		lines.append("%s %s%s%s" % [tag, prefix, str(obj["title"]), step_str])
	return "\n".join(lines)
