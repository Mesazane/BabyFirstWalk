class_name ZoneHazard
extends HazardBase
## Floor zone hazards: pillow_pile (slow_zone), spill_puddle (slide_zone), rug_edge (trip_zone) (A-05).
## Gameplay only; the 3D view draws it (D-020).

const SHAPE_HEIGHT_PX := 280.0

var zone_length: float = 300.0
var _bounce_amt: float = 0.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _on_configured(_spawn_dict: Dictionary) -> void:
	_on_runtime_bound()


func _on_runtime_bound() -> void:
	if cfg.has("length"):
		zone_length = float(cfg["length"])
	if collision_shape != null:
		_set_box_shape(collision_shape, Vector2(zone_length, SHAPE_HEIGHT_PX), Vector2(zone_length * 0.5, 0.0))


func _tick_hazard(delta: float) -> void:
	_bounce_amt = maxf(0.0, _bounce_amt - delta * 3.0)


func _on_baby_area_entered(baby: Baby) -> void:
	if not baby.active_zones.has(self):
		baby.active_zones.append(self)
	if hits_baby(baby):
		_bounce_amt = 1.0
		if behavior == &"slide_zone":
			AudioDirector.play(&"tell_puddle", 1.0, -4.0)


func _on_baby_area_exited(baby: Baby) -> void:
	baby.active_zones.erase(self)


## Read-only accessor for the 3D view layer (D-017).
func get_bounce_amount() -> float:
	return _bounce_amt
