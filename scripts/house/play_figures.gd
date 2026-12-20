class_name PlayFigures
extends RefCounted
## Small procedural pieces for the playgroup hazards (D-045 / D-047): the big striped rubber ball (built
## like NurseryKit's toy ball, so it matches the nursery) and the soft floor shadow under a hazard.
## The kids are Bean's own model (BabyAvatar) and the car is a Blender model (see PlayHazards).

const WHITE := Color("#FBF6EE")


## Big rubber ball of radius `r`, centred at the origin (so it can roll), with two stripes.
static func ball(color: Color, r: float) -> Node3D:
	var k := NurseryKit.Kit.new(false)
	k.add(_sphere(r), Transform3D.IDENTITY, color)
	k.add(_torus(r * 0.93, r * 1.02), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), WHITE)
	k.add(_torus(r * 0.93, r * 1.02), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), color.lerp(WHITE, 0.55))
	var root := Node3D.new()
	root.name = "Ball"
	root.add_child(k.commit("BallMesh"))
	return root


## A soft dark disc on the floor (no real shadows on the web build), like Bean's.
static func shadow(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.004
	cyl.radial_segments = 24
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.16, 0.1, 0.08, 0.3)
	cyl.material = m
	mi.mesh = cyl
	mi.position.y = 0.004
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


static func _torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 20
	m.ring_segments = 6
	return m
