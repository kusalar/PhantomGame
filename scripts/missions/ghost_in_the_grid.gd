extends Node3D
## Mission controller for GHOST IN THE GRID.
## Wires SecurityTerminal, SecurityManager, HackingManager, TakedownManager, LockedDoor, and SecurityCamera.

@onready var security_terminal: Area3D = $Interactables/SecurityTerminal
@onready var locked_door: Node3D = $Interactables/LockedDoor
@onready var security_manager: Node = $Systems/SecurityManager
@onready var hacking_manager: Node = $Systems/HackingManager


func _ready() -> void:
	if hacking_manager != null and hacking_manager.has_method("set_security_manager"):
		hacking_manager.set_security_manager(security_manager)

	security_terminal.terminal_activated.connect(_on_terminal_activated)

	if GameState.facility_unlocked:
		locked_door.unlock()


func _process(delta: float) -> void:
	if not GameState.mission_complete and not get_tree().paused:
		GameState.mission_elapsed_time += delta


func _on_terminal_activated() -> void:
	locked_door.unlock()
