extends CharacterBody3D
## Third-person cyber-operative controller for PHANTOM.
## Supports WASD movement relative to camera, sprint, crouch, jump, smooth camera orbit,
## mouse capture/release, and nearby interactable detection.

signal crouch_state_changed(is_crouching: bool)

@export_group("Movement")
@export var walk_speed: float = 4.5
@export var sprint_speed: float = 7.8
@export var crouch_speed: float = 2.4
@export var acceleration: float = 12.0
@export var deceleration: float = 14.0
@export var rotation_speed: float = 10.0
@export var jump_velocity: float = 5.2

@export_group("Camera")
@export var min_pitch_deg: float = -45.0
@export var max_pitch_deg: float = 55.0
@export var camera_follow_speed: float = 14.0
@export var stand_pivot_height: float = 1.45
@export var crouch_pivot_height: float = 0.95

const DistractionScript = preload("res://scripts/stealth/distraction_device.gd")
const AppearanceScript = preload("res://scripts/player/phantom_appearance.gd")

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var is_crouching: bool = false
var is_sprinting: bool = false
var is_in_cover_zone: bool = false
var distraction_count: int = 3
var emp_charges: int = 2
var scanner_charges: int = 2
var cloak_charges: int = 2
var is_cloaked: bool = false
var is_dead: bool = false

var _cloak_timer: float = 0.0
var _scanner_cooldown: float = 0.0
var _cloak_cooldown: float = 0.0

var _yaw: float = 0.0
var _pitch: float = -12.0
var _current_interactable: Node = null
var _was_on_floor: bool = true
var _footstep_timer: float = 0.0
var _controls_enabled: bool = true
var _anim_time: float = 0.0
var _invuln_timer: float = 0.0
var _anim_player: AnimationPlayer = null

@onready var visual_root: Node3D = $VisualRoot
@onready var hips_node: Node3D = $VisualRoot/Hips
@onready var left_leg: Node3D = $VisualRoot/Hips/LeftLegPivot
@onready var right_leg: Node3D = $VisualRoot/Hips/RightLegPivot
@onready var left_arm: Node3D = $VisualRoot/Hips/Torso/LeftArmPivot
@onready var right_arm: Node3D = $VisualRoot/Hips/Torso/RightArmPivot
@onready var standing_collision: CollisionShape3D = $StandingCollision
@onready var crouching_collision: CollisionShape3D = $CrouchingCollision
@onready var head_clearance_ray: RayCast3D = $HeadClearanceRay
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var interaction_area: Area3D = $InteractionArea


func _ready() -> void:
	add_to_group("player")
	_yaw = rotation.y
	camera_pivot.top_level = true
	camera_pivot.global_position = global_position + Vector3(0.0, stand_pivot_height, 0.0)
	_apply_crouch_state(false)
	_setup_animations()
	AppearanceScript.apply_to_player(self, GameState.phantom_appearance)
	var extra := GameState.progression.get_extra_gadget_charges()
	distraction_count += extra
	emp_charges += extra
	GameState.set_equipment_counts(distraction_count, emp_charges)
	capture_mouse()


func capture_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func release_mouse() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if not _controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = GameState.mouse_sensitivity
		_yaw -= event.relative.x * sens
		_pitch = clampf(_pitch - rad_to_deg(event.relative.y * sens), min_pitch_deg, max_pitch_deg)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
			capture_mouse()
	elif event.is_action_pressed("interact") and not get_tree().paused:
		if _current_interactable != null and _current_interactable.has_method("interact"):
			_current_interactable.interact(self)
	elif event is InputEventKey and event.pressed and not event.echo and not get_tree().paused:
		if event.keycode == KEY_Q:
			throw_distraction()
		elif event.keycode == KEY_F:
			use_emp_pulse()
		elif event.keycode == KEY_R:
			use_threat_scanner()
		elif event.keycode == KEY_G:
			use_stealth_cloak()


func _physics_process(delta: float) -> void:
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
	if _scanner_cooldown > 0.0:
		_scanner_cooldown -= delta
	if _cloak_cooldown > 0.0:
		_cloak_cooldown -= delta
	if is_cloaked:
		_cloak_timer -= delta
		if _cloak_timer <= 0.0:
			is_cloaked = false
			if visual_root != null:
				visual_root.scale = Vector3.ONE
	if is_dead or not _controls_enabled:
		velocity.x = lerpf(velocity.x, 0.0, 12.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 12.0 * delta)
		move_and_slide()
		_update_camera(delta)
		return
	# Gravity
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		# Jump
		if Input.is_action_just_pressed("jump") and not is_crouching:
			velocity.y = jump_velocity

	# Crouch toggle/hold handling (press Ctrl/C to toggle for comfortable stealth)
	if Input.is_action_just_pressed("crouch"):
		if is_crouching:
			if not head_clearance_ray.is_colliding():
				_apply_crouch_state(false)
		else:
			_apply_crouch_state(true)

	# Sprint (auto-stands if space/headroom allows)
	is_sprinting = Input.is_action_pressed("sprint") and not is_crouching and is_on_floor()

	# Movement input relative to camera yaw
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis := Basis(Vector3.UP, _yaw)
	var move_dir := (cam_basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed + GameState.progression.get_crouch_speed_bonus()
	elif is_sprinting and input_vec.length() > 0.1:
		target_speed = sprint_speed

	if move_dir.length() > 0.01:
		velocity.x = lerpf(velocity.x, move_dir.x * target_speed, acceleration * delta)
		velocity.z = lerpf(velocity.z, move_dir.z * target_speed, acceleration * delta)
		# Smoothly rotate visual mesh toward movement direction
		var target_angle := atan2(move_dir.x, move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_angle, rotation_speed * delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, deceleration * delta)
		velocity.z = lerpf(velocity.z, 0.0, deceleration * delta)

	move_and_slide()
	_process_noise_events(delta)
	_animate_character(delta)
	_update_camera(delta)
	_update_interactables()
	_update_stealth_indicator()


func _update_camera(delta: float) -> void:
	var target_height := crouch_pivot_height if is_crouching else stand_pivot_height
	var target_pos := global_position + Vector3(0.0, target_height, 0.0)
	camera_pivot.global_position = camera_pivot.global_position.lerp(target_pos, camera_follow_speed * delta)
	camera_pivot.rotation = Vector3(deg_to_rad(_pitch), _yaw, 0.0)
	if camera != null:
		var target_fov := 77.0 if is_sprinting else (68.0 if is_crouching else 72.0)
		camera.fov = lerpf(camera.fov, target_fov, 8.0 * delta)


func _apply_crouch_state(crouching: bool) -> void:
	is_crouching = crouching
	standing_collision.disabled = crouching
	crouching_collision.disabled = not crouching
	var target_scale_y := 0.65 if crouching else 1.0
	var tween := create_tween()
	tween.tween_property(visual_root, "scale:y", target_scale_y, 0.14).set_trans(Tween.TRANS_SINE)
	emit_signal("crouch_state_changed", is_crouching)


func _update_interactables() -> void:
	var closest: Node = null
	var closest_dist := INF
	for area in interaction_area.get_overlapping_areas():
		if area.has_method("get_interaction_prompt") and area.has_method("can_interact"):
			if area.can_interact():
				var d := global_position.distance_squared_to(area.global_position)
				if d < closest_dist:
					closest_dist = d
					closest = area

	if closest != _current_interactable:
		_current_interactable = closest
		if _current_interactable != null:
			GameState.set_interaction_prompt(_current_interactable.get_interaction_prompt(), true)
		else:
			GameState.set_interaction_prompt("", false)
	elif _current_interactable != null:
		GameState.set_interaction_prompt(_current_interactable.get_interaction_prompt(), true)


func _update_stealth_indicator() -> void:
	# Do not override active AI detection/alert states on the HUD
	if GameState.detection_level > 10.0 or GameState.stealth_status == "DETECTED":
		return
	if is_in_cover_zone or is_crouching:
		GameState.set_stealth("HIDDEN" if not is_sprinting else "CAUTION", 0.0)
	elif is_sprinting and velocity.length() > 5.0:
		GameState.set_stealth("CAUTION", 5.0)
	else:
		GameState.set_stealth("HIDDEN", 0.0)


func _process_noise_events(delta: float) -> void:
	var on_floor := is_on_floor()
	if not _was_on_floor and on_floor:
		# Jump landing noise burst
		GameState.emit_noise(global_position, 9.0, 0.85, self)
	_was_on_floor = on_floor

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var noise_mult := GameState.progression.get_noise_multiplier()
	if on_floor and horiz_speed > 0.6:
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			if is_crouching:
				GameState.emit_noise(global_position, 3.0 * noise_mult, 0.25, self)
				_footstep_timer = 0.62
			elif is_sprinting:
				GameState.emit_noise(global_position, 12.5 * noise_mult, 1.0, self)
				_footstep_timer = 0.28
			else:
				GameState.emit_noise(global_position, 6.5 * noise_mult, 0.55, self)
				_footstep_timer = 0.45
	else:
		_footstep_timer = 0.1


func get_visibility_multiplier() -> float:
	var mult := 1.0
	if is_crouching:
		mult *= 0.5
	elif is_sprinting:
		mult *= 1.35
	if is_in_cover_zone:
		mult *= 0.35
	if is_cloaked:
		mult *= 0.45
	return mult


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled


func take_damage(amount: float) -> void:
	if is_dead or _invuln_timer > 0.0:
		return
	_invuln_timer = 0.6
	var final_dmg := amount * (1.0 - GameState.progression.get_damage_reduction())
	GameState.set_health(GameState.player_health - final_dmg)
	if visual_root != null:
		var tw := create_tween()
		tw.tween_property(visual_root, "rotation_degrees:z", -10.0, 0.08)
		tw.tween_property(visual_root, "rotation_degrees:z", 0.0, 0.14)
	if GameState.player_health <= 0.0:
		is_dead = true
		_controls_enabled = false
		if visual_root != null:
			var dtw := create_tween()
			dtw.tween_property(visual_root, "rotation_degrees:x", -80.0, 0.28)
		GameState.notify_player_died()


func reset_after_respawn(spawn_pos: Vector3) -> void:
	is_dead = false
	_controls_enabled = true
	_invuln_timer = 1.0
	global_position = spawn_pos
	velocity = Vector3.ZERO
	if visual_root != null:
		visual_root.rotation_degrees = Vector3.ZERO
	GameState.set_health(GameState.max_health)


func throw_distraction(target_pos: Vector3 = Vector3.INF) -> bool:
	if distraction_count <= 0:
		return false
	distraction_count -= 1
	GameState.set_equipment_counts(distraction_count, emp_charges)

	var dev := DistractionScript.new()
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.12
	col.shape = sph
	dev.add_child(col)
	get_parent().add_child(dev)

	if target_pos != Vector3.INF:
		dev.global_position = target_pos
		dev._trigger_noise()
	else:
		var fwd := -camera_pivot.global_transform.basis.z
		dev.global_position = global_position + Vector3(0.0, 1.4, 0.0) + fwd * 0.8
		dev.linear_velocity = fwd * 8.5 + Vector3(0.0, 3.0, 0.0)
	return true


func use_emp_pulse() -> bool:
	if emp_charges <= 0:
		return false
	emp_charges -= 1
	GameState.set_equipment_counts(distraction_count, emp_charges)

	var audio := get_tree().get_first_node_in_group("audio_manager")
	if audio != null and audio.has_method("play_sfx"):
		audio.play_sfx("res://assets/sounds/emp_pulse.wav")

	# Lightweight expanding cyan EMP ring VFX
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.94, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.94, 1.0, 1.0)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.mesh = torus
	ring.material_override = mat
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.5, 0.0)
	var tw := ring.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(6.5, 1.0, 6.5), 0.32)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32)
	tw.chain().tween_callback(ring.queue_free)

	var stun_dur := 4.0 + GameState.progression.get_emp_duration_bonus()
	for g in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(g) and g is Node3D and (g as Node3D).global_position.distance_to(global_position) <= 6.5:
			if g.has_method("stun"):
				g.stun(stun_dur)

	for cam in get_tree().get_nodes_in_group("security_cameras"):
		if is_instance_valid(cam) and cam is Node3D and (cam as Node3D).global_position.distance_to(global_position) <= 8.0:
			if cam.has_method("disable_camera"):
				cam.disable_camera()
	return true


func use_threat_scanner() -> bool:
	if scanner_charges <= 0 or _scanner_cooldown > 0.0:
		return false
	scanner_charges -= 1
	_scanner_cooldown = 8.0
	var count := 0
	for g in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(g) and g is Node3D and (g as Node3D).global_position.distance_to(global_position) <= 18.0:
			count += 1
	GameState.set_interaction_prompt("THREAT SCANNER: %d HOSTILES WITHIN 18M" % count, true)
	return true


func use_stealth_cloak() -> bool:
	if cloak_charges <= 0 or _cloak_cooldown > 0.0 or is_cloaked:
		return false
	cloak_charges -= 1
	is_cloaked = true
	_cloak_timer = 4.5
	_cloak_cooldown = 12.0
	return true


func play_takedown_pose(target_pos: Vector3, duration: float) -> void:
	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.01:
		visual_root.rotation.y = atan2(dir.x, dir.z)
	if right_arm != null and left_arm != null:
		var tw := create_tween()
		tw.tween_property(right_arm, "rotation_degrees:x", -75.0, duration * 0.4)
		tw.parallel().tween_property(left_arm, "rotation_degrees:x", -60.0, duration * 0.4)
		tw.tween_property(right_arm, "rotation_degrees:x", 0.0, duration * 0.6)
		tw.parallel().tween_property(left_arm, "rotation_degrees:x", 0.0, duration * 0.6)


func _setup_animations() -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	add_child(_anim_player)
	var lib := AnimationLibrary.new()

	var idle := Animation.new()
	idle.length = 1.6
	idle.loop_mode = Animation.LOOP_LINEAR
	var t_hips := idle.add_track(Animation.TYPE_VALUE)
	idle.track_set_path(t_hips, "VisualRoot/Hips:position:y")
	idle.track_insert_key(t_hips, 0.0, 0.88)
	idle.track_insert_key(t_hips, 0.8, 0.895)
	idle.track_insert_key(t_hips, 1.6, 0.88)
	lib.add_animation("idle", idle)

	var jump_anim := Animation.new()
	jump_anim.length = 0.4
	var tj := jump_anim.add_track(Animation.TYPE_VALUE)
	jump_anim.track_set_path(tj, "VisualRoot/Hips:position:y")
	jump_anim.track_insert_key(tj, 0.0, 0.88)
	jump_anim.track_insert_key(tj, 0.2, 0.94)
	jump_anim.track_insert_key(tj, 0.4, 0.88)
	lib.add_animation("jump", jump_anim)

	_anim_player.add_animation_library("", lib)
	_anim_player.play("idle", 0.15)


func _animate_character(delta: float) -> void:
	if left_leg == null or right_leg == null:
		return
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.25 and is_on_floor():
		_anim_time += delta * (7.0 + horiz_speed * 1.4)
		var swing := sin(_anim_time) * clampf(horiz_speed / sprint_speed, 0.28, 1.0) * 0.65
		left_leg.rotation.x = swing
		right_leg.rotation.x = -swing
		left_arm.rotation.x = -swing * 0.75
		right_arm.rotation.x = swing * 0.75
	else:
		_anim_time += delta * 2.2
		left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, 10.0 * delta)
		right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, 10.0 * delta)
		left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, 10.0 * delta)
		right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.0, 10.0 * delta)
		if hips_node != null:
			hips_node.position.y = 0.88 + sin(_anim_time) * 0.012


func set_in_cover(in_cover: bool) -> void:
	is_in_cover_zone = in_cover
