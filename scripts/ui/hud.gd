extends CanvasLayer
## Futuristic HUD for PHANTOM PROTOCOL.
## Displays mission name, objective, stealth status, health, detection meter,
## interaction prompts, pause menu, and mission complete overlay.

@onready var mission_label: Label = %MissionLabel
@onready var objective_label: Label = %ObjectiveLabel
@onready var stealth_label: Label = %StealthLabel
@onready var detection_bar: ProgressBar = %DetectionBar
@onready var enemy_state_label: Label = %EnemyStateLabel
@onready var direction_label: Label = %DirectionLabel
@onready var detected_banner: Label = %DetectedBanner
@onready var camera_warning_label: Label = %CameraWarningLabel
@onready var alarm_label: Label = %AlarmLabel
@onready var hacking_label: Label = %HackingLabel
@onready var health_bar: ProgressBar = %HealthBar
@onready var health_value_label: Label = %HealthValueLabel
@onready var interaction_panel: PanelContainer = %InteractionPanel
@onready var interaction_label: Label = %InteractionLabel
@onready var pause_overlay: ColorRect = %PauseOverlay
@onready var mission_complete_panel: PanelContainer = %MissionCompletePanel
@onready var result_rank_label: Label = %ResultRankLabel
@onready var mission_stats_label: Label = %MissionStatsLabel
@onready var next_mission_btn: Button = %NextMissionBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.visible = false
	mission_complete_panel.visible = false
	interaction_panel.visible = false

	# Initialize values from GameState
	mission_label.text = "MISSION // %s [%s]" % [GameState.current_mission_name, GameState.get_difficulty_name()]
	objective_label.text = GameState.current_objective
	_on_stealth_changed(GameState.stealth_status, GameState.detection_level)
	_on_health_changed(GameState.player_health, GameState.max_health)

	# Connect signals
	GameState.objective_changed.connect(_on_objective_changed)
	GameState.stealth_changed.connect(_on_stealth_changed)
	GameState.health_changed.connect(_on_health_changed)
	GameState.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	GameState.mission_completed.connect(_on_mission_completed)
	GameState.ai_awareness_changed.connect(_on_ai_awareness_changed)
	GameState.alarm_changed.connect(_on_alarm_changed)
	GameState.hacking_status_changed.connect(_on_hacking_status_changed)
	GameState.camera_detection_changed.connect(_on_camera_detection_changed)
	GameState.equipment_changed.connect(_on_equipment_changed)
	GameState.checkpoint_activated.connect(_on_checkpoint_activated)
	GameState.objectives.objectives_updated.connect(_on_objectives_updated)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	var paused := not get_tree().paused
	get_tree().paused = paused
	pause_overlay.visible = paused
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _on_objective_changed(new_objective: String) -> void:
	objective_label.text = new_objective


func _on_stealth_changed(status: String, level: float) -> void:
	stealth_label.text = "STEALTH: %s" % status
	detection_bar.value = level
	match status:
		"HIDDEN":
			stealth_label.modulate = Color(0.0, 0.94, 1.0, 1.0)
		"CAUTION":
			stealth_label.modulate = Color(1.0, 0.78, 0.15, 1.0)
		"DETECTED":
			stealth_label.modulate = Color(1.0, 0.2, 0.32, 1.0)
		_:
			stealth_label.modulate = Color.WHITE


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_value_label.text = "%d / %d" % [int(current), int(maximum)]


func _on_interaction_prompt_changed(prompt_text: String, is_visible: bool) -> void:
	interaction_label.text = prompt_text
	interaction_panel.visible = is_visible and not prompt_text.is_empty()


func _on_mission_completed(_mission_name: String) -> void:
	var rank := GameState.mission_rank
	result_rank_label.text = "RANK %s — %s (%d PTS)" % [GameState.last_mission_letter_rank, rank, GameState.last_mission_score]
	match rank:
		"GHOST":
			result_rank_label.modulate = Color(0.0, 0.94, 1.0, 1.0)
		"TACTICAL":
			result_rank_label.modulate = Color(1.0, 0.85, 0.15, 1.0)
		_:
			result_rank_label.modulate = Color(1.0, 0.22, 0.32, 1.0)

	var secs := int(GameState.mission_elapsed_time)
	var time_str := "%02d:%02d" % [secs / 60, secs % 60]
	var det_hist := "Alarm Triggered" if GameState.alarm_triggered else ("Exposed" if GameState.was_detected else "Undetected")
	mission_stats_label.text = (
		"Detection History: %s\nGuards Incapacitated: %d  |  Cameras Disabled: %d\nTerminal Breached: %s  |  Time: %s"
		% [
			det_hist,
			GameState.guards_incapacitated,
			GameState.cameras_disabled,
			"YES" if GameState.terminal_hacked else "NO",
			time_str,
		]
	)

	mission_complete_panel.modulate.a = 0.0
	mission_complete_panel.visible = true
	var tw := create_tween()
	tw.tween_property(mission_complete_panel, "modulate:a", 1.0, 0.25)
	var next_scene := GameState.campaign.get_next_mission_scene(GameState.current_mission_id)
	next_mission_btn.visible = not next_scene.is_empty()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_next_mission_pressed() -> void:
	var next_scene := GameState.campaign.get_next_mission_scene(GameState.current_mission_id)
	if not next_scene.is_empty():
		get_tree().paused = false
		get_tree().change_scene_to_file(next_scene)


func _on_alarm_changed(active: bool, reason: String) -> void:
	if active:
		alarm_label.text = "ALARM: ACTIVE (%s)" % reason
		alarm_label.modulate = Color(1.0, 0.2, 0.32, 1.0)
	else:
		alarm_label.text = "ALARM: NOMINAL"
		alarm_label.modulate = Color(0.0, 0.92, 1.0, 1.0)


func _on_hacking_status_changed(status: String) -> void:
	hacking_label.text = "HACK: %s" % status
	if status.contains("COMPLETE"):
		hacking_label.modulate = Color(0.15, 0.98, 0.55, 1.0)
	elif status.contains("FAILED"):
		hacking_label.modulate = Color(1.0, 0.2, 0.32, 1.0)
	else:
		hacking_label.modulate = Color(0.62, 0.88, 0.96, 1.0)


func _on_camera_detection_changed(progress_percent: float, warning_active: bool) -> void:
	camera_warning_label.visible = warning_active
	if warning_active:
		camera_warning_label.text = "CAMERA DETECTION: %d%%" % int(round(progress_percent))
		camera_warning_label.modulate = Color(1.0, 0.2, 0.32, 1.0) if progress_percent >= 75.0 else Color(1.0, 0.78, 0.15, 1.0)


func _on_equipment_changed(distractions: int, emp_charges: int) -> void:
	hacking_label.text = "DECOY [Q]: %d  |  EMP [F]: %d" % [distractions, emp_charges]


func _on_checkpoint_activated(cp_name: String) -> void:
	objective_label.text = "%s (CHECKPOINT SAVED: %s)" % [GameState.current_objective, cp_name]


func _on_objectives_updated() -> void:
	var summary := GameState.objectives.format_hud_summary()
	if not summary.is_empty():
		objective_label.text = summary


func _on_ai_awareness_changed(state_name: String, suspicion_percent: float, source_world_pos: Vector3, has_threat: bool) -> void:
	enemy_state_label.text = "AI STATE: %s (%d%%)" % [state_name, int(round(suspicion_percent))]
	detected_banner.visible = state_name in ["ALERT", "CHASE"]

	match state_name:
		"ALERT", "CHASE":
			enemy_state_label.modulate = Color(1.0, 0.2, 0.32, 1.0)
		"SUSPICIOUS":
			enemy_state_label.modulate = Color(1.0, 0.85, 0.1, 1.0)
		"INVESTIGATE", "SEARCH", "INVESTIGATE_BODY":
			enemy_state_label.modulate = Color(1.0, 0.48, 0.08, 1.0)
		_:
			enemy_state_label.modulate = Color(0.0, 0.9, 1.0, 1.0)

	if has_threat:
		direction_label.visible = true
		direction_label.text = _format_threat_direction(source_world_pos)
	else:
		direction_label.visible = false


func _format_threat_direction(target_pos: Vector3) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return "THREAT DIR: NEARBY"
	var to_enemy := target_pos - cam.global_position
	to_enemy.y = 0.0
	if to_enemy.length_squared() < 0.01:
		return "THREAT DIR: CLOSE"
	to_enemy = to_enemy.normalized()

	var cam_fwd := -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var f := cam_fwd.dot(to_enemy)
	var r := cam_right.dot(to_enemy)
	if f > 0.55:
		return "THREAT DIR: ▲ AHEAD"
	elif f < -0.55:
		return "THREAT DIR: ▼ BEHIND"
	elif r > 0.0:
		return "THREAT DIR: ▶ RIGHT"
	else:
		return "THREAT DIR: ◀ LEFT"


func _on_resume_pressed() -> void:
	if get_tree().paused:
		_toggle_pause()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)


func _on_exit_pressed() -> void:
	get_tree().quit()
