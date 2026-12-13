extends Node3D
## Mission 1 controller: GHOST IN THE GRID.
## Wires SecurityTerminal, SecurityManager, HackingManager, CinematicManager, and story progression.

const CinematicMgrScript = preload("res://scripts/cinematics/cinematic_manager.gd")

@onready var player: CharacterBody3D = $Player
@onready var security_terminal: Area3D = $Interactables/SecurityTerminal
@onready var locked_door: Node3D = $Interactables/LockedDoor
@onready var security_manager: Node = $Systems/SecurityManager
@onready var hacking_manager: Node = $Systems/HackingManager

var _cinematic: CinematicMgrScript = null


func _ready() -> void:
	GameState.begin_mission("ghost_in_the_grid", "GHOST IN THE GRID", "Infiltrate NEXUS Sector-04 and steal the NEXUS Data Core.")
	if hacking_manager != null and hacking_manager.has_method("set_security_manager"):
		hacking_manager.set_security_manager(security_manager)

	security_terminal.terminal_activated.connect(_on_terminal_activated)

	_cinematic = CinematicMgrScript.new()
	add_child(_cinematic)

	if DisplayServer.get_name() != "headless":
		_play_opening_cinematic()


func _process(delta: float) -> void:
	if not GameState.mission_complete and not get_tree().paused:
		GameState.mission_elapsed_time += delta


func _on_terminal_activated() -> void:
	locked_door.unlock()


func _play_opening_cinematic() -> void:
	var cam_start := Transform3D(Basis(), Vector3(0.0, 4.6, 19.5)).looking_at(Vector3(0.0, 1.5, 4.0), Vector3.UP)
	var cam_end := Transform3D(Basis(), Vector3(-2.5, 3.2, 13.5)).looking_at(Vector3(0.0, 1.5, -4.0), Vector3.UP)
	var lines := [
		{"speaker": "SYSTEM // 2089", "text": "NEXUS CORPORATION — SECTOR-04 INFRASTRUCTURE NODE."},
		{"speaker": "PHANTOM", "text": "Target confirmed: the NEXUS Data Core. Director Vance's patrols are active."},
		{"speaker": "DIRECTOR VANCE // NEXUS", "text": "All Sector-04 units, maintain perimeter sweeps. Nothing enters the grid unseen."},
	]
	_cinematic.play_cinematic("m1_intro", player, cam_start, cam_end, 4.5, lines, "MISSION 01 // GHOST IN THE GRID")
