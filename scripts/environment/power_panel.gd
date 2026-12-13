class_name PowerPanel
extends Area3D
## Interactable power control panel that toggles connected lights and security cameras.

signal power_toggled(power_on: bool)

@export var panel_name: String = "SECTOR POWER PANEL"
@export var linked_light_paths: Array[NodePath] = []
@export var linked_camera_paths: Array[NodePath] = []

var power_enabled: bool = true


func can_interact() -> bool:
	return true


func get_interaction_prompt() -> String:
	return "[E] CUT POWER (%s)" % panel_name if power_enabled else "[E] RESTORE POWER (%s)" % panel_name


func interact(_player: Node) -> void:
	toggle_power()


func toggle_power() -> void:
	power_enabled = not power_enabled
	for lp in linked_light_paths:
		var light := get_node_or_null(lp)
		if light != null and "visible" in light:
			light.visible = power_enabled

	for cp in linked_camera_paths:
		var cam := get_node_or_null(cp)
		if cam != null:
			if not power_enabled and cam.has_method("disable_camera"):
				cam.disable_camera()
			elif power_enabled and "is_disabled" in cam:
				cam.is_disabled = false

	GameState.set_power_status(power_enabled)
	if not power_enabled:
		var squad := get_tree().get_first_node_in_group("squad_coordinator")
		if squad != null and squad.has_method("report_environmental_evidence"):
			squad.report_environmental_evidence("POWER_FAILURE", global_position, 2)
	emit_signal("power_toggled", power_enabled)
