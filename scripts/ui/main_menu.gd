extends Control
## Main Menu controller for PHANTOM PROTOCOL.
## Handles New Game, Continue, Settings, Exit, and lightweight glitch/ambient effects.

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var status_label: Label = %StatusLabel
@onready var continue_button: Button = %ContinueButton
@onready var new_game_button: Button = %NewGameButton
@onready var settings_panel: PanelContainer = %SettingsPanel
@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_value_label: Label = %SensitivityValueLabel
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value_label: Label = %VolumeValueLabel
@onready var fullscreen_check: CheckButton = %FullscreenCheck

var _glitch_timer: float = 0.0
var _base_title_pos: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rng.randomize()
	_base_title_pos = title_label.position

	# Enable Continue only if a save file exists
	continue_button.disabled = not GameState.has_save_game()
	settings_panel.visible = false

	# Sync settings UI with GameState
	sensitivity_slider.value = GameState.mouse_sensitivity * 1000.0
	volume_slider.value = GameState.master_volume * 100.0
	fullscreen_check.button_pressed = GameState.fullscreen
	_update_settings_labels()

	new_game_button.grab_focus()


func _process(delta: float) -> void:
	_glitch_timer -= delta
	if _glitch_timer <= 0.0:
		# Trigger brief subtle horizontal jitter
		if _rng.randf() < 0.22:
			title_label.position = _base_title_pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-1.0, 1.0))
			title_label.modulate = Color(0.2, 0.98, 1.0, 1.0) if _rng.randf() > 0.5 else Color(1.0, 0.25, 0.6, 1.0)
			_glitch_timer = _rng.randf_range(0.04, 0.09)
		else:
			title_label.position = _base_title_pos
			title_label.modulate = Color(0.0, 0.94, 1.0, 1.0)
			_glitch_timer = _rng.randf_range(0.35, 1.6)


func _on_new_game_pressed() -> void:
	GameState.reset_mission_state()
	_launch_mission()


func _on_continue_pressed() -> void:
	if GameState.load_progress():
		_launch_mission()


func _launch_mission() -> void:
	status_label.text = "INITIALIZING NEURAL LINK // LOADING SECTOR-04..."
	var err := get_tree().change_scene_to_file(GameState.FIRST_MISSION_SCENE)
	if err != OK:
		status_label.text = "ERROR: Failed to load mission scene (%d)." % err


func _on_settings_pressed() -> void:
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
