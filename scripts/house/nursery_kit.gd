class_name NurseryKit
extends RefCounted
## Procedural nursery props for Bean's room (D-028): crib with a turning mobile, changing table, rocking
## chair, toy chest, toy shelf, teddy, foam play mat, toys and wall decorations (bunting, name plaques,
## frames, cloud / star / moon / heart shapes). A prop in data/house.json picks one with "kit" instead of
## "model". Every kit is built from primitives merged into one mesh per colour (a handful of draw calls,
## no textures, nothing to licence) and uses the cutaway shader directly. Kits face +Z before "rot";
## wall kits ("wall": true) hang on the wall behind them and share the walls' cutaway (wall_mode).

const WHITE := Color("#FBF6EE")
const WOOD := Color("#E8C9A0")
const PINK := Color("#F7C6D0")
const MINT := Color("#BFE6D2")
const YELLOW := Color("#FBE3A1")
const BLUE := Color("#CFE6F7")
const LILAC := Color("#DCCDF2")
const CORAL := Color("#F4A99A")
const HONEY := Color("#D9A46A")
const CREAM := Color("#F2D3A6")
const DARK := Color("#4A3A36")
const PASTELS: Array[Color] = [PINK, MINT, YELLOW, BLUE, LILAC]

static var _mats: Dictionary = {}
static var _shapes: Dictionary = {}


## Builds the kit named by p["kit"]. The wrapper's origin is the bottom centre of the footprint (before
## "y"); meta "fit_size" is the rotated bounding box and "fit_offset" its centre in the floor plane.
static func build(p: Dictionary) -> Node3D:
	var kind: String = str(p.get("kit", ""))
	var wall: bool = bool(p.get("wall", false))
	var k := Kit.new(wall)
	var spin: Kit = null
	match kind:
		"crib":
			spin = Kit.new(false)
			_crib(k, spin)
		"changing_table":
			_changing_table(k)
		"rocking_chair":
			_rocking_chair(k, _col(p, "color", PINK))
		"toy_chest":
			_toy_chest(k, _col(p, "color", MINT))
		"toy_shelf":
			_toy_shelf(k, float(p.get("width", 0.9)))
		"teddy":
			_teddy(k, Transform3D.IDENTITY.scaled(Vector3.ONE * float(p.get("size", 1.0))), _col(p, "color", HONEY))
		"play_mat":
			_play_mat(k, int(p.get("tiles", 3)), float(p.get("tile_m", 0.42)))
		"blocks":
			_blocks(k, str(p.get("letters", "ABC")))
		"ring_stacker":
			_ring_stacker(k)
		"ball":
			_ball(k, _col(p, "color", CORAL))
		"bunting":
			_bunting(k, float(p.get("length", 2.0)), float(p.get("sag", 0.15)), int(p.get("flags", 11)))
		"plaques":
			_plaques(k, str(p.get("text", "BEAN")), float(p.get("size", 0.22)))
		"frame":
			var fs: Vector2 = HouseConfig.vec2(p.get("size", [0.3, 0.38]))
			_frame(k, fs, _col(p, "bg", BLUE), str(p.get("shape", "star")), _col(p, "shape_color", YELLOW))
		"decal":
			var s: float = float(p.get("size", 0.3))
			k.shape(str(p.get("shape", "star")), Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, 0.015)), Vector3(0, 0, 0.0075)), _col(p, "color", WHITE))
		_:
			if not PlayKit.build_into(k, kind, p):  # playground kits (D-044)
				push_warning("NurseryKit: unknown kit '%s'" % kind)
	var wrapper := Node3D.new()
	wrapper.name = kind.to_pascal_case()
	var body := Node3D.new()
	wrapper.add_child(body)
	body.add_child(k.commit("Mesh"))
	for t in k.texts:
		body.add_child(t)
	if spin != null:
		var sp := Spinner.new()
		sp.name = "Mobile"
		sp.position = spin.pivot
		sp.add_child(spin.commit("MobileMesh"))
		body.add_child(sp)
	wrapper.rotation_degrees = Vector3(0, float(p.get("rot", 0.0)), 0)
	var box: AABB = ModelFit.merged_aabb(body)
	var size: Vector3 = ModelFit.rotated_size(box.size, float(p.get("rot", 0.0)))
	var c: Vector3 = wrapper.basis * box.get_center()
	wrapper.set_meta("fit_size", size)
	wrapper.set_meta("fit_offset", Vector2(c.x, c.z))
	return wrapper


static func _col(p: Dictionary, key: String, fallback: Color) -> Color:
	return Color(str(p[key])) if p.has(key) else fallback


static func material(color: Color, wall: bool) -> ShaderMaterial:
	var key: String = "%s/%s" % [color.to_html(false), wall]
	if not _mats.has(key):
		var m: ShaderMaterial = Cutout.make(color, wall)
		m.set_shader_parameter("roughness_v", 0.85)
		_mats[key] = m
	return _mats[key]


# --- 2D outlines (unit size, centred, y up) extruded into thin solids ----------------------------------

static func outline(name: String) -> PackedVector2Array:
	match name:
		"star":
			var pts := PackedVector2Array()
			for i in range(10):
				var a: float = PI * 0.5 + TAU * float(i) / 10.0
				var r: float = 0.5 if i % 2 == 0 else 0.21
				pts.append(Vector2(cos(a), sin(a)) * r)
			return pts
		"heart":
			var pts := PackedVector2Array()
			for i in range(28):
				var t: float = TAU * float(i) / 28.0
				pts.append(Vector2(16.0 * pow(sin(t), 3), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) / 34.0 + Vector2(0, 0.05))
			return pts
		"moon":
			var cut: Array[PackedVector2Array] = Geometry2D.clip_polygons(_circle(0.5, 24, Vector2.ZERO), _circle(0.42, 24, Vector2(0.2, 0.1)))
			return _largest(cut)
		"cloud":
			var acc: PackedVector2Array = _circle(0.2, 16, Vector2(-0.3, -0.06))
			for c in [[0.26, Vector2(-0.04, 0.06)], [0.2, Vector2(0.26, -0.02)], [0.16, Vector2(0.12, 0.16)]]:
				acc = _largest(Geometry2D.merge_polygons(acc, _circle(float(c[0]), 16, c[1] as Vector2)))
			acc = _largest(Geometry2D.merge_polygons(acc, PackedVector2Array([Vector2(-0.3, -0.26), Vector2(0.26, -0.22), Vector2(0.26, -0.02), Vector2(-0.3, -0.06)])))
			return acc
		_:
			return _circle(0.5, 20, Vector2.ZERO)


static func _circle(r: float, n: int, c: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func _largest(polys: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area: float = -1.0
	for poly in polys:
		var a: float = 0.0
		for i in range(poly.size()):
			a += poly[i].cross(poly[(i + 1) % poly.size()])
		if absf(a) > best_area:
			best_area = absf(a)
			best = poly
	return best


## Unit extrusion of an outline: front face at z = +0.5, back at -0.5 (scale z for the depth).
static func shape_mesh(name: String) -> ArrayMesh:
	if _shapes.has(name):
		return _shapes[name]
	var poly: PackedVector2Array = outline(name)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	for i in range(0, idx.size(), 3):
		var a: Vector2 = poly[idx[i]]
		var b: Vector2 = poly[idx[i + 1]]
		var c: Vector2 = poly[idx[i + 2]]
		_tri(st, Vector3(a.x, a.y, 0.5), Vector3(b.x, b.y, 0.5), Vector3(c.x, c.y, 0.5), Vector3.BACK)
		_tri(st, Vector3(a.x, a.y, -0.5), Vector3(b.x, b.y, -0.5), Vector3(c.x, c.y, -0.5), Vector3.FORWARD)
	var ccw: bool = not Geometry2D.is_polygon_clockwise(poly)
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var d: Vector2 = b - a
		var n2: Vector2 = Vector2(d.y, -d.x) if ccw else Vector2(-d.y, d.x)
		var n := Vector3(n2.x, n2.y, 0).normalized()
		var a0 := Vector3(a.x, a.y, 0.5)
		var b0 := Vector3(b.x, b.y, 0.5)
		var a1 := Vector3(a.x, a.y, -0.5)
		var b1 := Vector3(b.x, b.y, -0.5)
		_tri(st, a0, b0, b1, n)
		_tri(st, a0, b1, a1, n)
	st.index()
	var m: ArrayMesh = st.commit()
	_shapes[name] = m
	return m


## Adds a triangle facing `n` (Godot's front faces wind clockwise seen from outside).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t: Vector3 = b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2((v as Vector3).x + 0.5, 0.5 - (v as Vector3).y))
		st.add_vertex(v)


# --- Kits ----------------------------------------------------------------------------------------------

## 1.30 x 0.72 m crib, rail 0.95 m, slats on all sides, drawer underneath; the mobile turns above it.
static func _crib(k: Kit, mobile: Kit) -> void:
	var hw: float = 0.62
	var hd: float = 0.33
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(0.06, 1.0, 0.06), Vector3(sx * hw, 0.5, sz * hd), WHITE)
			k.sphere(0.04, Vector3(sx * hw, 1.03, sz * hd), MINT)
	for y in [0.27, 0.93]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(hw * 2.0, 0.05, 0.05), Vector3(0, y, sz * hd), WOOD if y > 0.5 else WHITE)
		for sx in [-1.0, 1.0]:
			k.box(Vector3(0.05, 0.05, hd * 2.0), Vector3(sx * hw, y, 0), WOOD if y > 0.5 else WHITE)
	for i in range(13):
		var x: float = lerpf(-hw + 0.09, hw - 0.09, float(i) / 12.0)
		for sz in [-1.0, 1.0]:
			k.cyl(0.014, 0.014, 0.64, Vector3(x, 0.6, sz * hd), WHITE)
	for i in range(5):
		var z: float = lerpf(-hd + 0.1, hd - 0.1, float(i) / 4.0)
		for sx in [-1.0, 1.0]:
			k.cyl(0.014, 0.014, 0.64, Vector3(sx * hw, 0.6, z), WHITE)
	# Drawer, mattress, sheet, blanket, pillow and a small teddy.
	k.box(Vector3(1.18, 0.15, 0.6), Vector3(0, 0.12, 0.02), PINK)
	k.sphere(0.022, Vector3(-0.3, 0.12, 0.33), WHITE)
	k.sphere(0.022, Vector3(0.3, 0.12, 0.33), WHITE)
	k.box(Vector3(1.18, 0.12, 0.62), Vector3(0, 0.35, 0), WHITE)
	k.box(Vector3(1.18, 0.012, 0.62), Vector3(0, 0.416, 0), BLUE)
	k.box(Vector3(0.6, 0.035, 0.6), Vector3(0.27, 0.43, 0), MINT, Vector3(0, 0, -3))
	k.box(Vector3(0.08, 0.04, 0.6), Vector3(-0.02, 0.44, 0), WHITE)
	k.sphere(0.12, Vector3(-0.42, 0.45, 0), WHITE, Vector3(1.0, 0.35, 1.5))
	_teddy(k, Transform3D(Basis(Vector3.UP, 0.4) * Basis.from_scale(Vector3.ONE * 0.5), Vector3(0.05, 0.42, -0.12)), LILAC)
	# Mobile arm from the back rail, curving over the middle.
	k.cyl(0.012, 0.012, 0.6, Vector3(0, 1.25, -hd - 0.04), WOOD)
	k.box(Vector3(0.03, 0.03, 0.06), Vector3(0, 0.95, -hd - 0.02), WOOD)
	k.cyl(0.012, 0.012, 0.36, Vector3(0, 1.55, -hd + 0.14), WOOD, Vector3(90, 0, 0))
	k.sphere(0.02, Vector3(0, 1.55, -hd - 0.04), WOOD)
	mobile.pivot = Vector3(0, 1.52, -0.01)
	mobile.cyl(0.035, 0.05, 0.04, Vector3(0, 0.0, 0), WHITE)
	var shapes: Array = [["star", YELLOW], ["moon", CREAM], ["cloud", WHITE], ["heart", PINK], ["star", BLUE]]
	for i in range(shapes.size()):
		var a: float = TAU * float(i) / float(shapes.size())
		var at := Vector3(cos(a), 0, sin(a)) * 0.2
		mobile.cyl(0.006, 0.006, 0.2, Vector3(at.x * 0.5, -0.01, at.z * 0.5), WHITE, Vector3(0, -rad_to_deg(a), 90))
		var drop: float = 0.16 + 0.05 * float(i % 2)
		mobile.cyl(0.003, 0.003, drop, at + Vector3(0, -drop * 0.5, 0), DARK)
		var basis: Basis = Basis(Vector3.UP, -a + PI * 0.5) * Basis.from_scale(Vector3(0.12, 0.12, 0.025))
		mobile.shape(str(shapes[i][0]), Transform3D(basis, at + Vector3(0, -drop - 0.06, 0)), shapes[i][1])


## Dresser with three pastel drawers, a changing pad, nappies and a milk bottle on top.
static func _changing_table(k: Kit) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.cyl(0.025, 0.02, 0.08, Vector3(sx * 0.42, 0.04, sz * 0.2), WOOD)
	k.box(Vector3(0.95, 0.74, 0.48), Vector3(0, 0.45, 0), WHITE)
	var fronts: Array[Color] = [PINK, MINT, YELLOW]
	for i in range(3):
		var y: float = 0.2 + 0.235 * float(i)
		k.box(Vector3(0.86, 0.2, 0.02), Vector3(0, y, 0.245), fronts[i])
		k.sphere(0.022, Vector3(-0.2, y, 0.265), WOOD)
		k.sphere(0.022, Vector3(0.2, y, 0.265), WOOD)
	k.box(Vector3(1.0, 0.04, 0.52), Vector3(0, 0.84, 0), WOOD)
	k.box(Vector3(0.6, 0.05, 0.44), Vector3(-0.17, 0.885, 0), BLUE)
	for sz in [-1.0, 1.0]:
		k.cyl(0.035, 0.035, 0.6, Vector3(-0.17, 0.92, sz * 0.19), BLUE, Vector3(0, 0, 90))
	k.cyl(0.035, 0.035, 0.44, Vector3(-0.45, 0.92, 0), BLUE, Vector3(90, 0, 0))
	for i in range(3):
		k.box(Vector3(0.17, 0.05, 0.13), Vector3(0.3 + 0.01 * float(i % 2), 0.885 + 0.05 * float(i), -0.08), WHITE, Vector3(0, 8.0 * float(i), 0))
	# Milk bottle: milk, collar, teat.
	k.cyl(0.032, 0.032, 0.12, Vector3(0.32, 0.92, 0.13), Color("#FFFDF5"))
	k.cyl(0.035, 0.035, 0.03, Vector3(0.32, 0.995, 0.13), BLUE)
	k.cyl(0.009, 0.022, 0.04, Vector3(0.32, 1.03, 0.13), CREAM)


## Nursing rocker with curved runners, cushions and arm rests.
static func _rocking_chair(k: Kit, cushion: Color) -> void:
	var r: float = 1.1
	for sx in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		for i in range(9):
			var z: float = lerpf(-0.4, 0.4, float(i) / 8.0)
			var p := Vector3(sx * 0.25, r - sqrt(r * r - z * z) + 0.02, z)
			if i > 0:
				var d: Vector3 = p - prev
				var ang: float = rad_to_deg(atan2(d.y, d.z))
				k.box(Vector3(0.04, 0.035, d.length() + 0.01), (p + prev) * 0.5, WOOD, Vector3(-ang, 0, 0))
			prev = p
		for sz in [-1.0, 1.0]:
			k.cyl(0.018, 0.018, 0.38, Vector3(sx * 0.23, 0.22, sz * 0.18), WOOD)
		k.box(Vector3(0.05, 0.035, 0.46), Vector3(sx * 0.26, 0.64, 0.02), WOOD)
		k.cyl(0.015, 0.015, 0.22, Vector3(sx * 0.26, 0.53, 0.2), WOOD)
	k.box(Vector3(0.52, 0.05, 0.46), Vector3(0, 0.42, 0), WOOD)
	k.box(Vector3(0.46, 0.07, 0.42), Vector3(0, 0.48, 0.01), cushion)
	var back := Basis(Vector3.RIGHT, deg_to_rad(-12))
	for sx in [-1.0, 1.0]:
		k.add(_cyl_mesh(0.02, 0.02, 0.62), Transform3D(back, Vector3(sx * 0.23, 0.72, -0.24)), WOOD)
	for y in [0.72, 0.98]:
		k.add(_box_mesh(Vector3(0.5, 0.05, 0.03)), Transform3D(back, Vector3(0, y, -0.24 - (y - 0.72) * 0.21)), WOOD)
	k.add(_sphere_mesh(0.2), Transform3D(back * Basis.from_scale(Vector3(1.05, 1.15, 0.3)), Vector3(0, 0.76, -0.2)), cushion)
	k.sphere(0.07, Vector3(0.12, 0.6, -0.1), WHITE, Vector3(1.2, 0.9, 0.6))


## Pastel chest with the lid propped open and toys peeking out.
static func _toy_chest(k: Kit, color: Color) -> void:
	# Body top (0.385) sits below the rim top (0.41): equal heights z-fought (D-037). The rim is an open
	# frame, so the toys inside stay visible.
	k.box(Vector3(0.7, 0.345, 0.42), Vector3(0, 0.2125, 0), color)
	k.box(Vector3(0.72, 0.04, 0.44), Vector3(0, 0.05, 0), WHITE)
	for sz in [-1.0, 1.0]:
		k.box(Vector3(0.72, 0.04, 0.035), Vector3(0, 0.39, sz * 0.2025), WHITE)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(0.035, 0.04, 0.37), Vector3(sx * 0.3425, 0.39, 0), WHITE)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.sphere(0.03, Vector3(sx * 0.31, 0.025, sz * 0.17), WOOD)
	k.add(_box_mesh(Vector3(0.72, 0.035, 0.44)), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-75)), Vector3(0, 0.62, -0.25)), WHITE)
	k.shape("star", Transform3D(Basis.IDENTITY.scaled(Vector3(0.2, 0.2, 0.02)), Vector3(0, 0.22, 0.215)), YELLOW)
	k.sphere(0.08, Vector3(-0.16, 0.43, 0.02), CORAL)
	k.box(Vector3(0.09, 0.09, 0.09), Vector3(0.12, 0.43, 0.06), BLUE, Vector3(10, 30, 15))
	_teddy(k, Transform3D(Basis(Vector3.UP, -0.3) * Basis.from_scale(Vector3.ONE * 0.45), Vector3(0.1, 0.36, -0.08)), HONEY)


## Low cube shelf: fabric bins, picture books, a little teddy and a star night light on top.
static func _toy_shelf(k: Kit, w: float) -> void:
	var d: float = 0.32
	for sx in [-1.0, 0.0, 1.0]:
		k.box(Vector3(0.03, 0.58, d), Vector3(sx * (w * 0.5 - 0.015), 0.29, 0), WHITE)
	for y in [0.015, 0.29, 0.565]:
		k.box(Vector3(w, 0.03, d), Vector3(0, y, 0), WHITE)
	k.box(Vector3(w, 0.58, 0.01), Vector3(0, 0.29, -d * 0.5 + 0.005), MINT)
	var q: float = w * 0.25 - 0.0075
	var bin_w: float = w * 0.5 - 0.07
	k.box(Vector3(bin_w, 0.22, 0.27), Vector3(-q, 0.145, 0.02), PINK)
	k.box(Vector3(0.12, 0.05, 0.005), Vector3(-q, 0.2, 0.158), WHITE)
	k.box(Vector3(bin_w, 0.22, 0.27), Vector3(q, 0.42, 0.02), BLUE)
	k.box(Vector3(0.12, 0.05, 0.005), Vector3(q, 0.475, 0.158), WHITE)
	var bx: float = 0.06 + (w * 0.5 - 0.06 - 6.0 * 0.045) * 0.5
	var cols: Array[Color] = [CORAL, YELLOW, MINT, LILAC, BLUE, PINK]
	for i in range(6):
		var h: float = 0.17 + 0.04 * float((i * 7) % 3)
		k.box(Vector3(0.035, h, 0.2), Vector3(bx, 0.03 + h * 0.5, 0.0), cols[i], Vector3(0, 0, -12.0 if i == 5 else 0.0))
		bx += 0.045
	_teddy(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.5), Vector3(-q, 0.305, 0.02)), CREAM)
	k.cyl(0.05, 0.06, 0.03, Vector3(q, 0.595, 0), WOOD)
	k.shape("star", Transform3D(Basis.IDENTITY.scaled(Vector3(0.16, 0.16, 0.04)), Vector3(q, 0.69, 0)), YELLOW)


## Sitting teddy, ~0.38 m tall at scale 1, facing +Z.
static func _teddy(k: Kit, xf: Transform3D, fur: Color) -> void:
	var saved: Transform3D = k.base
	k.base = saved * xf
	var light: Color = fur.lerp(Color.WHITE, 0.45)
	k.sphere(0.11, Vector3(0, 0.13, 0), fur, Vector3(1.0, 1.1, 0.9))
	k.sphere(0.07, Vector3(0, 0.12, 0.05), light, Vector3(1.0, 1.1, 0.6))
	k.sphere(0.085, Vector3(0, 0.29, 0.0), fur)
	for sx in [-1.0, 1.0]:
		k.sphere(0.032, Vector3(sx * 0.062, 0.355, -0.01), fur)
		k.sphere(0.017, Vector3(sx * 0.062, 0.355, 0.012), light)
		k.sphere(0.04, Vector3(sx * 0.105, 0.15, 0.03), fur, Vector3(1.0, 1.5, 1.0))
		k.sphere(0.045, Vector3(sx * 0.06, 0.04, 0.08), fur, Vector3(1.0, 0.9, 1.5))
		k.sphere(0.022, Vector3(sx * 0.06, 0.04, 0.145), light, Vector3(1.0, 1.0, 0.4))
		k.sphere(0.011, Vector3(sx * 0.03, 0.31, 0.074), DARK)
		k.sphere(0.022, Vector3(sx * 0.025, 0.215, 0.07), PINK, Vector3(1.4, 0.8, 0.6))
	k.sphere(0.036, Vector3(0, 0.27, 0.07), light, Vector3(1.0, 0.8, 0.8))
	k.sphere(0.012, Vector3(0, 0.285, 0.1), DARK)
	k.base = saved


## Foam puzzle mat (flat enough to be floor: Bean crawls on it), a shape inset on each tile.
static func _play_mat(k: Kit, n: int, tile: float) -> void:
	var shapes: Array[String] = ["star", "heart", "moon", "cloud"]
	var off: float = (float(n) - 1.0) * 0.5 * tile
	for iz in range(n):
		for ix in range(n):
			var i: int = iz * n + ix
			var c: Color = PASTELS[i % PASTELS.size()]
			var at := Vector3(float(ix) * tile - off, 0.009, float(iz) * tile - off)
			k.box(Vector3(tile - 0.006, 0.018, tile - 0.006), at, c)
			var inset: Color = PASTELS[(i + 2) % PASTELS.size()]
			var basis: Basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(tile * 0.55, tile * 0.55, 0.004))
			k.shape(shapes[i % shapes.size()], Transform3D(basis, at + Vector3(0, 0.01, 0)), inset)


## Little pile of letter blocks.
static func _blocks(k: Kit, letters: String) -> void:
	var s: float = 0.08
	var spots: Array[Vector3] = [Vector3(-0.05, s * 0.5, 0.02), Vector3(0.05, s * 0.5, -0.02), Vector3(0.0, s * 1.5, 0.0), Vector3(0.0, s * 0.5, 0.11)]
	var rots: Array[float] = [10.0, -15.0, 35.0, -30.0]
	for i in range(mini(letters.length(), spots.size())):
		var c: Color = PASTELS[(i + 1) % PASTELS.size()]
		var basis := Basis(Vector3.UP, deg_to_rad(rots[i]))
		k.add(_box_mesh(Vector3(s, s, s)), Transform3D(basis, spots[i]), c)
		for face in [0, 1]:
			var fb: Basis = basis * Basis(Vector3.UP, PI * 0.5 * float(face))
			k.text(letters[i], 0.06, Transform3D(fb, spots[i] + fb * Vector3(0, -0.002, s * 0.5 + 0.002)), WHITE, 0.004)


## Ring stacker: wooden base and peg, five shrinking rings, a ball on top.
static func _ring_stacker(k: Kit) -> void:
	k.cyl(0.075, 0.08, 0.03, Vector3(0, 0.015, 0), WOOD)
	k.cyl(0.012, 0.012, 0.2, Vector3(0, 0.13, 0), WOOD)
	var cols: Array[Color] = [CORAL, YELLOW, MINT, BLUE, LILAC]
	var y: float = 0.045
	for i in range(5):
		var outer: float = 0.075 - 0.01 * float(i)
		var tube: float = 0.017 - 0.0015 * float(i)
		k.add(_torus_mesh(outer - tube * 2.0, outer), Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1.3, 1)), Vector3(0, y, 0)), cols[i])
		y += tube * 2.4
	k.sphere(0.03, Vector3(0, 0.24, 0), PINK)


static func _ball(k: Kit, color: Color) -> void:
	k.sphere(0.09, Vector3(0, 0.09, 0), color)
	k.add(_torus_mesh(0.082, 0.094), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.09, 0)), WHITE)
	k.add(_torus_mesh(0.082, 0.094), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0, 0.09, 0)), YELLOW)


## Pennant garland along local X (0..length), hanging from both ends at y = 0.
static func _bunting(k: Kit, length: float, sag: float, flags: int) -> void:
	var segs: int = 16
	var pt: Callable = func(t: float) -> Vector3:
		return Vector3((t - 0.5) * length, -sag * 4.0 * t * (1.0 - t), 0.02)
	for i in range(segs):
		var a: Vector3 = pt.call(float(i) / float(segs))
		var b: Vector3 = pt.call(float(i + 1) / float(segs))
		var d: Vector3 = b - a
		k.box(Vector3(d.length() + 0.004, 0.008, 0.008), (a + b) * 0.5, WHITE, Vector3(0, 0, rad_to_deg(atan2(d.y, d.x))))
	for sx in [-1.0, 1.0]:
		k.sphere(0.018, Vector3(sx * length * 0.5, 0, 0.015), WOOD)
	for i in range(flags):
		var t: float = (float(i) + 0.5) / float(flags)
		var p: Vector3 = pt.call(t)
		var w: float = minf(0.17, length / float(flags) * 0.85)
		var tilt: float = rad_to_deg(atan2(-sag * 4.0 * (1.0 - 2.0 * t), length))
		k.add(_prism_mesh(Vector3(w, w * 1.2, 0.008)), Transform3D(Basis(Vector3.BACK, deg_to_rad(180.0 + tilt)), p + Vector3(0, -w * 0.6, 0)), PASTELS[i % PASTELS.size()])


## Round name plaques, one letter each, in a gentle arc.
static func _plaques(k: Kit, text: String, size: float) -> void:
	var n: int = text.length()
	for i in range(n):
		var x: float = (float(i) - (float(n) - 1.0) * 0.5) * size * 1.08
		var y: float = -absf(x) * 0.12
		var c: Color = PASTELS[i % PASTELS.size()]
		k.shape("circle", Transform3D(Basis.IDENTITY.scaled(Vector3(size, size, 0.018)), Vector3(x, y, 0.009)), c)
		k.text(text[i], size * 0.62, Transform3D(Basis.IDENTITY, Vector3(x, y - size * 0.04, 0.02)), WHITE, 0.008)


## Wall picture: wooden frame, coloured mat and a shape.
static func _frame(k: Kit, size: Vector2, bg: Color, shape_name: String, shape_color: Color) -> void:
	k.box(Vector3(size.x, size.y, 0.025), Vector3(0, 0, 0.0125), WOOD)
	k.box(Vector3(size.x - 0.05, size.y - 0.05, 0.01), Vector3(0, 0, 0.027), bg)
	var s: float = minf(size.x, size.y) * 0.6
	k.shape(shape_name, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, 0.008)), Vector3(0, 0, 0.034)), shape_color)


# --- Primitive meshes (low poly) ------------------------------------------------------------------------

static func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl_mesh(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	return m


static func _sphere_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return m


static func _torus_mesh(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 16
	m.ring_segments = 8
	return m


static func _prism_mesh(size: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = size
	return m


## Collects primitives into one SurfaceTool per colour; commit() turns them into one MeshInstance3D.
class Kit:
	var wall: bool = false
	var base: Transform3D = Transform3D.IDENTITY
	var pivot: Vector3 = Vector3.ZERO
	var texts: Array[MeshInstance3D] = []
	var _tools: Dictionary = {}  # Color -> SurfaceTool
	var _colors: Array[Color] = []

	func _init(is_wall: bool) -> void:
		wall = is_wall

	func add(mesh: Mesh, xf: Transform3D, color: Color) -> void:
		if not _tools.has(color):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_tools[color] = st
			_colors.append(color)
		(_tools[color] as SurfaceTool).append_from(mesh, 0, base * xf)

	func box(size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
		add(NurseryKit._box_mesh(size), Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos), color)

	func cyl(top: float, bottom: float, h: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
		add(NurseryKit._cyl_mesh(top, bottom, h), Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos), color)

	func sphere(r: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE) -> void:
		add(NurseryKit._sphere_mesh(r), Transform3D(Basis.IDENTITY.scaled(scale), pos), color)

	func shape(name: String, xf: Transform3D, color: Color) -> void:
		add(NurseryKit.shape_mesh(name), xf, color)

	## Extruded letters stay separate meshes (TextMesh), centred on `xf`, facing its +Z.
	func text(s: String, height: float, xf: Transform3D, color: Color, depth: float) -> void:
		var tm := TextMesh.new()
		tm.text = s
		tm.font_size = 48
		tm.pixel_size = height / 48.0
		tm.depth = depth
		tm.curve_step = 2.0
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.transform = base * xf
		mi.material_override = NurseryKit.material(color, wall)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		texts.append(mi)

	func commit(node_name: String) -> MeshInstance3D:
		var am := ArrayMesh.new()
		for c in _colors:
			(_tools[c] as SurfaceTool).commit(am)
			am.surface_set_material(am.get_surface_count() - 1, NurseryKit.material(c, wall))
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi
