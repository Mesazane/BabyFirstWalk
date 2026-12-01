class_name Baby
extends Node2D
## Player entity managing the 9-state baby machine (MC-01..MC-08), step execution,
## free lateral movement + two-axis balance (D-019), zone multipliers, and LimbRig animation state.

const FLOOR_BASELINE_Y := 560.0
const TRIGGER_PRESS_THRESHOLD := 0.5
const TRIGGER_RELEASE_THRESHOLD := 0.3
## Tolerance past a static block's front face before it counts as alongside (not a tunable).
const BLOCK_FACE_TOL_PX := 8.0

enum State {
	IDLE,
	STEPPING,
	BRACED,
	FALLEN,
	BONKED,
	SPUN,
	EVENT,
	SLEEPY,
	HUGGED,
}

@onready var limb_rig: LimbRig = $LimbRig
@onready var hitbox_area: Area2D = $HitboxArea

var state: int = State.IDLE
var stage: StringName = &"crawl"
var current_lane: int = 1
var lateral := LateralModel.new()
var touch_lateral_axis: float = 0.0
var touch_lean_back: float = 0.0

var world_x: float = 0.0
var combo: int = 0
var last_grade: StringName = &""
var last_dt: float = 0.0
var last_step_time: float = -1.0
var last_side: int = 0
var sim_clock: float = 0.0
var valid_steps_count: int = 0

var wobble_model := WobbleModel.new()
var post_hit_invuln_timer: float = 0.0

var active_zones: Array = []
var active_static_blocks: Array = []
var active_event: Node = null
var wall_assist_cfg: Variant = null

var _state_timer: float = 0.0
var _step_tween: Tween
var _step_target_x: float = 0.0
var _prev_world_x: float = 0.0
var _event_side: int = 1
var _slide_tween: Tween
var _brace_held: bool = false
var _brace_entering: bool = false
var _brace_exiting: bool = false
var _brace_transition_timer: float = 0.0
var _armed_slide_dist: float = 0.0
var _armed_puddle_zone: Node = null

# Analog gamepad trigger / stick hysteresis state (MC-01)
var _rt_armed: bool = true


func _ready() -> void:
	_apply_lane_visuals(true)
	if limb_rig != null:
		limb_rig.set_stage(stage)
		limb_rig.set_pose(&"idle")
	EventBus.pause_requested.connect(_on_pause_changed)


func reset_for_run(start_x: float = 0.0, start_stage: StringName = &"crawl") -> void:
	_kill_movement_tweens()
	world_x = start_x
	position.x = world_x
	_prev_world_x = world_x
	stage = start_stage
	lateral.reset()
	state = State.IDLE
	combo = 0
	last_grade = &""
	last_dt = 0.0
	last_step_time = -1.0
	last_side = 0
	sim_clock = 0.0
	valid_steps_count = 0
	post_hit_invuln_timer = 0.0
	_state_timer = 0.0
	_brace_held = false
	_brace_entering = false
	_brace_exiting = false
	_armed_slide_dist = 0.0
	_armed_puddle_zone = null
	active_zones.clear()
	active_event = null
	wobble_model.reset()
	_apply_lane_visuals(true)
	if limb_rig != null:
		limb_rig.set_stage(stage)
		limb_rig.set_pose(&"idle")
		limb_rig.set_wobble(0.0)
	EventBus.stage_changed.emit(stage)
	EventBus.wobble_changed.emit(0.0)


func respawn_at(cp_x: float, new_stage: StringName) -> void:
	_kill_movement_tweens()
	world_x = cp_x
	position.x = world_x
	_prev_world_x = world_x
	lateral.reset()
	stage = new_stage
	state = State.IDLE
	combo = 0
	last_grade = &""
	last_step_time = -1.0
	last_side = 0
	post_hit_invuln_timer = 0.0
	_brace_held = false
	_brace_entering = false
	_brace_exiting = false
	_armed_slide_dist = 0.0
	_armed_puddle_zone = null
	active_zones.clear()
	active_event = null
	wobble_model.reset()
	_apply_lane_visuals(true)
	if limb_rig != null:
		limb_rig.set_stage(stage)
		limb_rig.set_pose(&"idle")
		limb_rig.set_wobble(0.0)
	EventBus.stage_changed.emit(stage)
	EventBus.lane_changed.emit(current_lane)
	EventBus.wobble_changed.emit(0.0)


func set_stage_name(new_stage: StringName) -> void:
	if stage != new_stage:
		stage = new_stage
		if limb_rig != null:
			limb_rig.set_stage(stage)
		EventBus.stage_changed.emit(stage)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if state == State.SLEEPY or state == State.HUGGED:
		return

	if event.is_action_pressed("pause"):
		GameState.toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if GameState.is_paused or not GameState.run_active:
		return

	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		EventBus.input_device_changed.emit(&"gamepad")
	elif event is InputEventKey:
		EventBus.input_device_changed.emit(&"keyboard")

	if event.is_action_pressed("step"):
		press_step()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("brace"):
		set_brace_held(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_released("brace"):
		set_brace_held(false)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not GameState.run_active or GameState.is_paused:
		return

	_poll_gamepad_axes()
	sim_clock += delta
	var forward_speed: float = maxf(0.0, (world_x - _prev_world_x) / maxf(delta, 0.0001))
	_prev_world_x = world_x

	if post_hit_invuln_timer > 0.0:
		post_hit_invuln_timer = maxf(0.0, post_hit_invuln_timer - delta)

	if state == State.SLEEPY or state == State.HUGGED:
		return

	# Idle energy drain (MC-07)
	GameState.drain_idle_energy(delta, state == State.BRACED)
	if _check_sleepy():
		return

	# Brace enter/exit transitions (MC-06)
	if _brace_entering:
		_brace_transition_timer -= delta
		if _brace_transition_timer <= 0.0:
			_brace_entering = false
			if _brace_held:
				state = State.BRACED
				if limb_rig != null:
					limb_rig.set_pose(&"braced")
				AudioDirector.play(&"brace")
	elif _brace_exiting:
		_brace_transition_timer -= delta
		if _brace_transition_timer <= 0.0:
			_brace_exiting = false
			if state == State.BRACED:
				state = State.IDLE
				if limb_rig != null:
					limb_rig.set_pose(&"idle")

	# Timed stun states (FALLEN, BONKED, SPUN)
	if state in [State.FALLEN, State.BONKED, State.SPUN]:
		_state_timer -= delta
		if _state_timer <= 0.0:
			state = State.IDLE
			if limb_rig != null:
				limb_rig.set_pose(&"idle")
		return

	var stage_cfg: Dictionary = Config.stage(String(stage))

	# Combo stall reset (MC-02)
	if last_side != 0 and (sim_clock - last_step_time) >= float(stage_cfg["stall_after"]):
		combo = 0

	# Check pending puddle slide once baby exits the spill zone
	_check_puddle_exit_slide()

	# Free lateral movement (D-019)
	_tick_lateral(delta, stage_cfg)

	# Wobble update (MC-04, two axes D-019)
	if state == State.BRACED:
		wobble_model.tick_braced(delta, float(Config.brace()["stabilize_rate"]))
	elif state in [State.IDLE, State.STEPPING]:
		var wall_mult: float = 1.0
		if wall_assist_cfg is Dictionary:
			var wa: Dictionary = wall_assist_cfg
			if get_occupied_lanes().has(int(wa["lane"])):
				wall_mult = float(wa["instability_mult"])
		wobble_model.tick(delta, stage_cfg, wall_mult)
		wobble_model.apply_lateral(delta, lateral.norm(float(stage_cfg["lateral_speed"])), stage_cfg)
		wobble_model.tick_pitch(
			delta, stage_cfg, forward_speed, _lean_back_amount(),
			float(Config.movement()["momentum_tau"])
		)
		_check_wobble_fall()

	if limb_rig != null:
		limb_rig.set_wobble(wobble_model.wobble)
		limb_rig.set_status(combo, GameState.energy_model.value / GameState.energy_model.max_value)
	EventBus.wobble_changed.emit(_signed_tilt())


func _poll_gamepad_axes() -> void:
	for dev_id in Input.get_connected_joypads():
		var rt: float = Input.get_joy_axis(dev_id, JOY_AXIS_TRIGGER_RIGHT)
		if rt >= TRIGGER_PRESS_THRESHOLD and _rt_armed:
			_rt_armed = false
			EventBus.input_device_changed.emit(&"gamepad")
			press_step()
		elif rt < TRIGGER_RELEASE_THRESHOLD:
			_rt_armed = true



## Public entry point for one step tap (W / Up / RT / touch). Hands alternate automatically (D-019).
func press_step() -> StringName:
	if state == State.EVENT and active_event != null:
		_event_side = -_event_side
		active_event.call("process_press", _event_side, sim_clock)
		return &"event"
	var side: int = -last_side if last_side != 0 else -1
	return press_hand(side)


## Step with an explicit hand (-1 left, +1 right); press_step() picks the hand for the player.
func press_hand(side: int) -> StringName:
	if state == State.EVENT and active_event != null:
		active_event.call("process_press", side, sim_clock)
		return &"event"

	if state not in [State.IDLE, State.STEPPING]:
		return &""
	if _brace_entering or _brace_exiting:
		return &""

	var stage_cfg: Dictionary = Config.stage(String(stage))
	var step_cfg: Dictionary = Config.step()
	var assist_on: bool = GameState.assist_enabled
	var assist_disable_mash: bool = assist_on and bool(Config.assist_mode()["disable_mash_penalty"])

	if last_side != 0:
		last_dt = sim_clock - last_step_time
		if last_dt >= float(stage_cfg["stall_after"]):
			combo = 0
	else:
		last_dt = 0.0

	var step_grade: StringName = StepJudge.grade(
		side,
		sim_clock,
		last_step_time,
		last_side,
		stage_cfg,
		assist_on,
		Config.assist_window_mult(),
		Config.first_step_grade()
	)
	last_grade = step_grade

	var puddle_kick_mult: float = _get_puddle_kick_mult()
	var rug_kick: float = _get_rug_non_perfect_kick()

	if step_grade == &"too_fast":
		wobble_model.apply_step(side, step_grade, stage_cfg, assist_disable_mash, puddle_kick_mult, 0.0)
		if limb_rig != null:
			limb_rig.animate_step(side, step_grade, combo)
		EventBus.step_taken.emit(side, step_grade, combo)
		_check_wobble_fall()
		return step_grade

	# Non-rejected press (MC-03): snap current step tween if mid-step
	_finish_step_tween_instantly()

	var zone_mult: float = _get_zone_speed_mult()
	var dist: float = StepJudge.step_distance(stage_cfg, step_cfg, step_grade, combo, zone_mult)
	combo = StepJudge.update_combo(combo, step_grade, step_cfg["combo"])
	last_step_time = sim_clock
	last_side = side
	if step_grade in [&"perfect", &"good"]:
		valid_steps_count += 1

	GameState.spend_energy(float(stage_cfg["step_energy"]))
	wobble_model.apply_step(side, step_grade, stage_cfg, assist_disable_mash, puddle_kick_mult, rug_kick)

	# Arm puddle slide if stepping inside a spill puddle
	var puddle_node: Node = _get_active_puddle_zone()
	if puddle_node != null:
		_armed_slide_dist = float(Config.hazard("spill_puddle")["slide_distance"])
		_armed_puddle_zone = puddle_node

	_start_step_tween(dist, float(step_cfg["step_move_duration"]))
	if limb_rig != null:
		limb_rig.animate_step(side, step_grade, combo)
	EventBus.step_taken.emit(side, step_grade, combo)

	if not _check_sleepy():
		_check_wobble_fall()
	return step_grade


## Puts the baby on a hazard row instantly (respawn helpers, tests, preview harness).
func set_lateral_lane(lane_idx: int) -> void:
	lateral.reset(Config.lane_y_offset(lane_idx))
	_apply_lane_visuals(true)


func _tick_lateral(delta: float, stage_cfg: Dictionary) -> void:
	var mv: Dictionary = Config.movement()
	var axis: float = 0.0
	if state in [State.IDLE, State.STEPPING, State.BONKED] and not (_brace_entering or _brace_exiting):
		axis = _lateral_axis(float(mv["stick_deadzone"]))
	var prev_y: float = lateral.y
	var was_beside: bool = _beside_static_block()
	var moved: float = lateral.tick(
		delta, axis, float(stage_cfg["lateral_speed"]), float(mv["lateral_accel_px_s2"]),
		float(mv["lateral_min_px"]), float(mv["lateral_max_px"])
	)
	if moved > 0.0 and not was_beside and _beside_static_block():
		# A block alongside the baby acts as a side wall (D-021): no sideways entry.
		lateral.y = prev_y
		lateral.vel = 0.0
		moved = 0.0
	if moved > 0.0:
		GameState.spend_energy(moved / 100.0 * float(Config.energy()["lateral_cost_per_100px"]))
		_apply_lane_visuals(true)


func _lateral_axis(deadzone: float) -> float:
	var axis: float = Input.get_axis("move_left", "move_right") + touch_lateral_axis
	for dev_id in Input.get_connected_joypads():
		var sx: float = Input.get_joy_axis(dev_id, JOY_AXIS_LEFT_X)
		if absf(sx) >= deadzone:
			axis += sx
	return clampf(axis, -1.0, 1.0)


func _lean_back_amount() -> float:
	var amount: float = Input.get_action_strength("lean_back") + touch_lean_back
	for dev_id in Input.get_connected_joypads():
		amount += maxf(0.0, Input.get_joy_axis(dev_id, JOY_AXIS_TRIGGER_LEFT))
	return clampf(amount, 0.0, 1.0)


func _signed_tilt() -> float:
	return (1.0 if wobble_model.wobble >= 0.0 else -1.0) * wobble_model.tilt()


func set_brace_held(held: bool) -> void:
	_brace_held = held
	if state == State.EVENT or state == State.SLEEPY or state == State.HUGGED:
		return
	var brace_cfg: Dictionary = Config.brace()
	if held:
		if state in [State.IDLE, State.STEPPING] and not _brace_entering:
			_finish_step_tween_instantly()
			_brace_exiting = false
			_brace_entering = true
			_brace_transition_timer = float(brace_cfg["sit_down_time"])
	else:
		_brace_entering = false
		if state == State.BRACED and not _brace_exiting:
			_brace_exiting = true
			_brace_transition_timer = float(brace_cfg["stand_up_time"])


func enter_event(ev_node: Node) -> void:
	_kill_movement_tweens()
	active_event = ev_node
	state = State.EVENT
	_brace_held = false
	_brace_entering = false
	_brace_exiting = false
	if limb_rig != null:
		limb_rig.set_pose(&"event")


func exit_event(granted_stage: StringName) -> void:
	active_event = null
	set_stage_name(granted_stage)
	state = State.IDLE
	last_side = 0
	last_step_time = -1.0
	wobble_model.reset()
	if limb_rig != null:
		limb_rig.set_pose(&"idle")
		limb_rig.set_wobble(0.0)


func apply_bonk(
	hazard_type: StringName,
	stop_x: float,
	knockback: float,
	energy_cost: float,
	cooldown: float
) -> bool:
	if post_hit_invuln_timer > 0.0 or state in [State.SLEEPY, State.HUGGED, State.FALLEN, State.SPUN]:
		return false
	_kill_movement_tweens()
	_armed_slide_dist = 0.0
	_brace_entering = false
	_brace_exiting = false

	world_x = maxf(0.0, minf(world_x, stop_x) - knockback)
	position.x = world_x
	_prev_world_x = world_x

	var hc: Dictionary = Config.hazard_common()
	wobble_model.momentum = 0.0
	wobble_model.kick_pitch(-float(hc["bonk_wobble_kick"]), "bonk_%s" % String(hazard_type))
	if bool(hc["bonk_resets_combo"]):
		combo = 0

	state = State.BONKED
	_state_timer = cooldown
	post_hit_invuln_timer = float(hc["post_hit_invulnerability"])
	if limb_rig != null:
		limb_rig.set_pose(&"bonked")

	GameState.record_bonk(hazard_type, energy_cost)
	_check_sleepy()
	return true


func apply_spin(hazard_type: StringName, stun_time: float, energy_cost: float) -> bool:
	if post_hit_invuln_timer > 0.0 or state in [State.SLEEPY, State.HUGGED, State.FALLEN, State.SPUN]:
		return false
	_kill_movement_tweens()
	_armed_slide_dist = 0.0
	_brace_entering = false
	_brace_exiting = false
	combo = 0

	var hc: Dictionary = Config.hazard_common()
	state = State.SPUN
	_state_timer = stun_time
	post_hit_invuln_timer = float(hc["post_hit_invulnerability"])
	if limb_rig != null:
		limb_rig.set_pose(&"spun")
		limb_rig.animate_spin(stun_time)

	GameState.record_spin(hazard_type, energy_cost)
	_check_sleepy()
	return true


func enter_hugged(goal_x: float) -> void:
	_kill_movement_tweens()
	state = State.HUGGED
	_brace_held = false
	_brace_entering = false
	_brace_exiting = false
	wobble_model.reset()
	if limb_rig != null:
		limb_rig.set_wobble(0.0)
		limb_rig.set_pose(&"hugged")
	var tw := create_tween()
	tw.tween_method(_set_world_x, world_x, goal_x, 0.65).set_ease(Tween.EASE_OUT)


## True when the baby's sideways body overlaps [centre ± half] (D-021).
func overlaps_lateral(centre: float, half: float) -> bool:
	return lateral.overlaps(centre, half, float(Config.movement()["baby_half_width_px"]))


func get_occupied_lanes() -> Array[int]:
	return lateral.rows_touched(
		Config.lane()["y_offsets_px"], Config.lane_band_half_px(),
		float(Config.movement()["baby_half_width_px"])
	)


func get_state_name() -> String:
	return String(State.keys()[state])


func _apply_lane_visuals(_snap_y: bool) -> void:
	var nearest: int = lateral.nearest_row(Config.lane()["y_offsets_px"])
	if nearest != current_lane:
		current_lane = nearest
		EventBus.lane_changed.emit(current_lane)
	position.y = FLOOR_BASELINE_Y + lateral.y


func _start_step_tween(dist: float, dur: float) -> void:
	var target: float = _clamp_x_against_static_blocks(world_x + dist)
	state = State.STEPPING
	if limb_rig != null:
		limb_rig.set_pose(&"stepping")
	_step_target_x = target
	_step_tween = create_tween()
	_step_tween.tween_method(_set_world_x, world_x, target, dur).set_ease(Tween.EASE_OUT)
	_step_tween.finished.connect(func() -> void:
		if state == State.STEPPING:
			state = State.IDLE
			if limb_rig != null:
				limb_rig.set_pose(&"idle")
	)


func _finish_step_tween_instantly() -> void:
	if _step_tween != null and _step_tween.is_valid():
		_step_tween.kill()
		_set_world_x(_step_target_x)


func _kill_movement_tweens() -> void:
	if _step_tween != null and _step_tween.is_valid():
		_step_tween.kill()
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()


func _set_world_x(x_val: float) -> void:
	var clamped: float = clampf(x_val, 0.0, Config.total_world_length())
	clamped = _clamp_x_against_static_blocks(clamped)
	world_x = clamped
	position.x = world_x


## True when a static block overlaps the baby sideways while the baby is already past its
## front face, i.e. the block is alongside rather than ahead (D-021).
func _beside_static_block() -> bool:
	for blk in active_static_blocks:
		if is_instance_valid(blk) and world_x > float(blk.get("world_x")) + BLOCK_FACE_TOL_PX:
			if (blk as HazardBase).hits_baby(self):
				return true
	return false


func _clamp_x_against_static_blocks(target_x: float) -> float:
	var best_x: float = target_x
	for blk in active_static_blocks:
		if not is_instance_valid(blk) or not (blk as HazardBase).hits_baby(self):
			continue
		var left_edge: float = float(blk.get("world_x"))
		var width_val: float = float(blk.get("block_width"))
		if world_x <= left_edge + BLOCK_FACE_TOL_PX and best_x >= left_edge:
			best_x = minf(best_x, left_edge)
		elif world_x > left_edge + BLOCK_FACE_TOL_PX and world_x < left_edge + width_val:
			best_x = minf(best_x, left_edge)
	return best_x


func _check_wobble_fall() -> void:
	if state == State.BRACED and not bool(Config.brace()["can_fall_while_braced"]):
		return
	var stage_cfg: Dictionary = Config.stage(String(stage))
	if wobble_model.has_fallen(stage_cfg):
		_kill_movement_tweens()
		_armed_slide_dist = 0.0
		_brace_entering = false
		_brace_exiting = false
		var cause: String = "%s:%s" % [wobble_model.fall_direction(), wobble_model.last_cause]
		state = State.FALLEN
		_state_timer = float(stage_cfg["stun_after_fall"])
		combo = 0
		last_side = 0
		last_step_time = -1.0
		wobble_model.reset()
		if limb_rig != null:
			limb_rig.set_pose(&"fallen")
			limb_rig.set_wobble(0.0)
		GameState.record_fall(stage, world_x, cause)
		_check_sleepy()


func _check_sleepy() -> bool:
	if state == State.SLEEPY or state == State.HUGGED:
		return false
	if GameState.is_sleepy():
		_kill_movement_tweens()
		_armed_slide_dist = 0.0
		_brace_held = false
		_brace_entering = false
		_brace_exiting = false
		active_event = null
		state = State.SLEEPY
		if limb_rig != null:
			limb_rig.set_pose(&"sleepy")
		EventBus.sleepy.emit()
		return true
	return false


func _get_zone_speed_mult() -> float:
	var mult: float = 1.0
	for z in active_zones:
		if is_instance_valid(z) and (z as HazardBase).hits_baby(self):
			if str(z.get("behavior")) == "slow_zone":
				mult *= float(Config.hazard("pillow_pile")["step_length_mult"])
	return mult


func _get_puddle_kick_mult() -> float:
	var mult: float = 1.0
	for z in active_zones:
		if is_instance_valid(z) and (z as HazardBase).hits_baby(self):
			if str(z.get("behavior")) == "slide_zone":
				mult *= float(Config.hazard("spill_puddle")["wobble_kick_mult"])
	return mult


func _get_rug_non_perfect_kick() -> float:
	for z in active_zones:
		if is_instance_valid(z) and (z as HazardBase).hits_baby(self):
			if str(z.get("behavior")) == "trip_zone":
				return float(Config.hazard("rug_edge")["non_perfect_wobble_kick"])
	return 0.0


func _get_active_puddle_zone() -> Node:
	for z in active_zones:
		if is_instance_valid(z) and (z as HazardBase).hits_baby(self):
			if str(z.get("behavior")) == "slide_zone":
				return z
	return null


func _check_puddle_exit_slide() -> void:
	if _armed_slide_dist <= 0.0 or _armed_puddle_zone == null:
		return
	if state not in [State.IDLE, State.STEPPING]:
		return
	if not is_instance_valid(_armed_puddle_zone) or not active_zones.has(_armed_puddle_zone):
		var dist: float = _armed_slide_dist
		_armed_slide_dist = 0.0
		_armed_puddle_zone = null
		var slide_target: float = _clamp_x_against_static_blocks(world_x + dist)
		if _slide_tween != null and _slide_tween.is_valid():
			_slide_tween.kill()
		_slide_tween = create_tween()
		_slide_tween.tween_method(_set_world_x, world_x, slide_target, 0.24).set_ease(Tween.EASE_OUT)
		EventBus.puddle_slid.emit(world_x, current_lane)


func _on_pause_changed(paused: bool) -> void:
	touch_lateral_axis = 0.0
	touch_lean_back = 0.0
	if paused:
		_brace_held = false
		if _brace_entering:
			_brace_entering = false
		if _step_tween != null and _step_tween.is_valid():
			_step_tween.pause()
		if _slide_tween != null and _slide_tween.is_valid():
			_slide_tween.pause()
	else:
		if _step_tween != null and _step_tween.is_valid():
			_step_tween.play()
		if _slide_tween != null and _slide_tween.is_valid():
			_slide_tween.play()
