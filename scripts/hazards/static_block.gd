class_name StaticBlockHazard
extends HazardBase
## Static block hazards: toy_blocks, shoe_pile, chair_legs (A-04).
## Gameplay only; the 3D view draws it (D-020).

const TELL_DISTANCE_PX := 280.0
const SHAPE_HEIGHT_PX := 280.0

var block_width: float = 120.0
var _baby_inside: Baby = null

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _on_configured(_spawn_dict: Dictionary) -> void:
	_on_runtime_bound()


func _on_runtime_bound() -> void:
	if cfg.has("width"):
		block_width = float(cfg["width"])
	if collision_shape != null:
		_set_box_shape(collision_shape, Vector2(block_width, SHAPE_HEIGHT_PX), Vector2(block_width * 0.5, 0.0))


func _tick_hazard(_delta: float) -> void:
	if _baby_inside != null and is_instance_valid(_baby_inside):
		if hits_baby(_baby_inside):
			_try_bonk(_baby_inside)


func _on_baby_area_entered(baby: Baby) -> void:
	_baby_inside = baby
	if not baby.active_static_blocks.has(self):
		baby.active_static_blocks.append(self)
	if hits_baby(baby):
		_try_bonk(baby)


func _on_baby_area_exited(baby: Baby) -> void:
	if _baby_inside == baby:
		_baby_inside = null
	baby.active_static_blocks.erase(self)


func _try_bonk(baby: Baby) -> void:
	if contact_cooldown_timer > 0.0:
		return
	var cost: float = float(cfg["energy_cost"])
	var kb: float = float(cfg["knockback"])
	var cd: float = float(cfg["bonk_cooldown"])
	if baby.apply_bonk(hazard_type, world_x, kb, cost, cd):
		contact_cooldown_timer = cd


## True while the baby is within the tell distance (3D view jiggle, D-017).
func is_telling() -> bool:
	return _baby_ref != null and absf(world_x - _baby_ref.world_x) <= TELL_DISTANCE_PX
