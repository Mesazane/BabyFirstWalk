class_name HazardBase
extends Area2D
## Base Area2D for all hazards and zones (MC-09).
## Spawned from the JSON by WorldBuilder via setup(); gameplay only, the 3D view draws it (D-020).

const FLOOR_BASELINE_Y := 560.0

@export var hazard_type: StringName = &""
@export var lanes: Array[int] = [1]
@export var spawn_world_x: float = 0.0
@export var room_start_x: float = 0.0

var behavior: StringName = &""
var world_x: float = 0.0
var cfg: Dictionary = {}
var contact_cooldown_timer: float = 0.0
var lateral_half_px: float = 0.0
var _baby_ref: Baby = null


func setup(
	h_type: StringName,
	h_cfg: Dictionary,
	spawn_dict: Dictionary,
	r_start_x: float,
	baby_node: Baby
) -> void:
	hazard_type = h_type
	cfg = h_cfg
	behavior = StringName(str(h_cfg.get("behavior", "")))
	room_start_x = r_start_x
	spawn_world_x = r_start_x + float(spawn_dict["x"])
	world_x = spawn_world_x
	_baby_ref = baby_node
	lateral_half_px = float(h_cfg["lateral_width_px"]) * 0.5

	lanes.clear()
	if spawn_dict.has("lanes"):
		for ln in spawn_dict["lanes"]:
			lanes.append(int(ln))
	elif spawn_dict.has("lane"):
		lanes.append(int(spawn_dict["lane"]))
	elif spawn_dict.has("from_lane"):
		lanes.append(int(spawn_dict["from_lane"]))

	position = Vector2(world_x, FLOOR_BASELINE_Y)
	_on_configured(spawn_dict)


func _on_configured(_spawn_dict: Dictionary) -> void:
	pass


func _on_runtime_bound() -> void:
	pass


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if contact_cooldown_timer > 0.0:
		contact_cooldown_timer = maxf(0.0, contact_cooldown_timer - delta)
	_tick_hazard(delta)


func _tick_hazard(_delta: float) -> void:
	pass


func occupies(lane: int) -> bool:
	return lanes.has(lane)


## Sideways centres (px offsets from the middle row) this hazard covers: one per row.
func lateral_centres() -> Array[float]:
	var out: Array[float] = []
	for ln in lanes:
		out.append(Config.lane_y_offset(ln))
	return out


## True when the baby's body overlaps this hazard's real sideways width on any of its rows
## (D-021), instead of the whole row band.
func hits_baby(baby: Baby) -> bool:
	if baby == null or not is_instance_valid(baby):
		return false
	for c in lateral_centres():
		if baby.overlaps_lateral(c, lateral_half_px):
			return true
	return false


func is_overlapping_baby_x(baby: Baby) -> bool:
	if baby == null or not is_instance_valid(baby):
		return false
	for area in get_overlapping_areas():
		if area.get_parent() == baby:
			return true
	return false


func reset_dynamic() -> void:
	contact_cooldown_timer = 0.0


func _on_area_entered(area: Area2D) -> void:
	var parent: Node = area.get_parent()
	if parent is Baby:
		_on_baby_area_entered(parent as Baby)


func _on_area_exited(area: Area2D) -> void:
	var parent: Node = area.get_parent()
	if parent is Baby:
		_on_baby_area_exited(parent as Baby)


func _on_baby_area_entered(_baby: Baby) -> void:
	pass


func _on_baby_area_exited(_baby: Baby) -> void:
	pass


func _set_box_shape(shape_node: CollisionShape2D, size: Vector2, offset: Vector2) -> void:
	var rect := RectangleShape2D.new()
	rect.size = size
	shape_node.shape = rect
	shape_node.position = offset
