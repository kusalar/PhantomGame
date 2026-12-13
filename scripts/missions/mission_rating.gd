class_name MissionRating
extends RefCounted
## Transparent mission scoring and S/A/B/C/D ranking system.

const RANK_TITLES := {
	"S": "PERFECT GHOST",
	"A": "ELITE OPERATIVE",
	"B": "PROFESSIONAL",
	"C": "SURVIVOR",
	"D": "COMPROMISED",
}


static func calculate_score(stats: Dictionary) -> int:
	var score := 1000
	var detections := int(stats.get("confirmed_detections", 0))
	var alarms := int(stats.get("alarms_triggered", 0))
	var deaths := int(stats.get("deaths", 0))
	var dmg := float(stats.get("damage_received", 0.0))
	var opt_done := int(stats.get("optional_completed", 0))
	var intel := int(stats.get("intel_collected", 0))
	var elapsed := float(stats.get("elapsed_time", 120.0))

	if alarms == 0:
		score += 500
	if detections == 0:
		score += 500
	score += opt_done * 200
	score += intel * 150
	score += maxi(0, 300 - int(elapsed))

	score -= detections * 250
	score -= alarms * 300
	score -= deaths * 300
	score -= int(dmg / 10.0) * 5
	return maxi(0, score)


static func get_rank(score: int) -> String:
	if score >= 2100: return "S"
	if score >= 1650: return "A"
	if score >= 1200: return "B"
	if score >= 750: return "C"
	return "D"


static func get_rank_title(rank: String) -> String:
	return str(RANK_TITLES.get(rank, "SURVIVOR"))


static func rank_value(rank: String) -> int:
	match rank:
		"S": return 5
		"A": return 4
		"B": return 3
		"C": return 2
		"D": return 1
		_: return 0
