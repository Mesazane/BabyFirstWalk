class_name MilkBottlePickup
extends Area2D
## Milk bottle pickup (MC-10, A-03_milk_bottle).
## Gameplay only; the 3D view draws it (D-020).

const FLOOR_BASELINE_Y := 560.0
const SHAPE_HEIGHT_PX := 280.0

@export var milk_id: String = ""
@export var lane: int = 1
@export var world_x: float = 0.0

var pickup_radius: float = 50.0
var collected: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func setup(id_str: String, spawn_dict: Dictionary, r_start_x: float) -> void:
	milk_id = id_str
	lane = int(spawn_dict["lane"])
	world_x = r_start_x + float(spawn_dict["x"])
	position = Vector2(world_x, FLOOR_BASELINE_Y)
	pickup_radius = float(Config.pickup("milk_bottle")["pickup_radius"])
	if collision_shape != null:
		var rect := RectangleShape2D.new()
		rect.size = Vector2(pickup_radius * 2.0, SHAPE_HEIGHT_PX)
		collision_shape.shape = rect
	refresh_from_state()


func refresh_from_state() -> void:
	collected = GameState.is_milk_collected(milk_id)
	visible = not collected
	monitoring = not collected


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	area_entered.connect(_on_area_entered)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or collected:
		return
	for area in get_overlapping_areas():
		var p: Node = area.get_parent()
		if p is Baby:
			_try_collect(p as Baby)


func _on_area_entered(area: Area2D) -> void:
	if collected:
		return
	var p: Node = area.get_parent()
	if p is Baby:
		_try_collect(p as Baby)


func _try_collect(baby: Baby) -> void:
	if collected:
		return
	var half: float = float(Config.pickup("milk_bottle")["lateral_width_px"]) * 0.5
	if baby.overlaps_lateral(Config.lane_y_offset(lane), half):
		collected = true
		visible = false
		set_deferred("monitoring", false)
		GameState.collect_milk(milk_id, world_x)
