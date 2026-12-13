class_name ChallengeMode
extends RefCounted
## Optional replay challenge modes for PHANTOM PROTOCOL.

const MODES := ["NONE", "GHOST_RUN", "NO_TRACE", "TIME_ATTACK", "HARDCORE"]

const DESCRIPTIONS := {
	"NONE": "Standard Campaign Rules",
	"GHOST_RUN": "0 confirmed detections, 0 takedowns",
	"NO_TRACE": "0 takedowns, 0 alarms",
	"TIME_ATTACK": "Complete mission within 120 seconds",
	"HARDCORE": "Nightmare difficulty, 0 deaths",
}


static func evaluate(mode: String, stats: Dictionary) -> bool:
	match mode:
		"GHOST_RUN":
			return int(stats.get("confirmed_detections", 0)) == 0 and int(stats.get("takedowns", 0)) == 0
		"NO_TRACE":
			return int(stats.get("takedowns", 0)) == 0 and int(stats.get("alarms_triggered", 0)) == 0
		"TIME_ATTACK":
			return float(stats.get("elapsed_time", 999.0)) <= 120.0
		"HARDCORE":
			return int(stats.get("deaths", 0)) == 0
		_:
			return false
