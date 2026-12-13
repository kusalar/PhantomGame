extends Node3D
## Mission 3 controller: THE NEXUS TOWER.
## Corporate HQ infiltration with stealth/hacking/maintenance routes, branching choices, and 3 endings.

const CinematicMgrScript = preload("res://scripts/cinematics/cinematic_manager.gd")

@onready var player: CharacterBody3D = $Player
@onready var exec_terminal: Area3D = $Interactables/ExecutiveTerminal
@onready var core_terminal: Area3D = $Interactables/CentralCoreTerminal
@onready var locked_door: Node3D = $Interactables/LockedDoor
@onready var security_manager: Node = $Systems/SecurityManager
@onready var hacking_manager: Node = $Systems/HackingManager

var _cinematic: CinematicMgrScript = null


func _ready() -> void:
	GameState.begin_mission("nexus_tower", "THE NEXUS TOWER", "Infiltrate NEXUS HQ and reach the Central Intelligence Core.")
	if hacking_manager != null and hacking_manager.has_method("set_security_manager"):
		hacking_manager.set_security_manager(security_manager)

	exec_terminal.terminal_activated.connect(_on_exec_terminal_activated)
	core_terminal.core_decision_made.connect(_on_core_decision_made)

	var om := GameState.objectives
	om.register_objective("m3_main", "Resolve Project AEGIS at Central Core", "", om.ObjType.MAIN, 0)
	om.register_objective("m3_opt_intel", "Discover Vance Executive Memo", "", om.ObjType.OPTIONAL, 75)
	om.register_objective("m3_opt_cam", "Disable Executive Surveillance", "", om.ObjType.OPTIONAL, 100)
	om.register_objective("m3_hidden_quiet", "Reach Core without triggering alarm", "", om.ObjType.HIDDEN, 150, 1, om.ObjState.LOCKED)
	var tlog := get_node_or_null("Interactables/TruthLog")
	if tlog != null and tlog.has_signal("log_read"):
		tlog.log_read.connect(func(_id: String): om.complete_objective("m3_opt_intel", GameState.progression))
	var cam := get_node_or_null("Security/SecurityCamera1")
	if cam != null and cam.has_signal("camera_disabled"):
		cam.camera_disabled.connect(func(): om.complete_objective("m3_opt_cam", GameState.progression))

	_cinematic = CinematicMgrScript.new()
	add_child(_cinematic)

	if DisplayServer.get_name() != "headless":
		_play_opening_cinematic()


func _process(delta: float) -> void:
	if not GameState.mission_complete and not get_tree().paused:
		GameState.mission_elapsed_time += delta


func _on_exec_terminal_activated() -> void:
	locked_door.unlock()
	GameState.set_objective("Executive Network breached. Enter the Central Intelligence Chamber.")


func _on_core_decision_made(choice_id: String) -> void:
	GameState.set_objective("DECISION EXECUTED: %s" % GameState.campaign.determine_ending())
	if DisplayServer.get_name() != "headless" and _cinematic != null:
		var lines := _get_ending_lines(choice_id)
		var cam_s := Transform3D(Basis(), Vector3(0.0, 3.6, -12.0)).looking_at(Vector3(0.0, 1.5, -19.0), Vector3.UP)
		var cam_e := Transform3D(Basis(), Vector3(3.5, 4.5, -14.0)).looking_at(Vector3(0.0, 1.5, -19.0), Vector3.UP)
		if not _cinematic.cinematic_finished.is_connected(_on_ending_cinematic_done):
			_cinematic.cinematic_finished.connect(_on_ending_cinematic_done, CONNECT_ONE_SHOT)
		_cinematic.play_cinematic("m3_ending", player, cam_s, cam_e, 4.5, lines, "ENDING // %s" % GameState.campaign.determine_ending().replace("_", " "))
	else:
		GameState.complete_mission()


func _on_ending_cinematic_done(_cid: String) -> void:
	GameState.complete_mission()


func _get_ending_lines(choice_id: String) -> Array:
	match choice_id:
		"DESTROY_CORE":
			return [
				{"speaker": "PHANTOM", "text": "Overloading AEGIS core nodes. No corporation should ever hold this power."},
				{"speaker": "DIRECTOR VANCE // NEXUS", "text": "No! Do you have any idea what you've just collapsed?!"},
				{"speaker": "ENDING // SYSTEM COLLAPSE", "text": "NEXUS Tower goes dark across the skyline. Humanity's choices are its own again."},
			]
		"SEIZE_CONTROL":
			return [
				{"speaker": "PHANTOM", "text": "Vance's credentials are wiped. AEGIS now answers to a new architect."},
				{"speaker": "SYSTEM // AEGIS", "text": "ROOT AUTHORITY TRANSFERRED TO PHANTOM."},
				{"speaker": "ENDING // THE NEW ORDER", "text": "From the shadows of 2089, PHANTOM rewrites the rules of the grid."},
			]
		_:
			return [
				{"speaker": "PHANTOM", "text": "AEGIS logs transmitted to every independent node worldwide. Zero trace left behind."},
				{"speaker": "DIRECTOR VANCE // NEXUS", "text": "Impossible... the leaks are everywhere! Lock down the tower!"},
				{"speaker": "ENDING // GHOST PROTOCOL", "text": "By dawn, NEXUS falls. PHANTOM vanishes back into the digital night."},
			]


func _play_opening_cinematic() -> void:
	var cam_start := Transform3D(Basis(), Vector3(0.0, 5.0, 21.0)).looking_at(Vector3(0.0, 1.5, 0.0), Vector3.UP)
	var cam_end := Transform3D(Basis(), Vector3(-3.0, 3.6, 13.0)).looking_at(Vector3(0.0, 1.8, -8.0), Vector3.UP)
	var lines := [
		{"speaker": "SYSTEM // NEXUS TOWER", "text": "EXECUTIVE ATRIUM — FLOOR 88."},
		{"speaker": "DIRECTOR VANCE // NEXUS", "text": "Welcome to the top, Ghost. You can't stop Project AEGIS."},
		{"speaker": "PHANTOM", "text": "We'll see about that. Time to reach the Central Intelligence Core."},
	]
	_cinematic.play_cinematic("m3_intro", player, cam_start, cam_end, 4.2, lines, "MISSION 03 // THE NEXUS TOWER")
