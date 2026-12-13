extends SceneTree
## Headless verification suite for PHANTOM PROTOCOL Phase 4 (Scenarios A-Q).

const CampaignMgrScript = preload("res://scripts/campaign/campaign_manager.gd")
const SaveMgrScript = preload("res://scripts/campaign/campaign_save_manager.gd")
const CinematicMgrScript = preload("res://scripts/cinematics/cinematic_manager.gd")

const TEST_SAVE := "user://test_phase4_campaign.cfg"
const TEST_BAD_SAVE := "user://test_phase4_corrupt.cfg"

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label + (" -> " + detail if not detail.is_empty() else ""))


func _step(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _run_all() -> void:
	# Clean temp test files
	for p in [TEST_SAVE, TEST_BAD_SAVE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	# A & B & C: CampaignManager initializes, New Campaign unlocks M1, M2 & M3 locked
	var cm := CampaignMgrScript.new()
	cm.save_path = TEST_SAVE
	cm.start_new_campaign(true)
	_assert(cm.get_ordered_missions().size() == 3, "Scenario A: CampaignManager initializes 3 missions")
	_assert(cm.is_mission_unlocked("ghost_in_the_grid"), "Scenario B: New campaign unlocks Mission 1")
	_assert(not cm.is_mission_unlocked("dead_signal") and not cm.is_mission_unlocked("nexus_tower"), "Scenario C: M2 & M3 locked before M1 completion")

	# D: Completing Mission 1 unlocks Mission 2
	cm.complete_mission("ghost_in_the_grid", "COMPROMISED", 42.5, true)
	_assert(cm.is_mission_unlocked("dead_signal") and not cm.is_mission_unlocked("nexus_tower"), "Scenario D: Completing M1 unlocks M2")

	# E: Mission 1 result affects Mission 2 security conditions (real gameplay logic)
	var gs := root.get_node_or_null("GameState")
	gs.campaign.save_path = TEST_SAVE
	gs.campaign.load_campaign()
	var m2_scene: PackedScene = load("res://scenes/missions/dead_signal.tscn")
	var m2_comp := m2_scene.instantiate()
	root.add_child(m2_comp)
	await _step(3)
	var comp_tier: String = m2_comp.get_applied_security_tier()
	var extra_guard_active: bool = m2_comp.get_node("Enemies/ExtraGuard").visible
	m2_comp.queue_free()
	await _step(2)
	_assert(comp_tier == "COMPROMISED" and extra_guard_active, "Scenario E: M1 COMPROMISED activates extra security in M2", "tier=%s extra=%s" % [comp_tier, extra_guard_active])

	# F: Completing Mission 2 unlocks Mission 3
	cm.complete_mission("dead_signal", "TACTICAL", 65.0, true)
	_assert(cm.is_mission_unlocked("nexus_tower"), "Scenario F: Completing M2 unlocks M3")

	# G & H & I: Story flags & decisions persist across reload (simulated restart)
	cm.story_flags.set_flag("m2_aegis_log", true)
	cm.story_flags.set_decision("final_action", "DESTROY_CORE")
	cm.save_campaign()

	var cm_restarted := CampaignMgrScript.new()
	cm_restarted.save_path = TEST_SAVE
	var loaded_ok := cm_restarted.load_campaign()
	_assert(loaded_ok and cm_restarted.story_flags.has_flag("m2_aegis_log"), "Scenario G: Story flags persist after saving")
	_assert(cm_restarted.story_flags.get_decision("final_action") == "DESTROY_CORE", "Scenario H: Player decisions persist")
	_assert(cm_restarted.is_mission_unlocked("nexus_tower") and cm_restarted.get_mission("ghost_in_the_grid").completed, "Scenario I: Campaign progress survives restart")

	# J: Mission replay does not destroy campaign progress
	cm_restarted.select_mission_for_play("ghost_in_the_grid", true)
	cm_restarted.complete_mission("ghost_in_the_grid", "GHOST", 30.0, true)
	_assert(
		cm_restarted.is_mission_unlocked("nexus_tower") and cm_restarted.get_mission("dead_signal").completed,
		"Scenario J: Mission replay preserves unlocked/completed campaign progress"
	)

	# K: Ending selection reflects player decisions
	cm_restarted.story_flags.set_decision("final_action", "GHOST_EXPOSE")
	var e1 := cm_restarted.determine_ending()
	cm_restarted.story_flags.set_decision("final_action", "DESTROY_CORE")
	var e2 := cm_restarted.determine_ending()
	cm_restarted.story_flags.set_decision("final_action", "SEIZE_CONTROL")
	var e3 := cm_restarted.determine_ending()
	_assert(e1 == "GHOST_PROTOCOL" and e2 == "SYSTEM_COLLAPSE" and e3 == "THE_NEW_ORDER", "Scenario K: Endings match decisions", "%s/%s/%s" % [e1, e2, e3])

	# L & O: Main menu and all 3 mission scenes load successfully
	var menu_ok := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() != null
	var m1_ok := (load("res://scenes/missions/ghost_in_the_grid.tscn") as PackedScene).instantiate() != null
	var m3_scene: PackedScene = load("res://scenes/missions/nexus_tower.tscn")
	var m3_inst := m3_scene.instantiate()
	root.add_child(m3_inst)
	await _step(3)
	_assert(menu_ok and m1_ok and m3_inst != null, "Scenario L & O: Main menu and all 3 mission scenes load")

	# P: Cinematics can be skipped without leaving player controls disabled
	var player := m3_inst.get_node("Player")
	var cin := CinematicMgrScript.new()
	m3_inst.add_child(cin)
	await _step(2)
	cin.play_cinematic("test_skip", player, Transform3D.IDENTITY, Transform3D.IDENTITY, 2.0, [{"speaker": "PHANTOM", "text": "Test"}], "")
	_assert(not player._controls_enabled, "Scenario P1: Cinematic locks player controls during playback")
	cin.skip_cinematic()
	_assert(player._controls_enabled and not cin.is_playing(), "Scenario P2: Skipping cinematic restores player controls")
	m3_inst.queue_free()
	await _step(2)

	# Q: Invalid or corrupt save data does not crash
	var f := FileAccess.open(TEST_BAD_SAVE, FileAccess.WRITE)
	f.store_string("THIS IS NOT VALID CONFIG DATA {{{[[[")
	f.close()
	var bad_res := SaveMgrScript.load_campaign(TEST_BAD_SAVE, "user://nonexistent_legacy.cfg")
	_assert(not bool(bad_res.get("valid", true)), "Scenario Q: Corrupted save handled gracefully without crash")

	# Cleanup temp files
	for p in [TEST_SAVE, TEST_BAD_SAVE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	print("PHASE 4 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
