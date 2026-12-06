class_name CrawlSim
extends RefCounted
## Crawl physics (D-025), "one key per limb": hold a limb key to lift that hand/knee, it reaches toward
## the aim point (mouse on the floor), release to plant it. The body follows the planted limbs
## (2D rigid fit), and balance is the centre of mass against the support polygon of the planted limbs.
## When the COM leaves the polygon the baby tips toward that side and falls if it goes too far.
## Pure logic on the floor plane (Vector2 = world x, z): deterministic, no engine physics.

const LH := 0
const RH := 1
const LK := 2
const RK := 3
const LIMB_COUNT := 4
const LIMB_KEYS: Array[String] = ["Q", "E", "A", "D"]

var cfg: Dictionary = {}
var collision: FloorCollision = null

var pos: Vector2 = Vector2.ZERO  ## pelvis on the floor plane
var yaw: float = 0.0  ## forward = (cos yaw, sin yaw)
var limb_pos: Array[Vector2] = []
var limb_planted: Array[bool] = []
var limb_lift_t: Array[float] = []
var limb_moved: Array[float] = []
var tilt: Vector2 = Vector2.ZERO  ## COM displacement from tipping (world metres)
var tilt_vel: Vector2 = Vector2.ZERO
var fallen_t: float = 0.0
var fall_dir_local: Vector2 = Vector2.ZERO  ## (forward, right) unit vector of the last fall
var speed_mult: float = 1.0
var events: Array[Dictionary] = []

var support_outside: float = -1.0  ## >0 when the COM is outside the support polygon
var pivot_dir: float = 0.0  ## latched turn side while pivoting (D-029): -1 left, +1 right, 0 none
var _turn_cache: float = 0.0  ## pivot angle of the current step
var _needs_release: Array[bool] = [false, false, false, false]


func setup(crawl_cfg: Dictionary, coll: FloorCollision, start_pos: Vector2, start_yaw: float) -> void:
	cfg = crawl_cfg
	collision = coll
	reset_pose(start_pos, start_yaw)


func reset_pose(p: Vector2, y: float) -> void:
	pos = p
	yaw = y
	limb_pos.clear()
	limb_planted.clear()
	limb_lift_t.clear()
	limb_moved.clear()
	for i in range(LIMB_COUNT):
		var lp: Vector2 = neutral_world(i)
		if collision != null:
			lp = collision.push_out(lp, f("limb_radius"))
		limb_pos.append(lp)
		limb_planted.append(true)
		limb_lift_t.append(0.0)
		limb_moved.append(0.0)
	tilt = Vector2.ZERO
	tilt_vel = Vector2.ZERO
	fallen_t = 0.0
	pivot_dir = 0.0
	_turn_cache = 0.0


func f(key: String) -> float:
	return float(cfg.get(key, 0.0))


func forward() -> Vector2:
	return Vector2(cos(yaw), sin(yaw))


func right() -> Vector2:
	return Vector2(-sin(yaw), cos(yaw))


## Body-frame (forward, right) offset -> world floor point.
func to_world(off: Vector2, p: Vector2 = pos, y: float = yaw) -> Vector2:
	return p + Vector2(cos(y), sin(y)) * off.x + Vector2(-sin(y), cos(y)) * off.y


func to_local(w: Vector2) -> Vector2:
	var d: Vector2 = w - pos
	return Vector2(d.dot(forward()), d.dot(right()))


static func is_hand(i: int) -> bool:
	return i == LH or i == RH


static func side_sign(i: int) -> float:
	return -1.0 if i == LH or i == LK else 1.0


func neutral_offset(i: int) -> Vector2:
	var n: Variant = cfg.get("hand_neutral" if is_hand(i) else "knee_neutral", [0, 0])
	return Vector2(float(n[0]), float(n[1]) * side_sign(i))


func anchor_offset(i: int) -> Vector2:
	if is_hand(i):
		return Vector2(f("body_len"), f("shoulder_half") * side_sign(i))
	return Vector2(0.0, f("hip_half") * side_sign(i))


func neutral_world(i: int) -> Vector2:
	return to_world(neutral_offset(i))


func com_point() -> Vector2:
	return to_world(Vector2(f("body_len") * f("com_fwd_frac"), 0.0)) + tilt


func chest_point() -> Vector2:
	return to_world(Vector2(f("body_len"), 0.0))


func is_fallen() -> bool:
	return fallen_t > 0.0


func planted_count() -> int:
	var n: int = 0
	for b in limb_planted:
		if b:
			n += 1
	return n


func support_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(LIMB_COUNT):
		if limb_planted[i]:
			pts.append(limb_pos[i])
	return pts


## Tilt in body frame (forward, right), normalised so 1.0 = falling.
func tilt_local() -> Vector2:
	var fd: float = maxf(0.001, f("fall_dist"))
	return Vector2(tilt.dot(forward()), tilt.dot(right())) / fd


func limb_lift_height(i: int) -> float:
	if limb_planted[i]:
		return 0.0
	return f("lift_height") * minf(1.0, limb_lift_t[i] / 0.1)


## Signed angle (radians) from the body's forward to the aim direction, seen from the pelvis.
func aim_angle(aim: Vector2) -> float:
	var d: Vector2 = aim - pos
	if d.length() < 0.001:
		return 0.0
	return wrapf(d.angle() - yaw, -PI, PI)


## Signed pivot angle for this aim (0 = no pivot). D-029: when the aim is more than pivot_min_deg off
## the heading, each lifted limb steps to where it would sit on a body turned by up to pivot_step_deg
## about a point between hips and shoulders, so a 90 or 180 degree turn is a few crawl cycles instead of
## a stall (the plain reach clamp keeps hands ahead of the body, which can only crab or back up).
## Once pivoting it keeps going until within pivot_exit_deg. Near 180 degrees the turn side is latched so it does not flip between left and right.
func pivot_angle(aim: Vector2) -> float:
	var a: float = aim_angle(aim)
	var min_a: float = deg_to_rad(f("pivot_min_deg"))
	# Hysteresis: start past pivot_min_deg, keep turning until within pivot_exit_deg.
	var gate: float = min_a if pivot_dir == 0.0 else minf(min_a, deg_to_rad(f("pivot_exit_deg")))
	if min_a <= 0.0 or absf(a) <= gate:
		pivot_dir = 0.0
		return 0.0
	if pivot_dir == 0.0 or absf(a) < deg_to_rad(f("pivot_latch_deg")):
		pivot_dir = signf(a) if a != 0.0 else 1.0
	var mag: float = absf(a) if signf(a) == pivot_dir else TAU - absf(a)
	return pivot_dir * minf(mag, deg_to_rad(f("pivot_step_deg")))


## Pelvis position and yaw of the virtual body turned by `turn` about the pivot point.
func pivot_frame(turn: float) -> Array:
	var piv: Vector2 = to_world(Vector2(f("body_len") * f("pivot_fwd_frac"), 0.0))
	return [piv + (pos - piv).rotated(turn), yaw + turn]


## Where a lifted limb reaches for: the aim point clamped to that limb's reach and side, or, while
## pivoting (D-029), its neutral spot on the turned body. Same reach and side rules either way.
func limb_target(i: int, aim: Vector2) -> Vector2:
	var hand: bool = is_hand(i)
	var bias: float = f("hand_fwd_bias" if hand else "knee_fwd_bias")
	var reach: float = f("hand_reach" if hand else "knee_reach")
	var centre: Vector2 = neutral_world(i) + forward() * bias
	var fp: Vector2 = pos
	var fy: float = yaw
	var t: Vector2 = aim
	var turn: float = _turn_cache
	if turn != 0.0:
		var fr: Array = pivot_frame(turn)
		fp = fr[0]
		fy = fr[1]
		t = to_world(neutral_offset(i), fp, fy) + Vector2(cos(fy), sin(fy)) * bias * f("pivot_fwd_keep")
	if t.distance_to(centre) > reach:
		t = centre + (t - centre).normalized() * reach
	# Keep each limb on its own side of the body and hands ahead of knees (in the turned frame).
	var d: Vector2 = t - fp
	var fwd := Vector2(cos(fy), sin(fy))
	var rgt := Vector2(-sin(fy), cos(fy))
	var loc := Vector2(d.dot(fwd), d.dot(rgt))
	var s: float = side_sign(i)
	loc.y = s * maxf(s * loc.y, 0.03)
	if hand:
		loc.x = maxf(loc.x, f("body_len") * 0.55)
	else:
		loc.x = minf(loc.x, f("body_len") - 0.06)
	return to_world(loc, fp, fy)


func step(dt: float, lift: Array, aim: Vector2) -> void:
	if fallen_t > 0.0:
		fallen_t -= dt
		if fallen_t <= 0.0:
			_recover(lift)
		return
	_update_limb_states(lift)
	_turn_cache = pivot_angle(aim)
	_move_lifted_limbs(dt, aim)
	_fit_body(dt)
	_update_tipping(dt)


func _update_limb_states(lift: Array) -> void:
	for i in range(LIMB_COUNT):
		var want_lift: bool = bool(lift[i]) if i < lift.size() else false
		if _needs_release[i]:
			if want_lift:
				continue
			_needs_release[i] = false
		if want_lift and limb_planted[i]:
			limb_planted[i] = false
			limb_lift_t[i] = 0.0
			limb_moved[i] = 0.0
			events.append({"type": "lift", "limb": i})
		elif not want_lift and not limb_planted[i] and limb_lift_t[i] >= f("min_lift_time"):
			# A quick tap still finishes a short swing, so tapping moves the limb too.
			limb_planted[i] = true
			events.append({"type": "plant", "limb": i, "dist": limb_moved[i]})


func _move_lifted_limbs(dt: float, aim: Vector2) -> void:
	var max_step: float = f("limb_speed") * speed_mult * dt
	var r: float = f("limb_radius")
	for i in range(LIMB_COUNT):
		if limb_planted[i]:
			# A planted limb left far behind by a turn gets dragged along.
			var n: Vector2 = neutral_world(i)
			var leash: float = f("hand_reach" if is_hand(i) else "knee_reach") * 1.7
			if limb_pos[i].distance_to(n) > leash:
				var dragged: Vector2 = n + (limb_pos[i] - n).normalized() * leash
				limb_pos[i] = collision.push_out(dragged, r) if collision != null else dragged
			continue
		limb_lift_t[i] += dt
		var target: Vector2 = limb_target(i, aim)
		var from: Vector2 = limb_pos[i]
		var to: Vector2 = from.move_toward(target, max_step)
		if collision != null:
			to = collision.sweep(from, to, r)
		limb_moved[i] += from.distance_to(to)
		limb_pos[i] = to


## 2D Procrustes fit of the neutral limb offsets onto the planted limbs.
func fit_target() -> Dictionary:
	var offs: Array[Vector2] = []
	var pts: Array[Vector2] = []
	for i in range(LIMB_COUNT):
		if limb_planted[i]:
			offs.append(neutral_offset(i))
			pts.append(limb_pos[i])
	if pts.is_empty():
		return {"pos": pos, "yaw": yaw}
	var co := Vector2.ZERO
	var cp := Vector2.ZERO
	for k in range(pts.size()):
		co += offs[k]
		cp += pts[k]
	co /= float(pts.size())
	cp /= float(pts.size())
	var y: float = yaw
	if pts.size() >= 2:
		var s_cross: float = 0.0
		var s_dot: float = 0.0
		for k in range(pts.size()):
			var a: Vector2 = offs[k] - co
			var b: Vector2 = pts[k] - cp
			s_cross += a.x * b.y - a.y * b.x
			s_dot += a.dot(b)
		y = atan2(s_cross, s_dot)
		# The spine also turns toward the hands: heading = knees-midpoint -> hands-midpoint
		# (lifted limbs count at their neutral spot), so reaching sideways steers the crawl.
		var hands_mid: Vector2 = (_limb_or_neutral(LH) + _limb_or_neutral(RH)) * 0.5
		var knees_mid: Vector2 = (_limb_or_neutral(LK) + _limb_or_neutral(RK)) * 0.5
		var axis: Vector2 = hands_mid - knees_mid
		if axis.length() > 0.05:
			y = y + wrapf(axis.angle() - y, -PI, PI) * f("spine_steer")
	var rotated_co: Vector2 = co.rotated(y)
	return {"pos": cp - rotated_co, "yaw": y}


func _limb_or_neutral(i: int) -> Vector2:
	return limb_pos[i] if limb_planted[i] else neutral_world(i)


func _fit_body(dt: float) -> void:
	var t: Dictionary = fit_target()
	var a_pos: float = 1.0 - exp(-f("body_follow") * dt)
	var a_yaw: float = 1.0 - exp(-f("yaw_follow") * dt)
	var new_pos: Vector2 = pos.lerp(t["pos"], a_pos)
	yaw = lerp_angle(yaw, float(t["yaw"]), a_yaw)
	if collision != null:
		var r: float = f("body_radius")
		pos = new_pos
		var push_hip: Vector2 = collision.push_out(pos, r) - pos
		var chest: Vector2 = chest_point()
		var push_chest: Vector2 = collision.push_out(chest, r) - chest
		var push: Vector2 = push_hip + push_chest
		if push.length() > 0.0:
			pos += push
	else:
		pos = new_pos


func _update_tipping(dt: float) -> void:
	var pts: PackedVector2Array = support_points()
	var com: Vector2 = com_point()
	if pts.is_empty():
		_fall(tilt if tilt.length() > 0.001 else forward())
		return
	var res: Array = support_distance(com, pts, f("support_margin"))
	support_outside = float(res[0])
	var closest: Vector2 = res[1]
	if support_outside > 0.0:
		var n: Vector2 = (com - closest).normalized()
		tilt_vel += n * f("tip_gain") * support_outside * dt
	else:
		tilt_vel += -tilt * f("tip_recover") * dt
	tilt_vel -= tilt_vel * minf(1.0, f("tip_damp") * dt)
	tilt += tilt_vel * dt
	if tilt.length() > f("fall_dist"):
		_fall(tilt)


## [outside_distance, closest_point]: distance of `p` outside the support shape (negative inside),
## where the shape is the convex hull of `pts` grown by `margin`.
static func support_distance(p: Vector2, pts: PackedVector2Array, margin: float) -> Array:
	if pts.size() == 1:
		return [p.distance_to(pts[0]) - margin, pts[0]]
	if pts.size() == 2:
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, pts[0], pts[1])
		return [p.distance_to(c) - margin, c]
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	var best_d: float = INF
	var best_c: Vector2 = pts[0]
	for k in range(hull.size() - 1):
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, hull[k], hull[k + 1])
		var d: float = p.distance_to(c)
		if d < best_d:
			best_d = d
			best_c = c
	if Geometry2D.is_point_in_polygon(p, hull):
		return [-best_d - margin, best_c]
	return [best_d - margin, best_c]


func _fall(dir_world: Vector2) -> void:
	var d: Vector2 = dir_world.normalized() if dir_world.length() > 0.0001 else forward()
	fall_dir_local = Vector2(d.dot(forward()), d.dot(right()))
	fallen_t = f("fall_time")
	events.append({"type": "fall", "dir_local": fall_dir_local})


func _recover(lift: Array) -> void:
	# Sit back up a little away from where we tipped, all four limbs planted.
	var back: Vector2 = -(forward() * fall_dir_local.x + right() * fall_dir_local.y) * 0.04
	var p: Vector2 = pos + back
	if collision != null:
		p = collision.push_out(p, f("body_radius"))
	reset_pose(p, yaw)
	for i in range(LIMB_COUNT):
		_needs_release[i] = i < lift.size() and bool(lift[i])
	events.append({"type": "recover"})


## Something knocked Bean over (Mochi the cat, D-030): falls away from `dir_world`'s opposite, i.e.
## in the direction of `dir_world`. Ignored while already down.
func knock_over(dir_world: Vector2) -> void:
	if is_fallen():
		return
	tilt = Vector2.ZERO
	tilt_vel = Vector2.ZERO
	_fall(dir_world)
	events[events.size() - 1]["cause"] = "knock"
