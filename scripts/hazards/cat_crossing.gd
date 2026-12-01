class_name CatCrossingHazard
extends HazardBase
## Cat ("Mochi") crossing lanes once on proximity (A-09).
## Gameplay only; the 3D view draws it (D-020).

const TELL_DURATION := 0.5
const FIRST_ROOM_SAFE_PX := 400.0
const BODY_WIDTH := 72.0
const SHAPE_HEIGHT_PX := 280.0

@export var from_lane: int = 0
@export var to_lane: int = 2

var current_lane: int = 0
var trigger_distance: float = 700.0
var cross_duration: float = 3.0

var _triggered: bool = false
var _tell_timer: float = 0.0
var _crossing: bool = false
var _cross_elapsed: float = 0.0
var _finished_cross: bool = false
var _current_y_off: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _on_configured(spawn_dict: Dictionary) -> void:
	from_lane = int(spawn_dict["from_lane"])
	to_lane = int(spawn_dict["to_lane"])
	_on_runtime_bound()


func _on_runtime_bound() -> void:
	if cfg.has("trigger_distance"):
		trigger_distance = float(cfg["trigger_distance"])
	if cfg.has("cross_duration"):
		cross_duration = float(cfg["cross_duration"])
	if collision_shape != null:
		_set_box_shape(collision_shape, Vector2(BODY_WIDTH, SHAPE_HEIGHT_PX), Vector2(0.0, 0.0))
	reset_dynamic()


func reset_dynamic() -> void:
	super.reset_dynamic()
	current_lane = from_lane
	lanes = [current_lane]
	_current_y_off = Config.lane_y_offset(from_lane)
	_triggered = false
	_tell_timer = 0.0
	_crossing = false
	_cross_elapsed = 0.0
	_finished_cross = false
	visible = true
	monitoring = true


func _tick_hazard(delta: float) -> void:
	if _finished_cross:
		return

	if not _triggered and _baby_ref != null:
		if world_x >= room_start_x + FIRST_ROOM_SAFE_PX:
			var dx: float = world_x - _baby_ref.world_x
			if dx >= -40.0 and dx <= trigger_distance:
				_triggered = true
				_tell_timer = TELL_DURATION
				AudioDirector.play(&"tell_cat", 1.0, -2.0)

	if _triggered and not _crossing:
		_tell_timer -= delta
		if _tell_timer <= 0.0:
			_crossing = true
			_cross_elapsed = 0.0

	if _crossing:
		_cross_elapsed += delta
		var p: float = clampf(_cross_elapsed / maxf(0.1, cross_duration), 0.0, 1.0)
		var y0: float = Config.lane_y_offset(from_lane)
		var y1: float = Config.lane_y_offset(to_lane)
		_current_y_off = lerpf(y0, y1, p)
		current_lane = _nearest_lane_for_y(_current_y_off)
		lanes = [current_lane]

		if _baby_ref != null and is_overlapping_baby_x(_baby_ref) and hits_baby(_baby_ref):
			_try_plop(_baby_ref)

		if p >= 1.0:
			_crossing = false
			_finished_cross = true
			visible = false
			monitoring = false



func lateral_centres() -> Array[float]:
	return [_current_y_off] as Array[float]


func _on_baby_area_entered(baby: Baby) -> void:
	if _finished_cross:
		return
	if hits_baby(baby):
		_try_plop(baby)


func _try_plop(baby: Baby) -> void:
	if contact_cooldown_timer > 0.0:
		return
	var stun_val: float = float(cfg["stun"])
	var cost: float = float(cfg["energy_cost"])
	if baby.apply_spin(hazard_type, stun_val, cost):
		contact_cooldown_timer = float(cfg["contact_cooldown"])


func _nearest_lane_for_y(y_val: float) -> int:
	var best_lane: int = 0
	var best_dist: float = INF
	for i in range(Config.lane_count()):
		var d: float = absf(y_val - Config.lane_y_offset(i))
		if d < best_dist:
			best_dist = d
			best_lane = i
	return best_lane


## Read-only accessors for the 3D view layer (D-017).
func get_lane_y_offset() -> float:
	return _current_y_off


func is_telling() -> bool:
	return _triggered and not _crossing and not _finished_cross


func is_crossing() -> bool:
	return _crossing
