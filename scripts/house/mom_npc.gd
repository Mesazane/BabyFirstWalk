class_name MomNpc
extends Node3D
## Mama in the living room (D-025). Starts facing away (looking out of the window); when Bean calls
## she turns around, kneels and opens her arms; at the goal she hugs. The model faces +Z.
## Floor (D-027): she stands on the floor height under her (rug), and every frame the model is shifted so
## the lowest point of her animated mesh rests exactly on it (kneeling knees do not sink, feet do not float).

var cfg: Dictionary = {}
var model: Node3D = null
var anim: AnimationPlayer = null
const MOM_CLUSTER_VERTS := 40  ## Mama's animation moves many small bones (knees, feet): keep them separate
var turned: bool = false
var floor_map: FloorMap = null
var floor_contact: FloorContact = null
var _tween: Tween = null


func setup(mom_cfg: Dictionary, at: Vector2) -> void:
	cfg = mom_cfg
	model = ModelFit.build({"path": str(cfg.get("model", "")), "height_m": float(cfg.get("height_m", 1.68))})
	add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap: Variant = model.get_meta("anim_player", null)
	anim = ap as AnimationPlayer if ap is AnimationPlayer else null
	position = Vector3(at.x, floor_map.height_at(at) if floor_map != null else 0.0, at.y)
	floor_contact = FloorContact.for_model(model, str(cfg.get("model", "")), [], MOM_CLUSTER_VERTS)
	face(HouseConfig.vec2(cfg.get("face_start", [0, -1])))
	_play(str(cfg.get("anim_idle", "idle")))
	_add_shadow()


func _add_shadow() -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.38
	cyl.bottom_radius = 0.38
	cyl.height = 0.004
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.16, 0.1, 0.08, 0.3)
	cyl.material = m
	mi.mesh = cyl
	mi.position.y = 0.004
	add_child(mi)


func _process(_delta: float) -> void:
	ground()


## Shifts the model so the lowest point of the animated mesh sits on the floor under Mama.
func ground() -> void:
	if floor_contact == null or model == null or not is_inside_tree():
		return
	if anim != null and anim.is_playing():
		anim.advance(0.0)  # make the skeleton match this frame's animation before measuring
	model.position.y -= floor_contact.lowest_y() - global_position.y


static func yaw_for(dir: Vector2) -> float:
	return atan2(dir.x, dir.y)


func face(dir: Vector2) -> void:
	if dir.length() > 0.001:
		rotation.y = yaw_for(dir)


func floor_pos() -> Vector2:
	return Vector2(position.x, position.z)


## Turns toward `target` over `seconds`, then kneels with open arms.
func turn_to(target: Vector2, seconds: float) -> void:
	if turned:
		return
	turned = true
	var goal_yaw: float = yaw_for(target - floor_pos())
	goal_yaw = rotation.y + wrapf(goal_yaw - rotation.y, -PI, PI)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", goal_yaw, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void: _play(str(cfg.get("anim_kneel", "mom_idle"))))


## Keeps looking at the baby after turning (small corrections only).
func track(target: Vector2, delta: float) -> void:
	if not turned or (_tween != null and _tween.is_running()):
		return
	var goal: float = yaw_for(target - floor_pos())
	rotation.y = lerp_angle(rotation.y, goal, 1.0 - exp(-3.0 * delta))


func hug() -> void:
	_play(str(cfg.get("anim_hug", "mom_hug")))


func _play(anim_name: String) -> void:
	if anim == null or not anim.has_animation(anim_name):
		return
	var a: Animation = anim.get_animation(anim_name)
	if a != null and anim_name != str(cfg.get("anim_hug", "mom_hug")):
		a.loop_mode = Animation.LOOP_LINEAR
	anim.play(anim_name, 0.35)
