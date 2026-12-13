class_name PhantomProgression
extends RefCounted
## Manages PHANTOM XP, leveling, skill points, skill purchases, duplicate-reward prevention, and gameplay modifiers.

const DataScript = preload("res://scripts/player/skill_tree_data.gd")

var total_xp: int = 0
var level: int = 1
var skill_points: int = 0
var purchased_skills: Dictionary = {} # skill_id -> int level
var mission_xp_records: Dictionary = {} # mission_id -> { "completed": bool, "no_alarm": bool, "s_rank": bool }


func reset() -> void:
	total_xp = 0
	level = 1
	skill_points = 0
	purchased_skills.clear()
	mission_xp_records.clear()


func get_xp_for_next_level() -> int:
	return 300 + (level - 1) * 150


func add_xp(amount: int) -> int:
	if amount <= 0:
		return 0
	total_xp += amount
	var levels_gained := 0
	while total_xp >= get_xp_for_next_level():
		total_xp -= get_xp_for_next_level()
		level += 1
		skill_points += 1
		levels_gained += 1
	return levels_gained


func award_mission_xp(mission_id: String, rank: String, alarm_triggered: bool, intel_count: int = 0) -> int:
	var rec: Dictionary = mission_xp_records.get(mission_id, {"completed": false, "no_alarm": false, "s_rank": false, "intel": 0})
	var earned := 0

	if not bool(rec.get("completed", false)):
		rec["completed"] = true
		earned += 300

	if not alarm_triggered and not bool(rec.get("no_alarm", false)):
		rec["no_alarm"] = true
		earned += 150

	if rank == "GHOST" and not bool(rec.get("s_rank", false)):
		rec["s_rank"] = true
		earned += 200

	var prev_intel := int(rec.get("intel", 0))
	if intel_count > prev_intel:
		earned += (intel_count - prev_intel) * 75
		rec["intel"] = intel_count

	mission_xp_records[mission_id] = rec
	add_xp(earned)
	return earned


func award_optional_xp(reward_id: String, xp: int) -> int:
	if xp <= 0:
		return 0
	if bool(mission_xp_records.get(reward_id, false)):
		return 0
	mission_xp_records[reward_id] = true
	add_xp(xp)
	return xp


func has_skill(skill_id: String) -> bool:
	return int(purchased_skills.get(skill_id, 0)) > 0


func can_purchase(skill_id: String) -> bool:
	var sk := DataScript.get_skill(skill_id)
	if sk.is_empty():
		return false
	if int(purchased_skills.get(skill_id, 0)) >= int(sk["max_level"]):
		return false
	if skill_points < int(sk["cost"]):
		return false
	var req := str(sk["requires"])
	if not req.is_empty() and not has_skill(req):
		return false
	return true


func purchase_skill(skill_id: String) -> bool:
	if not can_purchase(skill_id):
		return false
	var sk := DataScript.get_skill(skill_id)
	skill_points -= int(sk["cost"])
	purchased_skills[skill_id] = int(purchased_skills.get(skill_id, 0)) + 1
	return true


# Centralized, capped gameplay effect API
func get_noise_multiplier() -> float:
	var m := 1.0
	if has_skill("silent_steps"): m -= 0.15
	if has_skill("master_infiltrator"): m -= 0.10
	return maxf(m, 0.70)


func get_crouch_speed_bonus() -> float:
	return 0.5 if has_skill("shadow_movement") else 0.0


func get_detection_rate_multiplier() -> float:
	var m := 1.0
	if has_skill("ghost_presence"): m -= 0.15
	if has_skill("master_infiltrator"): m -= 0.10
	return maxf(m, 0.70)


func get_hack_time_bonus() -> float:
	var b := 0.0
	if has_skill("quick_hack"): b += 6.0
	if has_skill("pattern_recognition"): b += 4.0
	if has_skill("neural_interface"): b += 8.0
	return minf(b, 18.0)


func get_emp_duration_bonus() -> float:
	var b := 0.0
	if has_skill("extended_emp"): b += 1.5
	if has_skill("tactical_mastery"): b += 1.0
	return minf(b, 2.5)


func get_extra_gadget_charges() -> int:
	return 1 if has_skill("equipment_capacity") else 0


func get_damage_reduction() -> float:
	var r := 0.0
	if has_skill("reinforced_suit"): r += 0.15
	if has_skill("emergency_response"): r += 0.10
	return minf(r, 0.25)


func has_last_stand() -> bool:
	return has_skill("last_stand")


func to_dict() -> Dictionary:
	return {
		"total_xp": total_xp,
		"level": level,
		"skill_points": skill_points,
		"purchased_skills": purchased_skills.duplicate(true),
		"mission_xp_records": mission_xp_records.duplicate(true),
	}


func from_dict(data: Variant) -> void:
	reset()
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	total_xp = int(d.get("total_xp", 0))
	level = maxi(1, int(d.get("level", 1)))
	skill_points = maxi(0, int(d.get("skill_points", 0)))
	if d.get("purchased_skills") is Dictionary:
		purchased_skills = (d["purchased_skills"] as Dictionary).duplicate(true)
	if d.get("mission_xp_records") is Dictionary:
		mission_xp_records = (d["mission_xp_records"] as Dictionary).duplicate(true)
