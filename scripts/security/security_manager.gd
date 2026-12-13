class_name SecurityManager
extends Node
## Centralized security & alarm system for PHANTOM PROTOCOL.
## Propagates camera/terminal/body alerts to nearby guards with cooldown debouncing.

signal alarm_state_changed(active: bool, reason: String)

@export var alarm_duration: float = 16.0
@export var guard_alert_radius: float = 28.0

var is_alarm_active: bool = false
var _cooldown_timer: float = 0.0
var _retrigger_debounce: float = 0.0


func _ready() -> void:
	add_to_group("security_manager")


func _process(delta: float) -> void:
	if _retrigger_debounce > 0.0:
		_retrigger_debounce -= delta

	if is_alarm_active:
		_cooldown_timer -= delta
		if _cooldown_timer <= 0.0:
			reset_alarm()


func trigger_alarm(origin: Vector3, reason: String = "SECURITY BREACH") -> void:
	if is_alarm_active and _retrigger_debounce > 0.0:
		return

	is_alarm_active = true
	_cooldown_timer = alarm_duration
	_retrigger_debounce = 2.5

	GameState.record_alarm_triggered()
	GameState.set_alarm_status(true, reason)
	emit_signal("alarm_state_changed", true, reason)

	# Propagate alert to nearby active guards
	for guard in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(guard) and guard is Node3D:
			if (guard as Node3D).global_position.distance_to(origin) <= guard_alert_radius:
				if guard.has_method("receive_alarm"):
					guard.receive_alarm(origin)


func reset_alarm() -> void:
	if not is_alarm_active:
		return
	is_alarm_active = false
	_cooldown_timer = 0.0
	GameState.set_alarm_status(false, "NOMINAL")
	emit_signal("alarm_state_changed", false, "NOMINAL")
