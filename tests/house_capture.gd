extends SceneTree
## Windowed screenshot harness for house mode (D-025). Not part of the export.
## Run: godot --path . --resolution 1280x720 -s res://tests/house_capture.gd -- <out_dir> [poses|room]

var out: String = "user://"
var level  # HouseLevel (untyped: autoloads are not known when -s scripts compile)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	root.get_node("GameState").persistence_enabled = false
	level = (load("res://scenes/house/house.tscn") as PackedScene).instantiate()
	# The window may not have focus, and GameState pauses the tree on focus loss.
	level.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(level)
	if args.size() > 1 and args[1] == "poses":
		_poses()
	elif args.size() > 1 and args[1] == "room":
		_room()
	else:
		_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(2)
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot %s  crawl=%s run=%s room=%s stamina=%.1f rest=%.2f phase=%d fallen=%s" % [name, level.crawl.pos, level.run.pos, level.current_room, level.stamina, level.resting_t, level.phase, level.crawl.is_fallen()])


func _hold(actions: Array, seconds: float) -> void:
	for a in actions:
		Input.action_press(a)
	await create_timer(seconds).timeout
	for a in actions:
		Input.action_release(a)


func _gait(cycles: int, aim_fn: Callable) -> void:
	for c in cycles:
		level.aim_override = aim_fn.call()
		await _hold(["limb_lh", "limb_rk"], 0.22)
		await create_timer(0.1).timeout
		level.aim_override = aim_fn.call()
		await _hold(["limb_rh", "limb_lk"], 0.22)
		await create_timer(0.1).timeout


func _run() -> void:
	await _frames(20)
	await _shot("01_start")
	var c = level.crawl
	await _gait(4, func() -> Vector2: return Vector2(9.3, 0.8))
	level.aim_override = Vector2(9.3, 0.8)
	Input.action_press("limb_lh")
	Input.action_press("limb_rk")
	await create_timer(0.15).timeout
	await _shot("02_crawl_lift")
	Input.action_release("limb_lh")
	Input.action_release("limb_rk")
	await create_timer(0.2).timeout
	Input.action_press("limb_lh")
	Input.action_press("limb_lk")
	await create_timer(0.22).timeout
	await _shot("03_tipping")
	await create_timer(0.4).timeout
	await _shot("04_fallen")
	Input.action_release("limb_lh")
	Input.action_release("limb_lk")
	await create_timer(1.6).timeout
	c.reset_pose(Vector2(7.0, 0.8), PI)
	level.camera.snap(Vector3(7, 0, 0.8))
	await _gait(3, func() -> Vector2: return c.pos + Vector2(-2, 0))
	await _shot("05_corridor")
	c.reset_pose(Vector2(6.6, 3.9), PI * 0.5)
	level.camera.snap(Vector3(6.6, 0, 3.9))
	await _frames(30)
	await _shot("06_parents_room")
	c.reset_pose(Vector2(7.6, -1.4), -PI * 0.5)
	level.camera.snap(Vector3(7.6, 0, -1.4))
	await _frames(30)
	await _shot("07_kitchen")
	c.reset_pose(Vector2(4.1, 0.8), PI)
	level.camera.snap(Vector3(4.0, 0, 0.8))
	await _gait(4, func() -> Vector2: return c.pos + Vector2(-2, 0))
	await create_timer(0.8).timeout
	await _shot("08_standing_up")
	await create_timer(1.2).timeout
	print("phase after stand: ", level.phase)
	var r = level.run
	for i in 6:
		level.aim_override = Vector2(2.0, -2.5)
		level._stride_queue.append(i % 2)
		if r.lean.y > 0.15:
			Input.action_press("limb_lh")
		elif r.lean.y < -0.15:
			Input.action_press("limb_rh")
		await create_timer(0.3).timeout
		Input.action_release("limb_lh")
		Input.action_release("limb_rh")
	Input.action_press("limb_rh")
	await create_timer(0.12).timeout
	await _shot("09_running_arm")
	Input.action_release("limb_rh")
	r.reset_pose(Vector2(2.0, -1.0), -PI * 0.5)
	level.camera.snap(Vector3(2.0, 0, -1.0))
	await create_timer(0.3).timeout
	await _shot("10_calling")
	await create_timer(1.6).timeout
	await _shot("11_mama_turned")
	r.reset_pose(Vector2(2.55, -3.0), -PI * 0.5)
	await create_timer(0.6).timeout
	await _shot("12_goal")
	print("phase end: ", level.phase, " falls ", root.get_node("GameState").falls)
	quit()


## Close-up pose sheet: crawl neutral / lifted / tipping / fallen, stand, stride, arms.
func _zoom(p: Vector2) -> void:
	level.camera.target_size = 1.5
	level.camera.snap(Vector3(p.x, 0.25, p.y))


func _poses() -> void:
	var c = level.crawl
	var p := Vector2(9.7, 3.6)
	c.reset_pose(p, -PI * 0.5)
	await _frames(10)
	_zoom(c.pos)
	await _frames(20)
	await _shot("p01_crawl_neutral")
	level.aim_override = c.pos + Vector2(0.3, -1.0)
	Input.action_press("limb_lh")
	Input.action_press("limb_rk")
	await create_timer(0.12).timeout
	_zoom(c.pos)
	await _shot("p02_crawl_lift_diag")
	Input.action_release("limb_lh")
	Input.action_release("limb_rk")
	await create_timer(0.3).timeout
	Input.action_press("limb_rh")
	Input.action_press("limb_rk")
	await create_timer(0.2).timeout
	_zoom(c.pos)
	await _shot("p03_crawl_tipping_right")
	await create_timer(0.5).timeout
	await _shot("p04_crawl_fallen")
	Input.action_release("limb_rh")
	Input.action_release("limb_rk")
	await create_timer(1.8).timeout
	# Stand + run poses (drive the run sim directly).
	level.phase = 2
	var r = level.run
	r.reset_pose(Vector2(9.7, 3.6), -PI * 0.5)
	level.aim_override = r.pos + Vector2(0, -3)
	_zoom(r.pos)
	await _frames(30)
	await _shot("p05_stand")
	r.speed = 1.8
	r.stride_phase = 0.25
	r.phase_goal = 0.25
	r.since_stride = 0.0
	await _frames(3)
	level.camera.snap(Vector3(r.pos.x, 0.3, r.pos.y))
	await _shot("p06_stride")
	r.reset_pose(Vector2(9.7, 3.6), -PI * 0.5)
	Input.action_press("limb_lh")
	await create_timer(0.25).timeout
	_zoom(r.pos)
	await _shot("p07_left_arm_out")
	Input.action_press("limb_rh")
	await create_timer(0.25).timeout
	_zoom(r.pos)
	await _shot("p08_both_arms")
	Input.action_release("limb_lh")
	Input.action_release("limb_rh")
	quit()


## Bean's room (the nursery): the start view, a wide view and close-ups of each corner.
func _room() -> void:
	var c = level.crawl
	await _frames(20)
	await _shot("r01_start")
	var cam = level.camera
	# The camera follows Bean, so Bean is moved to each spot (the focus point).
	for spot in [[Vector2(9.75, 3.4), 5.2, "r02_wide"], [Vector2(10.6, 2.75), 2.6, "r03_crib"],
			[Vector2(10.6, 4.3), 2.6, "r04_shelf_teddy"], [Vector2(8.95, 4.2), 2.6, "r05_rocker"],
			[Vector2(8.9, 2.6), 2.6, "r06_changing_table"], [Vector2(8.7, 2.4), 1.8, "r08_chest_corner"]]:
		c.reset_pose(spot[0], -PI * 0.5)
		cam.target_size = spot[1]
		cam.snap(Vector3(spot[0].x, 0.3, spot[0].y))
		await _frames(10)
		await _shot(spot[2])
	c.reset_pose(Vector2(9.4, 2.4), -PI * 0.5)
	cam.target_size = 4.2
	cam.snap(Vector3(9.4, 0, 2.4))
	await _gait(3, func() -> Vector2: return c.pos + Vector2(0, -2))
	await _shot("r07_crawl_out")
	quit()
