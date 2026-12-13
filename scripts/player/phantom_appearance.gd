class_name PhantomAppearance
extends RefCounted
## Manages PHANTOM suit presets, helmet/visor/armor/equipment customization, and cosmetic unlocks.

const PRESETS := {
	"PHANTOM_STANDARD": {
		"name": "PHANTOM STANDARD",
		"suit_color": Color(0.08, 0.1, 0.14, 1.0),
		"armor_color": Color(0.14, 0.19, 0.27, 1.0),
		"visor_color": Color(0.0, 0.94, 1.0, 1.0),
		"accent_color": Color(0.95, 0.35, 0.12, 1.0),
		"helmet": "STANDARD",
		"equipment": "STANDARD",
	},
	"GHOST_OPERATIVE": {
		"name": "GHOST OPERATIVE",
		"suit_color": Color(0.1, 0.1, 0.13, 1.0),
		"armor_color": Color(0.18, 0.16, 0.24, 1.0),
		"visor_color": Color(0.7, 0.3, 1.0, 1.0),
		"accent_color": Color(0.62, 0.28, 0.95, 1.0),
		"helmet": "RECON",
		"equipment": "STEALTH_RIG",
	},
	"NEXUS_INFILTRATOR": {
		"name": "NEXUS INFILTRATOR",
		"suit_color": Color(0.09, 0.08, 0.1, 1.0),
		"armor_color": Color(0.2, 0.12, 0.14, 1.0),
		"visor_color": Color(1.0, 0.16, 0.26, 1.0),
		"accent_color": Color(1.0, 0.2, 0.28, 1.0),
		"helmet": "INFILTRATOR",
		"equipment": "TACTICAL_PACK",
	},
}

const VISOR_COLORS := {
	"CYAN": Color(0.0, 0.94, 1.0, 1.0),
	"VIOLET": Color(0.7, 0.3, 1.0, 1.0),
	"RED": Color(1.0, 0.16, 0.26, 1.0),
	"EMERALD": Color(0.15, 0.96, 0.55, 1.0),
}

const ARMOR_COLORS := {
	"GRAPHITE": Color(0.14, 0.19, 0.27, 1.0),
	"CHARCOAL": Color(0.16, 0.16, 0.19, 1.0),
	"OBSIDIAN": Color(0.07, 0.08, 0.11, 1.0),
	"CRIMSON_SLATE": Color(0.22, 0.12, 0.15, 1.0),
}


static func get_default_config() -> Dictionary:
	return {
		"preset": "PHANTOM_STANDARD",
		"helmet": "STANDARD",
		"visor_color": "CYAN",
		"armor_color": "GRAPHITE",
		"equipment": "STANDARD",
	}


static func is_preset_unlocked(preset_id: String, campaign: Variant) -> bool:
	if preset_id == "PHANTOM_STANDARD":
		return true
	if campaign == null:
		return false
	if preset_id == "GHOST_OPERATIVE":
		var m1 = campaign.get_mission("ghost_in_the_grid")
		return (m1 != null and m1.completed) or campaign.story_flags.has_flag("data_core_stolen")
	if preset_id == "NEXUS_INFILTRATOR":
		var m2 = campaign.get_mission("dead_signal")
		return (m2 != null and m2.completed) or campaign.story_flags.has_flag("m2_aegis_log") or campaign.story_flags.has_flag("m3_truth_discovered")
	return false


static func apply_to_player(player_root: Node3D, config: Dictionary) -> void:
	if player_root == null:
		return
	var preset_id := str(config.get("preset", "PHANTOM_STANDARD"))
	var preset: Dictionary = PRESETS.get(preset_id, PRESETS["PHANTOM_STANDARD"])

	var suit_col: Color = preset["suit_color"]
	var armor_col: Color = ARMOR_COLORS.get(str(config.get("armor_color", "GRAPHITE")), preset["armor_color"])
	var visor_col: Color = VISOR_COLORS.get(str(config.get("visor_color", "CYAN")), preset["visor_color"])
	var accent_col: Color = preset["accent_color"]

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = suit_col
	suit_mat.roughness = 0.65

	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = armor_col
	armor_mat.metallic = 0.55
	armor_mat.roughness = 0.36

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = visor_col
	visor_mat.emission_enabled = true
	visor_mat.emission = visor_col
	visor_mat.emission_energy_multiplier = 2.4

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = accent_col
	accent_mat.emission_enabled = true
	accent_mat.emission = accent_col
	accent_mat.emission_energy_multiplier = 1.2

	for path in ["VisualRoot/Hips/PelvisMesh", "VisualRoot/Hips/Torso/TorsoMesh"]:
		var m := player_root.get_node_or_null(path) as MeshInstance3D
		if m != null:
			m.material_override = suit_mat

	for path in [
		"VisualRoot/Hips/Torso/ChestArmor",
		"VisualRoot/Hips/Torso/LeftArmPivot/ShoulderPad",
		"VisualRoot/Hips/Torso/RightArmPivot/ShoulderPad",
		"VisualRoot/Hips/LeftLegPivot/Boot",
		"VisualRoot/Hips/RightLegPivot/Boot",
	]:
		var m := player_root.get_node_or_null(path) as MeshInstance3D
		if m != null:
			m.material_override = armor_mat

	for path in ["VisualRoot/Hips/Torso/HeadPivot/VisorMesh", "VisualRoot/Hips/Torso/SpineStrip"]:
		var m := player_root.get_node_or_null(path) as MeshInstance3D
		if m != null:
			m.material_override = visor_mat

	var pouch := player_root.get_node_or_null("VisualRoot/Hips/AccentPouchL") as MeshInstance3D
	if pouch != null:
		pouch.material_override = accent_mat
		var equip := str(config.get("equipment", "STANDARD"))
		pouch.visible = (equip != "STEALTH_RIG")
		pouch.scale = Vector3(1.3, 1.3, 1.3) if equip == "TACTICAL_PACK" else Vector3.ONE
