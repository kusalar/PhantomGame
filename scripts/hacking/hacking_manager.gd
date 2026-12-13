class_name HackingManager
extends CanvasLayer
## Coordinates interactive terminal hacking sessions, UI lifecycle, and security consequences.

signal hack_completed(terminal: Node, success: bool)

const MinigameScene = preload("res://scenes/ui/hacking_minigame.tscn")

var _minigame: Control = null
var _active_terminal: Node = null
var _active_player: Node = null
var _security_manager: Node = null


func _ready() -> void:
	add_to_group("hacking_manager")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_minigame = MinigameScene.instantiate()
	add_child(_minigame)
	_minigame.hack_succeeded.connect(_on_hack_succeeded)
	_minigame.hack_failed.connect(_on_hack_failed)
	_minigame.hack_cancelled.connect(_on_hack_cancelled)


func set_security_manager(manager: Node) -> void:
	_security_manager = manager


func is_hacking() -> bool:
	return _active_terminal != null


func start_hack(terminal: Node, player: Node, terminal_name: String, difficulty: int) -> void:
	if _active_terminal != null:
		return
	_active_terminal = terminal
	_active_player = player
	if _active_player != null and _active_player.has_method("set_controls_enabled"):
		_active_player.set_controls_enabled(false)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	GameState.set_hacking_status("BREACHING: %s" % terminal_name)
	_minigame.start_minigame(terminal_name, difficulty)


func _on_hack_succeeded() -> void:
	var term := _active_terminal
	_end_session()
	GameState.set_hacking_status("BREACH COMPLETE")
	if term != null and term.has_method("complete_hack"):
		term.complete_hack()
	emit_signal("hack_completed", term, true)


func _on_hack_failed() -> void:
	var term := _active_terminal
	_end_session()
	GameState.set_hacking_status("BREACH FAILED")
	if _security_manager != null and _security_manager.has_method("trigger_alarm") and term is Node3D:
		_security_manager.trigger_alarm((term as Node3D).global_position, "FAILED TERMINAL BREACH")
	emit_signal("hack_completed", term, false)


func _on_hack_cancelled() -> void:
	var term := _active_terminal
	_end_session()
	GameState.set_hacking_status("IDLE")
	emit_signal("hack_completed", term, false)


func _end_session() -> void:
	_active_terminal = null
	if _active_player != null and _active_player.has_method("set_controls_enabled"):
		_active_player.set_controls_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_active_player = null
