class_name GoalNode
extends Node2D
## Parents' open-arms goal in Kitchen & Living Room (MC-13, A-10_parents).
## Gameplay only; the 3D view draws the parents (D-020).

const FLOOR_BASELINE_Y := 560.0

@export var world_x: float = 10100.0

var trigger_radius: float = 80.0
var triggered: bool = false
var _baby_ref: Baby = null


func setup(goal_cfg: Dictionary, room_start_x: float, baby_node: Baby) -> void:
	world_x = room_start_x + float(goal_cfg["x"])
	position = Vector2(world_x, FLOOR_BASELINE_Y)
	_baby_ref = baby_node
	trigger_radius = float(Config.goal_cfg()["trigger_radius"])
	triggered = false


func _process(_delta: float) -> void:
	if triggered or _baby_ref == null or not GameState.run_active:
		return
	if absf(_baby_ref.world_x - world_x) <= trigger_radius or _baby_ref.world_x >= world_x:
		triggered = true
		_baby_ref.enter_hugged(world_x - 24.0)
		GameState.complete_goal()
