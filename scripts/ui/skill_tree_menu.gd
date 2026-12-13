extends Control
## Skill Tree UI displaying 4 branches, XP/level progress, skill points, and purchase controls.

const DataScript = preload("res://scripts/player/skill_tree_data.gd")

@onready var level_label: Label = %LevelLabel
@onready var points_label: Label = %PointsLabel
@onready var xp_bar: ProgressBar = %XPBar
@onready var branches_row: HBoxContainer = %BranchesRow
@onready var detail_label: Label = %SkillDetailLabel


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild_tree()


func _rebuild_tree() -> void:
	var prog := GameState.progression
	level_label.text = "LEVEL %d" % prog.level
	points_label.text = "SKILL POINTS: %d" % prog.skill_points
	xp_bar.max_value = prog.get_xp_for_next_level()
	xp_bar.value = prog.total_xp

	for child in branches_row.get_children():
		child.queue_free()

	for branch_name in DataScript.BRANCHES:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 10)

		var header := Label.new()
		header.text = branch_name
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_theme_color_override("font_color", Color(0.0, 0.94, 1.0, 1.0))
		col.add_child(header)

		for sk in DataScript.get_branch_skills(branch_name):
			var sid := str(sk["id"])
			var btn := Button.new()
			var owned := prog.has_skill(sid)
			var can_buy := prog.can_purchase(sid)
			if owned:
				btn.text = "%s [OWNED]" % sk["name"]
				btn.disabled = true
			elif can_buy:
				btn.text = "%s (%d PT)" % [sk["name"], int(sk["cost"])]
			else:
				btn.text = "%s [LOCKED - %d PT]" % [sk["name"], int(sk["cost"])]
				btn.disabled = true
			btn.pressed.connect(_on_skill_pressed.bind(sid))
			btn.mouse_entered.connect(_on_skill_hovered.bind(sk))
			col.add_child(btn)

		branches_row.add_child(col)


func _on_skill_hovered(sk: Dictionary) -> void:
	detail_label.text = "%s: %s" % [sk["name"], sk["desc"]]


func _on_skill_pressed(skill_id: String) -> void:
	if GameState.progression.purchase_skill(skill_id):
		GameState.campaign.save_campaign()
		var sk := DataScript.get_skill(skill_id)
		detail_label.text = "UNLOCKED: %s" % sk.get("name", skill_id)
		_rebuild_tree()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(GameState.MAIN_MENU_SCENE)
