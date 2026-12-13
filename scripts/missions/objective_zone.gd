extends Area3D
## First mission objective extraction/infiltration goal inside the NEXUS facility.


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and GameState.facility_unlocked:
		GameState.set_objective("OBJECTIVE COMPLETE: NEXUS Grid Access Secured.")
		GameState.complete_mission()
