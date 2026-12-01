class_name CheckpointNode
extends Node2D
## Room or mid-room checkpoint marker (MC-12).
## Gameplay only; the 3D view draws the flag (D-020).

const FLOOR_BASELINE_Y := 560.0

@export var room_id: String = ""
@export var world_x: float = 0.0

var reached: bool = false
var _baby_ref: Baby = null


func setup(r_id: String, cp_world_x: float, baby_node: Baby) -> void:
	room_id = r_id
	world_x = cp_world_x
	position = Vector2(world_x, FLOOR_BASELINE_Y - 120.0)
	_baby_ref = baby_node
	reached = world_x <= 1.0


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or reached or _baby_ref == null:
		return
	if _baby_ref.world_x >= world_x:
		reached = true
		GameState.set_checkpoint(room_id, world_x)
