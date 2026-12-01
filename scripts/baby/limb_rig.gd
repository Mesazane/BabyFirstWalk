class_name LimbRig
extends Node
## Animation state for Baby "Bean" (A-01 / A-08): stage, pose, expression and the short limb
## swing / bounce / nod / spin tweens fired on each step. Draws nothing itself; Baby3D reads
## these values every frame (D-020).

const WORRIED_WOBBLE := 0.7

var stage: StringName = &"crawl"
var pose: StringName = &"idle"
var expression: StringName = &"neutral"

var wobble_val: float = 0.0
var combo_val: int = 0
var energy_ratio: float = 1.0

var left_arm_swing: float = 0.0
var right_arm_swing: float = 0.0
var left_leg_swing: float = 0.0
var right_leg_swing: float = 0.0
var bounce_y: float = 0.0
var spin_angle: float = 0.0
var head_nod: float = 0.0

var _swing_tween: Tween


func set_stage(new_stage: StringName) -> void:
	stage = new_stage


func set_pose(new_pose: StringName) -> void:
	if pose != new_pose:
		pose = new_pose
		if pose != &"spun":
			spin_angle = 0.0
		_update_expression()


func set_wobble(val: float) -> void:
	wobble_val = val
	_update_expression()


func set_status(new_combo: int, new_energy_ratio: float) -> void:
	combo_val = new_combo
	energy_ratio = new_energy_ratio
	_update_expression()


func _update_expression() -> void:
	if pose == &"sleepy":
		expression = &"sleepy"
	elif pose == &"spun" or pose == &"bonked":
		expression = &"dizzy"
	elif pose == &"hugged":
		expression = &"happy"
	elif absf(wobble_val) > WORRIED_WOBBLE:
		expression = &"worried"
	elif energy_ratio < 0.2:
		expression = &"sleepy"
	elif combo_val >= 5:
		expression = &"focused"
	else:
		expression = &"neutral"


func animate_step(side: int, grade: StringName, new_combo: int) -> void:
	combo_val = new_combo
	_update_expression()
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()

	var swing_amp: float = 1.0
	if grade == &"too_fast":
		swing_amp = 0.35
	elif grade == &"same_hand":
		swing_amp = 0.55

	if side < 0:
		left_arm_swing = swing_amp
		right_leg_swing = swing_amp
		right_arm_swing = -0.35 * swing_amp
		left_leg_swing = -0.35 * swing_amp
	else:
		right_arm_swing = swing_amp
		left_leg_swing = swing_amp
		left_arm_swing = -0.35 * swing_amp
		right_leg_swing = -0.35 * swing_amp

	if grade == &"perfect":
		bounce_y = -9.0
		head_nod = 0.08
	elif grade == &"same_hand":
		bounce_y = 6.0
		head_nod = 0.26
	elif grade == &"early" or grade == &"late":
		bounce_y = -2.0
		head_nod = -0.18
	else:
		bounce_y = -4.0
		head_nod = 0.0

	_swing_tween = create_tween().set_parallel(true)
	_swing_tween.tween_property(self, "left_arm_swing", 0.0, 0.16).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "right_arm_swing", 0.0, 0.16).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "left_leg_swing", 0.0, 0.16).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "right_leg_swing", 0.0, 0.16).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "bounce_y", 0.0, 0.18).set_ease(Tween.EASE_OUT)
	_swing_tween.tween_property(self, "head_nod", 0.0, 0.20).set_ease(Tween.EASE_OUT)


func animate_spin(duration: float) -> void:
	spin_angle = 0.0
	var tw := create_tween()
	tw.tween_property(self, "spin_angle", TAU * 2.0, minf(duration, 0.85)).set_ease(Tween.EASE_OUT)
