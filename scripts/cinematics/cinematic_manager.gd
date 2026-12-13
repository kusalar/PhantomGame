class_name CinematicManager
extends Node
## Reusable camera-transition and dialogue cinematic controller.
## Guarantees player controls and camera are restored even when skipped.

signal cinematic_started(cinematic_id: String)
signal cinematic_finished(cinematic_id: String)

const DialogueBoxScene = preload("res://scenes/ui/dialogue_box.tscn")
const DialogueScript = preload("res://scripts/cinematics/dialogue_manager.gd")

var _dialogue: DialogueScript = null
var _cin_camera: Camera3D = null
var _active: bool = false
var _active_id: String = ""
var _active_player: Node = null
var _cam_tween: Tween = null


func _ready() -> void:
	add_to_group("cinematic_manager")
	_dialogue = DialogueBoxScene.instantiate()
	add_child(_dialogue)
	_dialogue.sequence_finished.connect(_on_dialogue_finished)

	_cin_camera = Camera3D.new()
	_cin_camera.name = "CinematicCamera"
	_cin_camera.fov = 65.0
	add_child(_cin_camera)


func get_dialogue_manager() -> DialogueScript:
	return _dialogue


func is_playing() -> bool:
	return _active


func play_cinematic(
	cinematic_id: String,
	player: Node,
	cam_start: Transform3D,
	cam_end: Transform3D,
	cam_duration: float,
	lines: Array,
	mission_banner: String = ""
) -> void:
	if _active:
		skip_cinematic()

	_active = true
	_active_id = cinematic_id
	_active_player = player
	emit_signal("cinematic_started", cinematic_id)

	if _active_player != null and _active_player.has_method("set_controls_enabled"):
		_active_player.set_controls_enabled(false)

	if _cin_camera != null:
		_cin_camera.global_transform = cam_start
		_cin_camera.current = true
		if _cam_tween != null:
			_cam_tween.kill()
		_cam_tween = create_tween()
		_cam_tween.tween_property(_cin_camera, "global_transform", cam_end, maxf(cam_duration, 0.2)).set_trans(Tween.TRANS_SINE)

	if not mission_banner.is_empty():
		_dialogue.show_mission_title(mission_banner, 2.5)

	_dialogue.play_sequence(lines, true)


func skip_cinematic() -> void:
	if not _active:
		return
	if _dialogue != null:
		_dialogue.skip_sequence()
	_restore_player_and_finish()


func _on_dialogue_finished() -> void:
	if _active:
		_restore_player_and_finish()


func _restore_player_and_finish() -> void:
	if _cam_tween != null:
		_cam_tween.kill()
		_cam_tween = null

	if _active_player != null and is_instance_valid(_active_player):
		if _active_player.has_method("set_controls_enabled"):
			_active_player.set_controls_enabled(true)
		var p_cam := _active_player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if p_cam != null:
			p_cam.current = true

	if DisplayServer.get_name() != "headless" and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var finished_id := _active_id
	_active = false
	_active_id = ""
	emit_signal("cinematic_finished", finished_id)
