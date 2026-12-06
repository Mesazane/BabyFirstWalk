class_name CatNpc
extends Node3D
## Mochi the cat (D-030): walks a patrol path from data/house.json ("hazards.cat"), back and forth with a
## pause at each end. HouseLevel steps the patrol at the fixed sim rate (sim_step) and checks the hit;
## this node only presents it: model, coat shader, gallop played at walking pace, and the D-027 ground
## solve so no paw sinks into the floor or floats over a rug.
## The supplied model faces +X and its bind pose is Z-up, so it is fitted from its posed bounds.

const COAT_SHADER := preload("res://shaders/cat_coat.gdshader")
const CLUSTER_VERTS := 30

var cfg: Dictionary = {}
var path: Array[Vector2] = []
var pos: Vector2 = Vector2.ZERO
var heading: Vector2 = Vector2.RIGHT
var target: int = 1
var step_dir: int = 1
var pause_t: float = 0.0
var flee_t: float = 0.0
var moving: bool = false

var model: Node3D = null
var anim: AnimationPlayer = null
var floor_map: FloorMap = null
var floor_contact: FloorContact = null
var _shown_yaw: float = 0.0


func f(key: String, default: float) -> float:
	return float(cfg.get(key, default))


## Patrol only (no model): enough for tests of the path and the hit logic.
func setup_patrol(cat_cfg: Dictionary) -> void:
	cfg = cat_cfg
	path.clear()
	for p in cfg.get("path", []):
		path.append(HouseConfig.vec2(p))
	if path.is_empty():
		path.append(Vector2.ZERO)
	pos = path[0]
	target = mini(1, path.size() - 1)
	step_dir = 1
	pause_t = f("start_pause_sec", 0.0)
	flee_t = 0.0
	if path.size() > 1:
		heading = (path[1] - path[0]).normalized()
	_shown_yaw = yaw_for(heading)


## Full setup: call after the node is in the tree (the model is posed to measure it).
func setup(cat_cfg: Dictionary) -> void:
	setup_patrol(cat_cfg)
	var mpath: String = str(cfg.get("model", ""))
	if not ResourceLoader.exists(mpath):
		push_warning("CatNpc: missing model %s" % mpath)
		return
	model = (load(mpath) as PackedScene).instantiate() as Node3D
	add_child(model)
	anim = ModelFit.find_anim_player(model)
	_play_stand()
	var box: AABB = ModelFit.posed_aabb(model)
	var s: float = f("length_m", 0.75) / maxf(0.0001, maxf(box.size.x, box.size.z))
	model.scale = Vector3.ONE * s
	var c: Vector3 = box.get_center()
	model.position = -Vector3(c.x, box.position.y, c.z) * s
	var mat := ShaderMaterial.new()
	mat.shader = COAT_SHADER
	var coat: Dictionary = cfg.get("coat", {}) as Dictionary
	for key in ["back_color", "belly_color", "stripe_color"]:
		if coat.has(key):
			mat.set_shader_parameter(key, Color(str(coat[key])))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_contact = FloorContact.for_model(model, mpath, [], CLUSTER_VERTS)
	_add_shadow()
	present(0.0)


func _add_shadow() -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = f("length_m", 0.75) * 0.2
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 0.004
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.16, 0.1, 0.08, 0.28)
	cyl.material = m
	mi.mesh = cyl
	mi.scale = Vector3(1.7, 1.0, 0.75)
	mi.position.y = 0.004
	add_child(mi)


# --- patrol (fixed-rate, deterministic) -----------------------------------------------------------

func speed() -> float:
	var v: float = f("speed_mps", 0.55)
	if flee_t > 0.0:
		v *= f("flee_speed_mult", 2.0)
	return v


func sim_step(dt: float) -> void:
	flee_t = maxf(0.0, flee_t - dt)
	if pause_t > 0.0 and flee_t <= 0.0:
		pause_t -= dt
		moving = false
		return
	if path.size() < 2:
		moving = false
		return
	var left: float = speed() * dt
	moving = true
	while left > 0.0:
		var goal: Vector2 = path[target]
		var d: Vector2 = goal - pos
		var dist: float = d.length()
		if dist > 0.0001:
			heading = d / dist
		if dist > left:
			pos += heading * left
			return
		pos = goal
		left -= dist
		var nxt: int = target + step_dir
		if nxt < 0 or nxt >= path.size():
			# An end of the path always means a rest, even mid-scamper: running straight back
			# would bump Bean again the moment his immunity ends.
			step_dir = -step_dir
			target += step_dir
			flee_t = 0.0
			pause_t = f("pause_sec", 1.2)
			moving = false
			return
		target = nxt


## Body as a segment (tail-side point, head-side point) on the floor.
func body_segment() -> Array[Vector2]:
	var half: float = f("body_half_len_m", 0.2)
	return [pos - heading * half, pos + heading * half]


## Distance from `p` to the cat's body segment (0 on the spine).
func distance_to(p: Vector2) -> float:
	var seg: Array[Vector2] = body_segment()
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1]))


func closest_point(p: Vector2) -> Vector2:
	var seg: Array[Vector2] = body_segment()
	return Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])


## After bumping Bean the cat scampers on (no pause) for flee_sec.
func bumped() -> void:
	flee_t = f("flee_sec", 1.2)
	pause_t = 0.0


# --- presentation -----------------------------------------------------------------------------------

static func yaw_for(dir: Vector2) -> float:
	return atan2(-dir.y, dir.x)  # the model faces +X


func present(delta: float) -> void:
	var h: float = floor_map.height_at(pos) if floor_map != null else 0.0
	position = Vector3(pos.x, h, pos.y)
	var goal: float = yaw_for(heading)
	_shown_yaw = goal if delta <= 0.0 else lerp_angle(_shown_yaw, goal, 1.0 - exp(-f("turn_smooth", 8.0) * delta))
	rotation.y = _shown_yaw
	if anim != null:
		var an: String = str(cfg.get("anim", ""))
		if moving and anim.has_animation(an):
			if anim.current_animation != an:
				var a: Animation = anim.get_animation(an)
				a.loop_mode = Animation.LOOP_LINEAR
				anim.play(an)
			anim.speed_scale = speed() / maxf(0.01, f("anim_ref_speed_mps", 1.0))
		elif not moving:
			_play_stand()
	ground()


func _play_stand() -> void:
	if anim == null:
		return
	var an: String = str(cfg.get("anim", ""))
	if not anim.has_animation(an):
		return
	if anim.current_animation != an:
		anim.play(an)
	anim.speed_scale = 0.0
	anim.seek(f("stand_frame_sec", 1.125), true)


## Shifts the model so the lowest point of the posed mesh rests on the floor (D-027 pattern).
func ground() -> void:
	if floor_contact == null or model == null or not is_inside_tree():
		return
	if anim != null and anim.is_playing():
		anim.advance(0.0)
	model.position.y -= floor_contact.lowest_y() - global_position.y


## Lowest point of the cat's mesh relative to its floor (tests: ~0 = standing on it).
func floor_clearance() -> float:
	if floor_contact == null:
		return 0.0
	return floor_contact.lowest_y() - global_position.y
