class_name AudioManager
extends Node
## Lightweight event-driven audio manager with safe handling for missing audio files.

var _sfx_player: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null


func _ready() -> void:
	add_to_group("audio_manager")
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)
	_music_player = AudioStreamPlayer.new()
	add_child(_music_player)

	if GameState.has_signal("alarm_changed"):
		GameState.alarm_changed.connect(_on_alarm_changed)
	if GameState.has_signal("hacking_status_changed"):
		GameState.hacking_status_changed.connect(_on_hacking_changed)
	if GameState.has_signal("mission_completed"):
		GameState.mission_completed.connect(_on_mission_completed)
	play_music("res://assets/sounds/stealth_ambience.wav")


func play_music(resource_path: String) -> void:
	if resource_path.is_empty() or not ResourceLoader.exists(resource_path):
		return
	var stream := load(resource_path) as AudioStream
	if stream == null:
		return
	_music_player.stream = stream
	_music_player.volume_db = linear_to_db(maxf(GameState.music_volume * GameState.master_volume * 0.45, 0.001))
	_music_player.play()


func _on_alarm_changed(active: bool, _reason: String) -> void:
	if active:
		play_sfx("res://assets/sounds/alarm_siren.wav")


func _on_hacking_changed(status: String) -> void:
	if status.contains("COMPLETE"):
		play_sfx("res://assets/sounds/hack_success.wav")
	elif status.contains("FAILED"):
		play_sfx("res://assets/sounds/hack_fail.wav")


func _on_mission_completed(_mission_name: String) -> void:
	play_sfx("res://assets/sounds/mission_complete.wav")


func play_sfx(resource_path: String) -> void:
	if resource_path.is_empty() or not ResourceLoader.exists(resource_path):
		return
	var stream := load(resource_path) as AudioStream
	if stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.volume_db = linear_to_db(maxf(GameState.sfx_volume * GameState.master_volume, 0.001))
	_sfx_player.play()


func play_sfx_3d(resource_path: String, world_pos: Vector3) -> void:
	if resource_path.is_empty() or not ResourceLoader.exists(resource_path):
		return
	var stream := load(resource_path) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(GameState.sfx_volume * GameState.master_volume, 0.001))
	get_tree().current_scene.add_child(p)
	p.global_position = world_pos
	p.finished.connect(p.queue_free)
	p.play()
