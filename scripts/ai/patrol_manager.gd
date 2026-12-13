class_name PatrolManager
extends Node
## Manages patrol waypoints, waypoint dwell timers, and return-to-patrol recovery.

@export var patrol_route_path: NodePath
@export var waypoint_wait_time: float = 1.6
@export var arrival_threshold: float = 0.65

var _waypoints: Array[Vector3] = []
var _current_index: int = 0
var _wait_timer: float = 0.0
var _is_waiting: bool = false


func _ready() -> void:
	refresh_waypoints()


func refresh_waypoints() -> void:
	_waypoints.clear()
	if not patrol_route_path.is_empty():
		var route_node := get_node_or_null(patrol_route_path)
		if route_node != null:
			for child in route_node.get_children():
				if child is Node3D:
					_waypoints.append((child as Node3D).global_position)

	# Fallback to parent spawn position if no route is configured
	if _waypoints.is_empty() and get_parent() is Node3D:
		_waypoints.append((get_parent() as Node3D).global_position)


func has_waypoints() -> bool:
	return not _waypoints.is_empty()


func get_current_waypoint() -> Vector3:
	if _waypoints.is_empty():
		return Vector3.ZERO
	return _waypoints[_current_index]


func is_waiting() -> bool:
	return _is_waiting


func update_patrol(current_pos: Vector3, delta: float) -> void:
	if _waypoints.size() <= 1:
		_is_waiting = true
		return

	if _is_waiting:
		_wait_timer -= delta
		if _wait_timer <= 0.0:
			_is_waiting = false
			_current_index = (_current_index + 1) % _waypoints.size()
		return

	var target := _waypoints[_current_index]
	var flat_dist := Vector2(current_pos.x - target.x, current_pos.z - target.z).length()
	if flat_dist <= arrival_threshold:
		_is_waiting = true
		_wait_timer = waypoint_wait_time


func select_closest_waypoint(current_pos: Vector3) -> Vector3:
	if _waypoints.is_empty():
		return current_pos
	var best_idx := 0
	var best_dist := INF
	for i in range(_waypoints.size()):
		var d := current_pos.distance_squared_to(_waypoints[i])
		if d < best_dist:
			best_dist = d
			best_idx = i
	_current_index = best_idx
	_is_waiting = false
	return _waypoints[_current_index]
