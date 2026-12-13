class_name EnemyStateMachine
extends Node
## Finite State Machine for NEXUS Security Guard AI.
## Manages transitions across PATROL, SUSPICIOUS, INVESTIGATE, SEARCH, ALERT, CHASE, and RETURN_TO_PATROL.

signal state_changed(old_state_name: String, new_state_name: String)

enum State {
	PATROL,
	SUSPICIOUS,
	INVESTIGATE,
	SEARCH,
	ALERT,
	CHASE,
	RETURN_TO_PATROL,
	INCAPACITATED,
	INVESTIGATE_BODY,
}

var current_state: State = State.PATROL
var previous_state: State = State.PATROL
var time_in_state: float = 0.0


func _process(delta: float) -> void:
	time_in_state += delta


func transition_to(new_state: State) -> void:
	if new_state == current_state:
		return
	var old_name := get_state_name(current_state)
	previous_state = current_state
	current_state = new_state
	time_in_state = 0.0
	emit_signal("state_changed", old_name, get_state_name(current_state))


func get_state_name(state: State = current_state) -> String:
	match state:
		State.PATROL: return "PATROL"
		State.SUSPICIOUS: return "SUSPICIOUS"
		State.INVESTIGATE: return "INVESTIGATE"
		State.SEARCH: return "SEARCH"
		State.ALERT: return "ALERT"
		State.CHASE: return "CHASE"
		State.RETURN_TO_PATROL: return "RETURN_TO_PATROL"
		State.INCAPACITATED: return "INCAPACITATED"
		State.INVESTIGATE_BODY: return "INVESTIGATE_BODY"
		_: return "UNKNOWN"
