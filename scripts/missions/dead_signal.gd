extends Node3D
## Mission 2 controller: DEAD SIGNAL.
## Underground NEXUS research facility escape with dynamic security based on Mission 1 outcome.

const CinematicMgrScript = preload("res://scripts/cinematics/cinematic_manager.gd")

@onready var player: CharacterBody3D = $Player
@onready var security_terminal: Area3D = $Interactables/SecurityTerminal
@onready var locked_door: Node3D = $Interactables/LockedDoor
@onready var security_manager: Node = $Systems/SecurityManager
@onready var hacking_manager: Node = $Systems/HackingManager
@onready var extra_guard: CharacterBody3D = $Enemies/ExtraGuard
@onready var extra_camera: Node3D = $Security/ExtraCamera

var _cinematic: CinematicMgrScript = null
var _m1_outcome_applied: String = "GHOST"


func _ready() -> void:
	GameState.begin_mission("dead_signal", "DEAD SIGNAL", "Escape the lockdown chamber and reach the extraction elevator.")
	if hacking_manager != null and hacking_manager.has_method("set_security_manager"):
		hacking_manager.set_security_manager(security_manager)

	security_terminal.terminal_activated.connect(_on_terminal_activated)
	_apply_mission1_consequences()

	var om := GameState.objectives
	om.register_objective("m2_main", "Escape the underground facility", "", om.ObjType.MAIN, 0)
	om.register_objective("m2_opt_power", "Cut facility power network", "", om.ObjType.OPTIONAL, 100)
	om.register_objective("m2_opt_intel", "Recover Project AEGIS Research Log", "", om.ObjType.OPTIONAL, 75)
	om.register_objective("m2_hidden_quiet", "Escape without full lockdown", "", om.ObjType.HIDDEN, 150, 1, om.ObjState.LOCKED)
	var pp := get_node_or_null("Interactables/PowerPanel")
	if pp != null and pp.has_signal("power_toggled"):
		pp.power_toggled.connect(func(on: bool):
			if not on: om.complete_objective("m2_opt_power", GameState.progression)
		)
	var log1 := get_node_or_null("Interactables/DataLog1")
	if log1 != null and log1.has_signal("log_read"):
		log1.log_read.connect(func(_id: String): om.complete_objective("m2_opt_intel", GameState.progression))

	_cinematic = CinematicMgrScript.new()
	add_child(_cinematic)

	if DisplayServer.get_name() != "headless":
		_play_opening_cinematic()


func _process(delta: float) -> void:
	if not GameState.mission_complete and not get_tree().paused:
		GameState.mission_elapsed_time += delta


func _apply_mission1_consequences() -> void:
	var m1 := GameState.campaign.get_mission("ghost_in_the_grid")
	var outcome := m1.outcome if (m1 != null and not m1.outcome.is_empty()) else "GHOST"
	_m1_outcome_applied = outcome

	match outcome:
		"COMPROMISED":
			# High security lockdown: enable extra guard & camera + boost perception
			_set_guard_alertness(15.5, 0.35)
			if extra_guard != null:
				extra_guard.visible = true
				extra_guard.process_mode = Node.PROCESS_MODE_INHERIT
			if extra_camera != null:
				extra_camera.visible = true
				extra_camera.process_mode = Node.PROCESS_MODE_INHERIT
		"TACTICAL":
			# Moderate suspicion, no extra reinforcements
			_set_guard_alertness(14.0, 0.2)
			_disable_extra_units()
		_:
			# GHOST: lower security awareness
			_set_guard_alertness(11.5, 0.0)
			_disable_extra_units()


func get_applied_security_tier() -> String:
	return _m1_outcome_applied


func _set_guard_alertness(det_dist: float, start_suspicion: float) -> void:
	for g in get_tree().get_nodes_in_group("enemies"):
		var perc := g.get_node_or_null("EnemyPerception")
		if perc != null:
			perc.detection_distance = det_dist
			perc.suspicion_level = start_suspicion


func _disable_extra_units() -> void:
	if extra_guard != null:
		extra_guard.visible = false
		extra_guard.process_mode = Node.PROCESS_MODE_DISABLED
		extra_guard.remove_from_group("enemies")
	if extra_camera != null:
		extra_camera.visible = false
		extra_camera.process_mode = Node.PROCESS_MODE_DISABLED


func _on_terminal_activated() -> void:
	locked_door.unlock()
	GameState.set_objective("Lockdown gate overridden. Reach the Extraction Elevator.")


func _play_opening_cinematic() -> void:
	var cam_start := Transform3D(Basis(), Vector3(0.0, 3.8, 17.0)).looking_at(Vector3(0.0, 1.2, 4.0), Vector3.UP)
	var cam_end := Transform3D(Basis(), Vector3(3.0, 3.0, 11.0)).looking_at(Vector3(0.0, 1.2, -6.0), Vector3.UP)
	var vance_line := "Lockdown initiated. Sector-04 is sealed—find the intruder!"
	if _m1_outcome_applied == "GHOST":
		vance_line = "Routine diagnostic sweep in Sub-Level 2. Keep sensors nominal."
	elif _m1_outcome_applied == "COMPROMISED":
		vance_line = "CODE RED! Full lockdown in Sub-Level 2! Deploy reserve units immediately!"

	var lines := [
		{"speaker": "SYSTEM // SUB-LEVEL 2", "text": "EMERGENCY LOCKDOWN ACTIVE — RESEARCH WING."},
		{"speaker": "DIRECTOR VANCE // NEXUS", "text": vance_line},
		{"speaker": "PHANTOM", "text": "I have the Data Core. Time to slip through the maintenance tunnels to the elevator."},
	]
	_cinematic.play_cinematic("m2_intro", player, cam_start, cam_end, 4.0, lines, "MISSION 02 // DEAD SIGNAL")
