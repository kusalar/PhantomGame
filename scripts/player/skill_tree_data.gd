class_name SkillTreeData
extends RefCounted
## Defines the 4 skill branches (16 skills) for PHANTOM's progression system.

const BRANCHES := ["GHOST", "HACKER", "TACTICAL", "SURVIVAL"]

const SKILLS := [
	# GHOST — STEALTH
	{"id": "silent_steps", "branch": "GHOST", "name": "SILENT STEPS", "desc": "Reduces movement noise radius by 15%.", "cost": 1, "requires": "", "max_level": 1},
	{"id": "shadow_movement", "branch": "GHOST", "name": "SHADOW MOVEMENT", "desc": "Increases crouch speed by 0.5 m/s.", "cost": 1, "requires": "silent_steps", "max_level": 1},
	{"id": "ghost_presence", "branch": "GHOST", "name": "GHOST PRESENCE", "desc": "Reduces enemy detection buildup by 15%.", "cost": 1, "requires": "shadow_movement", "max_level": 1},
	{"id": "master_infiltrator", "branch": "GHOST", "name": "MASTER INFILTRATOR", "desc": "Further reduces noise & detection by 10%.", "cost": 2, "requires": "ghost_presence", "max_level": 1},

	# HACKER — TECHNOLOGY
	{"id": "quick_hack", "branch": "HACKER", "name": "QUICK HACK", "desc": "Adds +6s to hacking puzzle timers.", "cost": 1, "requires": "", "max_level": 1},
	{"id": "pattern_recognition", "branch": "HACKER", "name": "PATTERN RECOGNITION", "desc": "Adds +4s extra hacking analysis time.", "cost": 1, "requires": "quick_hack", "max_level": 1},
	{"id": "system_override", "branch": "HACKER", "name": "SYSTEM OVERRIDE", "desc": "Reduces terminal breach difficulty pressure.", "cost": 1, "requires": "pattern_recognition", "max_level": 1},
	{"id": "neural_interface", "branch": "HACKER", "name": "NEURAL INTERFACE", "desc": "Grants +8s total hacking buffer.", "cost": 2, "requires": "system_override", "max_level": 1},

	# TACTICAL — GADGETS
	{"id": "extended_emp", "branch": "TACTICAL", "name": "EXTENDED EMP", "desc": "Increases EMP stun duration by +1.5s.", "cost": 1, "requires": "", "max_level": 1},
	{"id": "distraction_expert", "branch": "TACTICAL", "name": "DISTRACTION EXPERT", "desc": "Increases decoy noise radius by +2.5m.", "cost": 1, "requires": "extended_emp", "max_level": 1},
	{"id": "equipment_capacity", "branch": "TACTICAL", "name": "EQUIPMENT CAPACITY", "desc": "+1 Decoy and +1 EMP charge per mission.", "cost": 1, "requires": "distraction_expert", "max_level": 1},
	{"id": "tactical_mastery", "branch": "TACTICAL", "name": "TACTICAL MASTERY", "desc": "+1.0s EMP stun & +1.5m decoy range.", "cost": 2, "requires": "equipment_capacity", "max_level": 1},

	# SURVIVAL — DEFENSE
	{"id": "reinforced_suit", "branch": "SURVIVAL", "name": "REINFORCED SUIT", "desc": "Reduces incoming damage by 15%.", "cost": 1, "requires": "", "max_level": 1},
	{"id": "recovery_protocol", "branch": "SURVIVAL", "name": "RECOVERY PROTOCOL", "desc": "Extends invulnerability window by +0.25s.", "cost": 1, "requires": "reinforced_suit", "max_level": 1},
	{"id": "emergency_response", "branch": "SURVIVAL", "name": "EMERGENCY RESPONSE", "desc": "Further reduces incoming damage by 10%.", "cost": 1, "requires": "recovery_protocol", "max_level": 1},
	{"id": "last_stand", "branch": "SURVIVAL", "name": "LAST STAND", "desc": "Once per mission, survive lethal hit at 15 HP.", "cost": 2, "requires": "emergency_response", "max_level": 1},
]


static func get_skill(skill_id: String) -> Dictionary:
	for s in SKILLS:
		if s["id"] == skill_id:
			return s
	return {}


static func get_branch_skills(branch_name: String) -> Array:
	var out: Array = []
	for s in SKILLS:
		if s["branch"] == branch_name:
			out.append(s)
	return out
