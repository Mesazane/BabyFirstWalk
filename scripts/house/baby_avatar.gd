class_name BabyAvatar
extends Node3D
## House-mode view of Baby "Bean" (D-025): the skinned baby_bean.glb posed bone by bone.
## Crawl: two-bone IK puts each hand on its simulated contact point and aims each thigh at its knee
## point, so what you see is exactly what the balance sim uses. Run: procedural stride, arm poses from
## the Q/E arm keys, body lean from the balance state. Falls tip the whole body toward the fall side.
## Bone rotations are "global deltas" d in skeleton space (global pose = d * global rest).
## Skeleton axes: +Y up, +Z the baby's front, +X the baby's left.
## Floor (D-027): after every pose, a FloorContact built from the mesh finds the lowest point of the
## posed body; if it is below the floor, the whole body is lifted by that much (ground_lift), so no part
## of Bean ever sinks into the floor (falls, strides, the stand-up transition included).

const MODEL := preload("res://assets/models/baby/baby_bean.glb")
const KID_SHIRT_SHADER := preload("res://shaders/kid_shirt.gdshader")
const MODEL_SCALE := 0.1874
const POSE_BONES: Array[String] = [
	"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r",
]
const X_AXIS := Vector3(1, 0, 0)
const NEG_X := Vector3(-1, 0, 0)
const Z_AXIS := Vector3(0, 0, 1)
const FLOOR_CLEARANCE := 0.002

var cfg: Dictionary = {}
var crawl_cfg: Dictionary = {}
var run_cfg: Dictionary = {}
var world_scale: float = 1.0  ## skeleton unit -> metres

var body: Node3D
var model: Node3D
var skel: Skeleton3D
var shadow: MeshInstance3D
var bubble: Label3D
var zzz: Label3D
var floor_contact: FloorContact
## Floor heights (rugs) of the house; null = flat floor at y = 0 (title preview, unit tests).
var floor_map: FloorMap = null
var _floor_y: float = 0.0
## How far the floor moved the body this frame: > 0 pushed up out of the floor, < 0 settled a fallen
## body down onto it, 0 = nothing to correct.
var ground_lift: float = 0.0

var _id: Dictionary = {}
var _parent: Dictionary = {}
var _rest_pos: Dictionary = {}
var _rest_rot: Dictionary = {}
var _cur: Dictionary = {}
var _cur_hip_h: float = 0.3
var _cur_body_rot: Quaternion = Quaternion.IDENTITY
var _fall_amount: float = 0.0
var _bubble_t: float = 0.0
var _fx_t: float = 0.0


func setup(avatar_cfg: Dictionary, c_cfg: Dictionary, r_cfg: Dictionary) -> void:
	cfg = avatar_cfg
	crawl_cfg = c_cfg
	run_cfg = r_cfg
	var s: float = float(cfg.get("scale", 1.0))
	world_scale = MODEL_SCALE * s
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	model = MODEL.instantiate() as Node3D
	model.name = "Model"
	body.add_child(model)
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	skel = found[0] as Skeleton3D
	for i in range(skel.get_bone_count()):
		_id[skel.get_bone_name(i)] = i
	for b in POSE_BONES + ["middle_01_l", "middle_01_r", "ball_l", "ball_r", "Root"]:
		if not _id.has(b):
			continue
		var i: int = _id[b]
		var rest: Transform3D = skel.get_bone_global_rest(i)
		_rest_pos[b] = rest.origin
		_rest_rot[b] = rest.basis.get_rotation_quaternion()
		var p: int = skel.get_bone_parent(i)
		_parent[b] = skel.get_bone_name(p) if p >= 0 else ""
	# Skeleton front (+Z) -> avatar forward (+X); skeleton left (+X) -> avatar -Z.
	var fit := Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)).scaled(Vector3.ONE * world_scale)
	var hips: Vector3 = (_rest_pos["thigh_l"] + _rest_pos["thigh_r"]) * 0.5
	model.transform = Transform3D(fit, -(fit * hips))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_contact = FloorContact.for_model(model, MODEL.resource_path, POSE_BONES)
	_build_fx()


func _build_fx() -> void:
	shadow = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	var r: float = float(cfg.get("shadow_radius_m", 0.3))
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.004
	cyl.radial_segments = 24
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.16, 0.1, 0.08, 0.3)
	cyl.material = sm
	shadow.mesh = cyl
	shadow.position = Vector3(0.1, 0.004, 0)
	shadow.scale = Vector3(1.3, 1, 0.8)
	add_child(shadow)
	bubble = _label("MAMAA!", 72, Color("#E8575A"))
	bubble.position = Vector3(0, 1.25, 0)
	add_child(bubble)
	zzz = _label("Zzz", 64, Color("#5C8DE6"))
	zzz.position = Vector3(0, 0.75, 0)
	add_child(zzz)


func _label(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_modulate = Color("#4A3428")
	l.outline_size = 14
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.visible = false
	return l


func show_bubble(text: String, seconds: float = 1.8) -> void:
	bubble.text = text
	bubble.visible = true
	_bubble_t = seconds


func set_sleepy(on: bool) -> void:
	zzz.visible = on


func _process(delta: float) -> void:
	_fx_t += delta
	if _bubble_t > 0.0:
		_bubble_t -= delta
		bubble.position.y = 1.25 + sin(_fx_t * 9.0) * 0.03
		if _bubble_t <= 0.0:
			bubble.visible = false
	if zzz.visible:
		zzz.position.y = 0.75 + fmod(_fx_t * 0.15, 0.2)


# --- placement ----------------------------------------------------------------------------------

func _place_root(p: Vector2, yaw: float, footprint: Array = []) -> void:
	# Stand on the highest floor (rug) under the body: rising is instant (never inside the rug),
	# stepping down settles over a few frames.
	var target: float = 0.0
	if floor_map != null:
		target = floor_map.max_height([p] + footprint)
	_floor_y = target if target >= _floor_y else move_toward(_floor_y, target, 0.25 * get_process_delta_time() + 0.002)
	position = Vector3(p.x, _floor_y, p.y)
	rotation = Vector3(0.0, -yaw, 0.0)


## World floor height (rug top) under a floor point.
func _floor_at(p: Vector2) -> float:
	return floor_map.height_at(p) if floor_map != null else 0.0


## Body lean: x = pitch forward, y = roll right (radians).
static func _lean_quat(lean: Vector2) -> Quaternion:
	return Quaternion(Vector3(1, 0, 0), lean.y) * Quaternion(Vector3(0, 0, 1), -lean.x)


## Body rotation for a fall toward `dir_local` (forward, right): `pitch` / `roll` radians at full fall.
func _fall_lean(dir_local: Vector2, amount: float, pitch: float = 1.35, roll: float = 1.35) -> Vector2:
	if dir_local.length() < 0.001:
		return Vector2.ZERO
	var n: Vector2 = dir_local.normalized()
	return Vector2(n.x * pitch, n.y * roll) * amount


# --- crawl ----------------------------------------------------------------------------------------

## Crawl pose; `stand_blend` 0..1 blends toward the standing pose (stand-up transition).
func show_crawl(c: CrawlSim, delta: float, stand_blend: float = 0.0) -> void:
	_place_root(c.pos, c.yaw, [c.chest_point()] + c.limb_pos)
	_fall_amount = move_toward(_fall_amount, 1.0 if c.is_fallen() else 0.0, delta * (4.0 if c.is_fallen() else 2.0))
	var tl: Vector2 = c.tilt_local()
	# The crawling body already leans forward, so a face-plant needs far less pitch than a side roll.
	var fall: Vector2 = _fall_lean(c.fall_dir_local, 1.0, float(cfg.get("crawl_fall_pitch", 0.5)), float(cfg.get("crawl_fall_roll", 1.2)))
	var lean: Vector2 = Vector2(tl.x * 0.25, tl.y * 0.35).lerp(fall, _fall_amount)
	var hip_h: float = _crawl_hip_height(c)
	var target_rot: Quaternion = _lean_quat(lean)
	var a: float = 1.0 - exp(-float(cfg.get("pose_smooth", 16.0)) * delta)
	_cur_hip_h = lerpf(_cur_hip_h, lerpf(hip_h, float(cfg.get("stand_hip_h", 0.44)), stand_blend) - 0.08 * _fall_amount, a)
	_cur_body_rot = _cur_body_rot.slerp(target_rot, a)
	body.position = Vector3(0.0, _cur_hip_h, 0.0)
	body.quaternion = _cur_body_rot
	var crawl_d: Dictionary = _crawl_targets(c, hip_h)
	if stand_blend > 0.0:
		var stand_d: Dictionary = _run_targets(null, false, false, &"idle")
		var e: float = smoothstep(0.0, 1.0, stand_blend)
		for k in crawl_d.keys():
			crawl_d[k] = (crawl_d[k] as Quaternion).slerp(stand_d[k], e)
	# IK needs to stay glued to the contact points, so it uses a stiffer smoothing than other poses.
	_apply(crawl_d, minf(1.0, a * 1.8) if _fall_amount < 0.01 else a)
	_ground()


func _crawl_hip_height(c: CrawlSim) -> float:
	var lt: float = _len("thigh_l", "calf_l") * world_scale
	var base: float = float(cfg.get("crawl_hip_h", 0.24))
	var h: float = base
	for i in [CrawlSim.LK, CrawlSim.RK]:
		if not c.limb_planted[i]:
			continue
		var hip: Vector2 = c.to_world(c.anchor_offset(i))
		var d: float = hip.distance_to(c.limb_pos[i])
		h = minf(h, sqrt(maxf(0.0, lt * lt - d * d)) + float(cfg.get("knee_contact_h", 0.045)))
	return clampf(h, 0.12, base)


func _crawl_targets(c: CrawlSim, hip_h: float) -> Dictionary:
	var d: Dictionary = {}
	var la: float = (_len("upperarm_l", "lowerarm_l") + _len("lowerarm_l", "hand_l")) * world_scale * 0.95
	var sh_h: float = float(cfg.get("crawl_chest_h", 0.29))
	for i in [CrawlSim.LH, CrawlSim.RH]:
		if not c.limb_planted[i]:
			continue
		var sh: Vector2 = c.to_world(c.anchor_offset(i))
		var hd: float = sh.distance_to(c.limb_pos[i])
		sh_h = minf(sh_h, sqrt(maxf(0.0, la * la - hd * hd)) + float(cfg.get("hand_contact_h", 0.035)))
	sh_h = maxf(sh_h, hip_h + 0.02)
	var bend: float = atan2(float(crawl_cfg.get("body_len", 0.22)), sh_h - hip_h)
	_spine(d, bend, 0.15)
	var xf: Transform3D = skel.global_transform.affine_inverse()
	var fwd3 := Vector3(c.forward().x, 0.0, c.forward().y)
	var right3 := Vector3(c.right().x, 0.0, c.right().y)
	for s in ["l", "r"]:
		var side: float = -1.0 if s == "l" else 1.0
		var hi: int = CrawlSim.LH if s == "l" else CrawlSim.RH
		var ki: int = CrawlSim.LK if s == "l" else CrawlSim.RK
		# Arm: two-bone IK, elbow pointing back and out.
		var hp: Vector2 = c.limb_pos[hi]
		var hand_t: Vector3 = xf * Vector3(hp.x, _floor_at(hp) + c.limb_lift_height(hi) + float(cfg.get("hand_contact_h", 0.035)), hp.y)
		var pole: Vector3 = (xf.basis * (-fwd3 + Vector3.UP * 0.3 + right3 * side * 0.8)).normalized()
		_arm_ik(d, s, hand_t, pole, xf.basis * (fwd3 + Vector3.DOWN * float(cfg.get("hand_pitch", 0.35))))
		# Leg: thigh aims at the knee point, shin lies back along the floor, toes point back.
		var kp: Vector2 = c.limb_pos[ki]
		var knee_t: Vector3 = xf * Vector3(kp.x, _floor_at(kp) + c.limb_lift_height(ki) + float(cfg.get("knee_contact_h", 0.045)), kp.y)
		var hip_j: Vector3 = _pos(d, "thigh_" + s)
		d["thigh_" + s] = _aim("thigh_" + s, "calf_" + s, knee_t - hip_j)
		# Shin lies on the floor behind the knee, toes point back and up (nothing digs into the floor).
		d["calf_" + s] = _aim("calf_" + s, "foot_" + s, xf.basis * (-fwd3 + Vector3.UP * float(cfg.get("shin_rise", 0.05)) + right3 * side * 0.08))
		d["foot_" + s] = _aim("foot_" + s, "ball_" + s, xf.basis * (-fwd3 + Vector3.UP * float(cfg.get("toe_rise", 0.35)) + right3 * side * 0.1))
	return d


## Pelvis + spine bend forward by `bend` (from vertical); the head looks ahead.
func _spine(d: Dictionary, bend: float, head_tilt: float) -> void:
	d["pelvis"] = Quaternion(X_AXIS, bend * 0.5)
	for k in range(1, 4):
		d["spine_0%d" % k] = Quaternion(X_AXIS, bend * (0.5 + 0.5 * float(k) / 3.0))
	d["neck_01"] = Quaternion(X_AXIS, bend * 0.55)
	d["head"] = Quaternion(X_AXIS, head_tilt)
	d["clavicle_l"] = d["spine_03"]
	d["clavicle_r"] = d["spine_03"]


func _arm_ik(d: Dictionary, s: String, target: Vector3, pole: Vector3, hand_dir: Vector3) -> void:
	var up_b: String = "upperarm_" + s
	var lo_b: String = "lowerarm_" + s
	var ha_b: String = "hand_" + s
	var sh: Vector3 = _pos(d, up_b)
	var l1: float = _len(up_b, lo_b)
	var l2: float = _len(lo_b, ha_b)
	var to_t: Vector3 = target - sh
	var dist: float = clampf(to_t.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	var dir: Vector3 = to_t.normalized() if to_t.length() > 0.0001 else Vector3.DOWN
	var cos_a: float = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var pn: Vector3 = (pole - dir * pole.dot(dir))
	pn = pn.normalized() if pn.length() > 0.0001 else Vector3.UP
	var elbow: Vector3 = sh + dir * cos_a * l1 + pn * sqrt(maxf(0.0, 1.0 - cos_a * cos_a)) * l1
	d[up_b] = _aim(up_b, lo_b, elbow - sh)
	d[lo_b] = _aim(lo_b, ha_b, sh + dir * dist - elbow)
	d[ha_b] = _aim(ha_b, "middle_01_" + s, hand_dir)


# --- run ------------------------------------------------------------------------------------------

## `mood`: &"run", &"idle", &"call" (arms up) or &"hug" (arms reaching forward).
func show_run(r: RunSim, delta: float, mood: StringName = &"run") -> void:
	_place_root(r.pos, r.yaw)
	_fall_amount = move_toward(_fall_amount, 1.0 if r.is_fallen() else 0.0, delta * (4.0 if r.is_fallen() else 2.0))
	var max_lean: float = deg_to_rad(float(run_cfg.get("max_lean_deg", 34.0)))
	var lean: Vector2 = (r.lean * max_lean).lerp(_fall_lean(r.fall_dir_local, 1.0), _fall_amount)
	if mood == &"hug" or mood == &"push":
		lean = Vector2.ZERO
	var speed_frac: float = clampf(r.speed / maxf(0.1, float(run_cfg.get("max_speed", 2.7))), 0.0, 1.0)
	var bounce: float = absf(sin(r.stride_phase * TAU)) * 0.03 * speed_frac
	var hip_h: float = float(cfg.get("stand_hip_h", 0.44)) - bounce - 0.3 * _fall_amount
	var a: float = 1.0 - exp(-float(cfg.get("pose_smooth", 16.0)) * delta)
	_cur_hip_h = lerpf(_cur_hip_h, hip_h, a)
	_cur_body_rot = _cur_body_rot.slerp(_lean_quat(lean), a)
	body.position = Vector3(0.0, _cur_hip_h, 0.0)
	body.quaternion = _cur_body_rot
	_apply(_run_targets(r, r.arm_l, r.arm_r, mood), a)
	_ground()


## Playgroup kids (D-047) re-use Bean's model: `hue` (0..1) recolours the mint shirt (kid_shirt shader).
func recolor_shirt(hue: float) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in range(m.mesh.get_surface_count()):
			var sm := m.get_active_material(i) as StandardMaterial3D
			if sm == null or sm.albedo_texture == null or not str(sm.albedo_texture.resource_path).contains("albedo"):
				continue
			var mat := ShaderMaterial.new()
			mat.shader = KID_SHIRT_SHADER
			mat.set_shader_parameter("albedo_tex", sm.albedo_texture)
			mat.set_shader_parameter("shirt_hue", hue)
			m.set_surface_override_material(i, mat)


## Seated (a kid driving the ride-on car, D-047): hips at `seat_y` above the floor, thighs forward,
## shins down, hands forward on the wheel; the head bobs a little with `bob` (0..1).
func show_seated(p: Vector2, yaw: float, seat_y: float, delta: float, bob: float = 0.0) -> void:
	position = Vector3(p.x, _floor_at(p), p.y)
	rotation = Vector3(0.0, -yaw, 0.0)
	var a: float = 1.0 - exp(-float(cfg.get("pose_smooth", 16.0)) * delta) if delta > 0.0 else 1.0
	body.position = Vector3(0.0, seat_y + bob * 0.01, 0.0)
	body.quaternion = Quaternion.IDENTITY
	var d: Dictionary = {}
	_spine(d, 0.06, 0.05)
	for s in ["l", "r"]:
		var side: float = 1.0 if s == "l" else -1.0
		d["thigh_" + s] = _aim("thigh_" + s, "calf_" + s, Vector3(side * 0.12, -0.08, 1.0))
		d["calf_" + s] = _aim("calf_" + s, "foot_" + s, Vector3(side * 0.05, -1.0, 0.25))
		d["foot_" + s] = (d["calf_" + s] as Quaternion) * Quaternion(NEG_X, -0.6)
		d["upperarm_" + s] = _aim("upperarm_" + s, "lowerarm_" + s, Vector3(side * 0.3, -0.35, 1.0))
		d["lowerarm_" + s] = _aim("lowerarm_" + s, "hand_" + s, Vector3(side * 0.05, 0.05, 1.0))
		d["hand_" + s] = d["lowerarm_" + s]
	_apply(d, a)


## Floor collision: lifts the body until the lowest point of the posed mesh rests on the floor.
## While fallen, a body hovering above the floor also settles down onto it (it lies or sits on the floor).
func _ground() -> void:
	ground_lift = 0.0
	if floor_contact == null or not is_inside_tree():
		return
	var lo: float = floor_contact.lowest_y() - global_position.y
	if lo < FLOOR_CLEARANCE:
		ground_lift = FLOOR_CLEARANCE - lo
	elif _fall_amount > 0.0:
		ground_lift = (FLOOR_CLEARANCE - lo) * _fall_amount
	body.position.y += ground_lift


## Lowest point of the posed mesh above the floor (metres; negative = inside the floor).
func floor_clearance() -> float:
	return floor_contact.lowest_y() - global_position.y if floor_contact != null else 0.0


func _run_targets(r: RunSim, arm_l: bool, arm_r: bool, mood: StringName) -> Dictionary:
	var d: Dictionary = {}
	var speed_frac: float = 0.0
	var phase: float = 0.0
	if r != null:
		speed_frac = clampf(r.speed / maxf(0.1, float(run_cfg.get("max_speed", 2.7))), 0.0, 1.0)
		phase = r.stride_phase * TAU
	_spine(d, 0.08 + 0.22 * speed_frac, -0.05)
	var amp: float = 0.15 + 0.55 * speed_frac
	if r != null and r.is_fallen():
		amp = 0.1
	for s in ["l", "r"]:
		var side: float = 1.0 if s == "l" else -1.0  # skeleton +X is the baby's left
		var ph: float = phase if s == "l" else phase + PI
		var swing: float = sin(ph) * amp
		var bend: float = 0.12 + 0.9 * maxf(0.0, cos(ph)) * speed_frac
		var spread := Quaternion(Z_AXIS, side * 0.08)
		var thigh_dir: Vector3 = spread * (Quaternion(NEG_X, swing) * Vector3.DOWN)
		var calf_dir: Vector3 = spread * (Quaternion(NEG_X, swing - bend) * Vector3.DOWN)
		d["thigh_" + s] = _aim("thigh_" + s, "calf_" + s, thigh_dir)
		d["calf_" + s] = _aim("calf_" + s, "foot_" + s, calf_dir)
		d["foot_" + s] = (d["calf_" + s] as Quaternion) * Quaternion(NEG_X, -0.1)
		var out: bool = arm_l if s == "l" else arm_r
		var both: bool = arm_l and arm_r
		var upper: Vector3
		var lower: Vector3
		match mood:
			&"hug":
				upper = Vector3(side * 0.3, 0.3, 1.0)
				lower = Vector3(side * 0.05, 0.35, 1.0)
			&"push":  # a playgroup kid pushing a big ball (D-047): arms forward and down onto it
				upper = Vector3(side * 0.28, -0.45, 1.0)
				lower = Vector3(side * 0.08, -0.3, 1.0)
			&"call":
				upper = Vector3(side * 0.55, 1.0, 0.25)
				lower = Vector3(side * 0.3, 1.0, 0.4)
			_:
				if both:
					upper = Vector3(side * 0.55, 0.85, 0.15)
					lower = Vector3(side * 0.35, 1.0, 0.3)
				elif out:
					upper = Vector3(side * 1.0, 0.28, 0.05)
					lower = Vector3(side * 1.0, 0.45, 0.25)
				else:
					var arm_swing: float = -swing * 0.9
					upper = Quaternion(NEG_X, arm_swing) * Vector3(side * 0.42, -0.9, 0.0)
					lower = Quaternion(NEG_X, arm_swing + 0.5) * Vector3(side * 0.3, -0.9, 0.0)
		d["upperarm_" + s] = _aim("upperarm_" + s, "lowerarm_" + s, upper)
		d["lowerarm_" + s] = _aim("lowerarm_" + s, "hand_" + s, lower)
		d["hand_" + s] = _aim("hand_" + s, "middle_01_" + s, lower)
	if mood == &"call":
		d["head"] = Quaternion(X_AXIS, -0.35)
	return d


# --- skeleton helpers --------------------------------------------------------------------------------

func _len(a: String, b: String) -> float:
	return (_rest_pos[b] as Vector3).distance_to(_rest_pos[a])


## Rotation delta that turns bone `a` (pointing at child `b` in rest) toward `dir` (skeleton space).
func _aim(a: String, b: String, dir: Vector3) -> Quaternion:
	var rest_dir: Vector3 = ((_rest_pos[b] as Vector3) - (_rest_pos[a] as Vector3)).normalized()
	var to: Vector3 = dir.normalized()
	if to.length() < 0.5 or rest_dir.dot(to) < -0.9999:
		return Quaternion.IDENTITY
	return Quaternion(rest_dir, to)


func _delta(d: Dictionary, bone: String) -> Quaternion:
	if bone == "" or not d.has(bone):
		return Quaternion.IDENTITY
	return d[bone]


## Joint position in skeleton space for the delta set `d` (parents first).
func _pos(d: Dictionary, bone: String) -> Vector3:
	var p: String = _parent.get(bone, "")
	if p == "" or not _rest_pos.has(p):
		return _rest_pos[bone]
	return _pos(d, p) + _delta(d, p) * ((_rest_pos[bone] as Vector3) - (_rest_pos[p] as Vector3))


func _apply(target: Dictionary, blend: float) -> void:
	for b in POSE_BONES:
		var t: Quaternion = target.get(b, Quaternion.IDENTITY)
		var cur: Quaternion = _cur.get(b, t)
		_cur[b] = cur.slerp(t, blend).normalized()
	for b in POSE_BONES:
		var i: int = _id[b]
		var p: String = _parent[b]
		var pd: Quaternion = _cur.get(p, Quaternion.IDENTITY)
		var prest: Quaternion = _rest_rot.get(p, Quaternion.IDENTITY) if p != "" else Quaternion.IDENTITY
		skel.set_bone_pose_rotation(i, (prest.inverse() * pd.inverse() * (_cur[b] as Quaternion) * (_rest_rot[b] as Quaternion)).normalized())
