extends Area3D
## Stealth cover / hiding location zone.
## Notifies the player when entering or exiting shadowed cover.


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_in_cover"):
		body.set_in_cover(true)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("set_in_cover"):
		body.set_in_cover(false)
