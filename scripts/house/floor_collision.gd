class_name FloorCollision
extends RefCounted
## 2D collision on the floor plane (x, z) for the house (D-025): walls and furniture are axis-aligned
## rects. Deterministic and cheap, so the crawl/run sims behave the same on desktop and web.
## A uniform grid (BUCKET_M) is the broadphase: a query only tests the rects near the circle, so the
## extra colliders from the floor map (D-027) do not slow the sims down.

const BUCKET_M := 0.5

var rects: Array[Rect2] = []
var _grid: Dictionary = {}  # Vector2i -> PackedInt32Array of rect indices
var _grid_dirty: bool = true


func add_rect(r: Rect2) -> void:
	if r.size.x > 0.0 and r.size.y > 0.0:
		rects.append(r)
		_grid_dirty = true


func clear() -> void:
	rects.clear()
	_grid.clear()
	_grid_dirty = true


func _rebuild_grid() -> void:
	_grid.clear()
	for i in range(rects.size()):
		var r: Rect2 = rects[i]
		for gy in range(int(floor(r.position.y / BUCKET_M)), int(floor(r.end.y / BUCKET_M)) + 1):
			for gx in range(int(floor(r.position.x / BUCKET_M)), int(floor(r.end.x / BUCKET_M)) + 1):
				var k := Vector2i(gx, gy)
				var arr: PackedInt32Array = _grid.get(k, PackedInt32Array())
				arr.append(i)
				_grid[k] = arr
	_grid_dirty = false


## Indices of the rects whose buckets touch the circle's bounding box (each index once).
func _candidates(p: Vector2, radius: float) -> PackedInt32Array:
	if _grid_dirty:
		_rebuild_grid()
	var out := PackedInt32Array()
	var gx0: int = int(floor((p.x - radius) / BUCKET_M))
	var gx1: int = int(floor((p.x + radius) / BUCKET_M))
	var gy0: int = int(floor((p.y - radius) / BUCKET_M))
	var gy1: int = int(floor((p.y + radius) / BUCKET_M))
	for gy in range(gy0, gy1 + 1):
		for gx in range(gx0, gx1 + 1):
			var arr: Variant = _grid.get(Vector2i(gx, gy))
			if arr == null:
				continue
			for i in (arr as PackedInt32Array):
				if not out.has(i):
					out.append(i)
	return out


## True if a circle at `p` with radius `radius` overlaps any obstacle.
func blocked(p: Vector2, radius: float = 0.0) -> bool:
	for i in _candidates(p, radius):
		if _circle_rect_depth(p, radius, rects[i]).length_squared() > 0.0:
			return true
	return false


## Moves a circle out of every obstacle (a few relaxation passes). Returns the corrected centre.
func push_out(p: Vector2, radius: float) -> Vector2:
	var q: Vector2 = p
	for _pass in range(3):
		var moved: bool = false
		for i in _candidates(q, radius + 0.05):
			var push: Vector2 = _circle_rect_depth(q, radius, rects[i])
			if push.length_squared() > 0.0:
				q += push
				moved = true
		if not moved:
			break
	return q


## Walks from `from` toward `to` and stops just before the first obstacle (circle of `radius`).
func sweep(from: Vector2, to: Vector2, radius: float) -> Vector2:
	var dist: float = from.distance_to(to)
	if dist < 0.0001:
		return push_out(to, radius)
	var steps: int = maxi(1, int(ceil(dist / 0.04)))
	var last_free: Vector2 = from
	for i in range(1, steps + 1):
		var q: Vector2 = from.lerp(to, float(i) / float(steps))
		if blocked(q, radius):
			return last_free
		last_free = q
	return to


## Smallest vector that moves the circle out of `r` (ZERO if not overlapping).
static func _circle_rect_depth(p: Vector2, radius: float, r: Rect2) -> Vector2:
	var cx: float = clampf(p.x, r.position.x, r.end.x)
	var cy: float = clampf(p.y, r.position.y, r.end.y)
	var closest := Vector2(cx, cy)
	var d: Vector2 = p - closest
	var dist2: float = d.length_squared()
	if dist2 > 0.0:
		if dist2 >= radius * radius:
			return Vector2.ZERO
		var dist: float = sqrt(dist2)
		return d / dist * (radius - dist)
	# Centre inside the rect: push out through the nearest side.
	var left: float = p.x - r.position.x
	var right: float = r.end.x - p.x
	var top: float = p.y - r.position.y
	var bottom: float = r.end.y - p.y
	var m: float = minf(minf(left, right), minf(top, bottom))
	if m == left:
		return Vector2(-(left + radius), 0.0)
	if m == right:
		return Vector2(right + radius, 0.0)
	if m == top:
		return Vector2(0.0, -(top + radius))
	return Vector2(0.0, bottom + radius)
