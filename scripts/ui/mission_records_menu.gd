extends Control
## Mission Records & Challenge Mode Selection UI.

const ChallengeScript = preload("res://scripts/missions/challenge_mode.gd")

@onready var records_list: VBoxContainer = %RecordsList
@onready var challenge_label: Label = %ActiveChallengeLabel


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func _refresh() -> void:
	challenge_label.text = "ACTIVE CHALLENGE: %s — %s" % [
		GameState.active_challenge,
		str(ChallengeScript.DESCRIPTIONS.get(GameState.active_challenge, "")),
	]

	for child in records_list.get_children():
		child.queue_free()

	for m in GameState.campaign.get_ordered_missions():
		var rec: Dictionary = GameState.mission_records.get(m.mission_id, {})
		var best_score := int(rec.get("best_score", 0))
		var best_rank := str(rec.get("best_rank", "-"))
		var best_time := float(rec.get("best_time", 0.0))
		var ch_list: Array = rec.get("challenges", [])
		var lbl := Label.new()
		lbl.text = "%s  |  BEST RANK: %s  |  SCORE: %d  |  TIME: %.1fs  |  CHALLENGES: %s" % [
			m.mission_name, best_rank, best_score, best_time, ", ".join(ch_list) if not ch_list.is_empty() else "NONE"
		]
		records_list.add_child(lbl)


func _on_challenge_selected(mode: String) -> void:
	GameState.active_challenge = mode
	if mode == "HARDCORE":
		GameState.difficulty = GameState.Difficulty.NIGHTMARE
	_refresh()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
