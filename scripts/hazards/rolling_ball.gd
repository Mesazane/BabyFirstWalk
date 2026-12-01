class_name RollingBallHazard
extends HazardBase
## Approaching projectile hazard: rolling_ball (A-09).
## Gameplay only; the 3D view draws it (D-020).

const TELL_DELAY := 0.35
const FIRST_ROOM_SAFE_PX := 400.0
const SHAPE_HEIGHT_PX := 280.0

var speed: float = 140.0
var trigger_distance: float = 900.0
var radius: float = 40.0

var _triggered: bool = false
var _rolling: bool = false
var _tell_timer: float = 0.0
var _roll_angle: float = 0.0
var _despawned: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _on_configured(spawn_dict: Dictionary) -> void:
	if spawn_dict.has("speed"):
		speed = float(spawn_dict["speed"])
	_on_runtime_bound()


func _on_runtime_bound() -> void:
	if cfg.has("speed"):
		speed = float(cfg["speed"])
	if cfg.has("trigger_distance"):
		trigger_distance = float(cfg["trigger_distance"])
	if cfg.has("radius"):
		radius = float(cfg["radius"])
	if collision_shape != null:
		_set_box_shape(collision_shape, Vector2(radius * 2.0, SHAPE_HEIGHT_PX), Vector2(0.0, 0.0))
	reset_dynamic()


func reset_dynamic() -> void:
	super.reset_dynamic()
	world_x = spawn_world_x
	position.x = world_x
	_triggered = false
	_rolling = false
	_tell_timer = 0.0
	_roll_angle = 0.0
	_despawned = false
	visible = true
	monitoring = true


func _tick_hazard(delta: float) -> void:
	if _despawned:
		return

	if not _triggered and _baby_ref != null:
		if world_x >= room_start_x + FIRST_ROOM_SAFE_PX:
			var dx: float = world_x - _baby_ref.world_x
			if dx >= -radius and dx <= trigger_distance:
				_triggered = true
				_tell_timer = TELL_DELAY
				AudioDirector.play(&"tell_ball", 1.0, -2.0)

	if _triggered and not _rolling:
		_tell_timer -= delta
		if _tell_timer <= 0.0:
			_rolling = true

	if _rolling:
		world_x -= speed * delta
		position.x = world_x
		_roll_angle -= (speed * delta) / maxf(1.0, radius)
		if world_x < room_start_x - 350.0:
			_despawned = true
			visible = false
			monitoring = false
			return

	if _baby_ref != null and is_overlapping_baby_x(_baby_ref):
		if hits_baby(_baby_ref) and contact_cooldown_timer <= 0.0:
			_try_bonk(_baby_ref)


func _on_baby_area_entered(baby: Baby) -> void:
	if _despawned:
		return
	if hits_baby(baby):
		_try_bonk(baby)


func _try_bonk(baby: Baby) -> void:
	var cd: float = float(cfg["bonk_cooldown"])
	if baby.apply_bonk(hazard_type, world_x - radius, float(cfg["knockback"]), float(cfg["energy_cost"]), cd):
		contact_cooldown_timer = cd


## Read-only accessors for the 3D view layer (D-017).
func get_roll_angle() -> float:
	return _roll_angle


func is_triggered() -> bool:
	return _triggered and not _despawned
