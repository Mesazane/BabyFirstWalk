extends RefCounted
## Tests for the 3D third-person view layer (D-017): pure ViewMapper / camera / ModelFit maths,
## plus a live World check that the 3D views bind, follow the 2D sim and keep lanes readable.

## Allowed gap between a prop's drawn width and its collider (blob shadows draw a bit wider).
const PROP_WIDTH_TOL_PX := 6.0


func run(root: Window, assert_true: Callable, assert_eq: Callable, assert_near: Callable) -> void:
	var cfg := root.get_node("Config")
	_test_mapper(cfg, assert_true, assert_near)
	_test_camera_math(assert_true, assert_near)
	_test_model_fit(cfg, assert_true, assert_near)
	_test_world_binding(root, cfg, assert_true, assert_eq)


func _mapper(cfg: Node) -> ViewMapper:
	return ViewMapper.new(cfg.view_3d(), cfg.lane()["y_offsets_px"])


func _test_mapper(cfg: Node, assert_true: Callable, assert_near: Callable) -> void:
	var v: Dictionary = cfg.view_3d()
	var m := _mapper(cfg)
	var ppm: float = float(v["px_per_meter"])
	var spacing: float = float(v["lane_spacing_m"])
	assert_near.call(m.x_to_m(ppm * 3.0), 3.0, 0.0001, "ViewMapper x_to_m converts px to metres")
	assert_near.call(m.lane_to_z(1), 0.0, 0.0001, "ViewMapper middle lane at z = 0")
	assert_near.call(m.lane_to_z(0), -spacing, 0.0001, "ViewMapper lane 0 (wall) at -Z")
	assert_near.call(m.lane_to_z(2), spacing, 0.0001, "ViewMapper lane 2 (camera side) at +Z")
	var half_px: float = cfg.lane_y_offset(2) * 0.5
	assert_near.call(m.lane_y_to_z(half_px), spacing * 0.5, 0.0001, "ViewMapper mid-lane-change y maps halfway")
	assert_near.call(m.lane_pos_to_z(0.5), -spacing * 0.5, 0.0001, "ViewMapper fractional lane position")
	var p: Vector3 = m.world_pos(ppm * 10.0, cfg.lane_y_offset(0))
	assert_true.call(p.is_equal_approx(Vector3(10.0, 0.0, -spacing)), "ViewMapper world_pos combines x and lane")
	assert_true.call(m.lanes_min_z() < m.lane_to_z(0) and m.lanes_max_z() > m.lane_to_z(2), "ViewMapper lane bounds enclose all lanes")


func _test_camera_math(assert_true: Callable, assert_near: Callable) -> void:
	var behind: Vector3 = ChaseCamera3D.offset_dir(45.0, 0.0)
	assert_near.call(behind.x, -cos(deg_to_rad(45.0)), 0.0001, "ChaseCamera3D yaw 0 sits directly behind (-X)")
	assert_near.call(behind.y, sin(deg_to_rad(45.0)), 0.0001, "ChaseCamera3D pitch 45 deg elevation")
	var yawed: Vector3 = ChaseCamera3D.offset_dir(45.0, 40.0)
	assert_true.call(yawed.x < 0.0 and yawed.z > 0.0, "ChaseCamera3D yaw offset moves camera to front (+Z) side")
	assert_near.call(rad_to_deg(asin(yawed.y)), 45.0, 0.01, "ChaseCamera3D pitch stays 45 deg with yaw")


func _test_model_fit(cfg: Node, assert_true: Callable, assert_near: Callable) -> void:
	var models: Dictionary = cfg.view_3d()["models"]
	var missing: Array[String] = []
	for id in models.keys():
		if not ResourceLoader.exists(str((models[id] as Dictionary)["path"])):
			missing.append(str(id))
	assert_true.call(missing.is_empty(), "View3D model library paths all exist", str(missing))

	var cat: Node3D = ModelFit.build(models["cat"])
	var box: AABB = _world_aabb(cat)
	assert_near.call(box.size.y, float(models["cat"]["height_m"]), 0.01, "ModelFit height_m scales cat to target height")
	assert_near.call(box.position.y, 0.0, 0.005, "ModelFit puts model bottom on the floor")
	assert_near.call(box.get_center().x, 0.0, 0.01, "ModelFit centres model on X")
	assert_near.call(box.get_center().z, 0.0, 0.01, "ModelFit centres model on Z")
	cat.free()

	var bed_spec: Dictionary = (models["bed"] as Dictionary).duplicate()
	bed_spec["rot_deg"] = [0, 90, 0]
	var bed: Node3D = ModelFit.build(bed_spec)
	var fit: Vector3 = bed.get_meta("fit_size")
	var bed_box: AABB = _world_aabb(bed)
	assert_near.call(fit.z, bed_box.size.z, 0.01, "ModelFit fit_size accounts for Y rotation")
	assert_true.call(bed.get_child_count() == 1, "ModelFit wraps the instanced GLB")
	bed.free()


func _world_aabb(wrapper: Node3D) -> AABB:
	var model := wrapper.get_child(0) as Node3D
	var local: AABB = ModelFit.merged_aabb(model)
	return wrapper.transform * model.transform * local


func _test_world_binding(root: Window, cfg: Node, assert_true: Callable, assert_eq: Callable) -> void:
	var gs := root.get_node("GameState")
	var main_inst: MainController = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main_inst)
	main_inst.start_game()
	var world: WorldBuilder = main_inst._world
	var view: View3D = world.view_3d
	assert_true.call(view != null and view.bound, "View3D instanced in world.tscn and bound")
	assert_eq.call(_count_2d_art(world), 0, "D-020 no 2D art nodes (Polygon2D/Line2D/Sprite2D/Camera2D/Label) in the world")

	var expected: int = 1
	for container in [world.checkpoints_container, world.pickups_container, world.hazards_container, world.events_container]:
		expected += (container as Node).get_child_count()
	assert_eq.call(view.count_views(), expected, "View3D has one view per sim entity + Baby3D")
	assert_eq.call(view.rooms_root.get_child_count(), cfg.rooms().size() + 1, "View3D builds every room + end wall")

	var baby: Baby = world.baby
	var b3d := view.actors_root.get_node("Baby3D") as Baby3D
	baby.respawn_at(1234.0, &"crawl")
	world._snap_cameras()
	assert_true.call(b3d.position.is_equal_approx(view.mapper.world_pos(1234.0, 0.0)), "Baby3D snaps to sim world_x")
	assert_true.call(b3d.is_crawl_pose(), "Baby3D uses crawl pose in crawl stage")
	b3d._process(0.016)
	assert_true.call(view.camera.global_position.x < b3d.global_position.x, "Chase camera sits behind the baby")
	assert_true.call(view.camera.global_position.y > b3d.global_position.y + 1.0, "Chase camera sits above the baby")

	var x_m: float = view.mapper.x_to_m(baby.world_x) + view.camera.look_ahead_m
	var back_px: Vector2 = view.camera.unproject_position(Vector3(x_m, 0.0, view.mapper.lane_to_z(0)))
	var front_px: Vector2 = view.camera.unproject_position(Vector3(x_m, 0.0, view.mapper.lane_to_z(2)))
	assert_true.call(back_px.x < front_px.x, "Row 0 (A, left) appears left of row 2 (D, right) on screen (D-019)")

	_test_decor_clear_of_lanes(view, assert_true)
	_test_prop_widths_match_colliders(view, assert_true)
	assert_true.call(view.debug_line().begins_with("3d: "), "View3D debug overlay line available")

	gs.stop_run()
	root.remove_child(main_inst)
	main_inst.free()


func _test_decor_clear_of_lanes(view: View3D, assert_true: Callable) -> void:
	var bad: Array[String] = []
	var zmin: float = view.mapper.lanes_min_z()
	var zmax: float = view.mapper.lanes_max_z()
	for room in view.rooms_root.get_children():
		for c in room.get_children():
			if not String(c.name).begins_with("Decor_"):
				continue
			var half: float = ((c as Node3D).get_meta("fit_size", Vector3.ZERO) as Vector3).z * 0.5
			var z: float = (c as Node3D).position.z
			if z + half > zmin and z - half < zmax:
				bad.append("%s/%s" % [room.name, c.name])
	assert_true.call(bad.is_empty(), "Decor footprints stay clear of the 3 lanes", str(bad))


## Counts 2D drawing nodes under `node`, skipping the 3D view subtree (D-020).
func _count_2d_art(node: Node) -> int:
	var n: int = 0
	for c in node.get_children():
		if c is View3D:
			continue
		if c is Polygon2D or c is Line2D or c is Sprite2D or c is Camera2D or c is Label:
			n += 1
		n += _count_2d_art(c)
	return n



## D-021: each hazard prop's sideways (Z) footprint matches the collider's lateral_width_px.
func _test_prop_widths_match_colliders(view: View3D, assert_true: Callable) -> void:
	var bad: Array[String] = []
	var seen: Dictionary = {}
	for hv in view.find_children("View_*", "HazardView3D", true, false):
		var h: HazardBase = hv.hazard
		if seen.has(h.hazard_type):
			continue
		seen[h.hazard_type] = true
		var prop: Node3D = hv._mover if hv._mover != null else hv._lane_props[0]
		var z_m: float = ModelFit.merged_aabb(prop).size.z
		var centres: Array[float] = h.lateral_centres()
		var expect_px: float = h.lateral_half_px * 2.0
		if h.behavior == &"trip_zone":
			expect_px += centres.max() - centres.min()
		var expect_m: float = view.mapper.lane_y_to_z(expect_px)
		var tol_m: float = view.mapper.lane_y_to_z(PROP_WIDTH_TOL_PX)
		if absf(z_m - expect_m) > tol_m:
			bad.append("%s prop %.2fm vs collider %.2fm" % [h.hazard_type, z_m, expect_m])
	assert_true.call(seen.size() >= 8 and bad.is_empty(), "D-021 3D prop widths match hazard colliders", str(bad))
