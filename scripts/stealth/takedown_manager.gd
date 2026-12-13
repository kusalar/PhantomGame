class_name TakedownManager
extends Node
## Coordinates non-graphic stealth takedown sequences between PHANTOM and SecurityGuards.

signal takedown_started(guard: Node3D)
signal takedown_completed(guard: Node3D)

const TakedownAreaScript = preload("res://scripts/stealth/takedown_area.gd")

@export var takedown_duration: float = 0.45

var _is_performing: bool = false


func _ready() -> void:
	add_to_group("takedown_manager")


func is_performing() -> bool:
	return _is_performing


func perform_takedown(player: Node, guard: Node3D) -> bool:
	if _is_performing or player == null or guard == null:
		return false
	if not TakedownAreaScript.is_eligible(player as Node3D, guard, 2.2):
		return false

	_is_performing = true
	emit_signal("takedown_started", guard)

	if player.has_method("set_controls_enabled"):
		player.set_controls_enabled(false)
	if player.has_method("play_takedown_pose"):
		player.play_takedown_pose(guard.global_position, takedown_duration)

	GameState.set_interaction_prompt("", false)
	if guard.has_method("incapacitate"):
		guard.incapacitate()

	GameState.record_takedown()

	await get_tree().create_timer(takedown_duration).timeout
	if is_instance_valid(player) and player.has_method("set_controls_enabled"):
		player.set_controls_enabled(true)

	_is_performing = false
	emit_signal("takedown_completed", guard)
	return true
