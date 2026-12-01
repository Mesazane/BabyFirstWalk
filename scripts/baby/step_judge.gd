class_name StepJudge
extends RefCounted
## Pure rhythm step grading and distance/combo math (MC-02, MC-03).
## Contains zero Node/SceneTree references for headless unit testing.


## Grades a hand press (-1 left, +1 right) against stage timing windows.
static func grade(
	side: int,
	now: float,
	last_t: float,
	last_side: int,
	stage_cfg: Dictionary,
	assist: bool,
	assist_window_mult: float = 1.5,
	first_grade: StringName = &"good"
) -> StringName:
	var wmult: float = assist_window_mult if assist else 1.0
	if last_side == 0:
		return first_grade

	var dt: float = now - last_t
	var min_interval: float = float(stage_cfg["min_interval"])
	if dt < min_interval:
		return &"too_fast"
	if side == last_side:
		return &"same_hand"

	var perf: Array = stage_cfg["perfect"]
	var good_win: Array = stage_cfg["good"]
	var p0: float = float(perf[0]) / wmult
	var p1: float = float(perf[1]) * wmult
	var g0: float = float(good_win[0]) / wmult
	var g1: float = float(good_win[1]) * wmult

	if dt >= p0 and dt <= p1:
		return &"perfect"
	if dt >= g0 and dt <= g1:
		return &"good"
	if dt < g0:
		return &"early"
	return &"late"


## Returns multiplier >= 1.0 scaled by combo up to combo.max.
static func compute_combo_mult(combo: int, combo_cfg: Dictionary) -> float:
	var max_combo: int = maxi(1, int(combo_cfg["max"]))
	var max_mult: float = float(combo_cfg["max_step_length_mult"])
	var clamped: float = float(mini(maxi(combo, 0), max_combo))
	return 1.0 + (max_mult - 1.0) * clamped / float(max_combo)


## Updates combo counter according to step.combo rules (does not mutate on too_fast).
static func update_combo(current_combo: int, step_grade: StringName, combo_cfg: Dictionary) -> int:
	if step_grade == &"too_fast":
		return current_combo
	var builds: Array = combo_cfg["grades_that_build"]
	if builds.has(String(step_grade)):
		return current_combo + 1
	if step_grade == &"early" and bool(combo_cfg["early_resets"]):
		return 0
	if step_grade == &"late" and bool(combo_cfg["late_resets"]):
		return 0
	if step_grade == &"same_hand" and bool(combo_cfg["same_hand_resets"]):
		return 0
	return current_combo


## Computes step forward distance in pixels using pre-increment combo.
static func step_distance(
	stage_cfg: Dictionary,
	step_cfg: Dictionary,
	step_grade: StringName,
	combo: int,
	zone_mult: float = 1.0
) -> float:
	if step_grade == &"too_fast":
		return 0.0
	var base_len: float = float(stage_cfg["step_length"])
	var grade_mults: Dictionary = step_cfg["grade_step_length_mult"]
	var g_mult: float = float(grade_mults.get(String(step_grade), 0.0))
	var c_mult: float = compute_combo_mult(combo, step_cfg["combo"])
	return base_len * g_mult * c_mult * zone_mult
