extends SceneTree
## Headless verification for Milestone 9.6 (Dynamic Mission Objectives & Alternative Routes).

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
	var gs := root.get_node_or_null("GameState")
	gs.progression.reset()

	# 1. ObjectiveManager registration, multi-step, hidden discovery, failure, XP & duplicate prevention
	var om := gs.objectives
	om.clear()
	om.register_objective("opt_multi", "Hack 2 Nodes", "", om.ObjType.OPTIONAL, 100, 2)
	om.register_objective("hid_test", "Secret", "", om.ObjType.HIDDEN, 150, 1, om.ObjState.LOCKED)
	om.register_objective("fail_test", "No Alarm", "", om.ObjType.OPTIONAL, 50)
	_assert(om.get_visible_objectives().size() == 2, "Hidden objective concealed while LOCKED")

	om.discover_hidden("hid_test")
	_assert(om.get_visible_objectives().size() == 3, "Hidden objective visible after discovery")

	om.advance_objective("opt_multi", 1, gs.progression)
	_assert(int(om.get_objective("opt_multi")["state"]) == om.ObjState.IN_PROGRESS, "Multi-step objective IN_PROGRESS")
	om.advance_objective("opt_multi", 1, gs.progression)
	_assert(int(om.get_objective("opt_multi")["state"]) == om.ObjState.COMPLETED and gs.progression.total_xp == 100, "Multi-step objective COMPLETED & XP awarded")

	# Duplicate reward prevention
	om.register_objective("opt_multi", "Hack 2 Nodes", "", om.ObjType.OPTIONAL, 100, 1)
	om.complete_objective("opt_multi", gs.progression)
	_assert(gs.progression.total_xp == 100, "Duplicate objective XP prevented")

	om.fail_objective("fail_test")
	_assert(int(om.get_objective("fail_test")["state"]) == om.ObjState.FAILED, "Objective failure handled")

	# 2. Mission 1, 2, 3 objective integration
	var m1 := (load("res://scenes/missions/ghost_in_the_grid.tscn") as PackedScene).instantiate()
	root.add_child(m1)
	await physics_frame
	_assert(not gs.objectives.get_objective("m1_main").is_empty(), "Mission 1 registers dynamic objectives")
	m1.queue_free()
	await physics_frame

	var m2 := (load("res://scenes/missions/dead_signal.tscn") as PackedScene).instantiate()
	root.add_child(m2)
	await physics_frame
	_assert(not gs.objectives.get_objective("m2_opt_power").is_empty(), "Mission 2 registers dynamic objectives")
	m2.queue_free()
	await physics_frame

	var m3 := (load("res://scenes/missions/nexus_tower.tscn") as PackedScene).instantiate()
	root.add_child(m3)
	await physics_frame
	_assert(not gs.objectives.get_objective("m3_opt_intel").is_empty(), "Mission 3 registers dynamic objectives")
	m3.queue_free()
	await physics_frame

	print("MILESTONE 9.6 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
