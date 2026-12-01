class_name WobbleModel
extends RefCounted
## Pure inverted-pendulum balance simulation (MC-04), two axes (D-019).
## `wobble` = roll (side, -left/+right). `pitch` = fore/aft (+forward/-back).
## Forward momentum tilts the pitch balance point forward; each step pulls pitch toward it,
## so stopping suddenly at speed leaves the baby leaning and it topples forward.
## Injectable RNG allows deterministic unit tests and scripted rhythm verification.

var wobble: float = 0.0
var wobble_vel: float = 0.0
var pitch: float = 0.0
var pitch_vel: float = 0.0
var momentum: float = 0.0
var last_cause: String = "balanced"
var rng: RandomNumberGenerator


func _init(seed_val: int = 0) -> void:
	rng = RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()


func reset() -> void:
	wobble = 0.0
	wobble_vel = 0.0
	pitch = 0.0
	pitch_vel = 0.0
	momentum = 0.0
	last_cause = "balanced"


## Advances inverted-pendulum instability, ambient jitter, and damping for one frame.
func tick(dt: float, stage_cfg: Dictionary, zone_instability_mult: float = 1.0) -> void:
	var k: float = float(stage_cfg["instability"]) * zone_instability_mult
	var jitter: float = float(stage_cfg["ambient_jitter"])
	var damping: float = float(stage_cfg["damping"])

	wobble_vel += k * wobble * dt
	wobble_vel += rng.randf_range(-1.0, 1.0) * jitter * dt
	wobble_vel *= maxf(0.0, 1.0 - damping * dt)
	wobble += wobble_vel * dt


## Advances fore/aft balance: momentum smoothing (forward px/s), pitch pendulum, jitter,
## and the held lean-back input (0..1).
func tick_pitch(
	dt: float,
	stage_cfg: Dictionary,
	forward_speed: float,
	lean_back: float,
	momentum_tau: float,
	zone_instability_mult: float = 1.0
) -> void:
	momentum += (forward_speed - momentum) * (1.0 - exp(-dt / maxf(0.001, momentum_tau)))
	pitch_vel += float(stage_cfg["pitch_instability"]) * zone_instability_mult * pitch * dt
	pitch_vel += rng.randf_range(-1.0, 1.0) * float(stage_cfg["ambient_jitter"]) * dt
	if lean_back > 0.0:
		pitch_vel -= lean_back * float(stage_cfg["lean_back_rate"]) * dt
		if pitch < 0.0:
			last_cause = "leaned_back_too_far"
	pitch_vel *= maxf(0.0, 1.0 - float(stage_cfg["damping"]) * dt)
	pitch += pitch_vel * dt


## Sideways movement leans the baby toward its travel direction (lateral_norm in -1..1).
func apply_lateral(dt: float, lateral_norm: float, stage_cfg: Dictionary) -> void:
	if lateral_norm == 0.0:
		return
	wobble_vel += lateral_norm * float(stage_cfg["lateral_lean"]) * dt
	if absf(lateral_norm) > 0.5:
		last_cause = "fast_sidestep"


## Pitch balance point for the current momentum (forward lean while moving fast).
func lean_target(stage_cfg: Dictionary) -> float:
	var ref: float = maxf(1.0, float(stage_cfg["momentum_ref_speed"]))
	return clampf(momentum / ref, 0.0, 1.0) * float(stage_cfg["pitch_lean_at_ref"])


## Applies Brace stabilization decay (MC-04, MC-06).
func tick_braced(dt: float, stabilize_rate: float) -> void:
	wobble_vel = 0.0
	pitch_vel = 0.0
	momentum = 0.0
	wobble *= exp(-stabilize_rate * dt)
	pitch *= exp(-stabilize_rate * dt)
	if absf(wobble) < 0.001:
		wobble = 0.0
	if absf(pitch) < 0.001:
		pitch = 0.0
	last_cause = "braced"


## Applies step sway, recovery, mash kicks, and optional rug trip kick (MC-04).
func apply_step(
	side: int,
	step_grade: StringName,
	stage_cfg: Dictionary,
	assist_disable_mash: bool = false,
	kick_mult: float = 1.0,
	rug_non_perfect_kick: float = 0.0
) -> void:
	var rec_dict: Dictionary = stage_cfg["recovery"]
	match step_grade:
		&"perfect", &"good", &"early", &"late":
			var sway: float = float(stage_cfg["sway_per_step"]) * kick_mult
			wobble_vel += float(side) * sway
			var rec: float = float(rec_dict[String(step_grade)])
			wobble *= (1.0 - rec)
			_apply_step_pitch(step_grade, rec, stage_cfg, kick_mult)
			if step_grade != &"perfect" and rug_non_perfect_kick > 0.0:
				wobble += float(side) * rug_non_perfect_kick * kick_mult
				last_cause = "rug_trip_%s" % String(step_grade)
			elif step_grade == &"early" or step_grade == &"late":
				last_cause = "bad_rhythm_%s" % String(step_grade)
			else:
				last_cause = "step_%s" % String(step_grade)
		&"same_hand":
			if not assist_disable_mash:
				wobble += float(side) * float(stage_cfg["same_hand_kick"]) * kick_mult
				last_cause = "same_hand"
		&"too_fast":
			if not assist_disable_mash:
				var sign_val: float = -1.0 if rng.randf() < 0.5 else 1.0
				wobble += sign_val * float(stage_cfg["too_fast_kick"]) * kick_mult
				last_cause = "too_fast_mash"


## Feet catch the body: pitch moves toward the momentum lean target; early steps
## pitch forward, late steps pitch back.
func _apply_step_pitch(step_grade: StringName, rec: float, stage_cfg: Dictionary, kick_mult: float) -> void:
	var target: float = lean_target(stage_cfg)
	pitch = target + (pitch - target) * (1.0 - rec)
	pitch_vel *= (1.0 - rec)
	if step_grade == &"early":
		pitch_vel += float(stage_cfg["pitch_early_kick"]) * kick_mult
	elif step_grade == &"late":
		pitch_vel -= float(stage_cfg["pitch_late_kick"]) * kick_mult


func kick(amount: float, cause: String) -> void:
	wobble += amount
	last_cause = cause


func kick_random(magnitude: float, cause: String) -> void:
	var sign_val: float = -1.0 if rng.randf() < 0.5 else 1.0
	wobble += sign_val * magnitude
	last_cause = cause


func kick_pitch(amount: float, cause: String) -> void:
	pitch += amount
	last_cause = cause


## Combined tilt of both axes (0 = upright).
func tilt() -> float:
	return Vector2(wobble, pitch).length()


func has_fallen(stage_cfg: Dictionary) -> bool:
	return tilt() >= float(stage_cfg["fall_threshold"])


## Which way the baby is going over: "forward", "backward" or "side".
func fall_direction() -> String:
	if absf(pitch) > absf(wobble):
		return "forward" if pitch > 0.0 else "backward"
	return "side"
