class_name TransitionEvent
extends Node2D
## Pull-up / Let-go rhythm sequence event (MC-11, AT-13).
## Gameplay only; the 3D view draws the marker (D-020).

const FLOOR_BASELINE_Y := 560.0

@export var event_name: StringName = &""
@export var world_x: float = 0.0

var event_cfg: Dictionary = {}
var active: bool = false
var completed: bool = false
var progress: int = 0
var last_side: int = 0
var last_t: float = -1.0

var _baby_ref: Baby = null


func setup(ev_name: StringName, cfg_dict: Dictionary, ev_world_x: float, baby_node: Baby) -> void:
	event_name = ev_name
	event_cfg = cfg_dict
	world_x = ev_world_x
	position = Vector2(world_x, FLOOR_BASELINE_Y)
	_baby_ref = baby_node
	reset_event()


func reset_event() -> void:
	active = false
	completed = false
	progress = 0
	last_side = 0
	last_t = -1.0


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or completed or active or _baby_ref == null:
		return
	if not GameState.run_active or GameState.is_paused:
		return
	if _baby_ref.world_x >= world_x and _baby_ref.state in [Baby.State.IDLE, Baby.State.STEPPING]:
		trigger_event()


func trigger_event() -> void:
	if active or completed:
		return
	active = true
	progress = 0
	last_side = 0
	last_t = -1.0
	if _baby_ref != null:
		_baby_ref.enter_event(self)
	var seq_len: int = int(event_cfg["sequence_length"])
	EventBus.event_started.emit(event_name, str(event_cfg["prompt"]), seq_len)
	EventBus.event_progress_changed.emit(0, seq_len, false)


## Processes one hand press during the transition event per MC-11 exact pseudocode.
func process_press(side: int, now: float) -> bool:
	if not active or completed:
		return false

	var seq_len: int = int(event_cfg["sequence_length"])
	var target_interval: float = float(event_cfg["target_interval"])
	var tolerance: float = float(event_cfg["tolerance"])
	var fail_regress: int = int(event_cfg["fail_regress"])
	var regressed := false

	if last_side == 0:
		progress += 1
	elif side != last_side and absf((now - last_t) - target_interval) <= tolerance:
		progress += 1
	else:
		progress = maxi(0, progress - fail_regress)
		regressed = true

	last_side = side
	last_t = now
	EventBus.event_progress_changed.emit(progress, seq_len, regressed)

	if progress >= seq_len:
		_complete()
		return true
	return false


func _complete() -> void:
	active = false
	completed = true
	var cost: float = float(event_cfg["energy_cost"])
	var granted := StringName(str(event_cfg["grants_stage"]))
	GameState.spend_energy(cost)
	if _baby_ref != null:
		_baby_ref.exit_event(granted)
	EventBus.event_completed.emit(event_name, granted)
