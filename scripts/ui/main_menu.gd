extends Control
## Main Menu & Campaign Select controller for PHANTOM PROTOCOL.
## Supports New Campaign, Continue Campaign, Mission Select (with lock/replay), Settings, and Exit.

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var status_label: Label = %StatusLabel
@onready var continue_button: Button = %ContinueButton
@onready var new_game_button: Button = %NewGameButton
@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var mission_select_panel: PanelContainer = %MissionSelectPanel
@onready var controls_panel: PanelContainer = %ControlsPanel
@onready var credits_panel: PanelContainer = %CreditsPanel
@onready var mission_list_box: VBoxContainer = %MissionListBox
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_value_label: Label = %SensitivityValueLabel
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value_label: Label = %VolumeValueLabel
@onready var fullscreen_check: CheckButton = %FullscreenCheck

var _glitch_timer: float = 0.0
var _base_title_pos: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rng.randomize()
	_base_title_pos = title_label.position

	continue_button.disabled = not GameState.campaign.has_saved_campaign()
	settings_panel.visible = false
	mission_select_panel.visible = false
	controls_panel.visible = false
	credits_panel.visible = false

	sensitivity_slider.value = GameState.mouse_sensitivity * 1000.0
	volume_slider.value = GameState.master_volume * 100.0
	fullscreen_check.button_pressed = GameState.fullscreen
	_update_settings_labels()

	new_game_button.grab_focus()


func _process(delta: float) -> void:
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		if _rng.randf() < 0.22:
			title_label.position = _base_title_pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-1.0, 1.0))
			title_label.modulate = Color(0.2, 0.98, 1.0, 1.0) if _rng.randf() > 0.5 else Color(1.0, 0.25, 0.6, 1.0)
			_glitch_timer = _rng.randf_range(0.04, 0.09)
		else:
			title_label.position = _base_title_pos
			title_label.modulate = Color(0.0, 0.94, 1.0, 1.0)
			_glitch_timer = _rng.randf_range(0.35, 1.6)


func _on_new_game_pressed() -> void:
	GameState.campaign.start_new_campaign(true)
	var scene_path := GameState.campaign.select_mission_for_play("ghost_in_the_grid", false)
	_launch_scene(scene_path)


func _on_continue_pressed() -> void:
	if GameState.campaign.load_campaign():
		var next_id := GameState.campaign.get_continue_mission_id()
		var scene_path := GameState.campaign.select_mission_for_play(next_id, false)
		_launch_scene(scene_path)


func _on_mission_select_pressed() -> void:
	settings_panel.visible = false
	controls_panel.visible = false
	credits_panel.visible = false
	mission_select_panel.visible = not mission_select_panel.visible
	if mission_select_panel.visible:
		_populate_mission_select()


func _on_customize_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/character_customization.tscn")


func _on_skill_tree_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/skill_tree_menu.tscn")


func _on_loadout_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/gadget_loadout_menu.tscn")


func _on_records_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mission_records_menu.tscn")


func _on_controls_pressed() -> void:
	settings_panel.visible = false
	mission_select_panel.visible = false
	credits_panel.visible = false
	controls_panel.visible = not controls_panel.visible


func _on_credits_pressed() -> void:
	settings_panel.visible = false
	mission_select_panel.visible = false
	controls_panel.visible = false
	credits_panel.visible = not credits_panel.visible


func _on_close_controls_pressed() -> void:
	controls_panel.visible = false


func _on_close_credits_pressed() -> void:
	credits_panel.visible = false


func _populate_mission_select() -> void:
	for child in mission_list_box.get_children():
		child.queue_free()

	var ordered := GameState.campaign.get_ordered_missions()
	for i in range(ordered.size()):
		var m = ordered[i]
		var card := PanelContainer.new()
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		var lock_tag := "UNLOCKED" if m.unlocked else "LOCKED"
		var comp_tag := ("COMPLETED [%s]" % m.outcome) if m.completed else ("AVAILABLE" if m.unlocked else "LOCKED")
		title.text = "M%d: %s — %s" % [i + 1, m.mission_name, comp_tag]
		title.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0) if m.unlocked else Color(0.5, 0.55, 0.6))
		info.add_child(title)

		var desc := Label.new()
		desc.text = m.mission_description
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.75, 0.86, 0.94))
		info.add_child(desc)
		hbox.add_child(info)

		var btn := Button.new()
		btn.text = "REPLAY" if m.completed else ("DEPLOY" if m.unlocked else lock_tag)
		btn.disabled = not m.unlocked
		btn.pressed.connect(_on_mission_card_play.bind(m.mission_id, m.completed))
		hbox.add_child(btn)

		mission_list_box.add_child(card)


func _on_mission_card_play(mission_id: String, is_replay: bool) -> void:
	var scene_path := GameState.campaign.select_mission_for_play(mission_id, is_replay)
	if not scene_path.is_empty():
		_launch_scene(scene_path)


func _on_close_mission_select_pressed() -> void:
	mission_select_panel.visible = false


func _launch_scene(scene_path: String) -> void:
	if scene_path.is_empty():
		return
	status_label.text = "INITIALIZING NEURAL LINK // LOADING MISSION..."
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		status_label.text = "ERROR: Failed to load mission scene (%d)." % err


func _on_settings_pressed() -> void:
	mission_select_panel.visible = false
	settings_panel.visible = not settings_panel.visible


func _on_close_settings_pressed() -> void:
	GameState.save_settings()
	settings_panel.visible = false


func _on_sensitivity_changed(value: float) -> void:
	GameState.mouse_sensitivity = value / 1000.0
	_update_settings_labels()


func _on_volume_changed(value: float) -> void:
	GameState.master_volume = value / 100.0
	GameState.apply_settings()
	_update_settings_labels()


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	GameState.fullscreen = toggled_on
	GameState.apply_settings()


func _update_settings_labels() -> void:
	sensitivity_value_label.text = "%.1f" % sensitivity_slider.value
	volume_value_label.text = "%d%%" % int(round(volume_slider.value))


func _on_exit_pressed() -> void:
	get_tree().quit()
