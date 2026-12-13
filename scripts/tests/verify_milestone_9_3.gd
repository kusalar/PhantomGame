extends SceneTree
## Headless verification for Milestone 9.3 (Progression & Skill Tree System).

const ProgressionScript = preload("res://scripts/player/phantom_progression.gd")
const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")

const TEST_SAVE := "user://test_m93_campaign.cfg"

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
	gs.progression.reset()

	# 1. XP & leveling + duplicate reward prevention
	var xp1: int = gs.progression.award_mission_xp("ghost_in_the_grid", "GHOST", false, 1)
	var xp_dup: int = gs.progression.award_mission_xp("ghost_in_the_grid", "GHOST", false, 1)
	_assert(xp1 == 725 and gs.progression.level >= 2 and gs.progression.skill_points >= 1, "XP awarded and leveled up")
	_assert(xp_dup == 0, "Duplicate mission replay rewards prevented")

	# 2. Prerequisite validation & insufficient points
	_assert(not gs.progression.purchase_skill("shadow_movement"), "Cannot purchase skill without prerequisite")
	_assert(gs.progression.purchase_skill("silent_steps"), "Purchased root skill Silent Steps")
	_assert(gs.progression.get_noise_multiplier() < 1.0, "Silent Steps reduces noise multiplier")

	# 3. Save/load persistence
	var cm := CampaignMgrScript.new()
	cm.save_path = TEST_SAVE
	cm.start_new_campaign(true)
	gs.progression.reset()
	gs.progression.add_xp(400)
	gs.progression.purchase_skill("quick_hack")
	cm.save_campaign()

	gs.progression.reset()
	cm.load_campaign()
	_assert(gs.progression.has_skill("quick_hack") and gs.progression.get_hack_time_bonus() == 6.0, "Progression persists in campaign save")

	# 4. Skill Tree UI loads
	var tree_scene: PackedScene = load("res://scenes/ui/skill_tree_menu.tscn")
	var tree_ui := tree_scene.instantiate()
	root.add_child(tree_ui)
	await physics_frame
	_assert(tree_ui != null, "Skill Tree UI loads cleanly")
	tree_ui.queue_free()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("MILESTONE 9.3 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
