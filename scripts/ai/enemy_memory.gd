class_name EnemyMemory
extends Node
## Stores tactical memory for an enemy AI:
## last known player position, noise positions, hiding spots, investigation history, and elapsed time.

const MAX_INVESTIGATION_HISTORY := 6
const MEMORY_DECAY_SECONDS := 25.0

var last_known_player_pos: Vector3 = Vector3.ZERO
var has_last_known_player_pos: bool = false

var last_noise_pos: Vector3 = Vector3.ZERO
var has_last_noise_pos: bool = false

var last_known_hiding_pos: Vector3 = Vector3.ZERO
var has_last_known_hiding_pos: bool = false

var previous_investigation_positions: Array[Vector3] = []
var time_since_last_detection: float = 999.0
var evidence_records: Array[Dictionary] = []

# Key: quantized Vector3i -> { "pos": Vector3, "count": int }
var _hiding_spot_usage: Dictionary = {}


func _process(delta: float) -> void:
	time_since_last_detection += delta
	for i in range(evidence_records.size() - 1, -1, -1):
		evidence_records[i]["age"] = float(evidence_records[i]["age"]) + delta
		if float(evidence_records[i]["age"]) > MEMORY_DECAY_SECONDS:
			evidence_records.remove_at(i)


func record_evidence(evidence_type: String, pos: Vector3, priority: int = 1) -> void:
	evidence_records.append({"type": evidence_type, "pos": pos, "age": 0.0, "priority": priority})
	if evidence_records.size() > 10:
		evidence_records.pop_front()


func has_confirmed_sighting() -> bool:
	return has_last_known_player_pos and time_since_last_detection < 8.0


func record_player_sighting(pos: Vector3, player_in_cover: bool = false) -> void:
	last_known_player_pos = pos
	has_last_known_player_pos = true
	time_since_last_detection = 0.0
	if player_in_cover:
		record_hiding_location(pos)


func record_noise(pos: Vector3) -> void:
	last_noise_pos = pos
	has_last_noise_pos = true


func record_hiding_location(pos: Vector3) -> void:
	last_known_hiding_pos = pos
	has_last_known_hiding_pos = true
	var key := _quantize_pos(pos)
	if _hiding_spot_usage.has(key):
		_hiding_spot_usage[key]["count"] += 1
		_hiding_spot_usage[key]["pos"] = pos
	else:
		_hiding_spot_usage[key] = {"pos": pos, "count": 1}


func record_investigation_point(pos: Vector3) -> void:
	for existing in previous_investigation_positions:
		if existing.distance_to(pos) < 1.2:
			return
	previous_investigation_positions.push_back(pos)
	if previous_investigation_positions.size() > MAX_INVESTIGATION_HISTORY:
		previous_investigation_positions.pop_front()


func get_hiding_search_probability(pos: Vector3) -> float:
	var key := _quantize_pos(pos)
	if not _hiding_spot_usage.has(key):
		return 0.25
	var count: int = int(_hiding_spot_usage[key]["count"])
	return clampf(0.25 + float(count - 1) * 0.35, 0.25, 0.95)


func get_repeated_hiding_spots_near(origin: Vector3, max_distance: float) -> Array[Vector3]:
	var results: Array[Vector3] = []
	for entry in _hiding_spot_usage.values():
		var spot_pos: Vector3 = entry["pos"]
		var count: int = int(entry["count"])
		if spot_pos.distance_to(origin) <= max_distance and count >= 2:
			results.append(spot_pos)
	return results


func get_search_points(origin: Vector3, radius: float = 3.5) -> Array[Vector3]:
	var points: Array[Vector3] = []
	# Prioritize any repeatedly used hiding spots near the search origin
	var repeated := get_repeated_hiding_spots_near(origin, radius * 2.5)
	for spot in repeated:
		points.append(spot)

	if has_last_known_hiding_pos and last_known_hiding_pos.distance_to(origin) <= radius * 2.0:
		if not points.has(last_known_hiding_pos):
			points.append(last_known_hiding_pos)

	# Add local sweep offsets around the last known position
	var offsets: Array[Vector3] = [
		Vector3(radius * 0.7, 0.0, 0.0),
		Vector3(-radius * 0.7, 0.0, 0.0),
		Vector3(0.0, 0.0, radius * 0.7),
		Vector3(0.0, 0.0, -radius * 0.7),
	]
	for off in offsets:
		points.append(origin + off)

	return points


func clear_active_targets() -> void:
	has_last_known_player_pos = false
	has_last_noise_pos = false


func _quantize_pos(pos: Vector3) -> Vector3i:
	return Vector3i(roundi(pos.x / 2.0), roundi(pos.y), roundi(pos.z / 2.0))
