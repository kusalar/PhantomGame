class_name DialogueManager
extends CanvasLayer
## Reusable typewriter dialogue box & branching choice UI for PHANTOM PROTOCOL.

signal sequence_finished
signal choice_selected(choice_id: String)

@export var chars_per_second: float = 48.0

@onready var root_panel: PanelContainer = %DialoguePanel
@onready var speaker_label: Label = %SpeakerLabel
@onready var body_label: Label = %BodyLabel
@onready var hint_label: Label = %HintLabel
@onready var choice_container: VBoxContainer = %ChoiceContainer
@onready var title_banner: PanelContainer = %MissionTitleBanner
@onready var title_banner_label: Label = %MissionTitleBannerLabel

var _lines: Array = []
var _line_index: int = 0
var _is_playing: bool = false
var _is_choosing: bool = false
var _skippable: bool = true
var _full_text: String = ""
var _visible_chars: float = 0.0
var _typing_done: bool = false


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_panel.visible = false
	choice_container.visible = false
	title_banner.visible = false


func show_mission_title(title_text: String, duration: float = 2.6) -> void:
	title_banner_label.text = title_text
	title_banner.visible = true
	title_banner.modulate.a = 1.0
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(title_banner):
		title_banner.visible = false


func play_sequence(lines: Array, skippable: bool = true) -> void:
	if lines.is_empty():
		emit_signal("sequence_finished")
		return
	_lines = lines.duplicate(true)
	_line_index = 0
	_skippable = skippable
	_is_playing = true
	_is_choosing = false
	choice_container.visible = false
	root_panel.visible = true
	_show_current_line()


func present_choice(speaker: String, prompt: String, options: Array) -> void:
	_is_playing = false
	_is_choosing = true
	root_panel.visible = true
	speaker_label.text = speaker
	speaker_label.modulate = Color(0.0, 0.94, 1.0, 1.0)
	body_label.text = prompt
	_typing_done = true
	hint_label.text = "SELECT AN ACTION"

	for child in choice_container.get_children():
		child.queue_free()
	choice_container.visible = true

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for opt in options:
		var btn := Button.new()
		btn.text = str(opt.get("label", "Option"))
		var cid := str(opt.get("id", ""))
		btn.pressed.connect(_on_choice_pressed.bind(cid))
		choice_container.add_child(btn)


func skip_sequence() -> void:
	if not _is_playing or not _skippable:
		return
	_finish_sequence()


func _process(delta: float) -> void:
	if not _is_playing or _typing_done:
		return
	_visible_chars += chars_per_second * delta
	var count := mini(int(_visible_chars), _full_text.length())
	body_label.text = _full_text.substr(0, count)
	if count >= _full_text.length():
		_typing_done = true


func _unhandled_input(event: InputEvent) -> void:
	if not _is_playing:
		return
	if _skippable and (event.is_action_pressed("pause") or (event is InputEventKey and event.pressed and event.keycode == KEY_TAB)):
		get_viewport().set_input_as_handled()
		_finish_sequence()
		return

	if event.is_action_pressed("jump") or event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		if not _typing_done:
			body_label.text = _full_text
			_typing_done = true
		else:
			_advance_line()


func _show_current_line() -> void:
	var entry: Dictionary = _lines[_line_index]
	var speaker := str(entry.get("speaker", "PHANTOM"))
	speaker_label.text = speaker
	if speaker.contains("VANCE") or speaker.contains("NEXUS"):
		speaker_label.modulate = Color(1.0, 0.25, 0.56, 1.0)
	else:
		speaker_label.modulate = Color(0.0, 0.94, 1.0, 1.0)

	_full_text = str(entry.get("text", ""))
	_visible_chars = 0.0
	_typing_done = false
	body_label.text = ""
	hint_label.text = "[SPACE / CLICK] CONTINUE   |   [TAB / ESC] SKIP" if _skippable else "[SPACE / CLICK] CONTINUE"


func _advance_line() -> void:
	_line_index += 1
	if _line_index >= _lines.size():
		_finish_sequence()
	else:
		_show_current_line()


func _finish_sequence() -> void:
	_is_playing = false
	root_panel.visible = false
	emit_signal("sequence_finished")


func _on_choice_pressed(choice_id: String) -> void:
	_is_choosing = false
	choice_container.visible = false
	root_panel.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	emit_signal("choice_selected", choice_id)
