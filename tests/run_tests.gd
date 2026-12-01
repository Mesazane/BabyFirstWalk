extends SceneTree
## Headless automated test suite covering Config validation, pure models,
## and acceptance tests AT-01 through AT-15.
## Run: godot --headless --path . -s res://tests/run_tests.gd

var _failures: Array[String] = []
var _passed: int = 0
var _phase: int = 0
var _cleanup_frames: int = 0
var _save_before: String = ""


func _process(_delta: float) -> bool:
	if _phase == 0:
		_phase = 1
		_isolate_player_save()
		_run_all()
		return false
	_cleanup_frames += 1
	if _cleanup_frames < 2:
		return false
	_assert_eq(_read_player_save(), _save_before, "Test run leaves the player's save file untouched")
	var code: int = 0 if _failures.is_empty() else 1
	print("\n=== SUMMARY: %d passed, %d failed ===" % [_passed, _failures.size()])
	for f in _failures:
		printerr("FAIL DETAIL: ", f)
	quit(code)
	return true


## Tests must never write the real player save (best time, settings).
func _isolate_player_save() -> void:
	root.get_node("GameState").persistence_enabled = false
	_save_before = _read_player_save()


func _read_player_save() -> String:
	var path: String = root.get_node("GameState").SAVE_PATH
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _assert_true(cond: bool, name: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("PASS: ", name)
	else:
		var msg := name if detail.is_empty() else "%s (%s)" % [name, detail]
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _assert_eq(actual: Variant, expected: Variant, name: String) -> void:
	if actual == expected:
		_passed += 1
		print("PASS: ", name)
	else:
		var msg := "%s (expected=%s, actual=%s)" % [name, str(expected), str(actual)]
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _assert_near(actual: float, expected: float, tol: float, name: String) -> void:
	if absf(actual - expected) <= tol:
		_passed += 1
		print("PASS: ", name)
	else:
		var msg := "%s (expected=%.3f+-%.3f, actual=%.3f)" % [name, expected, tol, actual]
		_failures.append(msg)
		printerr("FAIL: ", msg)


func _run_all() -> void:
	_test_config_and_validation()
	_test_at02_step_judge_grading()
	_test_at03_combo_build_and_reset()
	_test_at04_step_distance_formula()
	_test_at05_06_07_wobble_sims()
	_test_pitch_momentum_sims()
	_test_lateral_model()
	_test_energy_model_and_at15_stars()

	var scene_suite_script: GDScript = load("res://tests/scene_test_suite.gd")
	var suite: RefCounted = scene_suite_script.new()
	suite.call("run", root, _assert_true, _assert_eq, _assert_near)

	var view3d_suite: RefCounted = (load("res://tests/view3d_test_suite.gd") as GDScript).new()
	view3d_suite.call("run", root, _assert_true, _assert_eq, _assert_near)


func _test_config_and_validation() -> void:
	var cfg := root.get_node("Config")
	_assert_eq(cfg.schema_version, 1, "Config schema_version == 1")
	_assert_true(cfg.get_validation_errors().is_empty(), "Config validation errors empty")
	_assert_near(cfg.total_world_length(), 10200.0, 0.1, "Total world length == 10200 px")
	_assert_near(cfg.room_start_x(1), 3000.0, 0.1, "Hallway start_x == 3000 px")
	_assert_near(cfg.room_start_x(2), 5400.0, 0.1, "Kitchen start_x == 5400 px")
	_assert_eq(cfg.stage_at_world_x(3020.0), &"crawl", "Stage before pull-up event is crawl")
	_assert_eq(cfg.stage_at_world_x(3080.0), &"stand", "Stage after pull-up event is stand")
	_assert_eq(cfg.stage_at_world_x(5420.0), &"stand", "Stage before let-go event is stand")
	_assert_eq(cfg.stage_at_world_x(5480.0), &"walk", "Stage after let-go event is walk")


func _test_at02_step_judge_grading() -> void:
	var cfg := root.get_node("Config")
	var crawl: Dictionary = cfg.stage("crawl")
	var first := StepJudge.grade(-1, 1.0, -1.0, 0, crawl, false, cfg.assist_window_mult(), cfg.first_step_grade())
	_assert_eq(first, &"good", "AT-02 first step grade is good")

	var cases: Array = [
		[0.10, &"too_fast"],
		[0.20, &"early"],
		[0.30, &"good"],
		[0.45, &"perfect"],
		[0.65, &"good"],
		[1.20, &"late"],
	]
	for c in cases:
		var dt: float = float(c[0])
		var expected: StringName = c[1]
		var g := StepJudge.grade(1, 10.0 + dt, 10.0, -1, crawl, false, cfg.assist_window_mult(), cfg.first_step_grade())
		_assert_eq(g, expected, "AT-02 crawl dt=%.2f -> %s" % [dt, String(expected)])

	var same_h := StepJudge.grade(-1, 10.45, 10.0, -1, crawl, false, cfg.assist_window_mult(), cfg.first_step_grade())
	_assert_eq(same_h, &"same_hand", "AT-02 same hand -> same_hand")


func _test_at03_combo_build_and_reset() -> void:
	var cfg := root.get_node("Config")
	var combo_cfg: Dictionary = cfg.step()["combo"]
	var combo: int = 0
	for i in range(10):
		combo = StepJudge.update_combo(combo, &"perfect", combo_cfg)
	_assert_eq(combo, 10, "AT-03 10 perfect steps -> combo 10")
	combo = StepJudge.update_combo(combo, &"same_hand", combo_cfg)
	_assert_eq(combo, 0, "AT-03 same_hand resets combo to 0")


func _test_at04_step_distance_formula() -> void:
	var cfg := root.get_node("Config")
	var step_cfg: Dictionary = cfg.step()
	for st in ["crawl", "stand", "walk"]:
		var st_cfg: Dictionary = cfg.stage(st)
		var dist: float = StepJudge.step_distance(st_cfg, step_cfg, &"perfect", 0, 1.0)
		_assert_near(dist, float(st_cfg["step_length"]), 1.0, "AT-04 %s perfect combo 0 distance" % st)


func _sim_wobble_60s(stage_name: String, press_dt: float, seed_val: int) -> int:
	var cfg := root.get_node("Config")
	var st_cfg: Dictionary = cfg.stage(stage_name)
	var wm := WobbleModel.new(seed_val)
	var t: float = 0.0
	var dt: float = 1.0 / 60.0
	var last_step: float = -1.0
	var last_side: int = 0
	var nxt_press: float = 0.0
	var side: int = -1
	var falls: int = 0

	while t < 60.0:
		if t >= nxt_press:
			var g := StepJudge.grade(side, t, last_step, last_side, st_cfg, false, cfg.assist_window_mult(), cfg.first_step_grade())
			if g != &"too_fast":
				last_step = t
				last_side = side
			wm.apply_step(side, g, st_cfg, false, 1.0, 0.0)
			side = -side
			nxt_press = t + press_dt
		wm.tick(dt, st_cfg, 1.0)
		if wm.has_fallen(st_cfg):
			falls += 1
			wm.reset()
			last_step = -1.0
			last_side = 0
			t += float(st_cfg["stun_after_fall"])
		t += dt
	return falls


func _test_at05_06_07_wobble_sims() -> void:
	var cfg := root.get_node("Config")
	for st in ["crawl", "stand", "walk"]:
		var st_cfg: Dictionary = cfg.stage(st)
		var mid: float = (float(st_cfg["perfect"][0]) + float(st_cfg["perfect"][1])) * 0.5
		var total_falls: int = 0
		for seed_i in range(5):
			total_falls += _sim_wobble_60s(st, mid, seed_i + 1)
		_assert_eq(total_falls, 0, "AT-05 60s perfect rhythm in %s -> 0 falls" % st)

	var mash_falls: int = _sim_wobble_60s("walk", 0.10, 1)
	_assert_true(mash_falls >= 20, "AT-06 60s mash (0.10s) in walk -> >=20 falls (got %d)" % mash_falls)

	var slow_falls: int = _sim_wobble_60s("walk", 0.80, 1)
	_assert_true(slow_falls >= 5, "AT-07 60s slow (0.80s) in walk -> >=5 falls (got %d)" % slow_falls)

	var wm := WobbleModel.new(42)
	wm.kick(0.85, "test")
	for _i in range(60):
		wm.tick_braced(1.0 / 60.0, float(cfg.brace()["stabilize_rate"]))
	_assert_true(absf(wm.wobble) < 0.05, "MC-06 brace decays wobble toward 0")


## Two-axis balance sim (D-019): steps every `interval` until `stop_at`, then optional lean back.
## Forward speed follows each step's distance over step_move_duration, like the Baby step tween.
## Returns [fell, direction, seconds_after_last_step].
func _sim_pitch(stage_name: String, interval: float, stop_at: float, lean_back_from: float, total: float, seed_val: int) -> Array:
	var cfg := root.get_node("Config")
	var st_cfg: Dictionary = cfg.stage(stage_name)
	var step_cfg: Dictionary = cfg.step()
	var move_dur: float = float(step_cfg["step_move_duration"])
	var tau: float = float(cfg.movement()["momentum_tau"])
	var wm := WobbleModel.new(seed_val)
	var dt: float = 1.0 / 60.0
	var t: float = 0.0
	var last_step: float = -1.0
	var last_side: int = 0
	var side: int = -1
	var combo: int = 0
	var next_press: float = 0.0
	var move_end: float = -1.0
	var move_speed: float = 0.0
	while t < total:
		if t < stop_at and t >= next_press:
			var g := StepJudge.grade(side, t, last_step, last_side, st_cfg, false, cfg.assist_window_mult(), cfg.first_step_grade())
			var dist: float = StepJudge.step_distance(st_cfg, step_cfg, g, combo, 1.0)
			combo = StepJudge.update_combo(combo, g, step_cfg["combo"])
			wm.apply_step(side, g, st_cfg, false, 1.0, 0.0)
			last_step = t
			last_side = side
			side = -side
			move_speed = dist / move_dur
			move_end = t + move_dur
			next_press = t + interval
		var speed: float = move_speed if t < move_end else 0.0
		var lean: float = 1.0 if lean_back_from >= 0.0 and t >= lean_back_from else 0.0
		wm.tick(dt, st_cfg, 1.0)
		wm.tick_pitch(dt, st_cfg, speed, lean, tau)
		if wm.has_fallen(st_cfg):
			return [true, wm.fall_direction(), t - last_step]
		t += dt
	return [false, "", 0.0]


func _test_pitch_momentum_sims() -> void:
	var cfg := root.get_node("Config")
	for st in ["crawl", "stand", "walk"]:
		var st_cfg: Dictionary = cfg.stage(st)
		var mid: float = (float(st_cfg["perfect"][0]) + float(st_cfg["perfect"][1])) * 0.5
		var falls: int = 0
		for seed_i in range(5):
			if _sim_pitch(st, mid, 30.0, -1.0, 30.0, seed_i + 1)[0]:
				falls += 1
		_assert_eq(falls, 0, "D-019 30s perfect rhythm in %s (roll + pitch) -> 0 falls" % st)
	for st in ["stand", "walk"]:
		var st_cfg: Dictionary = cfg.stage(st)
		var mid: float = (float(st_cfg["perfect"][0]) + float(st_cfg["perfect"][1])) * 0.5
		var stop: Array = _sim_pitch(st, mid, 8.0, -1.0, 12.0, 1)
		_assert_true(bool(stop[0]) and str(stop[1]) == "forward", "D-019 sudden stop at speed in %s -> falls forward (%s)" % [st, str(stop)])
		var braked: Array = _sim_pitch(st, mid, 8.0, 8.0, 9.3, 1)
		_assert_true(not bool(braked[0]), "D-019 sudden stop + lean back in %s -> stays up (%s)" % [st, str(braked)])
		var over: Array = _sim_pitch(st, mid, 0.01, 0.5, 6.0, 1)
		_assert_true(bool(over[0]) and str(over[1]) == "backward", "D-019 leaning back while standing still in %s -> falls backward (%s)" % [st, str(over)])
	var crawl_stop: Array = _sim_pitch("crawl", 0.475, 8.0, -1.0, 12.0, 1)
	_assert_true(not bool(crawl_stop[0]), "D-019 crawl sudden stop stays safe")


func _test_lateral_model() -> void:
	var lm := LateralModel.new()
	var rows: Array = [-70, 0, 70]
	lm.reset(-35.0)
	_assert_eq(lm.rows_touched(rows, 35.0, 16.0), [0, 1] as Array[int], "LateralModel between rows touches both")
	lm.reset(0.0)
	_assert_eq(lm.rows_touched(rows, 35.0, 16.0), [1] as Array[int], "LateralModel centred on row 1 touches only row 1")
	var moved: float = lm.tick(0.1, 1.0, 100.0, 500.0, -84.0, 84.0)
	_assert_near(lm.vel, 50.0, 0.001, "LateralModel accelerates toward target speed")
	_assert_near(moved, 5.0, 0.001, "LateralModel reports distance moved")
	for _i in range(100):
		lm.tick(0.1, 1.0, 100.0, 500.0, -84.0, 84.0)
	_assert_near(lm.y, 84.0, 0.001, "LateralModel clamps at the room edge")
	_assert_near(lm.vel, 0.0, 0.001, "LateralModel stops at the room edge")
	_assert_eq(lm.nearest_row(rows), 2, "LateralModel nearest row at right edge is row 2")
	lm.reset(0.0)
	_assert_true(lm.overlaps(20.0, 11.0, 16.0), "D-021 overlaps when |y - centre| < half + own_half")
	_assert_true(not lm.overlaps(30.0, 11.0, 16.0), "D-021 clear when |y - centre| >= half + own_half")


func _test_energy_model_and_at15_stars() -> void:
	var cfg := root.get_node("Config")
	var gs := root.get_node("GameState")
	var em := EnergyModel.new()
	em.configure(cfg.energy())
	_assert_near(em.value, 100.0, 0.01, "Energy starts at 100")
	em.spend(70.0)
	em.restore(25.0)
	_assert_near(em.value, 55.0, 0.01, "Milk restores 25 energy")
	em.restore(200.0)
	_assert_near(em.value, 100.0, 0.01, "Milk caps at max energy")
	em.spend(80.0)
	em.apply_room_entry_floor(50.0)
	_assert_near(em.value, 50.0, 0.01, "Room entry floor lifts energy to 50")

	var scoring: Dictionary = cfg.scoring()
	_assert_eq(gs.compute_stars(0, 3, 3, 200.0, scoring), 3, "AT-15 0 retries, 6 falls+bonks, 200s -> 3 stars")
	_assert_eq(gs.compute_stars(0, 6, 4, 200.0, scoring), 2, "0 retries, >8 hazard events -> 2 stars")
	_assert_eq(gs.compute_stars(1, 0, 0, 100.0, scoring), 1, "1 retry -> 1 star")
