class_name FloorMap
extends RefCounted
## Floor height map of the house (D-027), rasterised from the real geometry: every upward-facing
## triangle of the rooms (builder floors, room dioramas, props) up to `max_h_m` writes its height into a
## grid. Bumps up to `step_max_m` (rugs, mats, the run tape) are floor: Bean, Mama and the golden items
## stand on top of them. Anything higher is furniture, and raised_rects() turns the cells that no
## hand-placed collider covers yet into extra floor colliders, so Bean cannot crawl through it.
## Built once per layout and cached (the web build pays the raster cost on the first Play only).

const EMPTY := -1.0

var origin: Vector2 = Vector2.ZERO
var cell: float = 0.04
var w: int = 0
var h: int = 0
var heights: PackedFloat32Array = []
var step_max: float = 0.05
## Colliders for raised geometry, filled once by HouseBuilder (cached with the map).
var extra_rects: Array[Rect2] = []
var extra_done: bool = false

static var _cache_key: int = 0
static var _cache: FloorMap = null


## `root`: the node holding the room geometry. `bounds`: floor-plane area to cover.
static func build(root: Node3D, bounds: Rect2, cfg: Dictionary, cache_key: int = 0) -> FloorMap:
	if cache_key != 0 and cache_key == _cache_key and _cache != null:
		return _cache
	var m := FloorMap.new()
	m.cell = float(cfg.get("cell_m", 0.04))
	m.step_max = float(cfg.get("step_max_m", 0.05))
	var max_h: float = float(cfg.get("max_h_m", 0.6))
	var min_up: float = float(cfg.get("min_normal_y", 0.7))
	m.origin = bounds.position
	m.w = int(ceil(bounds.size.x / m.cell))
	m.h = int(ceil(bounds.size.y / m.cell))
	m.heights.resize(m.w * m.h)
	m.heights.fill(EMPTY)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		m._raster(mi.mesh.get_faces(), mi.global_transform, max_h, min_up)
	if cache_key != 0:
		_cache_key = cache_key
		_cache = m
	return m


func _raster(faces: PackedVector3Array, xf: Transform3D, max_h: float, min_up: float) -> void:
	for i in range(0, faces.size() - 2, 3):
		var a: Vector3 = xf * faces[i]
		var b: Vector3 = xf * faces[i + 1]
		var c: Vector3 = xf * faces[i + 2]
		var lo_y: float = minf(a.y, minf(b.y, c.y))
		if lo_y > max_h or maxf(a.y, maxf(b.y, c.y)) < -0.05:
			continue
		var n: Vector3 = (b - a).cross(c - a)
		var nl: float = n.length()
		if nl < 1e-9 or absf(n.y) < min_up * nl:
			continue
		var ix0: int = maxi(0, int(floor((minf(a.x, minf(b.x, c.x)) - origin.x) / cell)))
		var ix1: int = mini(w - 1, int(floor((maxf(a.x, maxf(b.x, c.x)) - origin.x) / cell)))
		var iz0: int = maxi(0, int(floor((minf(a.z, minf(b.z, c.z)) - origin.y) / cell)))
		var iz1: int = mini(h - 1, int(floor((maxf(a.z, maxf(b.z, c.z)) - origin.y) / cell)))
		# Edge functions in the floor plane (orientation-independent via the sign of the area).
		var area: float = (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
		if absf(area) < 1e-12:
			continue
		for iz in range(iz0, iz1 + 1):
			var pz: float = origin.y + (float(iz) + 0.5) * cell
			for ix in range(ix0, ix1 + 1):
				var px: float = origin.x + (float(ix) + 0.5) * cell
				var w0: float = ((b.x - px) * (c.z - pz) - (b.z - pz) * (c.x - px)) / area
				var w1: float = ((c.x - px) * (a.z - pz) - (c.z - pz) * (a.x - px)) / area
				var w2: float = 1.0 - w0 - w1
				if w0 < -0.001 or w1 < -0.001 or w2 < -0.001:
					continue
				var y: float = a.y * w0 + b.y * w1 + c.y * w2
				if y > max_h:
					continue
				var k: int = iz * w + ix
				if y > heights[k]:
					heights[k] = y


func _index(p: Vector2) -> int:
	var ix: int = int(floor((p.x - origin.x) / cell))
	var iz: int = int(floor((p.y - origin.y) / cell))
	if ix < 0 or iz < 0 or ix >= w or iz >= h:
		return -1
	return iz * w + ix


## Raw top surface at `p` (EMPTY where no floor geometry exists).
func surface_at(p: Vector2) -> float:
	var k: int = _index(p)
	return heights[k] if k >= 0 else EMPTY


## Standing height at `p`: the floor (rug, mat) under it, never below 0 and never a furniture top.
func height_at(p: Vector2) -> float:
	var y: float = surface_at(p)
	return y if y > 0.0 and y <= step_max else 0.0


## Highest standing height over a few floor points (a body resting on all of them).
func max_height(points: Array) -> float:
	var y: float = 0.0
	for p in points:
		y = maxf(y, height_at(p as Vector2))
	return y


## Rects covering cells higher than step_max that `coll` does not block yet (greedy row merge,
## then rows with the same span merge downward). Each cell is tested at its centre.
func raised_rects(coll: FloorCollision) -> Array[Rect2]:
	var solid := PackedByteArray()
	solid.resize(w * h)
	for iz in range(h):
		for ix in range(w):
			var k: int = iz * w + ix
			if heights[k] > step_max:
				var c := Vector2(origin.x + (float(ix) + 0.5) * cell, origin.y + (float(iz) + 0.5) * cell)
				if coll == null or not coll.blocked(c):
					solid[k] = 1
	var out: Array[Rect2] = []
	var open: Dictionary = {}  # Vector2i(x0, x1) -> index in out (span still growing downward)
	for iz in range(h):
		var spans: Array[Vector2i] = []
		var ix: int = 0
		while ix < w:
			if solid[iz * w + ix] == 1:
				var x0: int = ix
				while ix < w and solid[iz * w + ix] == 1:
					ix += 1
				spans.append(Vector2i(x0, ix))
			else:
				ix += 1
		var next_open: Dictionary = {}
		for s in spans:
			if open.has(s):
				var r: Rect2 = out[open[s]]
				r.size.y += cell
				out[open[s]] = r
				next_open[s] = open[s]
			else:
				out.append(Rect2(origin.x + float(s.x) * cell, origin.y + float(iz) * cell, float(s.y - s.x) * cell, cell))
				next_open[s] = out.size() - 1
		open = next_open
	return out
