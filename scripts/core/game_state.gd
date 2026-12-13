extends Node
## Global game state, settings persistence, campaign progression, and mission/stealth signal bus for PHANTOM PROTOCOL.

const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")
const AppearanceScript = preload("res://scripts/player/phantom_appearance.gd")
const ProgressionScript = preload("res://scripts/player/phantom_progression.gd")
const LoadoutScript = preload("res://scripts/player/gadget_loadout.gd")
const ObjMgrScript = preload("res://scripts/missions/objective_manager.gd")
const RatingScript = preload("res://scripts/missions/mission_rating.gd")
const ChallengeScript = preload("res://scripts/missions/challenge_mode.gd")

signal objective_changed(new_objective: String)
signal stealth_changed(status: String, detection_level: float)
signal health_changed(current: float, maximum: float)
signal interaction_prompt_changed(prompt_text: String, visible: bool)
signal mission_completed(mission_name: String)
signal noise_emitted(origin: Vector3, radius: float, intensity: float, source: Node3D)
signal ai_awareness_changed(state_name: String, suspicion_percent: float, source_world_pos: Vector3, has_threat: bool)
signal alarm_changed(active: bool, reason: String)
signal hacking_status_changed(status: String)
signal camera_detection_changed(progress_percent: float, warning_active: bool)
signal power_status_changed(power_on: bool)
signal equipment_changed(distractions: int, emp_charges: int)
signal checkpoint_activated(checkpoint_name: String)
signal player_died

const SAVE_PATH := "user://phantom_save.cfg"
const SETTINGS_PATH := "user://phantom_settings.cfg"

const FIRST_MISSION_SCENE := "res://scenes/missions/ghost_in_the_grid.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

var current_mission_id: String = "ghost_in_the_grid"
var current_mission_name: String = "GHOST IN THE GRID"
var current_objective: String = "Infiltrate the NEXUS Sector-04 alley and locate the Security Terminal."

var player_health: float = 100.0
var max_health: float = 100.0
var stealth_status: String = "HIDDEN"
var detection_level: float = 0.0

var terminal_hacked: bool = false
var facility_unlocked: bool = false
var mission_complete: bool = false

# Phase 3 Mission Consequence Stats
var guards_incapacitated: int = 0
var cameras_disabled: int = 0
var alarm_triggered: bool = false
var was_detected: bool = false
var exposure_count: int = 0
var mission_elapsed_time: float = 0.0
var mission_rank: String = "GHOST"
var current_hacking_status: String = "IDLE"
var current_alarm_active: bool = false

# Active AI awareness & camera tracking (keyed by instance_id)
var _enemy_awareness: Dictionary = {}
var _camera_detections: Dictionary = {}

# Campaign progression manager
var campaign: CampaignMgrScript = CampaignMgrScript.new()
var phantom_appearance: Dictionary = AppearanceScript.get_default_config()
var progression: ProgressionScript = ProgressionScript.new()
var gadget_loadout: LoadoutScript = LoadoutScript.new()
var objectives: ObjMgrScript = ObjMgrScript.new()
var mission_records: Dictionary = {}
var active_challenge: String = "NONE"
var last_mission_score: int = 0
var last_mission_letter_rank: String = "B"
var last_challenge_completed: bool = false

# User settings (Intel UHD friendly defaults)
enum Difficulty { RECRUIT, OPERATIVE, NIGHTMARE }

var mouse_sensitivity: float = 0.0025
var master_volume: float = 0.85
var music_volume: float = 0.7
var sfx_volume: float = 0.9
var fullscreen: bool = false
var difficulty: int = Difficulty.OPERATIVE


func _ready() -> void:
	load_settings()
	campaign.load_campaign()


func begin_mission(mission_id: String, mission_title: String, initial_objective: String) -> void:
	reset_mission_state()
	objectives.clear()
	current_mission_id = mission_id
	current_mission_name = mission_title
	current_objective = initial_objective
	campaign.current_mission_id = mission_id
	emit_signal("objective_changed", current_objective)


func reset_mission_state() -> void:
	current_mission_id = "ghost_in_the_grid"
	current_mission_name = "GHOST IN THE GRID"
	current_objective = "Infiltrate the NEXUS Facility and steal the NEXUS Data Core."
	player_health = max_health
	stealth_status = "HIDDEN"
	detection_level = 0.0
	terminal_hacked = false
	facility_unlocked = false
	mission_complete = false
	guards_incapacitated = 0
	cameras_disabled = 0
	alarm_triggered = false
	was_detected = false
	exposure_count = 0
	mission_elapsed_time = 0.0
	mission_rank = "GHOST"
	current_hacking_status = "IDLE"
	current_alarm_active = false
	_enemy_awareness.clear()
	_camera_detections.clear()
	emit_signal("objective_changed", current_objective)
	emit_signal("stealth_changed", stealth_status, detection_level)
	emit_signal("health_changed", player_health, max_health)
	emit_signal("ai_awareness_changed", "PATROL", 0.0, Vector3.ZERO, false)
	emit_signal("alarm_changed", false, "NOMINAL")
	emit_signal("hacking_status_changed", "IDLE")
	emit_signal("camera_detection_changed", 0.0, false)


func set_objective(text: String) -> void:
	current_objective = text
	emit_signal("objective_changed", current_objective)


func set_stealth(status: String, level: float) -> void:
	stealth_status = status
	detection_level = clampf(level, 0.0, 100.0)
	emit_signal("stealth_changed", stealth_status, detection_level)


func set_health(value: float) -> void:
	player_health = clampf(value, 0.0, max_health)
	emit_signal("health_changed", player_health, max_health)


func set_interaction_prompt(text: String, is_visible: bool) -> void:
	emit_signal("interaction_prompt_changed", text, is_visible)


func _record_mission_rating(intel_cnt: int) -> void:
	var stats := {
		"confirmed_detections": exposure_count,
		"alarms_triggered": 1 if alarm_triggered else 0,
		"deaths": 0,
		"damage_received": max_health - player_health,
		"takedowns": guards_incapacitated,
		"optional_completed": 0,
		"intel_collected": intel_cnt,
		"elapsed_time": mission_elapsed_time,
	}
	last_mission_score = RatingScript.calculate_score(stats)
	last_mission_letter_rank = RatingScript.get_rank(last_mission_score)
	last_challenge_completed = (active_challenge != "NONE") and ChallengeScript.evaluate(active_challenge, stats)

	var rec: Dictionary = mission_records.get(current_mission_id, {
		"best_score": 0, "best_rank": "D", "best_time": 9999.0, "challenges": []
	})
	if last_mission_score > int(rec.get("best_score", 0)):
		rec["best_score"] = last_mission_score
	if RatingScript.rank_value(last_mission_letter_rank) > RatingScript.rank_value(str(rec.get("best_rank", "D"))):
		rec["best_rank"] = last_mission_letter_rank
	if mission_elapsed_time > 0.0 and mission_elapsed_time < float(rec.get("best_time", 9999.0)):
		rec["best_time"] = mission_elapsed_time
	if last_challenge_completed:
		var ch: Array = rec.get("challenges", [])
		if not ch.has(active_challenge):
			ch.append(active_challenge)
		rec["challenges"] = ch
	mission_records[current_mission_id] = rec


func complete_mission() -> void:
	if mission_complete:
		return
	mission_complete = true
	mission_rank = get_mission_classification()
	var intel_cnt := 0
	if campaign.story_flags.has_flag("m2_aegis_log"): intel_cnt += 1
	if campaign.story_flags.has_flag("m3_truth_discovered"): intel_cnt += 1
	progression.award_mission_xp(current_mission_id, mission_rank, alarm_triggered, intel_cnt)
	_record_mission_rating(intel_cnt)
	campaign.complete_mission(current_mission_id, mission_rank, mission_elapsed_time)
	save_progress()
	emit_signal("mission_completed", current_mission_name)


func get_mission_classification() -> String:
	if alarm_triggered:
		return "COMPROMISED"
	elif was_detected or exposure_count > 0 or guards_incapacitated > 0:
		return "TACTICAL"
	return "GHOST"


func record_takedown() -> void:
	guards_incapacitated += 1


func record_camera_disabled() -> void:
	cameras_disabled += 1


func record_alarm_triggered() -> void:
	alarm_triggered = true
	was_detected = true
	exposure_count += 1


func set_alarm_status(active: bool, reason: String) -> void:
	current_alarm_active = active
	emit_signal("alarm_changed", active, reason)


func set_hacking_status(status: String) -> void:
	current_hacking_status = status
	emit_signal("hacking_status_changed", status)


func set_power_status(power_on: bool) -> void:
	emit_signal("power_status_changed", power_on)


func set_equipment_counts(distractions: int, emp_charges: int) -> void:
	emit_signal("equipment_changed", distractions, emp_charges)


func notify_checkpoint(cp_name: String) -> void:
	emit_signal("checkpoint_activated", cp_name)


func notify_player_died() -> void:
	emit_signal("player_died")


func report_camera_detection(cam_id: int, progress_01: float, active: bool) -> void:
	_camera_detections[cam_id] = {"progress": progress_01, "active": active}
	var best_p := 0.0
	var any_active := false
	for entry in _camera_detections.values():
		best_p = maxf(best_p, float(entry["progress"]))
		if bool(entry["active"]):
			any_active = true
	emit_signal("camera_detection_changed", best_p * 100.0, any_active)


func emit_noise(origin: Vector3, radius: float, intensity: float, source: Node3D = null) -> void:
	emit_signal("noise_emitted", origin, radius, intensity, source)


func report_enemy_awareness(enemy_id: int, state_name: String, suspicion_01: float, world_pos: Vector3) -> void:
	_enemy_awareness[enemy_id] = {
		"state": state_name,
		"suspicion": clampf(suspicion_01, 0.0, 1.0),
		"pos": world_pos,
		"priority": _state_priority(state_name)
	}
	_broadcast_highest_awareness()


func clear_enemy_awareness(enemy_id: int) -> void:
	if _enemy_awareness.erase(enemy_id):
		_broadcast_highest_awareness()


func _state_priority(state_name: String) -> int:
	match state_name:
		"CHASE": return 6
		"ALERT": return 5
		"SEARCH": return 4
		"INVESTIGATE": return 3
		"SUSPICIOUS": return 2
		"RETURN_TO_PATROL": return 1
		_: return 0


func _broadcast_highest_awareness() -> void:
	var best_state := "PATROL"
	var best_suspicion := 0.0
	var best_pos := Vector3.ZERO
	var best_score := -1.0
	var has_threat := false

	for data in _enemy_awareness.values():
		var score: float = float(data["priority"]) * 2.0 + float(data["suspicion"])
		if score > best_score:
			best_score = score
			best_state = data["state"]
			best_suspicion = float(data["suspicion"])
			best_pos = data["pos"]
		if int(data["priority"]) >= 2 or float(data["suspicion"]) > 0.05:
			has_threat = true

	var pct := best_suspicion * 100.0
	emit_signal("ai_awareness_changed", best_state, pct, best_pos, has_threat)

	if best_state == "CHASE" or best_state == "ALERT":
		if not was_detected:
			exposure_count += 1
		was_detected = true
		set_stealth("DETECTED", maxf(pct, 100.0))
	elif best_state in ["SUSPICIOUS", "INVESTIGATE", "SEARCH"] or pct > 10.0:
		set_stealth("CAUTION", pct)
	else:
		set_stealth("HIDDEN", pct)


func has_save_game() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("mission", "id", current_mission_id)
	cfg.set_value("mission", "name", current_mission_name)
	cfg.set_value("mission", "objective", current_objective)
	cfg.set_value("mission", "terminal_hacked", terminal_hacked)
	cfg.set_value("mission", "facility_unlocked", facility_unlocked)
	cfg.set_value("mission", "mission_complete", mission_complete)
	cfg.set_value("mission", "guards_incapacitated", guards_incapacitated)
	cfg.set_value("mission", "cameras_disabled", cameras_disabled)
	cfg.set_value("mission", "alarm_triggered", alarm_triggered)
	cfg.set_value("mission", "was_detected", was_detected)
	cfg.set_value("mission", "mission_elapsed_time", mission_elapsed_time)
	cfg.set_value("mission", "mission_rank", mission_rank)
	cfg.save(SAVE_PATH)


func load_progress() -> bool:
	if not has_save_game():
		return false
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return false
	current_mission_id = cfg.get_value("mission", "id", "ghost_in_the_grid")
	current_mission_name = cfg.get_value("mission", "name", "GHOST IN THE GRID")
	current_objective = cfg.get_value("mission", "objective", current_objective)
	terminal_hacked = cfg.get_value("mission", "terminal_hacked", false)
	facility_unlocked = cfg.get_value("mission", "facility_unlocked", false)
	mission_complete = cfg.get_value("mission", "mission_complete", false)
	return true


func get_difficulty_name() -> String:
	match difficulty:
		Difficulty.RECRUIT: return "RECRUIT"
		Difficulty.NIGHTMARE: return "NIGHTMARE"
		_: return "OPERATIVE"


func get_difficulty_modifiers() -> Dictionary:
	match difficulty:
		Difficulty.RECRUIT:
			return {"perception_mult": 0.72, "search_mult": 0.75, "reaction_mult": 1.35, "damage_mult": 0.7}
		Difficulty.NIGHTMARE:
			return {"perception_mult": 1.38, "search_mult": 1.4, "reaction_mult": 0.65, "damage_mult": 1.45}
		_:
			return {"perception_mult": 1.0, "search_mult": 1.0, "reaction_mult": 1.0, "damage_mult": 1.0}


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("gameplay", "difficulty", difficulty)
	cfg.save(SETTINGS_PATH)
	apply_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", 0.0025)
		master_volume = cfg.get_value("audio", "master_volume", 0.85)
		music_volume = cfg.get_value("audio", "music_volume", 0.7)
		sfx_volume = cfg.get_value("audio", "sfx_volume", 0.9)
		fullscreen = cfg.get_value("display", "fullscreen", false)
		difficulty = int(cfg.get_value("gameplay", "difficulty", Difficulty.OPERATIVE))
	apply_settings()


func apply_settings() -> void:
	var bus_idx := AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(master_volume, 0.001)))
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		DisplayServer.window_set_mode(mode)
