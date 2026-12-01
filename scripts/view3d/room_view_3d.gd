class_name RoomView3D
extends Node3D
## Static 3D shell for one room (D-017): wooden floor, three lane bands, back wall with the
## room's accent stripe, a doorway stub at the room's start, an optional wall-assist handrail
## and the decor list from `view_3d.rooms.<id>.decor` (room-local x in px).

var room_id: String = ""
var start_x_px: float = 0.0
var length_px: float = 0.0


func build(room_cfg: Dictionary, r_start_x: float, view_cfg: Dictionary, mapper: ViewMapper, factory: PropFactory) -> void:
	room_id = str(room_cfg["id"])
	name = "Room_%s" % room_id
	start_x_px = r_start_x
	length_px = float(room_cfg["length"])
	var x0: float = mapper.x_to_m(r_start_x)
	var len_m: float = mapper.px_to_m(length_px)
	var z_back: float = mapper.lanes_min_z() - float(view_cfg.get("floor_back_margin_m", 1.5))
	var z_front: float = mapper.lanes_max_z() + float(view_cfg.get("floor_front_margin_m", 1.2))
	position = Vector3(x0, 0.0, 0.0)
	_build_floor(len_m, z_back, z_front, mapper, factory)
	_build_wall(len_m, z_back, view_cfg, factory)
	_build_doorway(z_back, mapper, view_cfg, factory)
	var wall_assist: Variant = room_cfg.get("wall_assist", null)
	if wall_assist is Dictionary:
		_build_handrail(len_m, mapper, factory)
	var rooms_cfg: Dictionary = view_cfg.get("rooms", {})
	var decor: Array = (rooms_cfg.get(room_id, {}) as Dictionary).get("decor", [])
	for d in decor:
		_place_decor(d as Dictionary, z_back, z_front, mapper, factory)


func _build_floor(len_m: float, z_back: float, z_front: float, mapper: ViewMapper, factory: PropFactory) -> void:
	var depth: float = z_front - z_back
	var floor_mesh := Prim3D.box(Vector3(len_m, 0.1, depth), factory.col("floor"), Vector3(len_m * 0.5, -0.05, (z_back + z_front) * 0.5))
	floor_mesh.name = "Floor"
	add_child(floor_mesh)
	var lane_w: float = mapper.lane_half_width_m * 2.0
	for ln in range(mapper.lane_offsets_px.size()):
		var c: Color = factory.col("lane_a") if ln % 2 == 0 else factory.col("lane_b")
		var band := Prim3D.box(Vector3(len_m, 0.004, lane_w), c, Vector3(len_m * 0.5, 0.002, mapper.lane_to_z(ln)))
		band.name = "Lane%d" % ln
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(band)
	for edge_z in [mapper.lanes_min_z(), mapper.lanes_max_z()]:
		var line := Prim3D.box(Vector3(len_m, 0.006, 0.03), factory.col("lane_line"), Vector3(len_m * 0.5, 0.003, edge_z))
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)


func _build_wall(len_m: float, z_back: float, view_cfg: Dictionary, factory: PropFactory) -> void:
	var h: float = float(view_cfg.get("wall_height_m", 2.6))
	var t: float = float(view_cfg.get("wall_thickness_m", 0.12))
	var accent: Color = Color(str((factory.colors.get("room_accent", {}) as Dictionary).get(room_id, "#BFE3F5")))
	var wall := Prim3D.box(Vector3(len_m, h, t), factory.col("wall"), Vector3(len_m * 0.5, h * 0.5, z_back - t * 0.5))
	wall.name = "BackWall"
	add_child(wall)
	var stripe := Prim3D.box(Vector3(len_m, h * 0.35, t * 0.5), accent, Vector3(len_m * 0.5, h * 0.175, z_back - t * 0.2))
	stripe.name = "AccentStripe"
	add_child(stripe)
	var trim := Prim3D.box(Vector3(len_m, 0.06, t * 0.8), factory.col("wall"), Vector3(len_m * 0.5, h * 0.35, z_back))
	add_child(trim)


## A wall stub from the back wall to the lanes: reads as a doorway without anything
## crossing the lanes or standing between the chase camera (front side) and the baby.
func _build_doorway(z_back: float, mapper: ViewMapper, view_cfg: Dictionary, factory: PropFactory) -> void:
	var h: float = float(view_cfg.get("wall_height_m", 2.6))
	var w: float = float(view_cfg.get("doorway_post_width_m", 0.25))
	var stub_end: float = mapper.lanes_min_z() - 0.1
	var stub_d: float = stub_end - z_back
	var stub := Prim3D.box(Vector3(w, h, stub_d), factory.col("wall"), Vector3(0.0, h * 0.5, z_back + stub_d * 0.5))
	stub.name = "DoorStub"
	add_child(stub)


func _build_handrail(len_m: float, mapper: ViewMapper, factory: PropFactory) -> void:
	var h: float = factory.p("handrail_height_m", 0.42)
	var z: float = mapper.lanes_min_z() - 0.05
	var rail := Prim3D.cylinder(0.03, len_m, factory.col("handrail"), Vector3(len_m * 0.5, h, z))
	rail.rotation.z = PI * 0.5
	rail.name = "Handrail"
	add_child(rail)
	var n: int = maxi(2, int(len_m / 2.0))
	for k in range(n + 1):
		var px: float = len_m * float(k) / float(n)
		add_child(Prim3D.cylinder(0.02, h, factory.col("handrail"), Vector3(px, h * 0.5, z)))


func _place_decor(d: Dictionary, z_back: float, z_front: float, mapper: ViewMapper, factory: PropFactory) -> void:
	var m: Node3D = factory.model(str(d.get("model", "")), ModelFit.rot_from_spec(d))
	var size: Vector3 = m.get_meta("fit_size", Vector3.ZERO)
	var x: float = mapper.px_to_m(float(d.get("x_px", 0.0)))
	var z: float = 0.0
	match str(d.get("side", "back")):
		"back":
			z = z_back + size.z * 0.5 + 0.02
		"front":
			z = z_front - size.z * 0.5 - 0.05
		_:
			z = float(d.get("z_m", 0.0))
	if d.has("z_m"):
		z = float(d["z_m"])
	m.position = Vector3(x, float(d.get("y_m", 0.0)), z)
	m.name = "Decor_%s" % str(d.get("model", ""))
	add_child(m)
