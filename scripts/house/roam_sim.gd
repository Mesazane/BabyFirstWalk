class_name RoamSim
extends RefCounted
## Random roaming on the floor plane (D-045), pure logic (no nodes) so tests can step it headless.
## Used by the playgroup hazards: a ball pushed by a kid and a ride-on car. The roamer keeps a heading,
## picks a new random one every turn_sec (+- turn_jitter_sec) and whenever its body would leave its
## room (rect shrunk by margin_m) or touch a collider; it turns toward the wanted heading at turn_rate
## (rad/s; "snap_turn" turns at once, like a ball bouncing off a wall) and slows down in sharp turns.
## The body is a capsule: centre `pos`, from -back_m to +front_m along the heading, radius `radius`.
## A "trailing" body (the kid behind a ball, the car's tail) only blocks on its front end: the room
## rect is shrunk by back_m instead, so the tail stays inside the room whichever way the body turns
## (else a body against a wall could never turn away: its tail would be in the wall).

var cfg: Dictionary = {}
var bounds: Rect2 = Rect2()
var collision: FloorCollision = null
var rng := RandomNumberGenerator.new()

var pos: Vector2 = Vector2.ZERO
var heading: Vector2 = Vector2.RIGHT
var wanted: Vector2 = Vector2.RIGHT
var radius: float = 0.2
var front_m: float = 0.0
var back_m: float = 0.0
var trailing: bool = false
var pause_t: float = 0.0
var turn_t: float = 0.0
var odometer: float = 0.0  ## metres moved so far (rolling / walking animation)
var turns: int = 0  ## new headings picked so far (tests)


func f(key: String, default: float) -> float:
	return float(cfg.get(key, default))


## `seed_value` makes each hazard's random path repeatable for a given level start.
func setup(p_cfg: Dictionary, p_bounds: Rect2, p_collision: FloorCollision, start: Vector2, p_radius: float,
		p_front: float, p_back: float, seed_value: int, p_trailing: bool = false) -> void:
	cfg = p_cfg
	collision = p_collision
	radius = p_radius
	front_m = p_front
	back_m = p_back
	trailing = p_trailing
	bounds = p_bounds.grow(-f("margin_m", 0.3) - (back_m if trailing else 0.0))
	rng.seed = seed_value
	pos = start
	pause_t = f("start_pause_sec", 0.0)
	_pick_heading(true)
	heading = wanted


func step(dt: float) -> void:
	if pause_t > 0.0:
		pause_t -= dt
		return
	turn_t -= dt
	if turn_t <= 0.0:
		_pick_heading(false)
	_turn_toward(dt)
	var spd: float = f("speed_mps", 0.5) * clampf(heading.dot(wanted), 0.25, 1.0)
	var next: Vector2 = pos + heading * spd * dt
	if blocked_at(next, heading):
		if bool(cfg.get("snap_turn", false)):
			_pick_heading(false)
			heading = wanted
		elif heading.dot(wanted) > 0.95:
			_pick_heading(false)  # still turning toward a free heading: keep it until the turn is done
		return
	odometer += pos.distance_to(next)
	pos = next


## True when the capsule at `p` facing `dir` leaves the room or touches a collider.
func blocked_at(p: Vector2, dir: Vector2) -> bool:
	var pts: Array[Vector2] = _points(p, dir)
	if trailing:
		pts.resize(1)  # the front end only
	for c in pts:
		if not bounds.grow(-radius).has_point(c):
			return true
		if collision != null and collision.blocked(c, radius):
			return true
	return false


## Centre line end points of the capsule.
func _points(p: Vector2, dir: Vector2) -> Array[Vector2]:
	return [p + dir * front_m, p - dir * back_m]


## Distance from `p` to the body surface (negative inside).
func distance_to(p: Vector2) -> float:
	return p.distance_to(closest_point(p)) - radius


func closest_point(p: Vector2) -> Vector2:
	var a: Vector2 = pos - heading * back_m
	var b: Vector2 = pos + heading * front_m
	return Geometry2D.get_closest_point_to_segment(p, a, b)


## A random free heading (tries several; keeps the current one if none is free). `any` = no bias.
func _pick_heading(any: bool) -> void:
	turns += 1
	turn_t = maxf(0.3, f("turn_sec", 2.5) + rng.randf_range(-1.0, 1.0) * f("turn_jitter_sec", 1.0))
	var probe: float = maxf(0.25, radius + front_m)
	for i in range(12):
		var ang: float = rng.randf() * TAU
		var d := Vector2(cos(ang), sin(ang))
		if not any and i < 6 and d.dot(heading) < -0.2:
			continue  # prefer not to turn right round unless nothing else is free
		if not blocked_at(pos + d * probe, d):
			wanted = d
			return
	wanted = -heading


func _turn_toward(dt: float) -> void:
	if bool(cfg.get("snap_turn", false)):
		heading = wanted
		return
	var a: float = heading.angle_to(wanted)
	var max_step: float = f("turn_rate", 2.0) * dt
	heading = heading.rotated(clampf(a, -max_step, max_step)).normalized()


## After bumping Bean: head away from `from` and wait a moment.
func bounce_from(from: Vector2, wait_sec: float) -> void:
	var away: Vector2 = (pos - from)
	if away.length() < 0.001:
		away = -heading
	wanted = away.normalized()
	turn_t = f("turn_sec", 2.5)
	pause_t = wait_sec
