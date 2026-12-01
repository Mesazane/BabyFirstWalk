extends RefCounted
## Runtime scene acceptance tests loaded after SceneTree autoloads are initialized.


func run(root: Window, assert_true: Callable, assert_eq: Callable, assert_near: Callable) -> void:
	var cfg := root.get_node("Config")
	var gs := root.get_node("GameState")

	var main_packed: PackedScene = load("res://scenes/main.tscn")
	var main_inst := main_packed.instantiate()
	root.add_child(main_inst)
	main_inst.start_game()

	var world: WorldBuilder = main_inst._world
	var baby: Baby = world.baby if world != null else null
	assert_true.call(baby != null and world != null, "Main + World + Baby instantiated")

	# AT-01: Echo press event must be ignored by Baby._unhandled_input
	var before_x: float = baby.world_x
	var echo_ev := InputEventKey.new()
	echo_ev.keycode = KEY_W
	echo_ev.physical_keycode = KEY_W
	echo_ev.pressed = true
	echo_ev.echo = true
	baby._unhandled_input(echo_ev)
	assert_near.call(baby.world_x, before_x, 0.01, "AT-01 echo press ignored")

	# D-019: one step key, hands alternate automatically (no same-hand penalty possible)
	gs.start_new_run()
	baby.reset_for_run(0.0, &"crawl")
	baby.press_step()
	assert_eq.call(baby.last_side, -1, "D-019 first step tap uses the left hand")
	baby.sim_clock += 0.45
	var g2: StringName = baby.press_step()
	assert_true.call(baby.last_side == 1 and g2 != &"same_hand", "D-019 second tap alternates to the right hand")

	# AT-08 (D-019): free lateral movement, row overlap, wall clamp and energy per px
	gs.start_new_run()
	baby.reset_for_run(0.0, &"crawl")
	var mv: Dictionary = cfg.movement()
	baby.lateral.reset(cfg.lane_y_offset(0) * 0.5)
	baby._apply_lane_visuals(true)
	assert_eq.call(baby.get_occupied_lanes(), [0, 1] as Array[int], "AT-08 baby between rows 0 and 1 overlaps both")
	baby.set_lateral_lane(0)
	assert_eq.call(baby.get_occupied_lanes(), [0] as Array[int], "AT-08 baby on row 0 overlaps only row 0")
	assert_eq.call(baby.current_lane, 0, "AT-08 nearest row tracks lateral position")
	baby.set_lateral_lane(1)
	var e0: float = gs.energy_model.value
	baby.touch_lateral_axis = -1.0
	for _i in range(240):
		baby._tick_lateral(1.0 / 60.0, cfg.stage("crawl"))
	baby.touch_lateral_axis = 0.0
	assert_near.call(baby.lateral.y, float(mv["lateral_min_px"]), 0.01, "AT-08 holding left stops at the back wall")
	var expect_cost: float = absf(float(mv["lateral_min_px"])) / 100.0 * float(cfg.energy()["lateral_cost_per_100px"])
	assert_near.call(gs.energy_model.value, e0 - expect_cost, 0.01, "AT-08 sideways energy cost per px")
	assert_near.call(baby.position.y, Baby.FLOOR_BASELINE_Y + float(mv["lateral_min_px"]), 0.01, "AT-08 sim y follows lateral position")

	# AT-09 & AT-10: Toy blocks in lane 1 vs lane 0
	gs.start_new_run()
	baby.reset_for_run(710.0, &"crawl")
	baby.set_lateral_lane(1)
	var toy_block: StaticBlockHazard = null
	for h in world.hazards_container.get_children():
		if h is StaticBlockHazard and is_equal_approx((h as StaticBlockHazard).world_x, 700.0):
			toy_block = h as StaticBlockHazard
			break
	assert_true.call(toy_block != null, "Toy block at x=700 present")
	if toy_block != null:
		assert_true.call(toy_block.occupies(1), "AT-09 toy block occupies lane 1")
		assert_true.call(not toy_block.occupies(0), "AT-10 toy block does not occupy lane 0")
		_test_real_widths(baby, toy_block, cfg, assert_true)
		baby.reset_for_run(710.0, &"crawl")
		baby.set_lateral_lane(1)
		var e_before_bonk: float = gs.energy_model.value
		toy_block._try_bonk(baby)
		assert_eq.call(baby.state, Baby.State.BONKED, "AT-09 baby enters BONKED")
		assert_near.call(gs.energy_model.value, e_before_bonk - float(cfg.hazard("toy_blocks")["energy_cost"]), 0.01, "AT-09 toy block costs 6 energy")

	# AT-11: Robot vacuum spin-out (-10 energy, 1.2s stun, no repeat hit within 1s)
	gs.start_new_run()
	baby.reset_for_run(3900.0, &"stand")
	var vac: PatrolVacuumHazard = null
	for h in world.hazards_container.get_children():
		if h is PatrolVacuumHazard:
			vac = h as PatrolVacuumHazard
			break
	assert_true.call(vac != null, "Robot vacuum present")
	if vac != null:
		var e_vac0: float = gs.energy_model.value
		vac._try_spin(baby)
		assert_eq.call(baby.state, Baby.State.SPUN, "AT-11 vacuum sets SPUN state")
		assert_near.call(gs.energy_model.value, e_vac0 - 10.0, 0.01, "AT-11 vacuum costs 10 energy")
		vac._try_spin(baby)
		assert_near.call(gs.energy_model.value, e_vac0 - 10.0, 0.01, "AT-11 vacuum cooldown blocks immediate repeat hit")

	# AT-13: Pull-up event 6 alternating presses at ~0.5s -> stage becomes stand, energy -6
	gs.start_new_run()
	baby.reset_for_run(3060.0, &"crawl")
	var pull_ev: TransitionEvent = null
	for ev in world.events_container.get_children():
		if ev is TransitionEvent and (ev as TransitionEvent).event_name == &"pull_up":
			pull_ev = ev as TransitionEvent
			break
	assert_true.call(pull_ev != null, "Pull-up event present in hallway")
	if pull_ev != null:
		pull_ev.trigger_event()
		var e_ev0: float = gs.energy_model.value
		var side_ev: int = -1
		for i in range(6):
			pull_ev.process_press(side_ev, 1.0 + float(i) * 0.5)
			side_ev = -side_ev
		assert_true.call(pull_ev.completed, "AT-13 pull-up completes after 6 alternating presses")
		assert_eq.call(baby.stage, &"stand", "AT-13 baby stage upgrades to stand")
		assert_near.call(gs.energy_model.value, e_ev0 - 6.0, 0.01, "AT-13 pull-up costs 6 energy")

	# AT-14: Reach 0 energy in Hallway -> respawn at hallway start (3000), energy 60, retries = 1
	gs.start_new_run()
	gs.set_checkpoint("hallway", 3000.0)
	baby.reset_for_run(3800.0, &"stand")
	gs.spend_energy(100.0)
	assert_true.call(gs.is_sleepy(), "AT-14 energy 0 triggers sleepy condition")
	world.perform_sleepy_respawn_now()
	assert_near.call(baby.world_x, 3000.0, 0.1, "AT-14 respawn at Hallway start x=3000")
	assert_near.call(gs.energy_model.value, 60.0, 0.01, "AT-14 respawn restores energy to 60")
	assert_eq.call(gs.retries, 1, "AT-14 retries increments to 1")

	# MC-10: Milk pickup & restore on respawn at earlier checkpoint
	gs.start_new_run()
	var milk_node: MilkBottlePickup = world.pickups_container.get_child(0) as MilkBottlePickup
	assert_true.call(milk_node != null, "Milk bottle spawned in world")
	if milk_node != null:
		gs.spend_energy(40.0)
		var e_before_milk: float = gs.energy_model.value
		baby.set_lateral_lane(milk_node.lane)
		milk_node._try_collect(baby)
		assert_true.call(milk_node.collected, "MC-10 milk collected")
		assert_near.call(gs.energy_model.value, e_before_milk + 25.0, 0.01, "MC-10 milk restores 25 energy")
		world.perform_sleepy_respawn_now()
		assert_true.call(not milk_node.collected, "MC-10 milk reappears on respawn at earlier checkpoint")

	# AT-12: Focus loss auto-pauses and clears held inputs
	gs.start_new_run()
	gs.set_paused(false)
	gs.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true.call(gs.is_paused, "AT-12 focus loss auto-pauses game")
	gs.set_paused(false)

	# MC-09 Cat & Ball trigger + reset verification
	var ball_node: RollingBallHazard = null
	var cat_node: CatCrossingHazard = null
	for h in world.hazards_container.get_children():
		if h is RollingBallHazard and ball_node == null:
			ball_node = h as RollingBallHazard
		elif h is CatCrossingHazard and cat_node == null:
			cat_node = h as CatCrossingHazard
	assert_true.call(ball_node != null and cat_node != null, "MC-09 rolling ball and cat spawned")
	if ball_node != null:
		baby.reset_for_run(ball_node.spawn_world_x - 300.0, &"crawl")
		ball_node._tick_hazard(0.05)
		assert_true.call(ball_node._triggered, "MC-09 rolling ball triggers within trigger_distance")
		ball_node.reset_dynamic()
		assert_true.call(not ball_node._triggered, "MC-09 rolling ball resets on respawn")
	if cat_node != null:
		baby.reset_for_run(cat_node.spawn_world_x - 300.0, &"stand")
		cat_node._tick_hazard(0.05)
		assert_true.call(cat_node._triggered, "MC-09 cat triggers within trigger_distance")
		cat_node.reset_dynamic()
		assert_true.call(not cat_node._triggered, "MC-09 cat resets on respawn")

	# MC-14 Audio compass clarity increases toward goal
	var ad := root.get_node("AudioDirector")
	ad.set_baby_world_x(0.0)
	var far_clarity: float = ad.get_compass_clarity()
	ad.set_baby_world_x(cfg.goal_world_x() - 200.0)
	var near_clarity: float = ad.get_compass_clarity()
	assert_true.call(near_clarity > far_clarity, "MC-14 audio compass clarity ramps near goal")

	gs.stop_run()
	root.remove_child(main_inst)
	main_inst.free()


## D-021: hazards collide by their real sideways width, not the whole row.
func _test_real_widths(baby: Baby, toy_block: StaticBlockHazard, cfg: Node, assert_true: Callable) -> void:
	var half_toy: float = float(cfg.hazard("toy_blocks")["lateral_width_px"]) * 0.5
	var half_baby: float = float(cfg.movement()["baby_half_width_px"])
	var row_y: float = cfg.lane_y_offset(1)
	baby.lateral.reset(row_y)
	assert_true.call(toy_block.hits_baby(baby), "D-021 baby centred on the toy block's row hits it")
	baby.lateral.reset(row_y + half_toy + half_baby + 1.0)
	assert_true.call(baby.get_occupied_lanes().has(1), "D-021 (setup) baby still inside row 1's old band")
	assert_true.call(not toy_block.hits_baby(baby), "D-021 baby beside the narrow toy block slips past it")

	# Side wall: alongside the block, sliding sideways into it is refused.
	baby.reset_for_run(toy_block.world_x + float(toy_block.block_width) * 0.5, &"crawl")
	var start_y: float = row_y + half_toy + half_baby + 1.0
	baby.lateral.reset(start_y)
	if not baby.active_static_blocks.has(toy_block):
		baby.active_static_blocks.append(toy_block)
	baby.touch_lateral_axis = -1.0 if start_y > row_y else 1.0
	for _i in range(60):
		baby._tick_lateral(1.0 / 60.0, cfg.stage("crawl"))
	baby.touch_lateral_axis = 0.0
	assert_true.call(not toy_block.hits_baby(baby), "D-021 a block alongside acts as a side wall")
	assert_true.call(baby.state != Baby.State.BONKED, "D-021 side contact does not bonk")
	baby.active_static_blocks.erase(toy_block)

	var milk_half: float = float(cfg.pickup("milk_bottle")["lateral_width_px"]) * 0.5
	baby.lateral.reset(row_y + milk_half + half_baby + 1.0)
	assert_true.call(not baby.overlaps_lateral(row_y, milk_half), "D-021 milk needs real sideways overlap")
