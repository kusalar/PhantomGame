extends SceneTree
## Headless verification harness for PHANTOM PROTOCOL Phase 2 AI Scenarios A-H.

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label + (" -> " + detail if not detail.is_empty() else ""))


func _step_physics(frames: int) -> void:
	for i in range(frames):
		await physics_frame


func _run_tests() -> void:
	var game_state := root.get_node_or_null("GameState")
	if game_state != null:
		game_state.reset_mission_state()

	var mission_scene: PackedScene = load("res://scenes/missions/ghost_in_the_grid.tscn")
	var mission := mission_scene.instantiate()
	root.add_child(mission)
	await _step_physics(4)

	var player: CharacterBody3D = mission.get_node("Player")
	var guard: CharacterBody3D = mission.get_node("Enemies/SecurityGuard1")
	var perception = guard.get_node("EnemyPerception")
	var memory = guard.get_node("EnemyMemory")
	var fsm = guard.get_node("EnemyStateMachine")

	# Scenario A: Player behind guard / outside vision cone -> PATROL
	guard.global_position = Vector3(-4.5, 0.1, 8.2)
	guard.rotation = Vector3(0.0, 0.0, 0.0) # faces -Z
	player.global_position = Vector3(-4.5, 0.1, 18.0) # behind guard, outside noise radius
	perception.suspicion_level = 0.0
	fsm.transition_to(fsm.State.PATROL)
	await _step_physics(8)
	_assert(
		not perception.can_see_player and fsm.get_state_name() == "PATROL",
		"Scenario A: Outside vision remains PATROL",
		"see=%s state=%s" % [perception.can_see_player, fsm.get_state_name()]
	)

	# Scenario B: Player enters vision cone -> suspicion increases
	guard.global_position = Vector3(0.0, 0.1, 0.0)
	guard.rotation = Vector3(0.0, 0.0, 0.0) # faces -Z
	player.global_position = Vector3(0.0, 0.1, -4.0) # directly in front (-Z), clear LOS
	await _step_physics(15)
	_assert(
		perception.can_see_player and perception.suspicion_level > 0.15,
		"Scenario B: Vision increases suspicion",
		"see=%s susp=%.2f" % [perception.can_see_player, perception.suspicion_level]
	)

	# Scenario C: Player hides behind SightlinePillar (wall at z=6.2)
	guard.global_position = Vector3(0.0, 0.1, 2.0)
	guard.rotation = Vector3(0.0, PI, 0.0) # faces +Z toward pillar
	player.global_position = Vector3(0.0, 0.1, 9.0) # behind pillar at z=6.2
	await _step_physics(6)
	_assert(
		not perception.can_see_player,
		"Scenario C: Wall blocks line of sight",
		"see=%s" % perception.can_see_player
	)

	# Scenario D: Player emits sprint noise -> guard hears & transitions to SUSPICIOUS/INVESTIGATE
	player.global_position = Vector3(0.0, 0.1, 18.0) # out of sight
	perception.suspicion_level = 0.0
	fsm.transition_to(fsm.State.PATROL)
	var noise_pos := Vector3(3.0, 0.1, 4.0)
	game_state.emit_noise(noise_pos, 12.5, 1.0, player)
	await _step_physics(4)
	_assert(
		memory.has_last_noise_pos and fsm.get_state_name() in ["SUSPICIOUS", "INVESTIGATE"],
		"Scenario D: Sprint noise triggers investigation",
		"noise=%s state=%s" % [memory.has_last_noise_pos, fsm.get_state_name()]
	)

	# Scenario E: Guard reaches investigation target -> transitions to SEARCH
	guard._investigate_target = noise_pos
	guard.global_position = noise_pos + Vector3(0.0, 0.0, 0.3)
	fsm.transition_to(fsm.State.INVESTIGATE)
	await _step_physics(4)
	_assert(
		fsm.get_state_name() == "SEARCH",
		"Scenario E: Guard reaches last known pos and enters SEARCH",
		"state=%s" % fsm.get_state_name()
	)

	# Scenario F: Full detection -> ALERT -> CHASE
	perception.suspicion_level = 0.96
	guard.global_position = Vector3(0.0, 0.1, 2.0)
	guard.rotation = Vector3(0.0, 0.0, 0.0) # faces -Z
	player.global_position = Vector3(0.0, 0.1, -1.5) # directly in front
	await _step_physics(4)
	var saw_alert_or_chase: bool = fsm.get_state_name() in ["ALERT", "CHASE"]
	await _step_physics(35) # > 0.45s alert_duration at 60Hz
	_assert(
		saw_alert_or_chase and fsm.get_state_name() == "CHASE",
		"Scenario F: Full detection triggers ALERT then CHASE",
		"saw_alert=%s state=%s" % [saw_alert_or_chase, fsm.get_state_name()]
	)

	# Scenario G: Player escapes behind wall -> guard searches last known pos then returns to patrol
	player.global_position = Vector3(0.0, 0.1, 18.0) # far behind pillar/alley
	guard.global_position = memory.last_known_player_pos # reaches LKP with no LOS
	await _step_physics(6)
	_assert(
		fsm.get_state_name() == "SEARCH",
		"Scenario G1: Guard loses sight and searches LKP",
		"state=%s" % fsm.get_state_name()
	)

	# Fast-forward search points completion -> RETURN_TO_PATROL
	guard._search_index = guard._search_points.size()
	await _step_physics(4)
	_assert(
		fsm.get_state_name() in ["RETURN_TO_PATROL", "PATROL"],
		"Scenario G2: Guard returns to patrol after search",
		"state=%s" % fsm.get_state_name()
	)

	# Scenario H: Repeated hiding spot increases search probability and appears in search points
	var hide_spot := Vector3(-3.5, 0.1, 10.6)
	var p_before: float = memory.get_hiding_search_probability(hide_spot)
	memory.record_hiding_location(hide_spot)
	memory.record_hiding_location(hide_spot)
	var p_after: float = memory.get_hiding_search_probability(hide_spot)
	var search_pts: Array[Vector3] = memory.get_search_points(Vector3(-3.0, 0.1, 10.0), 3.5)
	_assert(
		p_after > p_before and search_pts.has(hide_spot),
		"Scenario H: Repeated hiding spot prioritized in memory & search",
		"p_before=%.2f p_after=%.2f has_spot=%s" % [p_before, p_after, search_pts.has(hide_spot)]
	)

	print("SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
