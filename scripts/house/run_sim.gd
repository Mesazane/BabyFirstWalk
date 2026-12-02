class_name RunSim
extends RefCounted
## Toddler run physics (D-025). Legs: tap left/right alternately to stride (each stride adds speed and
## catches the forward fall). Arms: hold left/right to stick that arm out and pull the lean that way;
## hold both to steady the wobble and lean back, at a speed cost. Heading turns toward the aim point.
## Balance is an unstable 2D lean (x = pitch forward, y = roll right): 1.0 in either axis is a fall.
## Pure logic on the floor plane (Vector2 = world x, z), deterministic (seeded RNG).

const LEFT := 0
const RIGHT := 1

var cfg: Dictionary = {}
var collision: FloorCollision = null
var rng := RandomNumberGenerator.new()

var pos: Vector2 = Vector2.ZERO
var yaw: float = 0.0
var speed: float = 0.0
var yaw_rate: float = 0.0
var lean: Vector2 = Vector2.ZERO
var lean_vel: Vector2 = Vector2.ZERO
var last_leg: int = -1
var since_stride: float = 99.0
var stride_phase: float = 0.0  ## animation phase, +0.5 per stride
var phase_goal: float = 0.0
var arm_l: bool = false
var arm_r: bool = false
var fallen_t: float = 0.0
var fall_dir_local: Vector2 = Vector2.ZERO  ## (forward, right)
var speed_mult: float = 1.0
var events: Array[Dictionary] = []


func setup(run_cfg: Dictionary, coll: FloorCollision, start_pos: Vector2, start_yaw: float, seed_value: int = 7) -> void:
	cfg = run_cfg
	collision = coll
	rng.seed = seed_value
	reset_pose(start_pos, start_yaw)


func reset_pose(p: Vector2, y: float) -> void:
	pos = p
	yaw = y
	speed = 0.0
	yaw_rate = 0.0
	lean = Vector2.ZERO
	lean_vel = Vector2.ZERO
	last_leg = -1
	since_stride = 99.0
	fallen_t = 0.0


func f(key: String) -> float:
	return float(cfg.get(key, 0.0))


func forward() -> Vector2:
	return Vector2(cos(yaw), sin(yaw))


func right() -> Vector2:
	return Vector2(-sin(yaw), cos(yaw))


func is_fallen() -> bool:
	return fallen_t > 0.0


func max_speed() -> float:
	var m: float = f("max_speed") * speed_mult
	if arm_l and arm_r:
		m *= f("both_arms_speed_mult")
	return m


## A leg tap. Returns the grade: &"good", &"same_leg" or &"too_fast" (ignored while fallen).
func stride(side: int) -> StringName:
	if is_fallen():
		return &""
	var grade: StringName = &"good"
	if side == last_leg:
		grade = &"same_leg"
	elif since_stride < f("min_interval"):
		grade = &"too_fast"
	var s: float = -1.0 if side == LEFT else 1.0
	match grade:
		&"good":
			speed = minf(max_speed(), speed + f("stride_impulse") * speed_mult * (1.0 - 0.5 * speed / maxf(0.1, max_speed())))
			var jitter: float = 1.0 + rng.randf_range(-1.0, 1.0) * f("roll_kick_jitter")
			lean_vel.y += s * f("roll_kick") * jitter
			lean.x *= 1.0 - f("stride_catch")
			lean_vel.x = lean_vel.x * 0.5 + f("stride_pitch_kick")
		&"same_leg":
			speed = minf(max_speed(), speed + f("stride_impulse") * 0.3)
			lean_vel.y += s * f("same_leg_roll_kick")
		&"too_fast":
			lean_vel.x += f("too_fast_pitch_kick")
	last_leg = side
	since_stride = 0.0
	phase_goal += 0.5
	events.append({"type": "stride", "side": side, "grade": grade})
	return grade


func step(dt: float, arms_left: bool, arms_right: bool, aim: Vector2) -> void:
	arm_l = arms_left
	arm_r = arms_right
	since_stride += dt
	stride_phase = move_toward(stride_phase, phase_goal, dt * maxf(2.2, speed * 2.2))
	if fallen_t > 0.0:
		fallen_t -= dt
		speed = move_toward(speed, 0.0, f("decel") * 3.0 * dt)
		if fallen_t <= 0.0:
			reset_pose(pos, yaw)
			events.append({"type": "recover"})
		return
	_steer(dt, aim)
	_update_speed(dt)
	_update_lean(dt)
	_move(dt)


func _steer(dt: float, aim: Vector2) -> void:
	var to_aim: Vector2 = aim - pos
	var prev: float = yaw
	if to_aim.length() > 0.35:
		var desired: float = atan2(to_aim.y, to_aim.x)
		var rate: float = f("turn_rate") / (1.0 + speed * f("turn_rate_speed_falloff"))
		var diff: float = wrapf(desired - yaw, -PI, PI)
		yaw += clampf(diff, -rate * dt, rate * dt)
	yaw_rate = wrapf(yaw - prev, -PI, PI) / maxf(dt, 0.0001)


func _update_speed(dt: float) -> void:
	speed -= speed * f("drag") * dt
	if since_stride > 0.45:
		speed = move_toward(speed, 0.0, f("decel") * dt)
	speed = clampf(speed, 0.0, max_speed() * 1.05)


func _update_lean(dt: float) -> void:
	# Standing still is stable; the faster the run, the more the lean runs away by itself.
	var speed_frac: float = clampf(speed / maxf(0.1, f("max_speed")), 0.0, 1.0)
	var acc: Vector2 = lean * f("instability") * (speed_frac * 1.2 - 0.2)
	# Running pitches the body forward; strides catch it (see stride()).
	acc.x += speed_frac * f("pitch_speed_drift")
	# Turning throws the body to the outside of the curve.
	acc.y += -yaw_rate * speed * f("centrifugal")
	acc += Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * f("ambient_noise") * (0.3 + speed_frac)
	var damp: Vector2 = Vector2(f("damping"), f("damping"))
	if arm_l and arm_r:
		damp.y = f("both_arms_damping")
		damp.x = f("damping") * 1.5
		acc.x -= f("arms_pitch_torque")
	elif arm_l:
		acc.y -= f("arm_torque")
	elif arm_r:
		acc.y += f("arm_torque")
	acc -= Vector2(lean_vel.x * damp.x, lean_vel.y * damp.y)
	lean_vel += acc * dt
	lean += lean_vel * dt
	var fl: float = f("fall_lean")
	if absf(lean.x) > fl or absf(lean.y) > fl:
		_fall(lean)


func _move(dt: float) -> void:
	var to: Vector2 = pos + forward() * speed * dt
	if collision == null:
		pos = to
		return
	var r: float = f("body_radius")
	var pushed: Vector2 = collision.push_out(to, r)
	var lost: float = (to - pushed).length()
	pos = pushed
	if lost > 0.0005:
		# Hitting something: a fast hit is a bonk (fall backward), a slow one just scrapes speed off.
		var into: float = lost / maxf(0.0001, speed * dt)
		if speed > f("bonk_speed") and into > 0.5:
			events.append({"type": "bonk"})
			_fall(Vector2(-1.0, 0.0))
		else:
			speed *= clampf(1.0 - into * 0.6, 0.0, 1.0)


func _fall(lean_dir: Vector2) -> void:
	var d: Vector2 = lean_dir.normalized() if lean_dir.length() > 0.0001 else Vector2(1, 0)
	fall_dir_local = d
	fallen_t = f("fall_time")
	speed *= 0.3
	events.append({"type": "fall", "dir_local": fall_dir_local})


## Something knocked Bean over (Mochi the cat, D-030): falls toward `dir_world`. Ignored while down.
func knock_over(dir_world: Vector2) -> void:
	if is_fallen():
		return
	var d: Vector2 = dir_world.normalized() if dir_world.length() > 0.0001 else -forward()
	lean = Vector2.ZERO
	lean_vel = Vector2.ZERO
	_fall(Vector2(d.dot(forward()), d.dot(right())))
	events[events.size() - 1]["cause"] = "knock"
