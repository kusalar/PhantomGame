class_name HidingLocker
extends Area3D
## Contextual hiding locker: player can enter/exit to become hidden from guards.

var _occupant: Node3D = null


func can_interact() -> bool:
	return true


func get_interaction_prompt() -> String:
	return "[E] EXIT LOCKER" if _occupant != null else "[E] HIDE IN LOCKER"


func interact(player: Node) -> void:
	if not (player is Node3D):
		return
	var p := player as Node3D
	if _occupant == null:
		_occupant = p
		if p.has_method("set_in_cover"):
			p.set_in_cover(true)
		if p.has_method("set_controls_enabled"):
			p.set_controls_enabled(false)
		p.visible = false
	else:
		p.visible = true
		if p.has_method("set_controls_enabled"):
			p.set_controls_enabled(true)
		if p.has_method("set_in_cover"):
			p.set_in_cover(false)
		_occupant = null
