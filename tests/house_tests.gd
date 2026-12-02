extends SceneTree
## Headless tests for house mode (D-025): collision, crawl balance, run balance, layout data, and the
## floor (D-027): nothing sinks into it, contacts touch it, rugs and raised furniture are respected.
## Run: godot --headless --path . -s res://tests/house_tests.gd

const DT := 1.0 / 120.0

var _passed: int = 0
var _failures: Array[String] = []


func _initialize() -> void:
	_test_collision()
	_test_crawl_stable_and_single_lift()
	_test_crawl_tips_on_bad_lifts()
	_test_crawl_diagonal_gait_advances()
	_test_crawl_turns_toward_aim()
	_test_crawl_blocked_by_wall()
	_test_run_rhythm_with_arm_balance()
	_test_run_same_leg_spam_falls()
	_test_run_bonk()
	_test_layout_data()
	_test_scoring()
	_test_nursery()
	_flow_stage = -1  # the flow test starts on the first frame, once every autoload is ready


func _finish() -> void:
	print("\n=== HOUSE SUMMARY: %d passed, %d failed ===" % [_passed, _failures.size()])
	for f in _failures:
		printerr("FAIL DETAIL: ", f)
	quit(0 if _failures.is_empty() else 1)


# --- integration: title -> house -> Mama -> results (runtime-loaded: autoloads exist by now) ---

var _main: Node = null
var _flow_frames: int = 0
var _flow_stage: int = 0


func _start_flow_test() -> void:
	root.get_node("GameState").persistence_enabled = false
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_main.start_game()
	_flow_stage = 1


func _process(delta: float) -> bool:
	if _flow_stage == 0:
		return false
	if _flow_stage == -1:
		_test_floor()  # needs nodes inside the tree (global transforms), so it runs on the first frame
		_start_flow_test()
		return false
	_flow_frames += 1
	var level: Node = _main._world
	if level == null and _flow_stage < 4:
		_ok(false, "Flow: house level exists at stage %d" % _flow_stage)
		_flow_stage = 0
		_finish()
		return false
	match _flow_stage:
		1:
			if _flow_frames < 5:
				return false
			_ok(level != null and level.get_class() == "Node3D" and level.has_method("_sim_step"), "Flow: Play starts house mode")
			_ok(level.current_room == "baby_room" and level.phase == 0, "Flow: starts crawling in Bean's room")
			# Jump to the hallway's last third: the baby must stand up and then run.
			level.crawl.reset_pose(Vector2(3.7, 0.8), PI)
			_flow_stage = 2
			_flow_frames = 0
		2:
			if _flow_frames == 3:
				_ok(level.phase == 1, "Flow: crossing the last third of the hallway stands Bean up")
			if _flow_frames > 260:
				_ok(level.phase == 2, "Flow: after standing up Bean runs")
				level.run.reset_pose(Vector2(2.0, -1.0), -PI * 0.5)
				_flow_stage = 3
				_flow_frames = 0
		3:
			if _flow_frames == 5:
				_ok(level.called, "Flow: entering the living room calls Mama")
			if _flow_frames > 200:
				_ok(level.mom.turned, "Flow: Mama turns around after the call")
				level.run.reset_pose(level.mom.floor_pos() + Vector2(0, 0.6), -PI * 0.5)
				_flow_stage = 4
				_flow_frames = 0
		4:
			if _flow_frames == 5:
				_ok(level.phase == 3, "Flow: reaching Mama is the goal")
			if _flow_frames == 200:
				var mc: float = level.mom.floor_contact.lowest_y() - level.mom.global_position.y
				_ok(mc > -0.002 and mc < 0.006, "Floor: hugging Mama rests on the floor (no sinking, no floating)", "clearance %.4f" % mc)
			if _flow_frames > 260:
				var screen: Node = _main._current_screen
				var is_results: bool = screen != null and screen.get_script() != null and str(screen.get_script().resource_path).ends_with("results.gd")
				_ok(is_results, "Flow: the results screen follows the hug")
				_flow_stage = 0
				_finish()
	return false


# --- floor (D-027) -------------------------------------------------------------------------------

const FDT := 1.0 / 60.0
const NO_LIFT := [false, false, false, false]


## Exact lowest world y of every skinned/static mesh under `n` (CPU skinning of all vertices).
static func _exact_lowest(n: Node) -> float:
	var lo: float = INF
	for mi_n in n.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null:
				for v in verts:
					lo = minf(lo, (mi.global_transform * v).y)
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / verts.size()
			var mats: Array[Transform3D] = []
			for k in range(mi.skin.get_bind_count()):
				var bi: int = mi.skin.get_bind_bone(k)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(k))
				mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(k))
			for vi in range(verts.size()):
				var y: float = 0.0
				for j in range(per):
					var w: float = weights[vi * per + j]
					if w > 0.0:
						y += (mats[bones[vi * per + j]] * verts[vi]).y * w
				lo = minf(lo, y)
	return lo


func _test_floor() -> void:
	var d: Dictionary = HouseConfig.data()
	var bake: FloorBake = FloorBake.get_bake()
	_ok(bake != null and bake.layout_hash == FloorBake.layout_hash_of(d),
		"Floor: data/floor_bake.res matches house.json (else run tools/bake_floor.gd)")

	var av := BabyAvatar.new()
	root.add_child(av)
	av.setup(d["avatar"], d["crawl"], d["run"])
	_ok(av.floor_contact != null and av.floor_contact.cluster_count() >= 15, "Floor: Bean has a floor collider built from the mesh",
		str(av.floor_contact.cluster_count() if av.floor_contact else 0))
	var c := CrawlSim.new()
	c.setup(d["crawl"], null, Vector2.ZERO, 0.0)
	for i in range(60):
		c.step(FDT, NO_LIFT, Vector2(2, 0))
		av.show_crawl(c, FDT)
	var exact: float = _exact_lowest(av)
	var hull: float = av.floor_contact.lowest_y()
	_ok(hull <= exact + 0.001 and exact - hull < 0.006, "Floor: the collider matches the skinned mesh within 6 mm",
		"hull %.4f exact %.4f" % [hull, exact])
	_ok(exact >= -0.001, "Floor: crawling Bean is not inside the floor", "%.4f" % exact)
	var fc: FloorContact = av.floor_contact
	var touch: Array = [fc.lowest_y_of("hand_l"), fc.lowest_y_of("hand_r"), fc.lowest_y_of("thigh_l"), fc.lowest_y_of("thigh_r")]
	_ok(touch.max() < 0.015 and av.ground_lift < 0.01, "Floor: crawling hands and knees touch the floor (no hovering)",
		"hands/knees %s lift %.3f" % [str(touch), av.ground_lift])

	# Every pose the game can show: lifts, all fall directions, standing up, running, run falls, call, hug.
	var worst: Dictionary = {"y": INF, "at": ""}  # lambdas copy locals, so the result lives in a Dictionary
	var check := func(name: String) -> void:
		var y: float = av.floor_clearance()
		if y < float(worst["y"]):
			worst["y"] = y
			worst["at"] = name
	for i in range(20):
		c.step(FDT, [true, false, false, true], Vector2(2, 0))
		av.show_crawl(c, FDT)
		check.call("diagonal lift")
	var settle: Array[float] = []
	for combo in [[true, false, true, false], [false, true, false, true], [true, true, false, false], [false, false, true, true]]:
		c.reset_pose(Vector2.ZERO, 0.0)
		for i in range(30):
			c.step(FDT, NO_LIFT, Vector2(2, 0))
			av.show_crawl(c, FDT)
		for i in range(80):
			c.step(FDT, combo, Vector2(2, 0))
			av.show_crawl(c, FDT)
			check.call("crawl fall %s" % str(combo))
		settle.append(av.floor_clearance())
	_ok(settle.max() < 0.006, "Floor: a fallen baby lies on the floor (no floating)", str(settle))
	for t in [0.2, 0.4, 0.6, 0.8, 1.0]:
		c.reset_pose(Vector2.ZERO, 0.0)
		for i in range(30):
			c.step(FDT, NO_LIFT, Vector2(2, 0))
			av.show_crawl(c, FDT, t)
		check.call("stand %.1f" % t)
	var r := RunSim.new()
	r.setup(d["run"], null, Vector2.ZERO, 0.0, 3)
	for spd in [0.0, 1.2, 2.7]:
		for i in range(90):
			r.reset_pose(Vector2.ZERO, 0.0)
			r.speed = spd
			r.stride_phase = float(i) * FDT * maxf(1.0, spd)
			av.show_run(r, FDT)
			check.call("run %.1f" % spd)
	for lean in [Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
		r.reset_pose(Vector2.ZERO, 0.0)
		r.lean = lean
		for i in range(90):
			r.step(FDT, false, false, Vector2(5, 0))
			av.show_run(r, FDT)
			check.call("run fall %s" % str(lean))
	for mood in [&"call", &"hug"]:
		r.reset_pose(Vector2.ZERO, 0.0)
		for i in range(40):
			av.show_run(r, FDT, mood)
		check.call(String(mood))
	_ok(float(worst["y"]) >= -0.001 and str(worst["at"]) != "", "Floor: no pose puts any part of Bean inside the floor",
		"worst %.4f at %s" % [float(worst["y"]), str(worst["at"])])
	_ok(_exact_lowest(av) >= -0.001, "Floor: the hug pose is above the floor (exact mesh check)")

	# Mama: every animation rests on the floor.
	var mom := MomNpc.new()
	root.add_child(mom)
	mom.setup(d["mom"], Vector2.ZERO)
	var mom_bad: Array[String] = []
	for a in mom.anim.get_animation_list():
		mom.anim.play(a)
		var length: float = mom.anim.current_animation_length
		for k in range(6):
			mom.anim.seek(length * float(k) / 6.0, true)
			mom.ground()
			var y: float = _exact_lowest(mom) - mom.global_position.y
			if y < -0.002 or y > 0.006:
				mom_bad.append("%s@%d: %.4f" % [a, k, y])
	_ok(mom_bad.is_empty(), "Floor: Mama's feet / knees rest on the floor in every animation", str(mom_bad))

	# The house: rugs are floor height, raised furniture is solid, props and items stand on the floor.
	var b := HouseBuilder.new()
	root.add_child(b)
	var coll: FloorCollision = b.build(d)
	var fm: FloorMap = b.floor_map
	var rug := Vector2.ZERO
	for iz in range(fm.h):
		for ix in range(fm.w):
			var y: float = fm.heights[iz * fm.w + ix]
			var p := Vector2(fm.origin.x + (float(ix) + 0.5) * fm.cell, fm.origin.y + (float(iz) + 0.5) * fm.cell)
			if rug == Vector2.ZERO and y > 0.008 and y <= fm.step_max and not coll.blocked(p, 0.35):
				rug = p
	_ok(rug != Vector2.ZERO, "Floor: the house has rugs in the floor map")
	var unblocked: int = 0
	for iz in range(fm.h):
		for ix in range(fm.w):
			if fm.heights[iz * fm.w + ix] > fm.step_max:
				var p := Vector2(fm.origin.x + (float(ix) + 0.5) * fm.cell, fm.origin.y + (float(iz) + 0.5) * fm.cell)
				if not coll.blocked(p):
					unblocked += 1
	_ok(unblocked == 0, "Floor: every raised surface (furniture) has a collider", "%d open cells" % unblocked)
	av.floor_map = fm
	c.reset_pose(rug, 0.0)
	for i in range(40):
		c.step(FDT, NO_LIFT, rug + Vector2(2, 0))
		av.show_crawl(c, FDT)
	_ok(av.global_position.y >= fm.height_at(rug) - 0.0001 and av.floor_clearance() >= -0.001,
		"Floor: Bean crawls on top of a rug, not through it", "rug %.3f avatar y %.3f clearance %.4f" % [fm.height_at(rug), av.global_position.y, av.floor_clearance()])
	var sunk: Array[String] = []
	for room in b.get_children():
		if not (room is Node3D) or not room.name.begins_with("Room_"):
			continue
		var rd: Dictionary = HouseConfig.room(room.name.substr(5))
		for ch in room.get_children():
			if ch is MeshInstance3D:
				continue  # builder floors and walls
			var spec_floor: float = float((rd.get("model", {}) as Dictionary).get("floor_y", 0.0))
			var y: float = _exact_lowest(ch)
			if y < -spec_floor - 0.006:
				sunk.append("%s/%s %.3f" % [room.name, ch.name, y])
	_ok(sunk.is_empty(), "Floor: no prop or room model sinks below the floor", str(sunk))
	av.queue_free()
	mom.queue_free()
	b.queue_free()


func _ok(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: ", name)
	else:
		var msg: String = name if detail.is_empty() else "%s (%s)" % [name, detail]
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _crawl(coll: FloorCollision = null, p: Vector2 = Vector2.ZERO, yaw: float = 0.0) -> CrawlSim:
	var s := CrawlSim.new()
	s.setup(HouseConfig.section("crawl"), coll, p, yaw)
	return s


func _has_event(events: Array[Dictionary], type: String) -> bool:
	for e in events:
		if str(e["type"]) == type:
			return true
	return false


func _run_crawl(s: CrawlSim, lift: Array, aim: Vector2, seconds: float) -> bool:
	var fell: bool = false
	for _i in range(int(seconds / DT)):
		s.step(DT, lift, aim)
		if s.is_fallen():
			fell = true
			break
	return fell


func _test_collision() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(0, 0, 1, 1))
	_ok(c.blocked(Vector2(0.5, 0.5)), "Collision: point inside rect is blocked")
	_ok(not c.blocked(Vector2(1.5, 0.5), 0.2), "Collision: circle clear of rect is free")
	var out: Vector2 = c.push_out(Vector2(1.1, 0.5), 0.2)
	_ok(absf(out.x - 1.2) < 0.001, "Collision: push_out moves circle to the surface", str(out))
	var sw: Vector2 = c.sweep(Vector2(2, 0.5), Vector2(-1, 0.5), 0.05)
	_ok(sw.x > 1.0, "Collision: sweep stops before the rect", str(sw))


func _test_crawl_stable_and_single_lift() -> void:
	var s := _crawl()
	_ok(not _run_crawl(s, [false, false, false, false], Vector2(5, 0), 3.0), "Crawl: all four planted stays balanced")
	s = _crawl()
	var fell: bool = _run_crawl(s, [true, false, false, false], Vector2(5, 0), 1.5)
	_ok(not fell, "Crawl: lifting one hand alone does not tip", "outside=%.3f" % s.support_outside)
	var lh: Vector2 = s.limb_pos[CrawlSim.LH]
	_ok(s.to_local(lh).x > HouseConfig.section("crawl")["hand_neutral"][0] + 0.05, "Crawl: lifted hand reaches toward the aim")


func _test_crawl_tips_on_bad_lifts() -> void:
	var s := _crawl()
	var fell: bool = _run_crawl(s, [true, false, true, false], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.y < -0.5, "Crawl: lifting left hand + left knee tips to the left", str(s.fall_dir_local))
	s = _crawl()
	fell = _run_crawl(s, [true, true, false, false], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.x > 0.5, "Crawl: lifting both hands face-plants forward", str(s.fall_dir_local))
	s = _crawl()
	fell = _run_crawl(s, [false, true, false, true], Vector2(5, 0), 1.5)
	_ok(fell and s.fall_dir_local.y > 0.5, "Crawl: lifting right hand + right knee tips to the right", str(s.fall_dir_local))
	# Recovery: after fall_time the baby is back on four limbs and the held keys must be released first.
	for _i in range(int((float(HouseConfig.section("crawl")["fall_time"]) + 0.2) / DT)):
		s.step(DT, [false, true, false, true], Vector2(5, 0))
	_ok(not s.is_fallen() and s.planted_count() == 4, "Crawl: recovers on four limbs while keys are still held")


## Diagonal pairs (left hand + right knee, then right hand + left knee), aim far ahead.
func _test_crawl_diagonal_gait_advances() -> void:
	var s := _crawl()
	var aim := Vector2(50, 0)
	var falls: int = 0
	var t: float = 0.0
	var seq: Array = [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]
	var durations: Array = [0.22, 0.12, 0.22, 0.12]
	var k: int = 0
	while t < 10.0:
		var lift: Array = seq[k % 4]
		var d: float = durations[k % 4]
		var e: float = 0.0
		while e < d:
			s.step(DT, lift, aim)
			if s.is_fallen():
				falls += 1
				while s.is_fallen():
					s.step(DT, [false, false, false, false], aim)
			e += DT
		t += d
		k += 1
	_ok(falls == 0, "Crawl: diagonal gait does not fall", "falls=%d" % falls)
	_ok(s.pos.x > 2.0, "Crawl: diagonal gait covers > 2 m in 10 s", "x=%.2f" % s.pos.x)
	print("  crawl gait speed: %.2f m/s" % (s.pos.x / 10.0))


func _test_crawl_turns_toward_aim() -> void:
	var s := _crawl()
	var aim := Vector2(0.0, 20.0)  # due "south" = +90 degrees
	for _cycle in range(14):
		for lift in [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]:
			_run_crawl(s, lift, aim, 0.2)
			while s.is_fallen():
				s.step(DT, [false, false, false, false], aim)
	_ok(s.yaw > deg_to_rad(35.0), "Crawl: placing limbs toward the side turns the body", "yaw=%.0f" % rad_to_deg(s.yaw))


func _test_crawl_blocked_by_wall() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(1.0, -2.0, 0.2, 4.0))
	var s := _crawl(c)
	for _cycle in range(30):
		for lift in [[true, false, false, true], [false, false, false, false], [false, true, true, false], [false, false, false, false]]:
			_run_crawl(s, lift, Vector2(10, 0), 0.2)
			while s.is_fallen():
				s.step(DT, [false, false, false, false], Vector2(10, 0))
	var max_x: float = s.chest_point().x
	for p in s.limb_pos:
		max_x = maxf(max_x, p.x)
	_ok(max_x < 1.0, "Crawl: wall stops the body and the hands", "max_x=%.2f" % max_x)


## A simple "player": alternate legs every 0.3 s and put out the arm opposite to the roll.
func _test_run_rhythm_with_arm_balance() -> void:
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 11)
	var t: float = 0.0
	var next_stride: float = 0.0
	var side: int = RunSim.LEFT
	var falls: int = 0
	var top_speed: float = 0.0
	while t < 12.0:
		if t >= next_stride:
			s.stride(side)
			side = 1 - side
			next_stride += 0.3
		var arm_l: bool = s.lean.y > 0.12 or s.lean.x > 0.45
		var arm_r: bool = s.lean.y < -0.12 or s.lean.x > 0.45
		s.step(DT, arm_l, arm_r, s.pos + Vector2(10, 0))
		if s.is_fallen():
			falls += 1
			while s.is_fallen():
				s.step(DT, false, false, s.pos + Vector2(10, 0))
		top_speed = maxf(top_speed, s.speed)
		t += DT
	_ok(falls == 0, "Run: rhythm + arm balancing does not fall", "falls=%d" % falls)
	_ok(top_speed > 1.8, "Run: rhythm reaches a running speed", "top=%.2f m/s" % top_speed)
	print("  run top speed: %.2f m/s, distance %.1f m" % [top_speed, s.pos.x])


func _test_run_same_leg_spam_falls() -> void:
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), null, Vector2.ZERO, 0.0, 3)
	var fell: bool = false
	var t: float = 0.0
	var next_stride: float = 0.0
	while t < 6.0 and not fell:
		if t >= next_stride:
			s.stride(RunSim.LEFT)
			next_stride += 0.25
		s.step(DT, false, false, s.pos + Vector2(10, 0))
		fell = s.is_fallen()
		t += DT
	_ok(fell and s.fall_dir_local.y < 0.0, "Run: spamming one leg tips the baby over to that side", str(s.fall_dir_local))


func _test_run_bonk() -> void:
	var c := FloorCollision.new()
	c.add_rect(Rect2(3.0, -2.0, 0.3, 4.0))
	var s := RunSim.new()
	s.setup(HouseConfig.section("run"), c, Vector2.ZERO, 0.0, 5)
	var bonk: bool = false
	var t: float = 0.0
	var next_stride: float = 0.0
	var side: int = 0
	while t < 6.0 and not bonk:
		if t >= next_stride:
			s.stride(side)
			side = 1 - side
			next_stride += 0.28
		s.step(DT, s.lean.y > 0.12, s.lean.y < -0.12, s.pos + Vector2(10, 0))
		bonk = _has_event(s.events, "bonk")
		s.events.clear()
		while s.is_fallen() and not bonk:
			s.step(DT, false, false, s.pos)
		t += DT
	_ok(bonk, "Run: running into a wall at speed bonks")
	_ok(s.pos.x < 3.0 - 0.1, "Run: the wall stops the baby", "x=%.2f" % s.pos.x)


func _test_scoring() -> void:
	var gs: GDScript = load("res://scripts/core/game_state.gd")
	var sc: Dictionary = HouseConfig.section("scoring")
	var max_m: int = int(sc["max_mishaps"])
	var max_t: float = float(sc["max_time_sec"])
	_ok(gs.compute_stars(0, 0, max_t - 1.0, sc) == 3, "Scoring: clean and quick = 3 stars")
	_ok(gs.compute_stars(max_m, 1, max_t - 1.0, sc) == 2, "Scoring: too many mishaps = 2 stars")
	_ok(gs.compute_stars(0, 0, max_t + 1.0, sc) == 2, "Scoring: too slow = 2 stars")
	_ok(gs.compute_stars(max_m + 5, 0, max_t * 3.0, sc) == 1, "Scoring: reaching Mama is always 1 star")


## Bean's room (D-028): every nursery kit and wall shape builds real geometry, Bean starts on the play
## mat, and the way from the start to the door stays clear of furniture.
func _test_nursery() -> void:
	var bad_shapes: Array[String] = []
	for sh in ["star", "heart", "moon", "cloud", "circle"]:
		var faces: int = NurseryKit.shape_mesh(sh).get_faces().size() / 3
		if faces < NurseryKit.outline(sh).size() * 3 - 4:
			bad_shapes.append("%s: %d faces" % [sh, faces])
	_ok(bad_shapes.is_empty(), "Nursery: every wall / mobile shape extrudes into a closed solid", str(bad_shapes))
	var room: Dictionary = HouseConfig.room("baby_room")
	var bad_kits: Array[String] = []
	var kits: int = 0
	for p in room.get("props", []):
		if not (p as Dictionary).has("kit"):
			continue
		kits += 1
		var n: Node3D = NurseryKit.build(p)
		var size: Vector3 = n.get_meta("fit_size", Vector3.ZERO)
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		if size.x <= 0.01 or size.y <= 0.005 or size.z <= 0.01 or mi.mesh.get_surface_count() == 0:
			bad_kits.append("%s %s" % [p["kit"], size])
		n.free()
	_ok(kits >= 10 and bad_kits.is_empty(), "Nursery: every kit in Bean's room builds a mesh with a footprint", "%d kits %s" % [kits, bad_kits])
	var b := HouseBuilder.new()
	root.add_child(b)
	var coll: FloorCollision = b.build(HouseConfig.data())
	var start: Vector2 = HouseConfig.vec2(HouseConfig.section("start")["pos"])
	_ok(b.floor_map.height_at(start) > 0.008, "Nursery: Bean starts on the play mat", "height %.3f" % b.floor_map.height_at(start))
	var door := Vector2.ZERO
	for d in HouseConfig.data()["doors"]:
		if str((d as Dictionary).get("_note", "")).begins_with("baby room"):
			door = Vector2((float(d["x0"]) + float(d["x1"])) * 0.5, float(d["z"]))
	var blocked_at: Array[String] = []
	for i in range(21):
		var q: Vector2 = start.lerp(door, float(i) / 20.0)
		if coll.blocked(q, 0.3):
			blocked_at.append(str(q))
	_ok(door != Vector2.ZERO and blocked_at.is_empty(), "Nursery: the way from the start to the door is clear", str(blocked_at))
	b.free()


func _test_layout_data() -> void:
	var d: Dictionary = HouseConfig.data()
	_ok(not d.is_empty(), "Layout: house.json parses")
	var start: Vector2 = HouseConfig.vec2(d["start"]["pos"])
	_ok(HouseConfig.room_at(start) == "baby_room", "Layout: the run starts in Bean's room")
	var mom: Dictionary = d["mom"]
	var mom_p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(mom["room"])), mom["pos"])
	_ok(HouseConfig.room_at(mom_p) == "living", "Layout: Mama stands in the living room")
	for door in d["doors"]:
		var mid := Vector2((float(door["x0"]) + float(door["x1"])) * 0.5, float(door["z"]))
		var a: String = HouseConfig.room_at(mid + Vector2(0, -0.3))
		var b: String = HouseConfig.room_at(mid + Vector2(0, 0.3))
		_ok(a != "" and b != "" and a != b, "Layout: door at x=%.1f joins two rooms (%s | %s)" % [mid.x, a, b])
	var corridor: Rect2 = HouseConfig.room_rect(HouseConfig.room("corridor"))
	var run_x: float = float(d["phase_switch"]["run_x"])
	_ok(absf(run_x - (corridor.position.x + corridor.size.x / 3.0)) < 0.05, "Layout: run starts at the last third of the corridor")
	for key in ["pacifier", "shoes"]:
		var it: Dictionary = d["golden_items"][key]
		var p: Vector2 = HouseConfig.room_point(HouseConfig.room(str(it["room"])), it["pos"])
		_ok(HouseConfig.room_at(p) == str(it["room"]), "Layout: %s lies inside %s" % [key, it["room"]])
