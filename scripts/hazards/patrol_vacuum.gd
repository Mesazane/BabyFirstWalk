class_name PatrolVacuumHazard
extends HazardBase
## Robot vacuum ("Roomby") patrolling a lane segment (A-06).
## Gameplay only; the 3D view draws it (D-020).

const BODY_RADIUS := 42.0
const SHAPE_HEIGHT_PX := 280.0

@export var speed_override: float = -1.0
@export var patrol_length_override: float = -1.0

var speed: float = 90.0
var patrol_length: float = 450.0
var _local_offset: float = 0.0
var _dir: float = 1.0
var _blink_t: float = 0.0
var _hum_timer: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _on_configured(spawn_dict: Dictionary) -> void:
	speed_override = float(spawn_dict.get("speed", -1.0))
	patrol_length_override = float(spawn_dict.get("patrol_length", -1.0))
	_on_runtime_bound()


func _on_runtime_bound() -> void:
	speed = speed_override if speed_override > 0.0 else float(cfg.get("default_speed", 90.0))
	patrol_length = patrol_length_override if patrol_length_override > 0.0 else float(cfg.get("patrol_length", 450.0))
	if collision_shape != null:
		_set_box_shape(collision_shape, Vector2(BODY_RADIUS * 2.0, SHAPE_HEIGHT_PX), Vector2(0.0, 0.0))
	reset_dynamic()


func reset_dynamic() -> void:
	super.reset_dynamic()
	_local_offset = 0.0
	_dir = 1.0
	world_x = spawn_world_x
	position.x = world_x


func _tick_hazard(delta: float) -> void:
	_blink_t += delta
	_hum_timer -= delta
	_local_offset += _dir * speed * delta
	if _local_offset >= patrol_length:
		_local_offset = patrol_length
		_dir = -1.0
	elif _local_offset <= 0.0:
		_local_offset = 0.0
		_dir = 1.0

	world_x = spawn_world_x + _local_offset
	position.x = world_x

	if _baby_ref != null:
		if absf(world_x - _baby_ref.world_x) < 600.0 and _hum_timer <= 0.0:
			_hum_timer = 1.4
			AudioDirector.play(&"tell_vacuum", 1.0, -10.0)
		if is_overlapping_baby_x(_baby_ref) and hits_baby(_baby_ref):
			_try_spin(_baby_ref)


func _on_baby_area_entered(baby: Baby) -> void:
	if hits_baby(baby):
		_try_spin(baby)


func _try_spin(baby: Baby) -> void:
	if contact_cooldown_timer > 0.0:
		return
	var stun_val: float = float(cfg["stun"])
	var cost: float = float(cfg["energy_cost"])
	if baby.apply_spin(hazard_type, stun_val, cost):
		contact_cooldown_timer = float(cfg["contact_cooldown"])


## Read-only accessors for the 3D view layer (D-017).
func get_direction() -> float:
	return _dir


func is_led_on() -> bool:
	return fmod(_blink_t, 0.6) < 0.35
