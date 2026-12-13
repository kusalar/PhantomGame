extends Area3D
## Optional story data log terminal for environmental storytelling and story flags.

signal log_read(log_id: String)

@export var log_id: String = "log_aegis_01"
@export var log_title: String = "NEXUS RESEARCH LOG // AEGIS"
@export var speaker_name: String = "DATA LOG // DR. ARIS"
@export_multiline var log_text: String = "Project AEGIS is no longer passive. Neural prediction models are being routed into civic infrastructure."

var _read: bool = false


func can_interact() -> bool:
	return not _read


func get_interaction_prompt() -> String:
	return "" if _read else "[E] READ %s" % log_title


func interact(_player: Node) -> void:
	if _read:
		return
	_read = true
	GameState.campaign.story_flags.set_flag(log_id, true)
	GameState.set_interaction_prompt("", false)
	emit_signal("log_read", log_id)

	var cin := get_tree().get_first_node_in_group("cinematic_manager")
	if cin != null and cin.has_method("get_dialogue_manager") and DisplayServer.get_name() != "headless":
		var dlg = cin.get_dialogue_manager()
		if dlg != null:
			dlg.play_sequence([{"speaker": speaker_name, "text": log_text}], true)
