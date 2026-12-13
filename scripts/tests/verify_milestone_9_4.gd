extends SceneTree
## Headless verification for Milestone 9.4 (Tactical Gadget Loadout & Equipment System).

const GadgetDataScript = preload("res://scripts/player/gadget_data.gd")
const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")

const TEST_SAVE := "user://test_m94_campaign.cfg"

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

	# 1. Locked gadget handling & duplicate prevention
	_assert(GadgetDataScript.is_unlocked("EMP_PULSE", cm), "EMP Pulse unlocked by default")
	_assert(not GadgetDataScript.is_unlocked("THREAT_SCANNER", cm), "Threat Scanner locked before M1")
	_assert(not gs.gadget_loadout.equip_slot("primary", "THREAT_SCANNER", cm), "Cannot equip locked gadget")
	_assert(not gs.gadget_loadout.equip_slot("primary", "EMP_PULSE", cm), "Cannot equip duplicate gadget across slots")

	# 2. Unlock & equip + save/load persistence
	cm.complete_mission("ghost_in_the_grid", "GHOST", 20.0, true)
	_assert(GadgetDataScript.is_unlocked("THREAT_SCANNER", cm), "Threat Scanner unlocked after M1")
	_assert(gs.gadget_loadout.equip_slot("primary", "THREAT_SCANNER", cm), "Equipped Threat Scanner to primary")
	cm.save_campaign()
	gs.gadget_loadout.reset()
	cm.load_campaign()
	_assert(gs.gadget_loadout.primary == "THREAT_SCANNER", "Loadout persists in campaign save")

	# 3. Loadout UI loads
	var lo_scene: PackedScene = load("res://scenes/ui/gadget_loadout_menu.tscn")
	var lo_ui := lo_scene.instantiate()
	root.add_child(lo_ui)
	await physics_frame
	_assert(lo_ui != null, "Gadget Loadout UI loads cleanly")
	lo_ui.queue_free()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("MILESTONE 9.4 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
