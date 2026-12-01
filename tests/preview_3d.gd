extends Node
## Dev-only preview harness for the 3D view (D-017): boots main.tscn straight into a run,
## optionally teleports the baby to `start_x` and auto-presses alternating hands so the
## Beckett screenshot loop can check poses/camera without input injection. Not shipped logic.

@export var start_x: float = 0.0
@export var start_lane: int = 1
@export var auto_walk: bool = false
@export var press_interval: float = 0.5
@export var show_debug: bool = true
@export var tour_xs: PackedFloat32Array = PackedFloat32Array()
@export var tour_dwell: float = 4.0

var _tour_idx: int = 0
var _tour_t: float = 0.0

var _main: MainController = null
var _timer: float = 0.0


func _ready() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as MainController
	add_child(_main)
	await get_tree().process_frame
	_main.start_game()
	await get_tree().process_frame
	var world: WorldBuilder = _main._world
	if world == null:
		return
	if start_x > 0.0:
		_skip_events_before(world, start_x)
		world.baby.respawn_at(start_x, Config.stage_at_world_x(start_x))
	world.baby.set_lateral_lane(start_lane)
	world._snap_cameras()
	if show_debug:
		_main.debug_overlay.panel.visible = true


func _process(delta: float) -> void:
	_tick_tour(delta)
	if not auto_walk or _main == null or _main._world == null:
		return
	_timer += delta
	if _timer >= press_interval:
		_timer = 0.0
		_main._world.baby.press_step()


func _tick_tour(delta: float) -> void:
	if tour_xs.is_empty() or _main == null or _main._world == null:
		return
	_tour_t += delta
	if _tour_t < tour_dwell:
		return
	_tour_t = 0.0
	var x: float = tour_xs[_tour_idx % tour_xs.size()]
	_tour_idx += 1
	_skip_events_before(_main._world, x)
	_main._world.baby.respawn_at(x, Config.stage_at_world_x(x))
	_main._world._snap_cameras()


func _skip_events_before(world: WorldBuilder, x: float) -> void:
	for ev in world.events_container.get_children():
		if ev is TransitionEvent:
			(ev as TransitionEvent).completed = (ev as TransitionEvent).world_x < x
