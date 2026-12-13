class_name GadgetData
extends RefCounted
## Defines the 5 tactical gadgets for PHANTOM PROTOCOL.

const GADGET_IDS := ["SOUND_DECOY", "EMP_PULSE", "HACKING_TOOLKIT", "THREAT_SCANNER", "STEALTH_CLOAK"]

const GADGETS := {
	"SOUND_DECOY": {
		"id": "SOUND_DECOY",
		"name": "SOUND DECOY [Q]",
		"desc": "Throwable acoustic emitter that lures guards to its landing point.",
		"charges": 3,
		"cooldown": 2.0,
		"default_unlocked": true,
	},
	"EMP_PULSE": {
		"id": "EMP_PULSE",
		"name": "EMP PULSE [F]",
		"desc": "Discharges an electromagnetic wave, stunning guards and disabling cameras.",
		"charges": 2,
		"cooldown": 4.0,
		"default_unlocked": true,
	},
	"HACKING_TOOLKIT": {
		"id": "HACKING_TOOLKIT",
		"name": "HACKING TOOLKIT [PASSIVE]",
		"desc": "Adds +5s to circuit-routing breach timers when equipped.",
		"charges": 2,
		"cooldown": 0.0,
		"default_unlocked": true,
	},
	"THREAT_SCANNER": {
		"id": "THREAT_SCANNER",
		"name": "THREAT SCANNER [R]",
		"desc": "Reveals nearby guards & cameras within 18m on the HUD for 5s.",
		"charges": 2,
		"cooldown": 8.0,
		"default_unlocked": false,
	},
	"STEALTH_CLOAK": {
		"id": "STEALTH_CLOAK",
		"name": "STEALTH CLOAK [G]",
		"desc": "Active optical camouflage reducing enemy detection by 55% for 4.5s.",
		"charges": 2,
		"cooldown": 12.0,
		"default_unlocked": false,
	},
}


static func get_gadget(gadget_id: String) -> Dictionary:
	return GADGETS.get(gadget_id, {})


static func is_unlocked(gadget_id: String, campaign: Variant) -> bool:
	var g := get_gadget(gadget_id)
	if g.is_empty():
		return false
	if bool(g.get("default_unlocked", false)):
		return true
	if campaign == null:
		return false
	if gadget_id == "THREAT_SCANNER":
		var m1 = campaign.get_mission("ghost_in_the_grid")
		return (m1 != null and m1.completed) or campaign.story_flags.has_flag("data_core_stolen")
	if gadget_id == "STEALTH_CLOAK":
		var m2 = campaign.get_mission("dead_signal")
		return (m2 != null and m2.completed) or campaign.story_flags.has_flag("escaped_facility")
	return false
