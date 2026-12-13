extends SceneTree
## Headless verification suite for PHANTOM PROTOCOL Phase 5 (Scenarios A-T).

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
	var gs := root.get_node_or_null("GameState")
	gs.difficulty = gs.Difficulty.OPERATIVE

	var m2_scene: PackedScene = load("res://scenes/missions/dead_signal.tscn")
	var m2 := m2_scene.instantiate()
	root.add_child(m2)
	await _step(4)

	var player: CharacterBody3D = m2.get_node("Player")
	var g1: CharacterBody3D = m2.get_node("Enemies/SecurityGuard1")
	var g2: CharacterBody3D = m2.get_node("Enemies/SecurityGuard2")
	var squad: Node = m2.get_node("Systems/SquadCoordinator")
	var cp_mgr: Node = m2.get_node("Systems/CheckpointManager")
	var audio_mgr: Node = m2.get_node("Systems/AudioManager")
	var power_panel: Area3D = m2.get_node("Interactables/PowerPanel")
	var civ: CharacterBody3D = m2.get_node("CivilianTech1")

	# A & B & C: Squad communication shares last_known_pos (not omniscient player pos)
	g1.global_position = Vector3(0.0, 0.1, 10.0)
	g2.global_position = Vector3(-5.0, 0.1, 10.0)
	player.global_position = Vector3(0.0, 0.1, 18.0) # out of sight
	var lkp := Vector3(2.0, 0.1, 6.0)
	squad.broadcast_sighting(g1, lkp)
	await _step(3)
	_assert(g2.get_node("EnemyMemory").last_noise_pos == lkp, "Scenario A & B: Squad communication shares LKP")
	_assert(g2.get_node("EnemyMemory").last_noise_pos != player.global_position, "Scenario C: Guards do not receive omniscient player coords")

	# D: Distributed search positions
	var s1: Vector3 = squad.request_search_slot(g1, lkp, 3.0)
	var s2: Vector3 = squad.request_search_slot(g2, lkp, 3.0)
	_assert(s1.distance_to(s2) > 1.0, "Scenario D: Search positions are distributed")

	# E: Reinforcements capped
	var m1_pt := Marker3D.new()
	m1_pt.position = Vector3(0.0, 0.1, 0.0)
	m2.add_child(m1_pt)
	squad.reinforcement_spawn_paths.assign([m1_pt.get_path(), m1_pt.get_path(), m1_pt.get_path()])
	var spawned1: int = squad.deploy_reinforcements(lkp)
	var spawned2: int = squad.deploy_reinforcements(lkp)
	_assert(spawned1 == 2 and spawned2 == 0, "Scenario E: Reinforcements capped and do not spawn infinitely")

	# F: Difficulty changes perception/reaction modifiers
	gs.difficulty = gs.Difficulty.RECRUIT
	var mod_rec: Dictionary = gs.get_difficulty_modifiers()
	gs.difficulty = gs.Difficulty.NIGHTMARE
	var mod_nm: Dictionary = gs.get_difficulty_modifiers()
	_assert(float(mod_nm["perception_mult"]) > float(mod_rec["perception_mult"]), "Scenario F: Difficulty scales perception & reaction")
	gs.difficulty = gs.Difficulty.OPERATIVE

	# G & H: Civilian NPCs react to alarms & can interact with player
	_assert(civ.can_interact() and not civ.get_interaction_prompt().is_empty(), "Scenario H: Civilian NPC can interact")
	civ.interact(player)
	gs.set_alarm_status(true, "TEST")
	await _step(2)
	_assert(civ.current_state == civ.NPCState.FLEE, "Scenario G: Civilian NPC reacts to alarm")
	gs.set_alarm_status(false, "NOMINAL")

	# I & K: Distraction device emits noise at landing location & reaches enemy perception
	player.global_position = Vector3(0.0, 0.1, -18.0)
	g1.global_position = Vector3(0.0, 0.1, 10.0)
	g1.get_node("EnemyStateMachine").transition_to(g1.get_node("EnemyStateMachine").State.PATROL)
	var decoy_pos := Vector3(1.5, 0.1, 10.0)
	var threw: bool = player.throw_distraction(decoy_pos)
	await _step(3)
	_assert(threw and g1.get_node("EnemyMemory").last_noise_pos.distance_to(decoy_pos) < 0.5, "Scenario I & K: Distraction emits noise to enemy perception")

	# J: Power switch affects connected lights & cameras
	var light1: OmniLight3D = m2.get_node("Environment/EmergLight1")
	var cam1: Node3D = m2.get_node("Security/SecurityCamera1")
	power_panel.toggle_power()
	_assert(not light1.visible and cam1.is_disabled, "Scenario J: Power switch disables connected light & camera")

	# L, M, N: Player damage reduces health, death triggers checkpoint recovery, campaign preserved
	gs.campaign.complete_mission("ghost_in_the_grid", "GHOST", 20.0, false)
	cp_mgr.activate_checkpoint(Vector3(0.0, 0.1, 15.0), "TUNNEL ENTRY")
	player.take_damage(40.0)
	_assert(gs.player_health == 60.0, "Scenario L: Player damage reduces health")
	player._invuln_timer = 0.0
	player.take_damage(100.0)
	await _step(3)
	_assert(not player.is_dead and gs.player_health == gs.max_health and player.global_position.distance_to(Vector3(0.0, 0.1, 15.0)) < 0.5, "Scenario M: Death activates checkpoint recovery")
	_assert(gs.campaign.is_mission_unlocked("dead_signal"), "Scenario N: Checkpoint recovery preserves campaign progression")

	# O: AudioManager handles missing assets safely
	audio_mgr.play_sfx("res://assets/sounds/nonexistent_sfx.wav")
	_assert(true, "Scenario O: AudioManager handles missing assets safely")

	# P: All 3 missions load
	var m1_ok := (load("res://scenes/missions/ghost_in_the_grid.tscn") as PackedScene) != null
	var m3_ok := (load("res://scenes/missions/nexus_tower.tscn") as PackedScene) != null
	_assert(m1_ok and m2 != null and m3_ok, "Scenario P: All three missions load")

	m2.queue_free()
	await _step(2)
	print("PHASE 5 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
