class_name SquadCoordinator
extends Node
## Coordinates guard radio communication, distributed search formations, flanking, and capped reinforcements.

signal squad_sighting_broadcast(reporter: Node3D, last_known_pos: Vector3)
signal reinforcements_deployed(count: int)
signal alert_stage_changed(stage_name: String)

enum AlertStage { NORMAL, SUSPICIOUS, SEARCH, ALERT, LOCKDOWN }

const GuardScene = preload("res://scenes/enemies/security_guard.tscn")

@export var communication_radius: float = 22.0
@export var max_reinforcements: int = 2
@export var reinforcement_spawn_paths: Array[NodePath] = []

var squad_alert_stage: AlertStage = AlertStage.NORMAL
var _alert_recovery_timer: float = 0.0
var _search_slot_index: int = 0
var _reinforcements_spawned: int = 0
var _last_broadcast_time: float = -10.0


func _ready() -> void:
	add_to_group("squad_coordinator")


func _process(delta: float) -> void:
	if squad_alert_stage != AlertStage.NORMAL:
		_alert_recovery_timer -= delta
		if _alert_recovery_timer <= 0.0:
			set_alert_stage(AlertStage.NORMAL)


func set_alert_stage(stage: AlertStage) -> void:
	if squad_alert_stage == stage:
		return
	squad_alert_stage = stage
	_alert_recovery_timer = 18.0 if stage != AlertStage.NORMAL else 0.0
	emit_signal("alert_stage_changed", get_alert_stage_name())


func get_alert_stage_name() -> String:
	match squad_alert_stage:
		AlertStage.SUSPICIOUS: return "SUSPICIOUS"
		AlertStage.SEARCH: return "SEARCH"
		AlertStage.ALERT: return "ALERT"
		AlertStage.LOCKDOWN: return "LOCKDOWN"
		_: return "NORMAL"


func report_environmental_evidence(evidence_type: String, pos: Vector3, priority: int = 1) -> Node3D:
	if priority >= 2 and squad_alert_stage < AlertStage.SUSPICIOUS:
		set_alert_stage(AlertStage.SUSPICIOUS)

	var best_guard: Node3D = null
	var best_score := INF
	for g in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(g) or not (g is Node3D):
			continue
		var dist := (g as Node3D).global_position.distance_to(pos)
		var score := dist
		if evidence_type == "DISABLED_CAMERA" and "guard_role" in g:
			if g.guard_role == g.GuardRole.CAMERA_OPERATOR or g.guard_role == g.GuardRole.INVESTIGATION:
				score *= 0.45
		if score < best_score:
			best_score = score
			best_guard = g as Node3D

	if best_guard != null and best_guard.has_method("receive_environmental_evidence"):
		best_guard.receive_environmental_evidence(evidence_type, pos)
	return best_guard


func broadcast_sighting(reporter: Node3D, last_known_pos: Vector3) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_broadcast_time < 1.2:
		return
	_last_broadcast_time = now

	emit_signal("squad_sighting_broadcast", reporter, last_known_pos)
	for guard in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(guard) or guard == reporter:
			continue
		if guard is Node3D and (guard as Node3D).global_position.distance_to(reporter.global_position) <= communication_radius:
			if guard.has_method("receive_squad_sighting"):
				guard.receive_squad_sighting(last_known_pos)


func request_search_slot(guard: Node3D, origin: Vector3, radius: float = 3.4) -> Vector3:
	var angles_deg := [0.0, 90.0, 180.0, 270.0, 45.0, 135.0]
	var idx := _search_slot_index % angles_deg.size()
	_search_slot_index += 1
	var ang := deg_to_rad(angles_deg[idx])
	return origin + Vector3(cos(ang) * radius, 0.0, sin(ang) * radius)


func get_flank_target(guard: Node3D, target_pos: Vector3) -> Vector3:
	var active_chasers := []
	for g in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(g) and g.has_method("is_chasing") and g.is_chasing():
			active_chasers.append(g)
	if active_chasers.size() < 2:
		return target_pos
	var idx := active_chasers.find(guard)
	if idx <= 0:
		return target_pos
	var side := 1.0 if (idx % 2 == 1) else -1.0
	var to_target := (target_pos - guard.global_position)
	to_target.y = 0.0
	if to_target.length_squared() < 0.01:
		return target_pos
	var perp := Vector3(-to_target.z, 0.0, to_target.x).normalized()
	return target_pos + perp * side * 2.4


func deploy_reinforcements(alert_origin: Vector3) -> int:
	if _reinforcements_spawned >= max_reinforcements or reinforcement_spawn_paths.is_empty():
		return 0

	var spawned_now := 0
	for path in reinforcement_spawn_paths:
		if _reinforcements_spawned >= max_reinforcements:
			break
		var marker := get_node_or_null(path) as Node3D
		if marker == null:
			continue
		var new_guard := GuardScene.instantiate()
		new_guard.global_position = marker.global_position
		get_parent().add_child(new_guard)
		if new_guard.has_method("receive_alarm"):
			new_guard.receive_alarm(alert_origin)
		_reinforcements_spawned += 1
		spawned_now += 1

	if spawned_now > 0:
		emit_signal("reinforcements_deployed", spawned_now)
	return spawned_now
