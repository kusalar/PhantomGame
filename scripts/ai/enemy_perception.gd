class_name EnemyPerception
extends Node3D
## Vision and Hearing perception module for NEXUS Security Guard.
## Uses direct physics ray queries for LOS, distance/posture modifiers, signal-based noise hearing,
## and an optional lightweight debug vision cone.

signal player_spotted(player_pos: Vector3, suspicion_level: float)
signal player_lost_sight(last_pos: Vector3)
signal noise_heard(origin: Vector3, intensity: float)

@export_group("Vision")
@export var detection_distance: float = 13.0
@export var fov_angle_deg: float = 95.0
@export var eye_height: float = 1.55
@export var base_suspicion_rate: float = 0.85
@export var suspicion_decay_rate: float = 0.30

@export_group("Hearing")
@export var hearing_multiplier: float = 1.0

@export_group("Debug")
@export var show_debug_vision_cone: bool = false:
	set(value):
		show_debug_vision_cone = value
		_update_debug_cone_visibility()

var suspicion_level: float = 0.0
var can_see_player: bool = false
var last_seen_player_pos: Vector3 = Vector3.ZERO

var _owner_body: CharacterBody3D = null
var _player_ref: Node3D = null
var _debug_mesh_instance: MeshInstance3D = null
var _debug_material: StandardMaterial3D = null


func _ready() -> void:
	_owner_body = get_parent() as CharacterBody3D
	if GameState.has_signal("noise_emitted"):
		GameState.noise_emitted.connect(_on_noise_emitted)
	_build_debug_cone()
	_update_debug_cone_visibility()


func _exit_tree() -> void:
	if GameState.has_signal("noise_emitted") and GameState.noise_emitted.is_connected(_on_noise_emitted):
		GameState.noise_emitted.disconnect(_on_noise_emitted)


func evaluate_vision(delta: float) -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if _player_ref == null or _owner_body == null:
		return

	var was_seeing := can_see_player
	var sight_info := _check_player_in_vision(_player_ref)
	can_see_player = sight_info["visible"]

	if can_see_player:
		var dist: float = sight_info["distance"]
		var dist_factor := clampf(1.3 - (dist / maxf(detection_distance, 0.1)) * 0.8, 0.35, 1.35)
		var vis_mult := 1.0
		if _player_ref.has_method("get_visibility_multiplier"):
			vis_mult = _player_ref.get_visibility_multiplier()

		var det_mult := GameState.progression.get_detection_rate_multiplier()
		suspicion_level = clampf(suspicion_level + base_suspicion_rate * dist_factor * vis_mult * det_mult * delta, 0.0, 1.0)
		last_seen_player_pos = _player_ref.global_position
		emit_signal("player_spotted", last_seen_player_pos, suspicion_level)
	else:
		if was_seeing:
			emit_signal("player_lost_sight", last_seen_player_pos)
		suspicion_level = clampf(suspicion_level - suspicion_decay_rate * delta, 0.0, 1.0)

	_update_debug_cone_color()


func _check_player_in_vision(player: Node3D) -> Dictionary:
	var origin := _owner_body.global_position + Vector3(0.0, eye_height, 0.0)
	var target_height := 1.25
	if "is_crouching" in player and player.is_crouching:
		target_height = 0.72
	var target := player.global_position + Vector3(0.0, target_height, 0.0)

	var to_player := target - origin
	var dist := to_player.length()
	if dist > detection_distance or dist < 0.01:
		return {"visible": false, "distance": dist}

	# Horizontal FOV check (guard faces -Z in local space)
	var forward := (-_owner_body.global_transform.basis.z)
	forward.y = 0.0
	forward = forward.normalized()

	var flat_dir := Vector3(to_player.x, 0.0, to_player.z).normalized()
	var angle_deg := rad_to_deg(forward.angle_to(flat_dir))
	if angle_deg > fov_angle_deg * 0.5:
		return {"visible": false, "distance": dist}

	# Line-of-sight raycast (layer 1 = world obstacles, layer 2 = player)
	var space_state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, target, 1 | 2)
	query.exclude = [_owner_body.get_rid()]
	var result := space_state.intersect_ray(query)

	if result.is_empty():
		return {"visible": false, "distance": dist}

	if result.get("collider") == player:
		return {"visible": true, "distance": dist}

	return {"visible": false, "distance": dist}


func _on_noise_emitted(origin: Vector3, radius: float, intensity: float, source: Node3D) -> void:
	if _owner_body == null or source == _owner_body:
		return
	var effective_radius := radius * hearing_multiplier
	var dist := _owner_body.global_position.distance_to(origin)
	if dist <= effective_radius:
		var proximity := clampf(1.0 - (dist / maxf(effective_radius, 0.1)), 0.15, 1.0)
		var bump := intensity * proximity * 0.45
		suspicion_level = clampf(maxf(suspicion_level, 0.15) + bump, 0.0, 0.92)
		emit_signal("noise_heard", origin, intensity)


func _build_debug_cone() -> void:
	_debug_mesh_instance = MeshInstance3D.new()
	_debug_mesh_instance.name = "DebugVisionCone"
	_debug_mesh_instance.position = Vector3(0.0, 0.08, 0.0)

	_debug_material = StandardMaterial3D.new()
	_debug_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_debug_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_debug_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_debug_material.albedo_color = Color(0.0, 0.85, 1.0, 0.18)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 14
	var half_fov := deg_to_rad(fov_angle_deg * 0.5)
	for i in range(segments):
		var t0 := -half_fov + (float(i) / segments) * (half_fov * 2.0)
		var t1 := -half_fov + (float(i + 1) / segments) * (half_fov * 2.0)
		var p0 := Vector3(sin(t0) * detection_distance, 0.0, -cos(t0) * detection_distance)
		var p1 := Vector3(sin(t1) * detection_distance, 0.0, -cos(t1) * detection_distance)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(p0)
		st.add_vertex(p1)

	_debug_mesh_instance.mesh = st.commit()
	_debug_mesh_instance.material_override = _debug_material
	add_child(_debug_mesh_instance)


func _update_debug_cone_visibility() -> void:
	if _debug_mesh_instance != null:
		_debug_mesh_instance.visible = show_debug_vision_cone


func _update_debug_cone_color() -> void:
	if _debug_material == null or not show_debug_vision_cone:
		return
	if can_see_player or suspicion_level >= 0.95:
		_debug_material.albedo_color = Color(1.0, 0.18, 0.28, 0.26)
	elif suspicion_level > 0.2:
		_debug_material.albedo_color = Color(1.0, 0.78, 0.15, 0.22)
	else:
		_debug_material.albedo_color = Color(0.0, 0.85, 1.0, 0.16)
