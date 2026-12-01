class_name WorldBuilder
extends Node2D
## Orchestrates the 3-room world: builds every hazard, pickup, checkpoint, event and the goal
## from the JSON at runtime (D-020), then binds the 3D view that renders them.

const STATIC_BLOCK_SCENE := preload("res://scenes/hazards/static_block.tscn")
const ZONE_SCENE := preload("res://scenes/hazards/zone.tscn")
const BALL_SCENE := preload("res://scenes/hazards/rolling_ball.tscn")
const VACUUM_SCENE := preload("res://scenes/hazards/robot_vacuum.tscn")
const CAT_SCENE := preload("res://scenes/hazards/cat.tscn")
const MILK_SCENE := preload("res://scenes/pickups/milk_bottle.tscn")

const SLEEPY_RESPAWN_DELAY := 1.5
const LANE_HINT_TRIGGER_X := 420.0
const ACTIVE_WINDOW_MULT := 1.5

@onready var hazards_container: Node2D = $Hazards
@onready var pickups_container: Node2D = $Pickups
@onready var events_container: Node2D = $Events
@onready var checkpoints_container: Node2D = $Checkpoints
@onready var baby: Baby = $Baby
@onready var view_3d: View3D = $View3D

var _hazards: Array[HazardBase] = []
var _pickups: Array[MilkBottlePickup] = []
var _events: Array[TransitionEvent] = []
var _goal: GoalNode = null
var _current_room_idx: int = 0
var _lane_hint_shown: bool = false
var _respawn_in_progress: bool = false


func _ready() -> void:
	_build_world_from_config()
	_bind_view_3d()
	EventBus.sleepy.connect(_on_sleepy)


## D-017 / D-020: the 2D sim is the invisible gameplay model; the 3D layer is the only view.
func _bind_view_3d() -> void:
	view_3d.bind(self)
	_snap_cameras()


func _snap_cameras() -> void:
	view_3d.snap()


func _build_world_from_config() -> void:
	_hazards.clear()
	_pickups.clear()
	_events.clear()

	var all_rooms: Array = Config.rooms()
	var acc_x: float = 0.0
	var milk_counter: int = 0

	for r_v in all_rooms:
		var r: Dictionary = r_v
		var r_id: String = str(r["id"])
		var r_len: float = float(r["length"])

		var ev_var: Variant = r.get("transition_event_at_entry", null)
		if ev_var is Dictionary:
			var ev_dict: Dictionary = ev_var
			var ev_name := StringName(str(ev_dict["event"]))
			var ev_node := TransitionEvent.new()
			ev_node.setup(ev_name, Config.transition_event(String(ev_name)), acc_x + float(ev_dict["x"]), baby)
			events_container.add_child(ev_node)
			_events.append(ev_node)

		for cp_x in r.get("checkpoints", []):
			var cp := CheckpointNode.new()
			cp.setup(r_id, acc_x + float(cp_x), baby)
			checkpoints_container.add_child(cp)

		for sp_v in r.get("spawns", []):
			var sp: Dictionary = sp_v
			var t_str: String = str(sp["type"])
			if t_str == "milk_bottle":
				var milk := MILK_SCENE.instantiate() as MilkBottlePickup
				pickups_container.add_child(milk)
				milk.setup("%s_%d" % [r_id, milk_counter], sp, acc_x)
				_pickups.append(milk)
				milk_counter += 1
			elif Config.has_hazard(t_str):
				_spawn_hazard(t_str, sp, acc_x)

		if r.get("goal", null) is Dictionary:
			var goal := GoalNode.new()
			goal.setup(r["goal"], acc_x, baby)
			events_container.add_child(goal)
			_goal = goal

		acc_x += r_len

	reset_world_run()


func _spawn_hazard(h_type_str: String, spawn_dict: Dictionary, r_start_x: float) -> void:
	var h_cfg: Dictionary = Config.hazard(h_type_str)
	var beh: String = str(h_cfg["behavior"])
	var h_node: HazardBase
	match beh:
		"static_block":
			h_node = STATIC_BLOCK_SCENE.instantiate() as HazardBase
		"slow_zone", "slide_zone", "trip_zone":
			h_node = ZONE_SCENE.instantiate() as HazardBase
		"approaching_projectile":
			h_node = BALL_SCENE.instantiate() as HazardBase
		"patrol":
			h_node = VACUUM_SCENE.instantiate() as HazardBase
		"lane_crossing":
			h_node = CAT_SCENE.instantiate() as HazardBase
		_:
			return
	hazards_container.add_child(h_node)
	h_node.setup(StringName(h_type_str), h_cfg, spawn_dict, r_start_x, baby)
	_hazards.append(h_node)


func reset_world_run() -> void:
	_current_room_idx = 0
	_lane_hint_shown = false
	_respawn_in_progress = false
	var first_room: Dictionary = Config.rooms()[0]
	baby.reset_for_run(0.0, StringName(str(first_room["stage"])))
	baby.wall_assist_cfg = first_room.get("wall_assist", null)
	_snap_cameras()
	for h in _hazards:
		h.reset_dynamic()
	for p in _pickups:
		p.refresh_from_state()
	for ev in _events:
		ev.reset_event()
	if _goal != null:
		_goal.triggered = false
	AudioDirector.set_baby_world_x(0.0)
	_update_hazard_sleep()


func _process(_delta: float) -> void:
	if not GameState.run_active or GameState.is_paused:
		return

	AudioDirector.set_baby_world_x(baby.world_x)
	_update_room_tracking()
	_update_hazard_sleep()

	if not _lane_hint_shown and baby.world_x >= LANE_HINT_TRIGGER_X:
		_lane_hint_shown = true
		EventBus.lane_hint_requested.emit("A / D: move sideways  |  S: lean back to slow down")


func _update_room_tracking() -> void:
	var new_idx: int = Config.room_index_at_world_x(baby.world_x)
	if new_idx != _current_room_idx:
		_current_room_idx = new_idx
		var r: Dictionary = Config.rooms()[new_idx]
		baby.wall_assist_cfg = r.get("wall_assist", null)
		GameState.on_room_entered(str(r["id"]), str(r["display_name"]))
		if r.get("transition_event_at_entry", null) == null:
			baby.set_stage_name(StringName(str(r["stage"])))


func _update_hazard_sleep() -> void:
	var active_radius: float = float(Config.viewport()["width"]) * ACTIVE_WINDOW_MULT
	for h in _hazards:
		var dist: float = absf(h.spawn_world_x - baby.world_x)
		var curr_dist: float = absf(h.world_x - baby.world_x)
		var should_wake: bool = dist <= active_radius or curr_dist <= active_radius
		h.process_mode = Node.PROCESS_MODE_INHERIT if should_wake else Node.PROCESS_MODE_DISABLED


func _on_sleepy() -> void:
	if _respawn_in_progress:
		return
	_respawn_in_progress = true
	await get_tree().create_timer(SLEEPY_RESPAWN_DELAY).timeout
	if not is_inside_tree() or not GameState.run_active:
		_respawn_in_progress = false
		return
	perform_sleepy_respawn_now()
	_respawn_in_progress = false


func perform_sleepy_respawn_now() -> void:
	var cp: Dictionary = GameState.apply_sleepy_respawn()
	var cp_x: float = float(cp["world_x"])
	var r_idx: int = Config.room_index_at_world_x(cp_x)
	_current_room_idx = r_idx
	var r_dict: Dictionary = Config.rooms()[r_idx]
	baby.wall_assist_cfg = r_dict.get("wall_assist", null)
	baby.respawn_at(cp_x, Config.stage_at_world_x(cp_x))
	_snap_cameras()

	for h in _hazards:
		if h.spawn_world_x >= cp_x:
			h.reset_dynamic()
	for ev in _events:
		if ev.world_x >= cp_x:
			ev.reset_event()
	for p in _pickups:
		p.refresh_from_state()
	_update_hazard_sleep()


func debug_teleport_next_room() -> void:
	var all_rooms: Array = Config.rooms()
	var next_idx: int = mini(_current_room_idx + 1, all_rooms.size() - 1)
	var target_x: float = Config.room_start_x(next_idx)
	_current_room_idx = next_idx
	var r_dict: Dictionary = all_rooms[next_idx]
	baby.wall_assist_cfg = r_dict.get("wall_assist", null)
	baby.respawn_at(target_x, Config.stage_at_world_x(target_x))
	GameState.set_checkpoint(str(r_dict["id"]), target_x)
	GameState.on_room_entered(str(r_dict["id"]), str(r_dict["display_name"]))
	_snap_cameras()
	for ev in _events:
		if ev.world_x >= target_x:
			ev.reset_event()
