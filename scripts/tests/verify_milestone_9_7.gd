extends SceneTree
## Headless verification for Milestone 9.7 (Replayability, Mission Ratings & Challenge Modes).

const RatingScript = preload("res://scripts/missions/mission_rating.gd")
const ChallengeScript = preload("res://scripts/missions/challenge_mode.gd")
const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")

const TEST_SAVE := "user://test_m97_campaign.cfg"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)


func _run() -> void:
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	# 1. Scoring & rank thresholds
	var s_stats := {"confirmed_detections": 0, "alarms_triggered": 0, "deaths": 0, "damage_received": 0.0, "optional_completed": 1, "intel_collected": 1, "elapsed_time": 45.0}
	var s_score := RatingScript.calculate_score(s_stats)
	_assert(RatingScript.get_rank(s_score) == "S", "Perfect stealth run achieves S rank")

	var d_stats := {"confirmed_detections": 3, "alarms_triggered": 2, "deaths": 1, "damage_received": 60.0, "optional_completed": 0, "intel_collected": 0, "elapsed_time": 200.0}
	var d_score := RatingScript.calculate_score(d_stats)
	_assert(RatingScript.get_rank(d_score) == "D", "Compromised run achieves D rank")

	# 2. Challenge evaluation
	_assert(ChallengeScript.evaluate("GHOST_RUN", {"confirmed_detections": 0, "takedowns": 0}), "GHOST_RUN passes with 0 detections & 0 takedowns")
	_assert(not ChallengeScript.evaluate("GHOST_RUN", {"confirmed_detections": 0, "takedowns": 1}), "GHOST_RUN fails with takedown")
	_assert(ChallengeScript.evaluate("TIME_ATTACK", {"elapsed_time": 95.0}), "TIME_ATTACK passes under 120s")

	# 3. Mission records & best score persistence
	var gs := root.get_node_or_null("GameState")
	var cm := CampaignMgrScript.new()
	cm.save_path = TEST_SAVE
	cm.start_new_campaign(true)
	gs.mission_records.clear()
	gs.active_challenge = "GHOST_RUN"
	gs.begin_mission("ghost_in_the_grid", "GHOST IN THE GRID", "Test")
	gs.mission_elapsed_time = 40.0
	gs.complete_mission()
	var best1: int = int(gs.mission_records["ghost_in_the_grid"]["best_score"])
	cm.save_campaign()
	gs.mission_records.clear()
	cm.load_campaign()
	_assert(int(gs.mission_records.get("ghost_in_the_grid", {}).get("best_score", 0)) == best1, "Mission records persist in campaign save")

	# 4. Records UI loads
	var rec_scene: PackedScene = load("res://scenes/ui/mission_records_menu.tscn")
	var rec_ui := rec_scene.instantiate()
	root.add_child(rec_ui)
	await physics_frame
	_assert(rec_ui != null, "Mission Records UI loads cleanly")
	rec_ui.queue_free()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("MILESTONE 9.7 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
