class_name ViewMapper
extends RefCounted
## Pure 2D-sim → 3D-view mapping (D-017). No node references, so it is testable headless.
## Sim x (px along the floor) → metres on +X. Lane y offset (px) → metres on Z
## (lane 0 = back/wall = -Z, lane 2 = front/camera side = +Z).

var px_per_meter: float = 200.0
var lane_spacing_m: float = 0.9
var lane_half_width_m: float = 0.45
var lane_offsets_px: Array[float] = []
var _lane_px_step: float = 70.0


func _init(view_cfg: Dictionary, offsets_px: Array) -> void:
	px_per_meter = maxf(1.0, float(view_cfg.get("px_per_meter", px_per_meter)))
	lane_spacing_m = float(view_cfg.get("lane_spacing_m", lane_spacing_m))
	lane_half_width_m = float(view_cfg.get("lane_half_width_m", lane_half_width_m))
	lane_offsets_px.clear()
	for o in offsets_px:
		lane_offsets_px.append(float(o))
	if lane_offsets_px.size() >= 2:
		_lane_px_step = maxf(0.001, absf(lane_offsets_px[1] - lane_offsets_px[0]))


func px_to_m(px: float) -> float:
	return px / px_per_meter


func x_to_m(world_x_px: float) -> float:
	return world_x_px / px_per_meter


## Converts a lane y offset in px (e.g. -70 / 0 / +70) into a Z position in metres.
func lane_y_to_z(y_off_px: float) -> float:
	return y_off_px / _lane_px_step * lane_spacing_m


func lane_to_z(lane_idx: int) -> float:
	if lane_offsets_px.is_empty():
		return 0.0
	return lane_y_to_z(lane_offsets_px[clampi(lane_idx, 0, lane_offsets_px.size() - 1)])


## Fractional lane position (0.5 = between lanes 0 and 1), used for goal placement.
func lane_pos_to_z(lane_pos: float) -> float:
	var lo: int = clampi(floori(lane_pos), 0, maxi(0, lane_offsets_px.size() - 1))
	var hi: int = clampi(lo + 1, 0, maxi(0, lane_offsets_px.size() - 1))
	return lerpf(lane_to_z(lo), lane_to_z(hi), clampf(lane_pos - float(lo), 0.0, 1.0))


func world_pos(world_x_px: float, y_off_px: float, height_m: float = 0.0) -> Vector3:
	return Vector3(x_to_m(world_x_px), height_m, lane_y_to_z(y_off_px))


func lanes_min_z() -> float:
	return lane_to_z(0) - lane_half_width_m


func lanes_max_z() -> float:
	return lane_to_z(lane_offsets_px.size() - 1) + lane_half_width_m
