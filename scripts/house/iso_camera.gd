class_name IsoCamera
extends Camera3D
## Orthographic isometric follow camera for house mode (D-025). Looks from the south-east toward the
## north-west, so the back (north/west) walls frame the room and the baby's whole body stays readable.

var cfg: Dictionary = {}
var target_pos: Vector3 = Vector3.ZERO
var target_size: float = 4.2
var _focus: Vector3 = Vector3.ZERO


func configure(c: Dictionary) -> void:
	cfg = c
	projection = PROJECTION_ORTHOGONAL
	rotation_degrees = Vector3(float(cfg.get("pitch_deg", -35.264)), float(cfg.get("yaw_deg", 45.0)), 0.0)
	near = float(cfg.get("near_m", 0.1))
	far = float(cfg.get("far_m", 80.0))
	size = float(cfg.get("crawl_size_m", 4.2))
	target_size = size


func to_camera_dir() -> Vector3:
	return global_transform.basis.z.normalized()


func snap(focus: Vector3) -> void:
	target_pos = focus
	_focus = focus
	size = target_size
	_place()


func _process(delta: float) -> void:
	var a: float = 1.0 - exp(-float(cfg.get("follow_smooth", 5.0)) * delta)
	_focus = _focus.lerp(target_pos, a)
	var z: float = 1.0 - exp(-float(cfg.get("zoom_smooth", 2.0)) * delta)
	size = lerpf(size, target_size, z)
	_place()


func _place() -> void:
	global_position = _focus + to_camera_dir() * float(cfg.get("distance_m", 30.0))


## Mouse (or any screen point) projected onto the floor plane y = 0.
func floor_point(screen: Vector2) -> Variant:
	var from: Vector3 = project_ray_origin(screen)
	var dir: Vector3 = project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return null
	var t: float = -from.y / dir.y
	var p: Vector3 = from + dir * t
	return Vector2(p.x, p.z)


## A screen-space stick direction turned into a floor direction (screen up = away from the camera).
func screen_dir_to_floor(stick: Vector2) -> Vector2:
	var r: Vector3 = global_transform.basis.x
	var up: Vector3 = -global_transform.basis.z
	var v: Vector3 = r * stick.x + up * -stick.y
	return Vector2(v.x, v.z).normalized() if Vector2(v.x, v.z).length() > 0.001 else Vector2.ZERO
