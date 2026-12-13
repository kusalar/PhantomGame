extends Control
## Character Customization screen for PHANTOM with live 3D preview, presets, and unlocks.

const AppearanceScript = preload("res://scripts/player/phantom_appearance.gd")

@onready var preview_player: Node3D = %PreviewPlayer
@onready var status_label: Label = %CustomStatusLabel
@onready var ghost_btn: Button = %GhostPresetBtn
@onready var nexus_btn: Button = %NexusPresetBtn

var _working_config: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if preview_player != null:
		preview_player.set_physics_process(false)
		preview_player.set_process_unhandled_input(false)

	_working_config = GameState.phantom_appearance.duplicate(true)
	_refresh_unlocks()
	_apply_preview()


func _refresh_unlocks() -> void:
	var ghost_ok := AppearanceScript.is_preset_unlocked("GHOST_OPERATIVE", GameState.campaign)
	var nexus_ok := AppearanceScript.is_preset_unlocked("NEXUS_INFILTRATOR", GameState.campaign)
	ghost_btn.disabled = not ghost_ok
	ghost_btn.text = "GHOST OPERATIVE" if ghost_ok else "GHOST OPERATIVE [LOCKED: COMPLETE M1]"
	nexus_btn.disabled = not nexus_ok
	nexus_btn.text = "NEXUS INFILTRATOR" if nexus_ok else "NEXUS INFILTRATOR [LOCKED: COMPLETE M2 / LOG]"


func _apply_preview() -> void:
	if preview_player != null:
		AppearanceScript.apply_to_player(preview_player, _working_config)
	status_label.text = "PRESET: %s  |  VISOR: %s  |  ARMOR: %s" % [
		str(_working_config.get("preset", "PHANTOM_STANDARD")),
		str(_working_config.get("visor_color", "CYAN")),
		str(_working_config.get("armor_color", "GRAPHITE")),
	]


func _on_rotate_left_pressed() -> void:
	if preview_player != null:
		preview_player.rotation_degrees.y -= 35.0


func _on_rotate_right_pressed() -> void:
	if preview_player != null:
		preview_player.rotation_degrees.y += 35.0


func _on_preset_selected(preset_id: String) -> void:
	if not AppearanceScript.is_preset_unlocked(preset_id, GameState.campaign):
		return
	var p: Dictionary = AppearanceScript.PRESETS[preset_id]
	_working_config["preset"] = preset_id
	_working_config["helmet"] = p["helmet"]
	_working_config["equipment"] = p["equipment"]
	match preset_id:
		"GHOST_OPERATIVE":
			_working_config["visor_color"] = "VIOLET"
			_working_config["armor_color"] = "CHARCOAL"
		"NEXUS_INFILTRATOR":
			_working_config["visor_color"] = "RED"
			_working_config["armor_color"] = "CRIMSON_SLATE"
		_:
			_working_config["visor_color"] = "CYAN"
			_working_config["armor_color"] = "GRAPHITE"
	_apply_preview()


func _on_visor_selected(color_id: String) -> void:
	_working_config["visor_color"] = color_id
	_apply_preview()


func _on_armor_selected(color_id: String) -> void:
	_working_config["armor_color"] = color_id
	_apply_preview()


func _on_apply_pressed() -> void:
	GameState.phantom_appearance = _working_config.duplicate(true)
	GameState.campaign.save_campaign()
	status_label.text = "APPEARANCE SAVED TO CAMPAIGN PROFILE."


func _on_reset_pressed() -> void:
	_working_config = AppearanceScript.get_default_config()
	_apply_preview()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
