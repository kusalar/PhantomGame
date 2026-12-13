extends Area3D
## Central NEXUS Intelligence Core terminal in Mission 3.
## Presents the final consequential decision and triggers the chosen campaign ending.

signal core_decision_made(choice_id: String)

var _used: bool = false


func can_interact() -> bool:
	return not _used


func get_interaction_prompt() -> String:
	return "" if _used else "[E] ACCESS CENTRAL INTELLIGENCE CORE"


func interact(_player: Node) -> void:
	if _used:
		return
	var cin := get_tree().get_first_node_in_group("cinematic_manager")
	if cin != null and cin.has_method("get_dialogue_manager") and DisplayServer.get_name() != "headless":
		var dlg = cin.get_dialogue_manager()
		if dlg != null:
			if not dlg.choice_selected.is_connected(_on_choice_selected):
				dlg.choice_selected.connect(_on_choice_selected, CONNECT_ONE_SHOT)
			dlg.present_choice(
				"AEGIS CENTRAL CORE // FINAL PROTOCOL",
				"The NEXUS neural network is exposed. Choose how to resolve Project AEGIS:",
				[
					{"id": "GHOST_EXPOSE", "label": "[1] GHOST PROTOCOL — Leak evidence anonymously & vanish"},
					{"id": "DESTROY_CORE", "label": "[2] SYSTEM COLLAPSE — Purge NEXUS infrastructure permanently"},
					{"id": "SEIZE_CONTROL", "label": "[3] THE NEW ORDER — Seize control of Project AEGIS"},
				]
			)
			return
	apply_decision("GHOST_EXPOSE")


func _on_choice_selected(choice_id: String) -> void:
	apply_decision(choice_id)


func apply_decision(choice_id: String) -> void:
	if _used:
		return
	_used = true
	GameState.set_interaction_prompt("", false)
	GameState.campaign.story_flags.set_decision("final_action", choice_id)
	GameState.facility_unlocked = true
	emit_signal("core_decision_made", choice_id)
