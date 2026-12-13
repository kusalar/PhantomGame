class_name CheckpointManager
extends Node
## Manages mission checkpoints, player respawn, security reset, and campaign-safe recovery.

signal checkpoint_saved(cp_name: String)
signal checkpoint_restored(cp_name: String)

var active_checkpoint_pos: Vector3 = Vector3.ZERO
var active_checkpoint_name: String = "MISSION START"
var saved_objective: String = ""


func _ready() -> void:
	add_to_group("checkpoint_manager")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		active_checkpoint_pos = player.global_position
	saved_objective = GameState.current_objective
	if GameState.has_signal("player_died"):
		GameState.player_died.connect(_on_player_died)


func activate_checkpoint(pos: Vector3, cp_name: String) -> void:
	active_checkpoint_pos = pos
	active_checkpoint_name = cp_name
	saved_objective = GameState.current_objective
	GameState.notify_checkpoint(cp_name)
	emit_signal("checkpoint_saved", cp_name)


func _on_player_died() -> void:
	recover_from_death()


func recover_from_death() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("reset_after_respawn"):
		player.reset_after_respawn(active_checkpoint_pos)

	var sec := get_tree().get_first_node_in_group("security_manager")
	if sec != null and sec.has_method("reset_alarm"):
		sec.reset_alarm()

	for g in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(g):
			var perc := g.get_node_or_null("EnemyPerception")
			var fsm := g.get_node_or_null("EnemyStateMachine")
			if perc != null:
				perc.suspicion_level = 0.0
				perc.can_see_player = false
			if fsm != null and fsm.get_state_name() != "INCAPACITATED":
				fsm.transition_to(fsm.State.RETURN_TO_PATROL)

	if not saved_objective.is_empty():
		GameState.set_objective(saved_objective)

	emit_signal("checkpoint_restored", active_checkpoint_name)
