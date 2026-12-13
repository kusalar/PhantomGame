extends SceneTree
## Master verification suite for Milestone 9.9 (End-to-End Integration).

const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")
const TEST_SAVE := "user://test_m99_campaign.cfg"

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

	var gs := root.get_node_or_null("GameState")
	var cm := CampaignMgrScript.new()
	cm.save_path = TEST_SAVE
	cm.start_new_campaign(true)

	# 1. End-to-end campaign + progression + customization + loadout + records
	gs.phantom_appearance["visor_color"] = "EMERALD"
	gs.progression.reset()
	gs.progression.add_xp(350)
	gs.progression.purchase_skill("silent_steps")
	gs.begin_mission("ghost_in_the_grid", "GHOST IN THE GRID", "Test")
	gs.mission_elapsed_time = 50.0
	gs.complete_mission()
	cm.save_campaign()

	gs.progression.reset()
	gs.mission_records.clear()
	cm.load_campaign()
	_assert(gs.progression.has_skill("silent_steps"), "Skill tree persists end-to-end")
	_assert(gs.phantom_appearance["visor_color"] == "EMERALD", "Customization persists end-to-end")
	_assert(not gs.mission_records.is_empty(), "Mission records persist end-to-end")

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("MILESTONE 9.9 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
