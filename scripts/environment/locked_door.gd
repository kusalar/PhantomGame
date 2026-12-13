extends Node3D
## Locked NEXUS Security Door.
## Displays locked prompt when closed; slides open smoothly when unlocked via SecurityTerminal.

var _is_unlocked: bool = false

@onready var door_panel: AnimatableBody3D = $DoorPanel
@onready var status_strip: MeshInstance3D = $DoorPanel/StatusStrip
@onready var lock_trigger: Area3D = $LockPromptTrigger


func unlock() -> void:
	if _is_unlocked:
		return
	_is_unlocked = true

	var green_mat := StandardMaterial3D.new()
	green_mat.albedo_color = Color(0.1, 0.95, 0.45, 1.0)
	green_mat.emission_enabled = true
	green_mat.emission = Color(0.1, 0.95, 0.45, 1.0)
	green_mat.emission_energy_multiplier = 2.0
	status_strip.material_override = green_mat

	# Slide door upward smoothly
	var tween := create_tween()
	tween.tween_property(door_panel, "position:y", 3.3, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_lock_prompt_trigger_body_entered(body: Node3D) -> void:
	if not _is_unlocked and body.is_in_group("player"):
		GameState.set_interaction_prompt("SECURITY GATE LOCKED — BREACH TERMINAL TO UNLOCK", true)


func _on_lock_prompt_trigger_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.set_interaction_prompt("", false)
