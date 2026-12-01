class_name Prim3D
extends RefCounted
## Primitive mesh + flat toon-ish material helpers for placeholder 3D props (D-017).

static var _mat_cache: Dictionary = {}


static func mat(col: Color, rough: float = 0.85, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%s" % [col.to_html(), rough, unshaded]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if col.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m


static func color(cfg_colors: Dictionary, key: String, fallback: String = "#FF00FF") -> Color:
	return Color(str(cfg_colors.get(key, fallback)))


static func _inst(mesh: PrimitiveMesh, col: Color, pos: Vector3, rough: float) -> MeshInstance3D:
	mesh.material = mat(col, rough)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	return mi


static func box(size: Vector3, col: Color, pos: Vector3 = Vector3.ZERO, rough: float = 0.85) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _inst(m, col, pos, rough)


static func sphere(radius: float, col: Color, pos: Vector3 = Vector3.ZERO, rough: float = 0.85) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 20
	m.rings = 10
	return _inst(m, col, pos, rough)


static func cylinder(radius: float, height: float, col: Color, pos: Vector3 = Vector3.ZERO, rough: float = 0.85) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 20
	return _inst(m, col, pos, rough)


static func capsule(radius: float, height: float, col: Color, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.0)
	m.radial_segments = 16
	m.rings = 6
	return _inst(m, col, pos, 0.8)


static func torus(inner: float, outer: float, col: Color, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	return _inst(m, col, pos, 0.6)


## Soft dark disc on the floor that grounds moving objects.
static func blob_shadow(radius: float, col: Color, alpha: float) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.004
	m.radial_segments = 24
	var c := col
	c.a = alpha
	m.material = mat(c, 1.0, true)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(0.0, 0.006, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func label(text: String, col: Color, font_size: int, pixel_size: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.font_size = font_size
	l.pixel_size = pixel_size
	l.outline_size = maxi(4, int(font_size / 8.0))
	l.outline_modulate = Color("#4A3428")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	return l
