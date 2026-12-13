class_name CampaignSaveManager
extends RefCounted
## Versioned persistent campaign save manager with safe migration from Phase 1-3 saves.

const CAMPAIGN_SAVE_PATH := "user://phantom_campaign.cfg"
const LEGACY_SAVE_PATH := "user://phantom_save.cfg"
const CURRENT_SAVE_VERSION := 2


static func has_campaign_save(path: String = CAMPAIGN_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


static func save_campaign(campaign_dict: Dictionary, path: String = CAMPAIGN_SAVE_PATH) -> int:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", CURRENT_SAVE_VERSION)
	cfg.set_value("campaign", "current_mission_id", str(campaign_dict.get("current_mission_id", "ghost_in_the_grid")))
	cfg.set_value("campaign", "campaign_completed", bool(campaign_dict.get("campaign_completed", false)))
	cfg.set_value("campaign", "ending_reached", str(campaign_dict.get("ending_reached", "")))
	cfg.set_value("story", "data", campaign_dict.get("story", {}))
	cfg.set_value("missions", "data", campaign_dict.get("missions", {}))
	cfg.set_value("appearance", "data", campaign_dict.get("appearance", {}))
	cfg.set_value("progression", "data", campaign_dict.get("progression", {}))
	cfg.set_value("loadout", "data", campaign_dict.get("loadout", {}))
	cfg.set_value("records", "data", campaign_dict.get("records", {}))
	return cfg.save(path)


static func load_campaign(path: String = CAMPAIGN_SAVE_PATH, legacy_path: String = LEGACY_SAVE_PATH) -> Dictionary:
	if FileAccess.file_exists(path):
		var cfg := ConfigFile.new()
		var err := cfg.load(path)
		if err != OK or not cfg.has_section("campaign"):
			return {"valid": false, "migrated": false}

		var ver := int(cfg.get_value("meta", "version", 1))
		var result := {
			"valid": true,
			"migrated": ver < CURRENT_SAVE_VERSION,
			"version": ver,
			"current_mission_id": str(cfg.get_value("campaign", "current_mission_id", "ghost_in_the_grid")),
			"campaign_completed": bool(cfg.get_value("campaign", "campaign_completed", false)),
			"ending_reached": str(cfg.get_value("campaign", "ending_reached", "")),
			"story": cfg.get_value("story", "data", {}),
			"missions": cfg.get_value("missions", "data", {}),
			"appearance": cfg.get_value("appearance", "data", {}),
			"progression": cfg.get_value("progression", "data", {}),
			"loadout": cfg.get_value("loadout", "data", {}),
			"records": cfg.get_value("records", "data", {}),
		}
		return result

	# Safe non-destructive migration from Phase 1-3 save if present
	if FileAccess.file_exists(legacy_path):
		var leg := ConfigFile.new()
		if leg.load(legacy_path) == OK:
			var m1_done := bool(leg.get_value("mission", "mission_complete", false))
			var m1_rank := str(leg.get_value("mission", "mission_rank", "GHOST" if m1_done else ""))
			var m1_time := float(leg.get_value("mission", "mission_elapsed_time", 0.0))
			return {
				"valid": true,
				"migrated": true,
				"version": 1,
				"current_mission_id": "dead_signal" if m1_done else "ghost_in_the_grid",
				"campaign_completed": false,
				"ending_reached": "",
				"story": {"flags": {"data_core_stolen": m1_done}, "decisions": {}},
				"missions": {
					"ghost_in_the_grid": {
						"unlocked": true,
						"completed": m1_done,
						"outcome": m1_rank,
						"completion_time": m1_time,
					},
					"dead_signal": {
						"unlocked": m1_done,
						"completed": false,
					},
				},
			}

	return {"valid": false, "migrated": false}
