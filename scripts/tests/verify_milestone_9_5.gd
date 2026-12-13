extends SceneTree
## Headless verification for Milestone 9.5 (Advanced Enemy Intelligence & Adaptive Stealth AI).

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
	var m2_scene: PackedScene = load("res://scenes/missions/dead_signal.tscn")
	var m2 := m2_scene.instantiate()
	root.add_child(m2)
	await physics_frame
	await physics_frame

	var g1 := m2.get_node("Enemies/SecurityGuard1")
	var g2 := m2.get_node("Enemies/SecurityGuard2")
	var mem1 := g1.get_node("EnemyMemory")
	var squad := m2.get_node("Systems/SquadCoordinator")
	var cam := m2.get_node("Security/SecurityCamera1")

	# 1. Adaptive memory & decay
	mem1.record_evidence("NOISE", Vector3(1, 0, 1), 1)
	_assert(mem1.evidence_records.size() == 1, "Evidence recorded in EnemyMemory")
	mem1._process(30.0)
	_assert(mem1.evidence_records.is_empty(), "Old evidence decays after MEMORY_DECAY_SECONDS")

	# 2. Disabled camera triggers targeted investigation & AlertStage escalation
	g2.guard_role = g2.GuardRole.CAMERA_OPERATOR
	cam.disable_camera()
	await physics_frame
	_assert(squad.get_alert_stage_name() == "SUSPICIOUS", "Disabled camera escalates SquadCoordinator AlertStage")
	_assert(g2.get_node("EnemyStateMachine").get_state_name() == "INVESTIGATE", "Camera Operator investigates disabled camera")

	# 3. Alert recovery
	squad._process(20.0)
	_assert(squad.get_alert_stage_name() == "NORMAL", "AlertStage recovers to NORMAL after cooldown")

	m2.queue_free()
	await physics_frame
	print("MILESTONE 9.5 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
