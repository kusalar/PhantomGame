extends Area3D
## Interactive NEXUS Security Terminal.
## Launches the interactive circuit-routing hacking minigame and unlocks linked doors / disables cameras.

signal terminal_activated

@export var terminal_name: String = "NEXUS SEC-NODE 04"
@export_enum("EASY", "NORMAL", "HARD") var difficulty: int = 1
@export var linked_door_paths: Array[NodePath] = []
@export var linked_camera_paths: Array[NodePath] = []

var _is_hacked: bool = false

@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var status_light: OmniLight3D = $StatusLight


func can_interact() -> bool:
	return not _is_hacked


func get_interaction_prompt() -> String:
	if _is_hacked:
		return ""
	return "[E] HACK %s" % terminal_name


func interact(player: Node) -> void:
	if _is_hacked:
		return
	var mgr := get_tree().get_first_node_in_group("hacking_manager")
	if mgr != null and mgr.has_method("start_hack"):
		mgr.start_hack(self, player, terminal_name, difficulty)
	else:
		complete_hack()


func complete_hack() -> void:
	if _is_hacked:
		return
	_is_hacked = true
	GameState.terminal_hacked = true
	GameState.facility_unlocked = true
	GameState.set_interaction_prompt("", false)
	GameState.set_objective("NEXUS Security Gate unlocked. Infiltrate and steal the NEXUS Data Core.")

	for path in linked_door_paths:
		var door := get_node_or_null(path)
		if door != null and door.has_method("unlock"):
			door.unlock()

	for path in linked_camera_paths:
		var cam := get_node_or_null(path)
		if cam != null and cam.has_method("disable_camera"):
			cam.disable_camera()

	GameState.save_progress()

	# Update visual feedback to breached green
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.95, 0.45, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.95, 0.45, 1.0)
	mat.emission_energy_multiplier = 2.0
	screen_mesh.material_override = mat
	if status_light:
		status_light.light_color = Color(0.1, 0.95, 0.45, 1.0)

	emit_signal("terminal_activated")
