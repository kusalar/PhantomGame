extends Control
## Tactical Gadget Loadout UI allowing players to inspect and equip gadgets into 3 slots.

const DataScript = preload("res://scripts/player/gadget_data.gd")

@onready var slots_label: Label = %SlotsLabel
@onready var gadget_list: VBoxContainer = %GadgetList
@onready var status_label: Label = %LoadoutStatusLabel

var _active_slot: String = "primary"


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_ui()


func _refresh_ui() -> void:
	var lo := GameState.gadget_loadout
	slots_label.text = "ACTIVE TARGET SLOT: %s\nPRIMARY: %s  |  SECONDARY: %s  |  SUPPORT: %s" % [
		_active_slot.to_upper(), lo.primary, lo.secondary, lo.support
	]

	for child in gadget_list.get_children():
		child.queue_free()

	for gid in DataScript.GADGET_IDS:
		var g: Dictionary = DataScript.get_gadget(gid)
		var unlocked := DataScript.is_unlocked(gid, GameState.campaign)
		var btn := Button.new()
		var equipped_tag := " [EQUIPPED]" if lo.is_equipped(gid) else ""
		var lock_tag := "" if unlocked else " [LOCKED]"
		btn.text = "%s — Charges: %d | CD: %.0fs%s%s\n%s" % [
			g["name"], int(g["charges"]), float(g["cooldown"]), equipped_tag, lock_tag, g["desc"]
		]
		btn.disabled = not unlocked
		btn.pressed.connect(_on_gadget_pressed.bind(gid))
		gadget_list.add_child(btn)


func _on_slot_selected(slot_name: String) -> void:
	_active_slot = slot_name
	_refresh_ui()


func _on_gadget_pressed(gadget_id: String) -> void:
	if GameState.gadget_loadout.equip_slot(_active_slot, gadget_id, GameState.campaign):
		status_label.text = "EQUIPPED %s TO %s SLOT." % [gadget_id, _active_slot.to_upper()]
	else:
		status_label.text = "CANNOT EQUIP %s (LOCKED OR ALREADY IN ANOTHER SLOT)." % gadget_id
	_refresh_ui()


func _on_apply_pressed() -> void:
	GameState.campaign.save_campaign()
	status_label.text = "LOADOUT SAVED TO CAMPAIGN PROFILE."


func _on_reset_pressed() -> void:
	GameState.gadget_loadout.reset()
	status_label.text = "LOADOUT RESET TO DEFAULTS."
	_refresh_ui()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
