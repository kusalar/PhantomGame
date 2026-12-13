class_name GadgetLoadout
extends RefCounted
## Manages PHANTOM's 3 tactical equipment slots (primary, secondary, support).

const DataScript = preload("res://scripts/player/gadget_data.gd")

var primary: String = "SOUND_DECOY"
var secondary: String = "EMP_PULSE"
var support: String = "HACKING_TOOLKIT"


func reset() -> void:
	primary = "SOUND_DECOY"
	secondary = "EMP_PULSE"
	support = "HACKING_TOOLKIT"


func equip_slot(slot_name: String, gadget_id: String, campaign: Variant) -> bool:
	if not DataScript.is_unlocked(gadget_id, campaign):
		return false
	# Prevent duplicate equipment across slots
	if slot_name != "primary" and primary == gadget_id:
		return false
	if slot_name != "secondary" and secondary == gadget_id:
		return false
	if slot_name != "support" and support == gadget_id:
		return false

	match slot_name:
		"primary":
			primary = gadget_id
			return true
		"secondary":
			secondary = gadget_id
			return true
		"support":
			support = gadget_id
			return true
	return false


func is_equipped(gadget_id: String) -> bool:
	return primary == gadget_id or secondary == gadget_id or support == gadget_id


func to_dict() -> Dictionary:
	return {
		"primary": primary,
		"secondary": secondary,
		"support": support,
	}


func from_dict(data: Variant) -> void:
	reset()
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	primary = str(d.get("primary", primary))
	secondary = str(d.get("secondary", secondary))
	support = str(d.get("support", support))
