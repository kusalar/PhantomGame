class_name SecurityGuard
extends CharacterBody3D
## NEXUS Security Guard AI controller.
## Coordinates EnemyStateMachine, EnemyPerception, EnemyMemory, and PatrolManager.

const StateMachineScript = preload("res://scripts/ai/enemy_state_machine.gd")
const PerceptionScript = preload("res://scripts/ai/enemy_perception.gd")
const MemoryScript = preload("res://scripts/ai/enemy_memory.gd")
const PatrolScript = preload("res://scripts/ai/patrol_manager.gd")

enum GuardRole { PATROL, HEAVY, INVESTIGATION, CAMERA_OPERATOR, ELITE }

@export_group("Role & Difficulty")
@export var guard_role: GuardRole = GuardRole.PATROL

@export_group("Movement")
@export var patrol_speed: float = 2.1
@export var investigate_speed: float = 3.0
@export var chase_speed: float = 5.1
@export var turn_speed: float = 6.5

@export_group("Patrol")
@export var patrol_route_path: NodePath
@export var show_debug_vision_cone: bool = true

@export_group("Timings")
@export var alert_duration: float = 0.45
@export var chase_lose_sight_timeout: float = 3.5
@export var search_point_dwell: float = 1.6

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _investigate_target: Vector3 = Vector3.ZERO
var _search_points: Array[Vector3] = []
var _search_index: int = 0
var _search_dwell_timer: float = 0.0
var _lose_sight_timer: float = 0.0
var _stuck_timer: float = 0.0
var _last_progress_pos: Vector3 = Vector3.ZERO
var _anim_time: float = 0.0
var _body_check_timer: float = 0.0
var _discovered_bodies: Dictionary = {}
var _attack_cooldown: float = 0.0
var _stun_timer: float = 0.0

@onready var state_machine: StateMachineScript = $EnemyStateMachine
@onready var perception: PerceptionScript = $EnemyPerception
@onready var memory: MemoryScript = $EnemyMemory
@onready var patrol_manager: PatrolScript = $PatrolManager
@onready var visual_root: Node3D = $VisualRoot
@onready var visor_mesh: MeshInstance3D = $VisualRoot/Hips/Torso/HeadPivot/VisorMesh
@onready var left_leg: Node3D = $VisualRoot/Hips/LeftLegPivot
@onready var right_leg: Node3D = $VisualRoot/Hips/RightLegPivot
@onready var left_arm: Node3D = $VisualRoot/Hips/Torso/LeftArmPivot
@onready var right_arm: Node3D = $VisualRoot/Hips/Torso/RightArmPivot
@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var state_label_3d: Label3D = $StateLabel3D


func _ready() -> void:
	add_to_group("enemies")
	if not patrol_route_path.is_empty():
		patrol_manager.patrol_route_path = patrol_route_path
		patrol_manager.refresh_waypoints()

	perception.show_debug_vision_cone = show_debug_vision_cone
	perception.player_spotted.connect(_on_player_spotted)
	perception.player_lost_sight.connect(_on_player_lost_sight)
	perception.noise_heard.connect(_on_noise_heard)
	state_machine.state_changed.connect(_on_state_changed)

	_last_progress_pos = global_position
	_apply_role_and_difficulty()
	_apply_state_visuals(state_machine.get_state_name())


func _exit_tree() -> void:
	GameState.clear_enemy_awareness(get_instance_id())


func _physics_process(delta: float) -> void:
	if state_machine.current_state == StateMachineScript.State.INCAPACITATED:
		velocity = Vector3.ZERO
		return

	if _stun_timer > 0.0:
		_stun_timer -= delta
		velocity = Vector3.ZERO
		return

	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta

	if not is_on_floor():
		velocity.y -= gravity * delta

	perception.evaluate_vision(delta)

	_body_check_timer += delta
	if _body_check_timer >= 0.35:
		_body_check_timer = 0.0
		_check_for_incapacitated_bodies()

	_process_state(delta)
	move_and_slide()
	_animate_limbs(delta)

	GameState.report_enemy_awareness(
		get_instance_id(),
		state_machine.get_state_name(),
		perception.suspicion_level,
		global_position
	)


func _process_state(delta: float) -> void:
	match state_machine.current_state:
		StateMachineScript.State.PATROL:
			_state_patrol(delta)
		StateMachineScript.State.SUSPICIOUS:
			_state_suspicious(delta)
		StateMachineScript.State.INVESTIGATE:
			_state_investigate(delta)
		StateMachineScript.State.SEARCH:
			_state_search(delta)
		StateMachineScript.State.ALERT:
			_state_alert(delta)
		StateMachineScript.State.CHASE:
			_state_chase(delta)
		StateMachineScript.State.RETURN_TO_PATROL:
			_state_return_to_patrol(delta)
		StateMachineScript.State.INVESTIGATE_BODY:
			_state_investigate_body(delta)
		StateMachineScript.State.INCAPACITATED:
			pass


func _state_patrol(delta: float) -> void:
	patrol_manager.update_patrol(global_position, delta)
	if patrol_manager.is_waiting() or not patrol_manager.has_waypoints():
		_stop_horizontal(delta)
	else:
		_move_toward_point(patrol_manager.get_current_waypoint(), patrol_speed, delta)

	if perception.suspicion_level >= 0.28:
		_pick_investigate_target()
		state_machine.transition_to(StateMachineScript.State.SUSPICIOUS)


func _state_suspicious(delta: float) -> void:
	_stop_horizontal(delta)
	_turn_toward(_investigate_target, delta)

	if perception.can_see_player and perception.suspicion_level >= 0.92:
		state_machine.transition_to(StateMachineScript.State.ALERT)
		return

	if perception.suspicion_level >= 0.42 or state_machine.time_in_state >= 1.1:
		if _has_valid_target():
			state_machine.transition_to(StateMachineScript.State.INVESTIGATE)
			return

	if perception.suspicion_level < 0.08 and state_machine.time_in_state >= 1.5:
		state_machine.transition_to(StateMachineScript.State.RETURN_TO_PATROL)


func _state_investigate(delta: float) -> void:
	if perception.can_see_player and perception.suspicion_level >= 0.92:
		state_machine.transition_to(StateMachineScript.State.ALERT)
		return

	var reached := _move_toward_point(_investigate_target, investigate_speed, delta)
	if reached or _is_stuck(delta, 2.2):
		memory.record_investigation_point(_investigate_target)
		_begin_search(_investigate_target)


func _state_search(delta: float) -> void:
	if perception.can_see_player and perception.suspicion_level >= 0.85:
		state_machine.transition_to(StateMachineScript.State.ALERT)
		return

	if _search_points.is_empty() or _search_index >= _search_points.size():
		memory.clear_active_targets()
		perception.suspicion_level = minf(perception.suspicion_level, 0.12)
		state_machine.transition_to(StateMachineScript.State.RETURN_TO_PATROL)
		return

	var target_pt := _search_points[_search_index]
	var reached := _move_toward_point(target_pt, investigate_speed * 0.85, delta)
	if reached or _is_stuck(delta, 1.8):
		_stop_horizontal(delta)
		# Look around at search point
		rotation.y += sin(state_machine.time_in_state * 3.2) * 1.4 * delta
		_search_dwell_timer += delta
		if _search_dwell_timer >= search_point_dwell:
			_search_dwell_timer = 0.0
			_search_index += 1
			_stuck_timer = 0.0


func _state_alert(delta: float) -> void:
	_stop_horizontal(delta)
	_turn_toward(memory.last_known_player_pos, delta * 1.6)
	var squad := get_tree().get_first_node_in_group("squad_coordinator")
	if squad != null and squad.has_method("broadcast_sighting"):
		squad.broadcast_sighting(self, memory.last_known_player_pos)
	if state_machine.time_in_state >= alert_duration:
		_lose_sight_timer = 0.0
		state_machine.transition_to(StateMachineScript.State.CHASE)


func _state_chase(delta: float) -> void:
	if perception.can_see_player:
		_lose_sight_timer = 0.0
		_investigate_target = memory.last_known_player_pos
		var move_target := memory.last_known_player_pos
		var squad := get_tree().get_first_node_in_group("squad_coordinator")
		if squad != null and squad.has_method("get_flank_target"):
			move_target = squad.get_flank_target(self, memory.last_known_player_pos)
		_move_toward_point(move_target, chase_speed, delta)

		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null and global_position.distance_to(player.global_position) <= 1.85 and _attack_cooldown <= 0.0:
			_attack_cooldown = 1.4
			if player.has_method("take_damage"):
				var mods := GameState.get_difficulty_modifiers()
				var base_dmg := 24.0 if guard_role == GuardRole.HEAVY else 16.0
				player.take_damage(base_dmg * float(mods["damage_mult"]))
	else:
		# Move only to last known position; never track through walls
		_lose_sight_timer += delta
		var reached := _move_toward_point(memory.last_known_player_pos, chase_speed, delta)
		if reached or _lose_sight_timer >= chase_lose_sight_timeout or _is_stuck(delta, 2.0):
			_begin_search(memory.last_known_player_pos)


func _state_return_to_patrol(delta: float) -> void:
	if perception.suspicion_level >= 0.28:
		_pick_investigate_target()
		state_machine.transition_to(StateMachineScript.State.SUSPICIOUS)
		return

	var return_pt := patrol_manager.get_current_waypoint()
	if _move_toward_point(return_pt, patrol_speed, delta) or _is_stuck(delta, 3.0):
		state_machine.transition_to(StateMachineScript.State.PATROL)


func _state_investigate_body(delta: float) -> void:
	if perception.can_see_player and perception.suspicion_level >= 0.85:
		state_machine.transition_to(StateMachineScript.State.ALERT)
		return

	var reached := _move_toward_point(_investigate_target, investigate_speed * 1.1, delta)
	if reached or _is_stuck(delta, 2.2):
		memory.record_investigation_point(_investigate_target)
		var sec := get_tree().get_first_node_in_group("security_manager")
		if sec != null and sec.has_method("trigger_alarm"):
			sec.trigger_alarm(_investigate_target, "DOWNED SECURITY UNIT DISCOVERED")
		_begin_search(_investigate_target)


func can_be_taken_down() -> bool:
	return state_machine.current_state not in [
		StateMachineScript.State.ALERT,
		StateMachineScript.State.CHASE,
		StateMachineScript.State.INCAPACITATED,
	]


func incapacitate() -> void:
	if state_machine.current_state == StateMachineScript.State.INCAPACITATED:
		return
	state_machine.transition_to(StateMachineScript.State.INCAPACITATED)
	remove_from_group("enemies")
	add_to_group("incapacitated_guards")
	GameState.clear_enemy_awareness(get_instance_id())
	perception.suspicion_level = 0.0
	perception.can_see_player = false
	perception.show_debug_vision_cone = false
	perception.set_process(false)
	if body_collision != null:
		body_collision.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	if visual_root != null:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(visual_root, "position:y", -0.68, 0.28)
		tw.tween_property(visual_root, "rotation_degrees:x", 82.0, 0.28)


func receive_alarm(origin: Vector3) -> void:
	if state_machine.current_state == StateMachineScript.State.INCAPACITATED:
		return
	memory.record_noise(origin)
	_investigate_target = origin
	perception.suspicion_level = maxf(perception.suspicion_level, 0.65)
	if state_machine.current_state not in [StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		state_machine.transition_to(StateMachineScript.State.INVESTIGATE)


func _check_for_incapacitated_bodies() -> void:
	if state_machine.current_state in [StateMachineScript.State.ALERT, StateMachineScript.State.CHASE, StateMachineScript.State.INVESTIGATE_BODY, StateMachineScript.State.INCAPACITATED]:
		return
	var bodies := get_tree().get_nodes_in_group("incapacitated_guards")
	for body in bodies:
		if not is_instance_valid(body) or body == self:
			continue
		var bid := body.get_instance_id()
		if _discovered_bodies.has(bid):
			continue
		var body_pos: Vector3 = (body as Node3D).global_position
		var dist := global_position.distance_to(body_pos)
		if dist > perception.detection_distance:
			continue
		# Raycast LOS check to fallen unit
		var origin := global_position + Vector3(0.0, 1.5, 0.0)
		var target := body_pos + Vector3(0.0, 0.35, 0.0)
		var query := PhysicsRayQueryParameters3D.create(origin, target, 1)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			_discovered_bodies[bid] = true
			_investigate_target = body_pos
			memory.record_noise(body_pos)
			perception.suspicion_level = maxf(perception.suspicion_level, 0.72)
			state_machine.transition_to(StateMachineScript.State.INVESTIGATE_BODY)
			return


func _animate_limbs(delta: float) -> void:
	if left_leg == null or right_leg == null:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.25:
		_anim_time += delta * (6.5 + horiz_speed * 1.4)
		var swing := sin(_anim_time) * clampf(horiz_speed / chase_speed, 0.25, 1.0) * 0.6
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.7
		right_arm.rotation.x = swing * 0.7
	else:
		left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, 10.0 * delta)
		right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, 10.0 * delta)
		left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, 10.0 * delta)
		right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.0, 10.0 * delta)


func _begin_search(origin: Vector3) -> void:
	var assigned_origin := origin
	var squad := get_tree().get_first_node_in_group("squad_coordinator")
	if squad != null and squad.has_method("request_search_slot"):
		assigned_origin = squad.request_search_slot(self, origin, 3.2)
	_search_points = memory.get_search_points(assigned_origin, 3.2)
	_search_index = 0
	_search_dwell_timer = 0.0
	_stuck_timer = 0.0
	state_machine.transition_to(StateMachineScript.State.SEARCH)


func is_chasing() -> bool:
	return state_machine.current_state == StateMachineScript.State.CHASE


func receive_squad_sighting(last_known_pos: Vector3) -> void:
	if state_machine.current_state in [StateMachineScript.State.INCAPACITATED, StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		return
	memory.record_noise(last_known_pos)
	memory.record_evidence("SQUAD_SIGHTING", last_known_pos, 2)
	_investigate_target = last_known_pos
	perception.suspicion_level = maxf(perception.suspicion_level, 0.58)
	state_machine.transition_to(StateMachineScript.State.INVESTIGATE)


func receive_environmental_evidence(evidence_type: String, pos: Vector3) -> void:
	if state_machine.current_state in [StateMachineScript.State.INCAPACITATED, StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		return
	memory.record_evidence(evidence_type, pos, 2)
	memory.record_noise(pos)
	_investigate_target = pos
	perception.suspicion_level = maxf(perception.suspicion_level, 0.48)
	state_machine.transition_to(StateMachineScript.State.INVESTIGATE)


func stun(duration: float = 4.0) -> void:
	if state_machine.current_state == StateMachineScript.State.INCAPACITATED:
		return
	_stun_timer = maxf(_stun_timer, duration)
	perception.suspicion_level = minf(perception.suspicion_level, 0.25)
	if state_machine.current_state in [StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		state_machine.transition_to(StateMachineScript.State.SEARCH)


func _apply_role_and_difficulty() -> void:
	var mods := GameState.get_difficulty_modifiers()
	var chest := get_node_or_null("VisualRoot/Hips/Torso/ChestArmor") as MeshInstance3D
	var armor_mat := StandardMaterial3D.new()
	armor_mat.metallic = 0.7
	armor_mat.roughness = 0.35

	match guard_role:
		GuardRole.HEAVY:
			patrol_speed = 1.75
			chase_speed = 4.4
			visual_root.scale = Vector3(1.16, 1.06, 1.16)
			armor_mat.albedo_color = Color(0.14, 0.15, 0.18, 1.0)
		GuardRole.INVESTIGATION:
			investigate_speed = 3.6
			perception.detection_distance = 15.0
			visual_root.scale = Vector3(0.96, 1.02, 0.96)
			armor_mat.albedo_color = Color(0.24, 0.2, 0.16, 1.0)
		GuardRole.CAMERA_OPERATOR:
			perception.fov_angle_deg = 110.0
			armor_mat.albedo_color = Color(0.14, 0.24, 0.3, 1.0)
		GuardRole.ELITE:
			chase_speed = 5.8
			perception.detection_distance = 15.5
			alert_duration = 0.32
			visual_root.scale = Vector3(1.04, 1.05, 1.04)
			armor_mat.albedo_color = Color(0.08, 0.08, 0.12, 1.0)
		_:
			armor_mat.albedo_color = Color(0.22, 0.24, 0.29, 1.0)

	if chest != null:
		chest.material_override = armor_mat

	perception.detection_distance *= float(mods["perception_mult"])
	perception.base_suspicion_rate *= float(mods["perception_mult"])
	alert_duration *= float(mods["reaction_mult"])
	search_point_dwell *= float(mods["search_mult"])


func _pick_investigate_target() -> void:
	if memory.has_last_known_player_pos and memory.time_since_last_detection < 8.0:
		_investigate_target = memory.last_known_player_pos
	elif memory.has_last_noise_pos:
		_investigate_target = memory.last_noise_pos
	else:
		_investigate_target = global_position + (-global_transform.basis.z * 3.0)


func _has_valid_target() -> bool:
	return memory.has_last_known_player_pos or memory.has_last_noise_pos


func _move_toward_point(target: Vector3, speed: float, delta: float) -> bool:
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var dist := to_target.length()
	if dist <= 0.75:
		_stop_horizontal(delta)
		return true

	var desired_dir := to_target.normalized()
	desired_dir = _steer_around_obstacles(desired_dir)

	velocity.x = lerpf(velocity.x, desired_dir.x * speed, 8.0 * delta)
	velocity.z = lerpf(velocity.z, desired_dir.z * speed, 8.0 * delta)
	_turn_toward(global_position + desired_dir, delta)
	return false


func _steer_around_obstacles(dir: Vector3) -> Vector3:
	var space_state := get_world_3d().direct_space_state
	var origin := global_position + Vector3(0.0, 0.8, 0.0)
	var forward_query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 1.4, 1)
	forward_query.exclude = [get_rid()]
	if space_state.intersect_ray(forward_query).is_empty():
		return dir

	# Try left and right 45-degree feelers
	var left_dir := dir.rotated(Vector3.UP, deg_to_rad(50.0))
	var right_dir := dir.rotated(Vector3.UP, deg_to_rad(-50.0))
	var left_q := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * 1.5, 1)
	left_q.exclude = [get_rid()]
	var right_q := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * 1.5, 1)
	right_q.exclude = [get_rid()]

	var left_hit := not space_state.intersect_ray(left_q).is_empty()
	var right_hit := not space_state.intersect_ray(right_q).is_empty()
	if not left_hit:
		return left_dir
	if not right_hit:
		return right_dir
	return dir.rotated(Vector3.UP, deg_to_rad(90.0))


func _turn_toward(target: Vector3, delta: float) -> void:
	var dir := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, turn_speed * delta)


func _stop_horizontal(delta: float) -> void:
	velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
	velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)


func _is_stuck(delta: float, timeout: float) -> bool:
	if global_position.distance_to(_last_progress_pos) > 0.35:
		_last_progress_pos = global_position
		_stuck_timer = 0.0
		return false
	_stuck_timer += delta
	if _stuck_timer >= timeout:
		_stuck_timer = 0.0
		return true
	return false


func _on_player_spotted(player_pos: Vector3, suspicion: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var in_cover := false
	if player != null and "is_in_cover_zone" in player:
		in_cover = player.is_in_cover_zone
	memory.record_player_sighting(player_pos, in_cover)
	_investigate_target = player_pos

	if suspicion >= 0.95 and state_machine.current_state not in [StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		state_machine.transition_to(StateMachineScript.State.ALERT)
	elif suspicion >= 0.25 and state_machine.current_state in [StateMachineScript.State.PATROL, StateMachineScript.State.RETURN_TO_PATROL]:
		state_machine.transition_to(StateMachineScript.State.SUSPICIOUS)


func _on_player_lost_sight(last_pos: Vector3) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and "is_in_cover_zone" in player and player.is_in_cover_zone:
		memory.record_hiding_location(last_pos)


func _on_noise_heard(origin: Vector3, _intensity: float) -> void:
	if state_machine.current_state in [StateMachineScript.State.ALERT, StateMachineScript.State.CHASE]:
		return
	memory.record_noise(origin)
	_investigate_target = origin
	if state_machine.current_state in [StateMachineScript.State.PATROL, StateMachineScript.State.RETURN_TO_PATROL]:
		state_machine.transition_to(StateMachineScript.State.SUSPICIOUS)
	elif state_machine.current_state == StateMachineScript.State.SEARCH:
		state_machine.transition_to(StateMachineScript.State.INVESTIGATE)


func _on_state_changed(_old_state: String, new_state: String) -> void:
	_stuck_timer = 0.0
	_last_progress_pos = global_position
	if new_state == "RETURN_TO_PATROL":
		patrol_manager.select_closest_waypoint(global_position)
	_apply_state_visuals(new_state)


func _apply_state_visuals(state_name: String) -> void:
	if state_label_3d != null:
		state_label_3d.text = state_name

	var col := Color(0.0, 0.9, 1.0, 1.0)
	var emissive := true
	match state_name:
		"SUSPICIOUS":
			col = Color(1.0, 0.85, 0.1, 1.0)
		"INVESTIGATE", "SEARCH", "INVESTIGATE_BODY":
			col = Color(1.0, 0.48, 0.08, 1.0)
		"ALERT", "CHASE":
			col = Color(1.0, 0.14, 0.22, 1.0)
		"INCAPACITATED":
			col = Color(0.18, 0.2, 0.24, 1.0)
			emissive = false

	if state_label_3d != null:
		state_label_3d.modulate = col

	if visor_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.emission_enabled = emissive
		if emissive:
			mat.emission = col
			mat.emission_energy_multiplier = 2.4
		visor_mesh.material_override = mat
