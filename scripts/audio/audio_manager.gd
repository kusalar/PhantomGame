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
