extends SceneTree
## Headless verification suite for PHANTOM PROTOCOL Phase 3 (Scenarios A-M).

const PuzzleGen = preload("res://scripts/hacking/hacking_puzzle_generator.gd")
const TakedownAreaScript = preload("res://scripts/stealth/takedown_area.gd")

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


func _is_puzzle_solvable(puzzle: Dictionary) -> bool:
	var size_n: int = int(puzzle["size"])
	var grid: Array = puzzle["grid"]
	var source: Vector2i = puzzle["source"]
	var dest: Vector2i = puzzle["dest"]
	# BFS over (pos, incoming_dir_bit) allowing any rotation of each cell's TileType
	var queue: Array[Vector2i] = []
	var visited := {}
	if _cell_can_accept_dir(grid[source.y][source.x], PuzzleGen.LEFT):
		queue.append(source)
		visited[source] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		if cur == dest and _cell_can_accept_dir(grid[dest.y][dest.x], PuzzleGen.RIGHT):
			return true
		var cell: Dictionary = grid[cur.y][cur.x]
		# Any rotation of a valid path cell can bridge two neighbors if tile has >=2 ports (or 1+1)
		for d in PuzzleGen.DIRS:
			var nxt: Vector2i = cur + d["delta"]
			if nxt.x < 0 or nxt.x >= size_n or nxt.y < 0 or nxt.y >= size_n or visited.has(nxt):
				continue
			if _cell_can_connect(cell, int(d["bit"])) and _cell_can_accept_dir(grid[nxt.y][nxt.x], int(d["opp"])):
				visited[nxt] = true
				queue.append(nxt)
	return false


func _cell_can_accept_dir(cell: Dictionary, dir_bit: int) -> bool:
	for r in range(4):
		if PuzzleGen.rotate_mask(PuzzleGen.get_base_mask(int(cell["type"])), r) & dir_bit:
			return true
	return false


func _cell_can_connect(cell: Dictionary, dir_bit: int) -> bool:
	return _cell_can_accept_dir(cell, dir_bit)


func _run_all() -> void:
	var gs := root.get_node_or_null("GameState")
	if gs != null:
		gs.reset_mission_state()

	var mission_scene: PackedScene = load("res://scenes/missions/ghost_in_the_grid.tscn")
	var mission := mission_scene.instantiate()
	root.add_child(mission)
	await _step(4)

	var player: CharacterBody3D = mission.get_node("Player")
	var guard1: CharacterBody3D = mission.get_node("Enemies/SecurityGuard1")
	var guard2: CharacterBody3D = mission.get_node("Enemies/SecurityGuard2")
	var terminal: Area3D = mission.get_node("Interactables/SecurityTerminal")
	var door: Node3D = mission.get_node("Interactables/LockedDoor")
	var cam: Node3D = mission.get_node("Security/SecurityCamera1")
	var sec_mgr: Node = mission.get_node("Systems/SecurityManager")

	# A: Hacking puzzle generates a valid solvable layout & starts unsolved
	var puz := PuzzleGen.generate_puzzle(PuzzleGen.Difficulty.NORMAL, 42)
	var eval_start := PuzzleGen.evaluate_connections(puz["grid"], int(puz["size"]), puz["source"], puz["dest"])
	_assert(_is_puzzle_solvable(puz) and not eval_start["solved"], "Scenario A: Puzzle is solvable and starts unsolved")

	# B: Correct circuit connections complete the hack
	var straight_grid := [
		[{"type": PuzzleGen.TileType.STRAIGHT, "rot": 1}, {"type": PuzzleGen.TileType.STRAIGHT, "rot": 1}],
		[{"type": PuzzleGen.TileType.EMPTY, "rot": 0}, {"type": PuzzleGen.TileType.EMPTY, "rot": 0}],
	]
	var eval_ok := PuzzleGen.evaluate_connections(straight_grid, 2, Vector2i(0, 0), Vector2i(1, 0))
	_assert(eval_ok["solved"], "Scenario B: Valid circuit connection completes hack")

	# C: Incorrect connections do not unlock the door
	straight_grid[0][1]["rot"] = 0 # Break connection
	var eval_bad := PuzzleGen.evaluate_connections(straight_grid, 2, Vector2i(0, 0), Vector2i(1, 0))
	_assert(not eval_bad["solved"] and not door._is_unlocked, "Scenario C: Incorrect circuit leaves door locked")

	# D & E: Successful terminal hacking unlocks linked door and disables linked camera
	terminal.complete_hack()
	await _step(3)
	_assert(door._is_unlocked, "Scenario D: Terminal hack unlocks linked door")
	_assert(cam.is_disabled, "Scenario E: Terminal hack disables linked camera")

	# F: Cannot perform takedown from front or outside distance
	guard1.global_position = Vector3(0.0, 0.1, 2.0)
	guard1.rotation = Vector3(0.0, 0.0, 0.0) # faces -Z
	player.global_position = Vector3(0.0, 0.1, 0.5) # in front (-Z), within 1.5m
	var front_ok := TakedownAreaScript.is_eligible(player, guard1, 2.1)
	player.global_position = Vector3(0.0, 0.1, 7.0) # behind, but too far (5m)
	var far_ok := TakedownAreaScript.is_eligible(player, guard1, 2.1)
	_assert(not front_ok and not far_ok, "Scenario F: Takedown blocked from front or out of range")

	# G & H: Valid stealth takedown incapacitates guard and stops patrol/chase
	player.global_position = Vector3(0.0, 0.1, 3.3) # behind (+Z) within 1.3m
	var rear_ok := TakedownAreaScript.is_eligible(player, guard1, 2.1)
	if rear_ok:
		guard1.incapacitate()
		gs.record_takedown()
	await _step(4)
	var g1_fsm = guard1.get_node("EnemyStateMachine")
	_assert(rear_ok and g1_fsm.get_state_name() == "INCAPACITATED", "Scenario G: Valid rear takedown incapacitates guard")
	_assert(guard1.velocity == Vector3.ZERO and not guard1.can_be_taken_down(), "Scenario H: Incapacitated guard cannot patrol or chase")

	# I: Another guard discovers incapacitated guard (player out of sight)
	player.global_position = Vector3(0.0, 0.1, 18.0)
	guard2.global_position = Vector3(0.0, 0.1, 5.2) # clear LOS to guard1 at z=2.0
	guard2.rotation = Vector3(0.0, 0.0, 0.0)
	await _step(30) # > 0.35s body_check_timer
	var g2_fsm = guard2.get_node("EnemyStateMachine")
	_assert(g2_fsm.get_state_name() in ["INVESTIGATE_BODY", "INVESTIGATE", "SEARCH"], "Scenario I: Guard discovers incapacitated colleague", "state=%s" % g2_fsm.get_state_name())

	# J & K: Camera detection increases awareness, and hacked camera stops detecting
	cam.is_disabled = false
	cam.detection_progress = 0.0
	cam.global_position = Vector3(4.0, 2.4, 12.0)
	cam.rotation = Vector3.ZERO
	cam.head_pivot.rotation = Vector3(deg_to_rad(-18.0), 0.0, 0.0)
	cam.scan_angle_deg = 0.0
	player.global_position = Vector3(4.0, 0.1, 7.5) # in front (-Z) of camera
	await _step(12)
	var det_before: float = cam.detection_progress
	cam.disable_camera()
	await _step(4)
	_assert(det_before > 0.05, "Scenario J: Active camera increases detection", "det=%.2f" % det_before)
	_assert(cam.is_disabled and cam.detection_progress == 0.0, "Scenario K: Hacked camera stops detecting")

	# L: Alarm propagates to nearby guards
	g2_fsm.transition_to(g2_fsm.State.PATROL)
	sec_mgr.trigger_alarm(Vector3(2.0, 0.1, 2.0), "TEST ALARM")
	await _step(3)
	_assert(sec_mgr.is_alarm_active and g2_fsm.get_state_name() in ["INVESTIGATE", "ALERT", "CHASE"], "Scenario L: Alarm propagates to nearby guards", "state=%s" % g2_fsm.get_state_name())

	# M: Mission completion produces correct result classifications
	gs.reset_mission_state()
	_assert(gs.get_mission_classification() == "GHOST", "Scenario M1: Clean run -> GHOST")
	gs.record_takedown()
	_assert(gs.get_mission_classification() == "TACTICAL", "Scenario M2: Takedown/exposure -> TACTICAL")
	gs.record_alarm_triggered()
	_assert(gs.get_mission_classification() == "COMPROMISED", "Scenario M3: Alarm triggered -> COMPROMISED")

	print("PHASE 3 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
