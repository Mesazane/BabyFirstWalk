class_name LateralModel
extends RefCounted
## Pure free sideways movement (D-019). `y` is the offset in px from the middle row
## (negative = back wall / screen left, positive = front / screen right).
## No node references, so it is testable headless.

var y: float = 0.0
var vel: float = 0.0


func reset(start_y: float = 0.0) -> void:
	y = start_y
	vel = 0.0


## Moves toward `axis * max_speed` with `accel`, clamped to [min_y, max_y].
## Returns the distance travelled this frame (px, always >= 0).
func tick(dt: float, axis: float, max_speed: float, accel: float, min_y: float, max_y: float) -> float:
	var target: float = clampf(axis, -1.0, 1.0) * max_speed
	vel = move_toward(vel, target, accel * dt)
	var before: float = y
	y = clampf(y + vel * dt, min_y, max_y)
	if (y <= min_y and vel < 0.0) or (y >= max_y and vel > 0.0):
		vel = 0.0
	return absf(y - before)


## Sideways speed as a fraction of max_speed (-1..1).
func norm(max_speed: float) -> float:
	return clampf(vel / maxf(1.0, max_speed), -1.0, 1.0)


## Row indices whose band (row_y ± band_half) touches [y - half_width, y + half_width].
func rows_touched(row_offsets: Array, band_half: float, half_width: float) -> Array[int]:
	var result: Array[int] = []
	for i in range(row_offsets.size()):
		var row_y: float = float(row_offsets[i])
		if y + half_width > row_y - band_half and y - half_width < row_y + band_half:
			result.append(i)
	return result


## True when [y ± own_half] overlaps [centre ± half] (real sideways footprints, D-021).
func overlaps(centre: float, half: float, own_half: float) -> bool:
	return absf(y - centre) < half + own_half


func nearest_row(row_offsets: Array) -> int:
	var best: int = 0
	var best_d: float = INF
	for i in range(row_offsets.size()):
		var d: float = absf(y - float(row_offsets[i]))
		if d < best_d:
			best_d = d
			best = i
	return best
