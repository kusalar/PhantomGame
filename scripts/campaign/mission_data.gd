class_name MissionData
extends RefCounted
## Data model for a single campaign mission in PHANTOM PROTOCOL.

var mission_id: String = ""
var mission_name: String = ""
var mission_description: String = ""
var scene_path: String = ""
var unlock_requirement: String = ""

var unlocked: bool = false
var completed: bool = false
var outcome: String = ""
var completion_time: float = 0.0
var decisions: Dictionary = {}
var rewards_or_flags: Array[String] = []


func _init(
	p_id: String = "",
	p_name: String = "",
	p_desc: String = "",
	p_scene: String = "",
	p_req: String = "",
	p_unlocked: bool = false
) -> void:
	mission_id = p_id
	mission_name = p_name
	mission_description = p_desc
	scene_path = p_scene
	unlock_requirement = p_req
	unlocked = p_unlocked


func to_dict() -> Dictionary:
	return {
		"unlocked": unlocked,
		"completed": completed,
		"outcome": outcome,
		"completion_time": completion_time,
		"decisions": decisions.duplicate(true),
		"rewards_or_flags": rewards_or_flags.duplicate(),
	}


func from_dict(data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	unlocked = bool(d.get("unlocked", unlocked))
	completed = bool(d.get("completed", completed))
	outcome = str(d.get("outcome", outcome))
	completion_time = float(d.get("completion_time", completion_time))
	var dec: Variant = d.get("decisions", {})
	if dec is Dictionary:
		decisions = dec.duplicate(true)
	var fl: Variant = d.get("rewards_or_flags", [])
	if fl is Array:
		rewards_or_flags.clear()
		for item in fl:
			rewards_or_flags.append(str(item))
