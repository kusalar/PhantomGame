extends Control
## Interactive circuit-routing hacking minigame UI.
## Supports mouse click to rotate tiles, R to reset, ESC to cancel, live signal path pulses, and timer.

signal hack_succeeded
signal hack_failed
signal hack_cancelled

const Gen = preload("res://scripts/hacking/hacking_puzzle_generator.gd")

@onready var title_label: Label = %HackTitleLabel
@onready var difficulty_label: Label = %DifficultyLabel
@onready var timer_label: Label = %TimerLabel
@onready var timer_bar: ProgressBar = %TimerBar
@onready var status_label: Label = %HackStatusLabel
@onready var grid_container: GridContainer = %CircuitGrid

var _puzzle: Dictionary = {}
var _difficulty: int = Gen.Difficulty.NORMAL
var _time_remaining: float = 38.0
var _time_limit: float = 38.0
var _active: bool = false
var _solved_lock: bool = false
var _tile_buttons: Array = []
var _pulse_time: float = 0.0


class CircuitTileControl extends Button:
	var grid_pos: Vector2i
	var mask: int = 0
	var is_powered: bool = false
	var is_source: bool = false
	var is_dest: bool = false
	var pulse_phase: float = 0.0

	func _init() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var sz := size
		var center := sz * 0.5
		var bg_col := Color(0.05, 0.09, 0.14, 0.92)
		if is_powered:
			bg_col = Color(0.04, 0.16, 0.22, 0.95)
		draw_rect(Rect2(Vector2.ZERO, sz), bg_col, true)

		var border_col := Color(0.15, 0.45, 0.6, 0.65)
		if is_powered:
			border_col = Color(0.0, 0.95, 1.0, 0.95)
		if is_source:
			border_col = Color(0.15, 1.0, 0.55, 1.0)
		elif is_dest:
			border_col = Color(1.0, 0.35, 0.65, 1.0)
		draw_rect(Rect2(Vector2.ZERO, sz), border_col, false, 2.0)

		var line_col := Color(0.25, 0.48, 0.58, 0.75)
		if is_powered:
			var pulse := 0.75 + 0.25 * sin(pulse_phase * 6.0)
			line_col = Color(0.0, 0.95 * pulse, 1.0, 1.0)

		var w := 6.0 if is_powered else 4.0
		if mask & Gen.UP:
			draw_line(center, Vector2(center.x, 0.0), line_col, w)
		if mask & Gen.RIGHT:
			draw_line(center, Vector2(sz.x, center.y), line_col, w)
		if mask & Gen.DOWN:
			draw_line(center, Vector2(center.x, sz.y), line_col, w)
		if mask & Gen.LEFT:
			draw_line(center, Vector2(0.0, center.y), line_col, w)

		# Center node
		draw_circle(center, 7.0 if is_powered else 5.0, line_col)
		if is_source:
			draw_circle(Vector2(6.0, center.y), 5.0, Color(0.15, 1.0, 0.55, 1.0))
		if is_dest:
			draw_circle(Vector2(sz.x - 6.0, center.y), 5.0, Color(1.0, 0.35, 0.65, 1.0))


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func start_minigame(terminal_name: String, difficulty: int = Gen.Difficulty.NORMAL) -> void:
	_difficulty = difficulty
	_solved_lock = false
	_active = true
	visible = true

	title_label.text = "CYBER-BREACH // %s" % terminal_name
	var diff_names := ["EASY", "NORMAL", "HARD"]
	difficulty_label.text = "SECURITY: %s" % diff_names[clampi(difficulty, 0, 2)]

	_generate_and_build()


func _generate_and_build() -> void:
	_puzzle = Gen.generate_puzzle(_difficulty)
	var toolkit_bonus := 5.0 if GameState.gadget_loadout.is_equipped("HACKING_TOOLKIT") else 0.0
	_time_limit = float(_puzzle["time_limit"]) + GameState.progression.get_hack_time_bonus() + toolkit_bonus
	_time_remaining = _time_limit
	status_label.text = "ROUTE SIGNAL FROM GREEN SOURCE (LEFT) TO MAGENTA NODE (RIGHT)"
	status_label.modulate = Color(0.7, 0.92, 1.0, 1.0)

	for child in grid_container.get_children():
		child.queue_free()
	_tile_buttons.clear()

	var size_n: int = int(_puzzle["size"])
	grid_container.columns = size_n
	var tile_px := 78 if size_n <= 4 else (64 if size_n == 5 else 54)

	var source: Vector2i = _puzzle["source"]
	var dest: Vector2i = _puzzle["dest"]

	for y in range(size_n):
		for x in range(size_n):
			var btn := CircuitTileControl.new()
			btn.custom_minimum_size = Vector2(tile_px, tile_px)
			btn.grid_pos = Vector2i(x, y)
			btn.is_source = (btn.grid_pos == source)
			btn.is_dest = (btn.grid_pos == dest)
			btn.pressed.connect(_on_tile_pressed.bind(btn.grid_pos))
			grid_container.add_child(btn)
			_tile_buttons.append(btn)

	_refresh_circuit()


func _process(delta: float) -> void:
	if not _active:
		return

	_pulse_time += delta
	for btn in _tile_buttons:
		if btn.is_powered:
			btn.pulse_phase = _pulse_time
			btn.queue_redraw()

	if _solved_lock:
		return

	_time_remaining = maxf(_time_remaining - delta, 0.0)
	timer_label.text = "%.1fs" % _time_remaining
	timer_bar.max_value = _time_limit
	timer_bar.value = _time_remaining

	if _time_remaining <= 0.0:
		_on_timeout()


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _solved_lock:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_cancel_hack()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_generate_and_build()


func _on_tile_pressed(pos: Vector2i) -> void:
	if not _active or _solved_lock:
		return
	var grid: Array = _puzzle["grid"]
	var cell: Dictionary = grid[pos.y][pos.x]
	cell["rot"] = (int(cell["rot"]) + 1) % 4
	_refresh_circuit()


func _refresh_circuit() -> void:
	var size_n: int = int(_puzzle["size"])
	var grid: Array = _puzzle["grid"]
	var source: Vector2i = _puzzle["source"]
	var dest: Vector2i = _puzzle["dest"]

	var eval := Gen.evaluate_connections(grid, size_n, source, dest)
	var powered: Dictionary = eval["powered"]

	for btn in _tile_buttons:
		var p: Vector2i = btn.grid_pos
		btn.mask = Gen.get_tile_mask(grid[p.y][p.x])
		btn.is_powered = powered.has(p)
		btn.queue_redraw()

	if eval["solved"]:
		_on_solved()


func _on_solved() -> void:
	_solved_lock = true
	status_label.text = "BREACH SUCCESSFUL // OVERRIDE COMPLETE"
	status_label.modulate = Color(0.15, 0.98, 0.55, 1.0)
	await get_tree().create_timer(0.65).timeout
	_active = false
	visible = false
	emit_signal("hack_succeeded")


func _on_timeout() -> void:
	_solved_lock = true
	status_label.text = "BREACH FAILED // SECURITY TRACE TRIGGERED"
	status_label.modulate = Color(1.0, 0.22, 0.32, 1.0)
	await get_tree().create_timer(0.75).timeout
	_active = false
	visible = false
	emit_signal("hack_failed")


func _cancel_hack() -> void:
	_active = false
	visible = false
	emit_signal("hack_cancelled")


func _on_reset_pressed() -> void:
	if _active and not _solved_lock:
		_generate_and_build()


func _on_cancel_pressed() -> void:
	if _active and not _solved_lock:
		_cancel_hack()
