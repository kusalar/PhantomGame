class_name CivilianNPC
extends CharacterBody3D
## Lightweight civilian NPC for NEXUS research & corporate environments.
## Supports idle, waypoint walking, alarm/noise fleeing, hiding, and contextual dialogue.

enum NPCState { IDLE, WALK, WORK, FLEE, HIDE }

@export var npc_name: String = "NEXUS TECHNICIAN"
@export_multiline var dialogue_line: String = "Security just changed shifts. The maintenance corridor is still accessible."
@export var walk_speed: float = 1.8
@export var flee_speed: float = 4.2
@export var safe_hide_pos: Vector3 = Vector3.ZERO

var current_state: NPCState = NPCState.IDLE
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _spoken_to: bool = false


func _ready() -> void:
	add_to_group("civilians")
	var torso := get_node_or_null("VisualRoot/Torso") as MeshInstance3D
	if torso != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.82, 0.86, 0.9, 1.0) if npc_name.contains("RESEARCHER") else Color(0.2, 0.26, 0.35, 1.0)
		mat.roughness = 0.7
		torso.material_override = mat
	if GameState.has_signal("alarm_changed"):
		GameState.alarm_changed.connect(_on_alarm_changed)
	if GameState.has_signal("noise_emitted"):
		GameState.noise_emitted.connect(_on_noise_emitted)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if current_state == NPCState.FLEE and safe_hide_pos != Vector3.ZERO:
		var to_safe := Vector3(safe_hide_pos.x - global_position.x, 0.0, safe_hide_pos.z - global_position.z)
		if to_safe.length() > 0.8:
			var dir := to_safe.normalized()
			velocity.x = dir.x * flee_speed
			velocity.z = dir.z * flee_speed
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			current_state = NPCState.HIDE
	else:
		velocity.x = lerpf(velocity.x, 0.0, 8.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 8.0 * delta)

	var vis := get_node_or_null("VisualRoot") as Node3D
	if vis != null:
		vis.scale.y = lerpf(vis.scale.y, 0.72 if current_state == NPCState.HIDE else 1.0, 8.0 * delta)

	move_and_slide()


func can_interact() -> bool:
	return current_state not in [NPCState.FLEE, NPCState.HIDE]


func get_interaction_prompt() -> String:
	return "[E] TALK TO %s" % npc_name if can_interact() else ""


func interact(_player: Node) -> void:
	if not can_interact():
		return
	_spoken_to = true
	var cin := get_tree().get_first_node_in_group("cinematic_manager")
	if cin != null and cin.has_method("get_dialogue_manager") and DisplayServer.get_name() != "headless":
		var dlg = cin.get_dialogue_manager()
		if dlg != null:
			dlg.play_sequence([{"speaker": npc_name, "text": dialogue_line}], true)


func _on_alarm_changed(active: bool, _reason: String) -> void:
	if active:
		current_state = NPCState.FLEE


func _on_noise_emitted(origin: Vector3, radius: float, intensity: float, _source: Node3D) -> void:
	if intensity >= 0.85 and global_position.distance_to(origin) <= radius:
		current_state = NPCState.FLEE
