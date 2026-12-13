extends SceneTree
## Headless verification for Milestone 9.2 (Phantom Character Customization).

const AppearanceScript = preload("res://scripts/player/phantom_appearance.gd")
const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")

const TEST_SAVE := "user://test_m92_campaign.cfg"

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

	# 1. Unlock conditions
	_assert(AppearanceScript.is_preset_unlocked("PHANTOM_STANDARD", cm), "Standard preset unlocked by default")
	_assert(not AppearanceScript.is_preset_unlocked("GHOST_OPERATIVE", cm), "Ghost Operative locked before M1")
	cm.complete_mission("ghost_in_the_grid", "GHOST", 20.0, true)
	_assert(AppearanceScript.is_preset_unlocked("GHOST_OPERATIVE", cm), "Ghost Operative unlocked after M1")

	# 2. Save/load persistence
	gs.phantom_appearance = {"preset": "GHOST_OPERATIVE", "visor_color": "VIOLET", "armor_color": "CHARCOAL", "helmet": "RECON", "equipment": "STEALTH_RIG"}
	cm.save_campaign()
	gs.phantom_appearance = AppearanceScript.get_default_config()
	cm.load_campaign()
	_assert(gs.phantom_appearance["preset"] == "GHOST_OPERATIVE" and gs.phantom_appearance["visor_color"] == "VIOLET", "Customization persists in campaign save")

	# 3. UI & Player application
	var cust_scene: PackedScene = load("res://scenes/ui/character_customization.tscn")
	var cust := cust_scene.instantiate()
	root.add_child(cust)
	await physics_frame
	_assert(cust != null and cust.get_node_or_null("%PreviewPlayer") != null, "Customization UI & 3D preview load")
	cust.queue_free()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))

	print("MILESTONE 9.2 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
