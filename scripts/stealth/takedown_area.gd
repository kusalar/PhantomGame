class_name TakedownArea
extends Area3D
## Interactable takedown trigger attached to SecurityGuard.
## Checks distance and rear-angle eligibility before offering [E] STEALTH TAKEDOWN.

@export var max_takedown_distance: float = 2.1

var _guard: Node3D = null


func _ready() -> void:
	_guard = get_parent() as Node3D


func can_interact() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _guard == null:
		return false
	return is_eligible(player, _guard, max_takedown_distance)


func get_interaction_prompt() -> String:
	return "[E] STEALTH TAKEDOWN" if can_interact() else ""


func interact(player: Node) -> void:
	if _guard == null:
		return
	var mgr := get_tree().get_first_node_in_group("takedown_manager")
	if mgr != null and mgr.has_method("perform_takedown"):
		mgr.perform_takedown(player, _guard)
	elif is_eligible(player as Node3D, _guard, max_takedown_distance) and _guard.has_method("incapacitate"):
		_guard.incapacitate()


static func is_eligible(player: Node3D, guard: Node3D, max_dist: float = 2.1) -> bool:
	if player == null or guard == null:
		return false
	if guard.has_method("can_be_taken_down") and not guard.can_be_taken_down():
		return false

	var flat_dist := Vector2(
		player.global_position.x - guard.global_position.x,
		player.global_position.z - guard.global_position.z
	).length()
	if flat_dist > max_dist:
		return false

	# Guard faces -Z in local space; player must be behind the guard
	var guard_forward := (-guard.global_transform.basis.z)
	guard_forward.y = 0.0
	guard_forward = guard_forward.normalized()

	var to_player := Vector3(
		player.global_position.x - guard.global_position.x,
		0.0,
		player.global_position.z - guard.global_position.z
	).normalized()

	return guard_forward.dot(to_player) < -0.1
