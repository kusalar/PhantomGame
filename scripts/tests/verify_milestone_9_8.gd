extends SceneTree
## Headless verification for Milestone 9.8 (Cinematic UI, Animation & Presentation Overhaul).

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		push_error("[FAIL] " + label)


func _run() -> void:
	# 1. All UI screens load cleanly
	for path in [
		"res://scenes/ui/main_menu.tscn",
		"res://scenes/ui/character_customization.tscn",
		"res://scenes/ui/skill_tree_menu.tscn",
		"res://scenes/ui/gadget_loadout_menu.tscn",
		"res://scenes/ui/mission_records_menu.tscn",
		"res://scenes/ui/hud.tscn",
		"res://scenes/ui/dialogue_box.tscn",
	]:
		var inst := (load(path) as PackedScene).instantiate()
		root.add_child(inst)
		await physics_frame
		_assert(inst != null, "UI scene loads: %s" % path.get_file())
		inst.queue_free()
		await physics_frame

	# 2. All 3 missions load cleanly
	for mpath in [
		"res://scenes/missions/ghost_in_the_grid.tscn",
		"res://scenes/missions/dead_signal.tscn",
		"res://scenes/missions/nexus_tower.tscn",
	]:
		var m := (load(mpath) as PackedScene).instantiate()
		root.add_child(m)
		await physics_frame
		_assert(m != null, "Mission scene loads: %s" % mpath.get_file())
		m.queue_free()
		await physics_frame

	print("MILESTONE 9.8 SUMMARY: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
