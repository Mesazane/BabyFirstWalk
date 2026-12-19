class_name PlayHazards
extends Node3D
## The playgroup hazards (D-045, look D-047) from "hazards.ball_kids" / "hazards.car": each is a RoamSim
## (random roaming in its room or "area") plus its figure. The kids are Bean's own model (BabyAvatar,
## a little bigger, shirt recoloured): walking with arms out behind a big striped ball, or seated in the
## ride-on car (assets/models/toys/ride_on_car.glb, made in Blender for this game). HouseLevel steps them
## at the sim rate (sim_step) and asks for the nearest one to Bean (nearest); present() poses them.

## One roaming hazard: kind "ball" (sim pos = the ball's centre, the kid walks behind it) or "car"
## (sim pos = the car's centre).
class Hazard:
	var kind: StringName
	var name: String
	var cfg: Dictionary
	var sim := RoamSim.new()
	var node: Node3D
	var ball: Node3D = null
	var kid: BabyAvatar = null
	var pose := RunSim.new()  ## drives BabyAvatar.show_run for a walking kid (never stepped)
	var yaw: float = 0.0
	var shown_odo: float = 0.0  ## sim.odometer at the last present()
	var bob: float = 0.0

var hazards: Array[Hazard] = []
var floor_map: FloorMap = null


## Builds every hazard in `hz` ("ball_kids" list + shared "ball_kid" numbers, "car"). `visual` = false
## builds the sims only (tests).
func setup(hz: Dictionary, collision: FloorCollision, visual: bool = true) -> void:
	var shared: Dictionary = hz.get("ball_kid", {}) as Dictionary
	var i: int = 0
	for e in hz.get("ball_kids", []):
		var c: Dictionary = shared.duplicate()
		c.merge(e as Dictionary, true)
		c["snap_turn"] = true  # a ball bounces off walls
		_add(&"ball", c, collision, visual, i)
		i += 1
	var car: Dictionary = hz.get("car", {}) as Dictionary
	if not car.is_empty():
		_add(&"car", car, collision, visual, i)


## The roaming rect: the room, or its "area" (room-local x0, z0, x1, z1).
static func roam_rect(c: Dictionary) -> Rect2:
	var room: Dictionary = HouseConfig.room(str(c.get("room", "")))
	if not c.has("area"):
		return HouseConfig.room_rect(room)
	var a: Array = c["area"]
	var p0: Vector2 = HouseConfig.room_point(room, [a[0], a[1]])
	var p1: Vector2 = HouseConfig.room_point(room, [a[2], a[3]])
	return Rect2(p0, p1 - p0)


func _add(kind: StringName, c: Dictionary, collision: FloorCollision, visual: bool, index: int) -> void:
	var h := Hazard.new()
	h.kind = kind
	h.cfg = c
	h.name = str(c.get("name", "A kid"))
	var start: Vector2 = HouseConfig.room_point(HouseConfig.room(str(c.get("room", ""))), c.get("start", [0, 0]))
	var seed_value: int = hash(h.name) + index
	if kind == &"ball":
		var r: float = float(c.get("ball_radius_m", 0.24))
		h.sim.setup(c, roam_rect(c), collision, start, r, 0.0, r + _kid_gap(c), seed_value, true)
	else:
		var w: float = float(c.get("width_m", 0.55))
		var half: float = maxf(0.0, float(c.get("length_m", 0.95)) * 0.5 - w * 0.5)
		h.sim.setup(c, roam_rect(c), collision, start, w * 0.5, half, half, seed_value, true)
	hazards.append(h)
	if visual:
		_build_visual(h)


## Ball centre to the kid's hips: the kid stands just behind the ball with arms out.
static func _kid_gap(c: Dictionary) -> float:
	return float(c.get("kid_gap_m", 0.2)) * float(c.get("kid_scale", 1.0))


func _build_visual(h: Hazard) -> void:
	h.node = Node3D.new()
	h.node.name = h.name
	add_child(h.node)
	h.kid = _make_kid(h.cfg)
	add_child(h.kid)  # world placed (BabyAvatar sets its own position and yaw)
	if h.kind == &"ball":
		var r: float = float(h.cfg.get("ball_radius_m", 0.24))
		h.ball = PlayFigures.ball(Color(str(h.cfg.get("ball_color", "#7FC4F0"))), r)
		h.ball.position.y = r
		h.node.add_child(h.ball)
		h.node.add_child(PlayFigures.shadow(r + 0.06))
	else:
		var car: Node3D = ModelFit.build({"path": str(h.cfg.get("model", "")), "max_extent_m": float(h.cfg.get("length_m", 0.95))})
		h.node.add_child(car)
		h.node.add_child(PlayFigures.shadow(float(h.cfg.get("length_m", 0.95)) * 0.55))
	h.yaw = atan2(h.sim.heading.x, h.sim.heading.y)
	_place(h, 0.0)


## Bean's model, scaled up by kid_scale, with its own shirt colour.
func _make_kid(c: Dictionary) -> BabyAvatar:
	var k: float = float(c.get("kid_scale", 1.1))
	var av_cfg: Dictionary = HouseConfig.section("avatar").duplicate()
	av_cfg["scale"] = float(av_cfg.get("scale", 1.0)) * k
	av_cfg["stand_hip_h"] = float(av_cfg.get("stand_hip_h", 0.44)) * k
	av_cfg["shadow_radius_m"] = float(av_cfg.get("shadow_radius_m", 0.3)) * k * 0.7
	var av := BabyAvatar.new()
	av.name = "Kid_%s" % str(c.get("name", ""))
	av.setup(av_cfg, HouseConfig.section("crawl"), HouseConfig.section("run"))
	av.floor_map = floor_map
	av.recolor_shirt(float(c.get("shirt_hue", 0.95)))
	return av


func sim_step(dt: float) -> void:
	for h in hazards:
		h.sim.step(dt)


## Nearest hazard to any probe: {"hazard": Hazard, "dist": float, "from": probe} ({} when none).
func nearest(probes: Array[Vector2]) -> Dictionary:
	var best: Dictionary = {}
	for h in hazards:
		for p in probes:
			var d: float = h.sim.distance_to(p)
			if best.is_empty() or d < float(best["dist"]):
				best = {"hazard": h, "dist": d, "from": p}
	return best


func present(delta: float) -> void:
	for h in hazards:
		if h.node != null:
			_place(h, delta)


func _place(h: Hazard, delta: float) -> void:
	var p: Vector2 = h.sim.pos
	var y: float = floor_map.height_at(p) if floor_map != null else 0.0
	h.node.position = Vector3(p.x, y, p.y)
	var target: float = atan2(h.sim.heading.x, h.sim.heading.y)
	h.yaw = lerp_angle(h.yaw, target, clampf(delta * 10.0, 0.0, 1.0)) if delta > 0.0 else target
	h.node.rotation.y = h.yaw
	var fwd := Vector2(sin(h.yaw), cos(h.yaw))
	var step_len: float = h.sim.odometer - h.shown_odo
	h.shown_odo = h.sim.odometer
	var dt: float = maxf(delta, 0.0001)
	if h.kind == &"ball":
		var r: float = float(h.cfg.get("ball_radius_m", 0.24))
		h.ball.rotate_object_local(Vector3.RIGHT, step_len / maxf(0.01, r))  # rolls along local +Z
		h.pose.pos = p - fwd * (r + _kid_gap(h.cfg))
		h.pose.yaw = fwd.angle()
		h.pose.speed = lerpf(h.pose.speed, step_len / dt, clampf(delta * 6.0, 0.0, 1.0))
		h.pose.stride_phase += step_len / maxf(0.1, float(h.cfg.get("kid_stride_m", 0.3)))
		h.kid.show_run(h.pose, delta, &"push")
	else:
		if step_len > 0.0:
			h.bob += delta * 9.0
		var back: float = float(h.cfg.get("seat_back_m", 0.1))
		h.kid.show_seated(p - fwd * back, fwd.angle(), float(h.cfg.get("seat_y_m", 0.42)), delta, absf(sin(h.bob)))


## After a bump: back off from Bean and wait.
func bumped(h: Hazard, bean_pos: Vector2) -> void:
	h.sim.bounce_from(bean_pos, float(h.cfg.get("bump_wait_sec", 0.8)))
