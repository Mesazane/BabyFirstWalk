class_name ChaseCamera3D
extends Camera3D
## Third-person chase camera (D-017, D-019): pitched down `pitch_deg` behind the baby.
## D-019 sets yaw 0 (straight behind), so A/D sideways movement reads as left/right on screen.
## yaw 0 = directly behind (looking +X), yaw 90 = pure side view from the front.
## Look-ahead along +X, exponential smoothing, and shake via h_offset/v_offset.

var pitch_deg: float = 45.0
var yaw_deg: float = 40.0
var distance_m: float = 4.6
var look_ahead_m: float = 1.4
var target_height_m: float = 0.35
var lane_follow: float = 0.5
var follow_smooth: float = 6.0
var shake_amp_m: float = 0.06
var shake_duration: float = 0.2

var _target: Node3D = null
var _focus: Vector3 = Vector3.ZERO
var _shake_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func configure(cam_cfg: Dictionary) -> void:
	pitch_deg = float(cam_cfg.get("pitch_deg", pitch_deg))
	yaw_deg = float(cam_cfg.get("yaw_deg", yaw_deg))
	distance_m = float(cam_cfg.get("distance_m", distance_m))
	look_ahead_m = float(cam_cfg.get("look_ahead_m", look_ahead_m))
	target_height_m = float(cam_cfg.get("target_height_m", target_height_m))
	lane_follow = float(cam_cfg.get("lane_follow", lane_follow))
	follow_smooth = float(cam_cfg.get("follow_smooth", follow_smooth))
	shake_amp_m = float(cam_cfg.get("shake_amp_m", shake_amp_m))
	shake_duration = float(cam_cfg.get("shake_duration", shake_duration))
	fov = float(cam_cfg.get("fov_deg", fov))
	near = float(cam_cfg.get("near_m", near))
	far = float(cam_cfg.get("far_m", far))


func _ready() -> void:
	_rng.randomize()
	EventBus.fell.connect(func(_s: StringName, _x: float, _c: String) -> void: trigger_shake())
	EventBus.bonked.connect(func(_h: StringName) -> void: trigger_shake())
	EventBus.hazard_spun.connect(func(_h: StringName) -> void: trigger_shake())


func follow(target: Node3D) -> void:
	_target = target
	make_current()
	snap_to_target()


## Unit vector from the focus point toward the camera.
static func offset_dir(pitch: float, yaw: float) -> Vector3:
	var p: float = deg_to_rad(pitch)
	var y: float = deg_to_rad(yaw)
	var horiz := Vector3(-cos(y), 0.0, sin(y))
	return (horiz * cos(p) + Vector3.UP * sin(p)).normalized()


func desired_focus() -> Vector3:
	if _target == null:
		return _focus
	var tp: Vector3 = _target.global_position
	return Vector3(tp.x + look_ahead_m, target_height_m, tp.z * lane_follow)


func snap_to_target() -> void:
	_focus = desired_focus()
	_shake_timer = 0.0
	h_offset = 0.0
	v_offset = 0.0
	_place()


func trigger_shake() -> void:
	if GameState.screen_shake_enabled:
		_shake_timer = shake_duration


func _place() -> void:
	global_position = _focus + offset_dir(pitch_deg, yaw_deg) * distance_m
	look_at(_focus, Vector3.UP)


func _process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_focus = _focus.lerp(desired_focus(), 1.0 - exp(-follow_smooth * delta))
	_place()
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var amp: float = shake_amp_m * (_shake_timer / maxf(0.001, shake_duration))
		h_offset = _rng.randf_range(-amp, amp)
		v_offset = _rng.randf_range(-amp, amp)
	else:
		h_offset = 0.0
		v_offset = 0.0
