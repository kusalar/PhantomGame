class_name SecurityCamera
extends Node3D
## Futuristic mounted security camera with horizontal sweep, LOS detection,
## alarm triggering, and terminal-hack disable support.

signal camera_disabled

@export_group("Scanning")
@export var scan_angle_deg: float = 48.0
@export var scan_speed: float = 0.75
@export var detection_distance: float = 11.5
@export var fov_angle_deg: float = 65.0
@export var detection_rate: float = 0.75
@export var decay_rate: float = 0.45
@export var show_debug_cone: bool = true

var is_disabled: bool = false
var detection_progress: float = 0.0
var is_seeing_player: bool = false

var _scan_time: float = 0.0
var _base_yaw: float = 0.0
var _player_ref: Node3D = null
var _debug_cone: MeshInstance3D = null

@onready var head_pivot: Node3D = $HeadPivot
@onready var lens_light_mesh: MeshInstance3D = $HeadPivot/LensLight


func _ready() -> void:
	add_to_group("security_cameras")
	_base_yaw = head_pivot.rotation.y
	_build_debug_cone()
	_update_indicator_color(Color(0.0, 0.9, 1.0, 1.0), true)


func _physics_process(delta: float) -> void:
	if is_disabled:
		return

	_scan_time += delta * scan_speed
	head_pivot.rotation.y = _base_yaw + sin(_scan_time) * deg_to_rad(scan_angle_deg)

	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if _player_ref == null:
		return

	is_seeing_player = _check_player_visible(_player_ref)
	if is_seeing_player:
		var vis_mult := 1.0
		if _player_ref.has_method("get_visibility_multiplier"):
			vis_mult = _player_ref.get_visibility_multiplier()
		detection_progress = clampf(detection_progress + detection_rate * vis_mult * delta, 0.0, 1.0)
		GameState.report_camera_detection(get_instance_id(), detection_progress, true)
		_update_indicator_color(Color(1.0, 0.16, 0.28, 1.0), true)

		if detection_progress >= 1.0:
			var sec := get_tree().get_first_node_in_group("security_manager")
			if sec != null and sec.has_method("trigger_alarm"):
				sec.trigger_alarm(_player_ref.global_position, "SECURITY CAMERA")
	else:
		if detection_progress > 0.0:
			detection_progress = clampf(detection_progress - decay_rate * delta, 0.0, 1.0)
			GameState.report_camera_detection(get_instance_id(), detection_progress, detection_progress > 0.05)
		_update_indicator_color(Color(0.0, 0.9, 1.0, 1.0), true)


func _check_player_visible(player: Node3D) -> bool:
	var origin := head_pivot.global_position
	var target_h := 0.72 if ("is_crouching" in player and player.is_crouching) else 1.25
	var target := player.global_position + Vector3(0.0, target_h, 0.0)

	var to_player := target - origin
	var dist := to_player.length()
	if dist > detection_distance or dist < 0.1:
		return false

	var forward := (-head_pivot.global_transform.basis.z).normalized()
	var angle := rad_to_deg(forward.angle_to(to_player.normalized()))
	if angle > fov_angle_deg * 0.5:
		return false

	var query := PhysicsRayQueryParameters3D.create(origin, target, 1 | 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == player


func disable_camera() -> void:
	if is_disabled:
		return
	is_disabled = true
	is_seeing_player = false
	detection_progress = 0.0
	GameState.report_camera_detection(get_instance_id(), 0.0, false)
	GameState.record_camera_disabled()
	if _debug_cone != null:
		_debug_cone.visible = false
	head_pivot.rotation.x = deg_to_rad(-28.0)
	_update_indicator_color(Color(0.22, 0.26, 0.3, 1.0), false)
	var squad := get_tree().get_first_node_in_group("squad_coordinator")
	if squad != null and squad.has_method("report_environmental_evidence"):
		squad.report_environmental_evidence("DISABLED_CAMERA", global_position, 2)
	emit_signal("camera_disabled")


func _update_indicator_color(col: Color, emissive: bool) -> void:
	if lens_light_mesh == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = emissive
	if emissive:
		mat.emission = col
		mat.emission_energy_multiplier = 2.4
	lens_light_mesh.material_override = mat


func _build_debug_cone() -> void:
	_debug_cone = MeshInstance3D.new()
	_debug_cone.visible = show_debug_cone
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.0, 0.85, 1.0, 0.14)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 10
	var half := deg_to_rad(fov_angle_deg * 0.5)
	for i in range(segs):
		var t0 := -half + (float(i) / segs) * (half * 2.0)
		var t1 := -half + (float(i + 1) / segs) * (half * 2.0)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(t0) * detection_distance, -2.6, -cos(t0) * detection_distance))
		st.add_vertex(Vector3(sin(t1) * detection_distance, -2.6, -cos(t1) * detection_distance))

	_debug_cone.mesh = st.commit()
	_debug_cone.material_override = mat
	head_pivot.add_child(_debug_cone)
