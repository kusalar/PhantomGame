class_name DistractionDevice
extends RigidBody3D
## Throwable distraction device that emits a controlled noise event on impact.

@export var noise_radius: float = 11.0
@export var noise_intensity: float = 0.95

var _triggered: bool = false
var _life_timer: float = 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_life_timer += delta
	if _life_timer >= 0.45 and not _triggered:
		_trigger_noise()
	if _life_timer >= 4.0:
		queue_free()


func _on_body_entered(_body: Node) -> void:
	if not _triggered:
		_trigger_noise()


func _trigger_noise() -> void:
	_triggered = true
	GameState.emit_noise(global_position, noise_radius, noise_intensity, self)
