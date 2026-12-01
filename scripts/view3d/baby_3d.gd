class_name Baby3D
extends Node3D
## 3D view of Baby "Bean" (A-01/A-08), built from primitives in scenes/view3d/baby_3d.tscn.
## Mirrors the LimbRig animation state every frame (stage, pose, swings, bounce, spin, nod, wobble)
## and the Baby's balance, so all feedback stays driven by the gameplay sim. Faces +X (run direction).
## bind_preview() drives it from a LimbRig alone (title screen). Pose angles are rig art constants.

const CRAWL_TORSO_PITCH := -1.25
const CRAWL_HEAD_LIFT := 1.0
const CRAWL_THIGH := 0.2
const CRAWL_KNEE := -1.5
const SIT_THIGH := 1.45
const SIT_KNEE := -1.45
const STAND_ARMS_UP := 2.5
const EVENT_ARMS_UP := 2.2
const WALK_ARMS_OUT := 0.9
const HUG_ARMS := 1.5
const BONK_ARM := 2.8
const BONK_LEAN := 0.35
const LEG_SWING_GAIN := 0.45
const ARM_SWING_GAIN := 0.5
const STEP_KNEE_BEND := 0.6
const UPRIGHT_HIP_H := 0.28
const CRAWL_HIP_H := 0.17
const SIT_HIP_H := 0.07
const FALLEN_HIP_H := 0.12
const WORRIED_WOBBLE := 0.7

var rig: LimbRig = null
var baby: Baby = null
var mapper: ViewMapper = null
var max_roll_rad: float = deg_to_rad(18.0)
var max_pitch_rad: float = deg_to_rad(22.0)
var fall_roll_rad: float = deg_to_rad(70.0)
var pose_smooth: float = 14.0

var _cur: Dictionary = {}
var _fx_t: float = 0.0
var _fall_sign: float = 1.0
var _last_roll: float = 0.0
var _last_pitch: float = 0.0

@onready var body: Node3D = $Body
@onready var torso: Node3D = $Body/Torso
@onready var head: Node3D = $Body/Torso/Head
@onready var eyes: Node3D = $Body/Torso/Head/Eyes
@onready var arm_l: Node3D = $Body/Torso/ArmL
@onready var arm_r: Node3D = $Body/Torso/ArmR
@onready var leg_l: Node3D = $Body/LegL
@onready var leg_r: Node3D = $Body/LegR
@onready var knee_l: Node3D = $Body/LegL/Knee
@onready var knee_r: Node3D = $Body/LegR/Knee
@onready var shadow: MeshInstance3D = $Shadow
@onready var bonk_stars: Node3D = $FX/BonkStars
@onready var sweat: Node3D = $FX/Sweat
@onready var zzz: Label3D = $FX/Zzz


func bind(baby_node: Baby, view_mapper: ViewMapper, baby_cfg: Dictionary) -> void:
	baby = baby_node
	rig = baby_node.limb_rig
	mapper = view_mapper
	scale = Vector3.ONE * float(baby_cfg.get("scale", 1.0))
	max_roll_rad = deg_to_rad(float(baby_cfg.get("max_roll_deg", 18.0)))
	max_pitch_rad = deg_to_rad(float(baby_cfg.get("max_pitch_deg", 22.0)))
	fall_roll_rad = deg_to_rad(float(baby_cfg.get("fall_roll_deg", 70.0)))
	pose_smooth = float(baby_cfg.get("pose_smooth", 14.0))
	if shadow != null:
		var r: float = float(baby_cfg.get("shadow_radius_m", 0.28))
		shadow.scale = Vector3(r / 0.28, 1.0, r / 0.28)
	_cur.clear()
	snap()


## Title-screen preview: animate from a LimbRig with no Baby, standing at the origin.
func bind_preview(rig_node: LimbRig, baby_cfg: Dictionary) -> void:
	baby = null
	rig = rig_node
	max_roll_rad = deg_to_rad(float(baby_cfg.get("max_roll_deg", 18.0)))
	pose_smooth = float(baby_cfg.get("pose_smooth", 14.0))
	_cur.clear()
	_apply_pose(1.0)


## Places the baby at its sim position immediately (reset / respawn / teleport).
func snap() -> void:
	if baby == null or mapper == null:
		return
	position = _sim_position()
	_apply_pose(1.0)


func _sim_position() -> Vector3:
	return mapper.world_pos(baby.world_x, baby.position.y - Baby.FLOOR_BASELINE_Y)


func _process(delta: float) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	_fx_t += delta
	if baby != null and is_instance_valid(baby) and mapper != null:
		position = _sim_position()
	_apply_pose(1.0 - exp(-pose_smooth * delta))
	_apply_fx()


func is_crawl_pose() -> bool:
	return rig != null and rig.stage == &"crawl" and rig.pose not in [&"braced", &"hugged", &"sleepy"]


func _targets() -> Dictionary:
	var pose: StringName = rig.pose
	var balance_pitch: float = baby.wobble_model.pitch if baby != null else 0.0
	if pose != &"fallen":
		_last_roll = rig.wobble_val
		_last_pitch = balance_pitch
	var t: Dictionary = {
		"hip": UPRIGHT_HIP_H, "pitch": 0.0, "head": 0.0, "arm_z": 0.0, "arm_x": 0.0,
		"thigh": 0.0, "knee": 0.0, "roll": clampf(rig.wobble_val, -1.15, 1.15) * max_roll_rad,
		"lean": clampf(balance_pitch, -1.15, 1.15) * max_pitch_rad,
	}
	if is_crawl_pose():
		t["hip"] = CRAWL_HIP_H
		t["pitch"] = CRAWL_TORSO_PITCH
		t["head"] = CRAWL_HEAD_LIFT
		t["arm_z"] = -CRAWL_TORSO_PITCH
		t["thigh"] = CRAWL_THIGH
		t["knee"] = CRAWL_KNEE
	elif rig.stage == &"stand":
		t["arm_z"] = STAND_ARMS_UP
	elif rig.stage == &"walk":
		t["arm_x"] = WALK_ARMS_OUT
	match pose:
		&"braced", &"sleepy":
			t["hip"] = SIT_HIP_H
			t["pitch"] = 0.0
			t["head"] = 0.45 if pose == &"sleepy" else 0.0
			t["thigh"] = SIT_THIGH
			t["knee"] = SIT_KNEE
			t["arm_z"] = 0.3
			t["arm_x"] = 0.2
		&"event":
			t["arm_z"] = EVENT_ARMS_UP
			t["arm_x"] = 0.0
		&"hugged":
			t["hip"] = UPRIGHT_HIP_H
			t["pitch"] = 0.0
			t["head"] = 0.0
			t["thigh"] = 0.0
			t["knee"] = 0.0
			t["arm_z"] = HUG_ARMS
			t["arm_x"] = 0.0
			t["roll"] = 0.0
			t["lean"] = 0.0
		&"bonked":
			t["pitch"] = float(t["pitch"]) + BONK_LEAN
		&"fallen":
			t["hip"] = FALLEN_HIP_H
			if absf(_last_pitch) > absf(_last_roll):
				t["roll"] = 0.0
				t["lean"] = fall_roll_rad * signf(_last_pitch)
			else:
				if absf(_last_roll) > 0.05:
					_fall_sign = signf(_last_roll)
				t["roll"] = fall_roll_rad * _fall_sign
				t["lean"] = 0.0
			t["thigh"] = 0.3
			t["knee"] = -0.3
	return t


func _apply_pose(blend: float) -> void:
	if rig == null or body == null:
		return
	var t: Dictionary = _targets()
	for k in t.keys():
		_cur[k] = lerpf(float(_cur.get(k, t[k])), float(t[k]), blend) if not _cur.is_empty() else float(t[k])
	var px_to_m: float = 1.0 / mapper.px_per_meter if mapper != null else 0.005
	body.position = Vector3(0.0, float(_cur["hip"]) - rig.bounce_y * px_to_m, 0.0)
	body.rotation = Vector3(float(_cur["roll"]), rig.spin_angle, -float(_cur["lean"]))
	torso.rotation = Vector3(0.0, 0.0, float(_cur["pitch"]))
	head.rotation = Vector3(0.0, 0.0, float(_cur["head"]) - rig.head_nod)

	var arm_z: float = float(_cur["arm_z"])
	var arm_x: float = float(_cur["arm_x"])
	arm_l.rotation = Vector3(arm_x, 0.0, arm_z + rig.left_arm_swing * ARM_SWING_GAIN)
	arm_r.rotation = Vector3(-arm_x, 0.0, arm_z + rig.right_arm_swing * ARM_SWING_GAIN)
	if rig.pose == &"bonked":
		arm_r.rotation = Vector3(-0.3, 0.0, BONK_ARM)

	var thigh: float = float(_cur["thigh"])
	var knee: float = float(_cur["knee"])
	leg_l.rotation = Vector3(0.0, 0.0, thigh + rig.left_leg_swing * LEG_SWING_GAIN)
	leg_r.rotation = Vector3(0.0, 0.0, thigh + rig.right_leg_swing * LEG_SWING_GAIN)
	knee_l.rotation = Vector3(0.0, 0.0, knee - absf(rig.left_leg_swing) * STEP_KNEE_BEND)
	knee_r.rotation = Vector3(0.0, 0.0, knee - absf(rig.right_leg_swing) * STEP_KNEE_BEND)
	_apply_expression()


func _apply_expression() -> void:
	if eyes == null:
		return
	var sy: float = 1.0
	match rig.expression:
		&"sleepy":
			sy = 0.15
		&"happy":
			sy = 0.35
		&"focused":
			sy = 0.7
		&"worried", &"dizzy":
			sy = 1.35
	eyes.scale = Vector3(1.0, sy, 1.0)


func _apply_fx() -> void:
	var pose: StringName = rig.pose
	bonk_stars.visible = pose == &"bonked" or pose == &"spun"
	if bonk_stars.visible:
		bonk_stars.rotation.y = _fx_t * 4.5
	var tilt: float = baby.wobble_model.tilt() if baby != null else absf(rig.wobble_val)
	var show_sweat: bool = tilt > WORRIED_WOBBLE and pose not in [&"fallen", &"braced", &"sleepy", &"hugged"]
	sweat.visible = show_sweat
	if show_sweat:
		sweat.position.y = 0.8 + sin(_fx_t * 8.0) * 0.02
	zzz.visible = pose == &"sleepy"
	if zzz.visible:
		var bob: float = fmod(_fx_t * 0.12, 0.15)
		zzz.position.y = 0.55 + bob
		zzz.modulate.a = clampf(1.0 - bob / 0.15, 0.2, 1.0)


func debug_summary() -> String:
	if baby == null:
		return "baby3d: unbound"
	return "pos(%.2f, %.2f) pose:%s roll:%.0f° lean:%.0f°" % [
		position.x, position.z, String(rig.pose), rad_to_deg(body.rotation.x), -rad_to_deg(body.rotation.z)
	]
