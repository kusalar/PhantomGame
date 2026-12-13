class_name CampaignManager
extends RefCounted
## Manages the 3-mission PHANTOM PROTOCOL story campaign, unlocks, replays, decisions, and endings.

const MissionDataScript = preload("res://scripts/campaign/mission_data.gd")
const StoryFlagScript = preload("res://scripts/campaign/story_flag_manager.gd")
const SaveMgrScript = preload("res://scripts/campaign/campaign_save_manager.gd")

const MISSION_ORDER := ["ghost_in_the_grid", "dead_signal", "nexus_tower"]

var missions: Dictionary = {} # mission_id -> MissionData
var story_flags: StoryFlagScript = StoryFlagScript.new()

var current_mission_id: String = "ghost_in_the_grid"
var is_replaying: bool = false
var campaign_completed: bool = false
var ending_reached: String = ""
var save_path: String = SaveMgrScript.CAMPAIGN_SAVE_PATH


func _init() -> void:
	_build_default_missions()


func _build_default_missions() -> void:
	missions.clear()
	missions["ghost_in_the_grid"] = MissionDataScript.new(
		"ghost_in_the_grid",
		"GHOST IN THE GRID",
		"Infiltrate NEXUS Sector-04 and steal the classified NEXUS Data Core.",
		"res://scenes/missions/ghost_in_the_grid.tscn",
		"",
		true
	)
	missions["dead_signal"] = MissionDataScript.new(
		"dead_signal",
		"DEAD SIGNAL",
		"Escape the locked-down NEXUS underground research facility with the Data Core.",
		"res://scenes/missions/dead_signal.tscn",
		"ghost_in_the_grid",
		false
	)
	missions["nexus_tower"] = MissionDataScript.new(
		"nexus_tower",
		"THE NEXUS TOWER",
		"Infiltrate NEXUS Corporate HQ, uncover Project AEGIS, and decide the future.",
		"res://scenes/missions/nexus_tower.tscn",
		"dead_signal",
		false
	)


func start_new_campaign(persist: bool = true) -> void:
	_build_default_missions()
	story_flags.clear()
	current_mission_id = "ghost_in_the_grid"
	is_replaying = false
	campaign_completed = false
	ending_reached = ""
	if persist:
		save_campaign()


func has_saved_campaign() -> bool:
	return SaveMgrScript.has_campaign_save(save_path) or SaveMgrScript.has_campaign_save(SaveMgrScript.LEGACY_SAVE_PATH)


func load_campaign() -> bool:
	var loaded := SaveMgrScript.load_campaign(save_path)
	if not bool(loaded.get("valid", false)):
		return false

	_build_default_missions()
	current_mission_id = str(loaded.get("current_mission_id", "ghost_in_the_grid"))
	if not missions.has(current_mission_id):
		current_mission_id = "ghost_in_the_grid"
	campaign_completed = bool(loaded.get("campaign_completed", false))
	ending_reached = str(loaded.get("ending_reached", ""))
	story_flags.from_dict(loaded.get("story", {}))
	if loaded.get("appearance") is Dictionary and not (loaded["appearance"] as Dictionary).is_empty():
		var tree := Engine.get_main_loop() as SceneTree
		var gs := tree.root.get_node_or_null("GameState") if tree != null else null
		if gs != null and "phantom_appearance" in gs:
			gs.phantom_appearance = (loaded["appearance"] as Dictionary).duplicate(true)
	if loaded.get("progression") is Dictionary and not (loaded["progression"] as Dictionary).is_empty():
		var tree2 := Engine.get_main_loop() as SceneTree
		var gs2 := tree2.root.get_node_or_null("GameState") if tree2 != null else null
		if gs2 != null and "progression" in gs2:
			gs2.progression.from_dict(loaded["progression"])
	if loaded.get("loadout") is Dictionary and not (loaded["loadout"] as Dictionary).is_empty():
		var tree3 := Engine.get_main_loop() as SceneTree
		var gs3 := tree3.root.get_node_or_null("GameState") if tree3 != null else null
		if gs3 != null and "gadget_loadout" in gs3:
			gs3.gadget_loadout.from_dict(loaded["loadout"])
	if loaded.get("records") is Dictionary and not (loaded["records"] as Dictionary).is_empty():
		var tree4 := Engine.get_main_loop() as SceneTree
		var gs4 := tree4.root.get_node_or_null("GameState") if tree4 != null else null
		if gs4 != null and "mission_records" in gs4:
			gs4.mission_records = (loaded["records"] as Dictionary).duplicate(true)

	var m_dict: Variant = loaded.get("missions", {})
	if m_dict is Dictionary:
		for mid in m_dict.keys():
			if missions.has(mid):
				missions[mid].from_dict(m_dict[mid])

	_recompute_unlocks()
	return true


func save_campaign() -> int:
	var m_out := {}
	for mid in MISSION_ORDER:
		if missions.has(mid):
			m_out[mid] = missions[mid].to_dict()

	var app_data := {}
	var prog_data := {}
	var loadout_data := {}
	var records_data := {}
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and "phantom_appearance" in gs:
			app_data = gs.phantom_appearance
		if gs != null and "progression" in gs:
			prog_data = gs.progression.to_dict()
		if gs != null and "gadget_loadout" in gs:
			loadout_data = gs.gadget_loadout.to_dict()
		if gs != null and "mission_records" in gs:
			records_data = gs.mission_records.duplicate(true)

	var payload := {
		"current_mission_id": current_mission_id,
		"campaign_completed": campaign_completed,
		"ending_reached": ending_reached,
		"story": story_flags.to_dict(),
		"missions": m_out,
		"appearance": app_data,
		"progression": prog_data,
		"loadout": loadout_data,
		"records": records_data,
	}
	return SaveMgrScript.save_campaign(payload, save_path)


func get_mission(mission_id: String) -> MissionDataScript:
	return missions.get(mission_id, null)


func get_ordered_missions() -> Array:
	var list: Array = []
	for mid in MISSION_ORDER:
		if missions.has(mid):
			list.append(missions[mid])
	return list


func is_mission_unlocked(mission_id: String) -> bool:
	var m := get_mission(mission_id)
	return m != null and m.unlocked


func get_continue_mission_id() -> String:
	# Return the furthest unlocked, uncompleted mission, or the last unlocked mission
	var candidate := "ghost_in_the_grid"
	for mid in MISSION_ORDER:
		var m := get_mission(mid)
		if m != null and m.unlocked:
			candidate = mid
			if not m.completed:
				return mid
	return candidate


func select_mission_for_play(mission_id: String, replay: bool = false) -> String:
	var m := get_mission(mission_id)
	if m == null or not m.unlocked:
		return ""
	current_mission_id = mission_id
	is_replaying = replay
	return m.scene_path


func complete_mission(mission_id: String, outcome: String, elapsed_time: float, persist: bool = true) -> void:
	var m := get_mission(mission_id)
	if m == null:
		return

	var was_already_completed := m.completed
	m.completed = true
	if not was_already_completed or not is_replaying or m.outcome.is_empty():
		m.outcome = outcome
		m.completion_time = elapsed_time

	if mission_id == "ghost_in_the_grid":
		story_flags.set_flag("data_core_stolen", true)
		story_flags.set_flag("m1_outcome_" + outcome.to_lower(), true)
	elif mission_id == "dead_signal":
		story_flags.set_flag("escaped_facility", true)
	elif mission_id == "nexus_tower":
		campaign_completed = true
		ending_reached = determine_ending()
		story_flags.set_flag("ending_" + ending_reached.to_lower(), true)

	_recompute_unlocks()

	# Advance current_mission_id only if not replaying an earlier mission
	if not is_replaying:
		var idx := MISSION_ORDER.find(mission_id)
		if idx >= 0 and idx + 1 < MISSION_ORDER.size():
			current_mission_id = MISSION_ORDER[idx + 1]

	is_replaying = false
	if persist:
		save_campaign()


func _recompute_unlocks() -> void:
	for mid in MISSION_ORDER:
		var m := get_mission(mid)
		if m == null:
			continue
		if m.unlock_requirement.is_empty():
			m.unlocked = true
		else:
			var req := get_mission(m.unlock_requirement)
			if req != null and req.completed:
				m.unlocked = true


func get_next_mission_scene(current_id: String) -> String:
	var idx := MISSION_ORDER.find(current_id)
	if idx >= 0 and idx + 1 < MISSION_ORDER.size():
		var nxt := get_mission(MISSION_ORDER[idx + 1])
		if nxt != null and nxt.unlocked:
			return nxt.scene_path
	return ""


func determine_ending() -> String:
	# Consequential ending based on Mission 3 choices:
	# CHOICE C: "final_action" -> "GHOST_EXPOSE" | "DESTROY_CORE" | "SEIZE_CONTROL"
	var final_choice := story_flags.get_decision("final_action", "")
	match final_choice:
		"DESTROY_CORE":
			return "SYSTEM_COLLAPSE"
		"SEIZE_CONTROL":
			return "THE_NEW_ORDER"
		"GHOST_EXPOSE":
			return "GHOST_PROTOCOL"
		_:
			# Fallback influenced by earlier decisions
			if story_flags.get_decision("security_grid", "") == "REDIRECT":
				return "THE_NEW_ORDER"
			return "GHOST_PROTOCOL"
