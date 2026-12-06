class_name HouseBuilder
extends Node3D
## Builds the house from data/house.json (D-025): floors, walls with door gaps, the room dioramas,
## furniture props and the matching floor colliders. All walls get colliders; only the sides listed in a
## room's "walls" get visible meshes (shared walls are drawn once, diorama walls are baked in the model).
## Then the FloorMap (D-027) is loaded from data/floor_bake.res (or rasterised if the bake is stale):
## rugs become floor height, and raised geometry that no hand-placed collider covers becomes colliders.

var data: Dictionary = {}
var collision := FloorCollision.new()
var floor_map: FloorMap = null


## Sun + environment from the "lighting" section, added under `parent` (house level and main menu).
static func build_lighting(parent: Node, l: Dictionary) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	var rot: Array = l.get("sun_rot_deg", [-58, 28, 0])
	sun.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	sun.light_energy = float(l.get("sun_energy", 0.75))
	sun.light_color = Color(str(l.get("sun_color", "#FFFFFF")))
	sun.shadow_enabled = bool(l.get("shadows", false))
	parent.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(str(l.get("bg_color", "#3B3340")))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(l.get("ambient_color", "#FFF4E0")))
	env.ambient_light_energy = float(l.get("ambient_energy", 0.55))
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	return sun


## One room on its own (main menu backdrop): `extra_walls` adds visible sides another room normally draws.
func build_single_room(d: Dictionary, room_id: String, extra_walls: Array = []) -> void:
	data = d
	collision.clear()
	var r: Dictionary = HouseConfig.room(room_id).duplicate(true)
	var walls: Array = (r.get("walls", []) as Array).duplicate()
	for w in extra_walls:
		if not w in walls:
			walls.append(w)
	r["walls"] = walls
	_build_room(r)
	var bake: FloorBake = FloorBake.get_bake()
	if bake != null and bake.layout_hash == FloorBake.layout_hash_of(data):
		floor_map = bake.to_floor_map()
		var rr: Rect2 = HouseConfig.room_rect(r)
		for e in floor_map.extra_rects:
			if rr.intersects(e):
				collision.add_rect(e)


func build(d: Dictionary) -> FloorCollision:
	build_geometry(d)
	_build_floor_map()
	return collision


## Rooms, walls, models, props and the run line (everything the floor map is rasterised from).
func build_geometry(d: Dictionary) -> void:
	data = d
	collision.clear()
	for r in data.get("rooms", []):
		_build_room(r as Dictionary)
	_build_run_line()


func _build_floor_map() -> void:
	var key: int = FloorBake.layout_hash_of(data)
	var bake: FloorBake = FloorBake.get_bake()
	if bake != null and bake.layout_hash == key:
		floor_map = bake.to_floor_map()
	else:
		push_warning("HouseBuilder: data/floor_bake.res is missing or stale, rasterising the floor now (run tools/bake_floor.gd)")
		floor_map = compute_floor_map(key)
	for r in floor_map.extra_rects:
		collision.add_rect(r)


## Rasterises the floor and the raised-geometry colliders from the built rooms (slow; used by the bake
## tool and by the stale-bake fallback).
func compute_floor_map(key: int) -> FloorMap:
	var bounds := Rect2()
	var first: bool = true
	for r in data.get("rooms", []):
		var rr: Rect2 = HouseConfig.room_rect(r as Dictionary)
		bounds = rr if first else bounds.merge(rr)
		first = false
	var m: FloorMap = FloorMap.build(self, bounds.grow(0.2), data.get("floor", {}), key)
	if not m.extra_done:
		m.extra_rects = m.raised_rects(collision)
		m.extra_done = true
	return m


func _build_room(r: Dictionary) -> void:
	var rect: Rect2 = HouseConfig.room_rect(r)
	var root := Node3D.new()
	root.name = "Room_%s" % str(r["id"])
	add_child(root)
	_build_floor(root, rect, Color(str(r.get("floor_color", "#D9A574"))))
	var visible_sides: Array = r.get("walls", [])
	for side in ["N", "S", "W", "E"]:
		_build_side(root, rect, side, side in visible_sides)
	if r.has("wall_paint"):
		_build_wall_paint(root, rect, r["wall_paint"] as Dictionary)
	if r.has("model"):
		var spec: Dictionary = (r["model"] as Dictionary).duplicate()
		var model: Node3D = ModelFit.build(spec)
		var off: Vector2 = HouseConfig.vec2(spec.get("offset", [0, 0]))
		var c: Vector2 = rect.get_center() + off
		model.position = Vector3(c.x, -float(spec.get("floor_y", 0.0)), c.y)
		root.add_child(model)
		Cutout.apply(model, float(spec.get("front_cut_h", 0.0)))
	for cf in r.get("colliders_frac", []):
		var a: Array = cf
		collision.add_rect(Rect2(
			rect.position.x + rect.size.x * float(a[0]), rect.position.y + rect.size.y * float(a[1]),
			rect.size.x * (float(a[2]) - float(a[0])), rect.size.y * (float(a[3]) - float(a[1]))))
	for p in r.get("props", []):
		_build_prop(root, r, p as Dictionary)


func _build_floor(root: Node3D, rect: Rect2, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(rect.size.x, 0.04, rect.size.y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	box.material = mat
	mi.mesh = box
	mi.position = Vector3(rect.get_center().x, -0.021, rect.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Door gaps [a, b] along this side, in the side's running coordinate (x for N/S, z for W/E).
func _door_gaps(rect: Rect2, side: String) -> Array:
	var gaps: Array = []
	var line: float = rect.position.y if side == "N" else rect.end.y if side == "S" else rect.position.x if side == "W" else rect.end.x
	for d in data.get("doors", []):
		var door: Dictionary = d
		if side in ["N", "S"] and door.has("z") and absf(float(door["z"]) - line) < 0.01:
			gaps.append([float(door["x0"]), float(door["x1"])])
		elif side in ["W", "E"] and door.has("x") and absf(float(door["x"]) - line) < 0.01:
			gaps.append([float(door["z0"]), float(door["z1"])])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return gaps


func _build_side(root: Node3D, rect: Rect2, side: String, visual: bool) -> void:
	var w: Dictionary = data.get("walls", {})
	var t: float = float(w.get("thickness_m", 0.12))
	var h: float = float(w.get("height_m", 2.3))
	var horizontal: bool = side in ["N", "S"]
	var line: float = rect.position.y if side == "N" else rect.end.y if side == "S" else rect.position.x if side == "W" else rect.end.x
	var a0: float = rect.position.x if horizontal else rect.position.y
	var a1: float = rect.end.x if horizontal else rect.end.y
	var gaps: Array = _door_gaps(rect, side)
	var segs: Array = []
	var cur: float = a0
	for g in gaps:
		if float(g[0]) > cur:
			segs.append([cur, float(g[0])])
		cur = maxf(cur, float(g[1]))
	if cur < a1:
		segs.append([cur, a1])
	var mat: ShaderMaterial = Cutout.make(Color(str(w.get("color", "#F4E8D2"))), true)
	for s in segs:
		var s0: float = float(s[0]) - (t * 0.5 if is_equal_approx(float(s[0]), a0) else 0.0)
		var s1: float = float(s[1]) + (t * 0.5 if is_equal_approx(float(s[1]), a1) else 0.0)
		var r2: Rect2
		if horizontal:
			r2 = Rect2(s0, line - t * 0.5, s1 - s0, t)
		else:
			r2 = Rect2(line - t * 0.5, s0, t, s1 - s0)
		collision.add_rect(r2)
		if visual:
			_wall_box(root, r2, 0.0, h, mat)
	if visual:
		# Door headers keep the wall line readable above each opening.
		var trim: ShaderMaterial = Cutout.make(Color(str(w.get("trim_color", "#C9A27E"))), true)
		for g in gaps:
			var r3: Rect2
			if horizontal:
				r3 = Rect2(float(g[0]), line - t * 0.5, float(g[1]) - float(g[0]), t)
			else:
				r3 = Rect2(line - t * 0.5, float(g[0]), t, float(g[1]) - float(g[0]))
			_wall_box(root, r3, 1.95, h, trim)


func _wall_box(root: Node3D, r: Rect2, y0: float, y1: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(r.size.x, y1 - y0, r.size.y)
	box.material = mat
	mi.mesh = box
	mi.position = Vector3(r.get_center().x, (y0 + y1) * 0.5, r.get_center().y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## A prop is a fitted GLB ("model") or a procedural NurseryKit ("kit"); "y" lifts it (wall decor, shelves).
func _build_prop(root: Node3D, r: Dictionary, p: Dictionary) -> void:
	var model: Node3D
	if p.has("kit"):
		model = NurseryKit.build(p)
	else:
		var spec: Dictionary = {"path": str(p.get("model", ""))}
		for k in ["height_m", "max_extent_m", "scale"]:
			if p.has(k):
				spec[k] = p[k]
		spec["rot_deg"] = [0, float(p.get("rot", 0.0)), 0]
		model = ModelFit.build(spec)
		Cutout.apply(model)
	var at: Vector2 = HouseConfig.room_point(r, p.get("pos", [0, 0]))
	model.position = Vector3(at.x, float(p.get("y", 0.0)), at.y)
	root.add_child(model)
	if bool(p.get("collide", true)):
		var size: Vector3 = model.get_meta("fit_size", Vector3.ZERO)
		var c: Vector2 = at + (model.get_meta("fit_offset", Vector2.ZERO) as Vector2)
		var shrink: float = 0.04
		collision.add_rect(Rect2(c.x - size.x * 0.5 + shrink, c.y - size.z * 0.5 + shrink,
			maxf(0.02, size.x - shrink * 2.0), maxf(0.02, size.z - shrink * 2.0)))


## Nursery paint (D-028) on the inner faces of all four walls: a lower wainscot, a chair rail, a
## baseboard and the upper colour, as thin wall-mode panels (they drop to stubs with the walls).
func _build_wall_paint(root: Node3D, rect: Rect2, wp: Dictionary) -> void:
	var w: Dictionary = data.get("walls", {})
	var t: float = float(w.get("thickness_m", 0.12))
	var h: float = float(w.get("height_m", 2.3))
	var rail_h: float = float(wp.get("rail_h", 0.9))
	var bands: Array = [
		[0.0, 0.09, Color(str(wp.get("base", "#FFFFFF"))), 0.018],
		[0.09, rail_h, Color(str(wp.get("lower", "#FBE3E8"))), 0.01],
		[rail_h, rail_h + 0.05, Color(str(wp.get("rail", "#FFFFFF"))), 0.022],
		[rail_h + 0.05, h, Color(str(wp.get("upper", "#DDEEF9"))), 0.01],
	]
	for side in ["N", "S", "W", "E"]:
		var horizontal: bool = side in ["N", "S"]
		var a0: float = (rect.position.x if horizontal else rect.position.y) + t * 0.5
		var a1: float = (rect.end.x if horizontal else rect.end.y) - t * 0.5
		var segs: Array = []
		var cur: float = a0
		for g in _door_gaps(rect, side):
			if float(g[0]) > cur:
				segs.append([cur, float(g[0])])
			cur = maxf(cur, float(g[1]))
		if cur < a1:
			segs.append([cur, a1])
		var face: float
		var inward: float
		match side:
			"N":
				face = rect.position.y + t * 0.5
				inward = 1.0
			"S":
				face = rect.end.y - t * 0.5
				inward = -1.0
			"W":
				face = rect.position.x + t * 0.5
				inward = 1.0
			_:
				face = rect.end.x - t * 0.5
				inward = -1.0
		for s in segs:
			for b in bands:
				var depth: float = float(b[3])
				var line: float = face + inward * depth * 0.5
				var r2: Rect2
				if horizontal:
					r2 = Rect2(float(s[0]), line - depth * 0.5, float(s[1]) - float(s[0]), depth)
				else:
					r2 = Rect2(line - depth * 0.5, float(s[0]), depth, float(s[1]) - float(s[0]))
				_wall_box(root, r2, float(b[0]), float(b[1]), NurseryKit.material(b[2] as Color, true))


## A soft tape line across the corridor where the crawl ends and the run begins.
func _build_run_line() -> void:
	var ps: Dictionary = data.get("phase_switch", {})
	var corridor: Rect2 = HouseConfig.room_rect(HouseConfig.room(str(ps.get("room", "corridor"))))
	var x: float = float(ps.get("run_x", corridor.position.x))
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.006, corridor.size.y - 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#F5C84C")
	mat.emission_enabled = true
	mat.emission = Color("#F5C84C") * 0.35
	box.material = mat
	mi.mesh = box
	mi.position = Vector3(x, 0.003, corridor.get_center().y)
	add_child(mi)
