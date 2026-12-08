class_name HouseInput
extends RefCounted
## Gameplay input reader (D-029), kept apart from the engine so tests can feed it raw values.
## - Aim: left OR right stick of ANY connected controller (the strongest wins), or the aim keys
##   (arrows / IJKL / D-pad). The mouse takes over on real mouse motion. With no stick, no aim key
##   and no mouse in charge, aim falls back to straight ahead of Bean, so he never turns around alone.
## - Triggers (L2 / R2): hysteresis (press >= trigger_press, release <= trigger_release) so analog
##   jitter in the browser cannot fire a second press (a "same_leg" double stride). Triggers that a
##   controller reports as digital arrive from Godot's mapping as axis 0 / 1 and pass through the same
##   gate. Triggers are therefore NOT bound in the InputMap (HouseConfig.bind_input skips them).
## Numbers: data/house.json "gamepad"; trigger -> action mapping: the "joy" lists in "input".

enum AimSource { NONE, MOUSE, STICK }

const TRIGGERS: Array[String] = ["L2", "R2"]

var cfg: Dictionary = {}
var trigger_action: Dictionary = {}  ## "L2" -> "limb_lk"
var trigger_held: Dictionary = {"L2": false, "R2": false}
var aim_vec: Vector2 = Vector2.ZERO  ## screen-space aim direction this frame (ZERO = none)
var source: AimSource = AimSource.NONE
var _presses: Array[String] = []  ## actions whose trigger was pressed since the last take_presses()


func setup(data: Dictionary) -> void:
	cfg = data.get("gamepad", {}) as Dictionary
	trigger_action.clear()
	var inp: Dictionary = KeyBindings.effective_input(data.get("input", {}) as Dictionary)
	for action in inp.keys():
		if not (inp[action] is Dictionary):
			continue
		for j in (inp[action] as Dictionary).get("joy", []):
			if str(j) in TRIGGERS:
				trigger_action[str(j)] = str(action)
	reset()


func reset() -> void:
	trigger_held = {"L2": false, "R2": false}
	aim_vec = Vector2.ZERO
	source = AimSource.NONE
	_presses.clear()


func f(key: String, default: float) -> float:
	return float(cfg.get(key, default))


## Schmitt trigger: a held trigger stays held until it drops to `release`, a free one needs `press`.
static func hysteresis(held: bool, value: float, press: float, release: float) -> bool:
	return value > release if held else value >= press


## Radial dead zone, rescaled so the edge of the dead zone is 0 and full tilt is 1.
static func dead_zone(v: Vector2, dz: float) -> Vector2:
	var l: float = v.length()
	if l <= dz:
		return Vector2.ZERO
	return v / l * minf(1.0, (l - dz) / maxf(0.001, 1.0 - dz))


## Raw state of every connected controller plus the aim keys, straight from the engine.
static func read_raw() -> Dictionary:
	var sticks: Array[Vector2] = []
	var trig: Dictionary = {"L2": 0.0, "R2": 0.0}
	for dev in Input.get_connected_joypads():
		sticks.append(Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)))
		sticks.append(Vector2(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)))
		trig["L2"] = maxf(float(trig["L2"]), Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT))
		trig["R2"] = maxf(float(trig["R2"]), Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT))
	var keys := Vector2.ZERO
	if InputMap.has_action("aim_left"):
		keys = Vector2(
			Input.get_action_strength("aim_right") - Input.get_action_strength("aim_left"),
			Input.get_action_strength("aim_down") - Input.get_action_strength("aim_up"))
	return {"sticks": sticks, "triggers": trig, "keys": keys}


func poll() -> void:
	feed(read_raw())


## One frame of raw input: {"sticks": Array[Vector2], "triggers": {"L2": float, "R2": float}, "keys": Vector2}.
func feed(raw: Dictionary) -> void:
	var press: float = f("trigger_press", 0.55)
	var release: float = f("trigger_release", 0.30)
	var trig: Dictionary = raw.get("triggers", {}) as Dictionary
	for t in TRIGGERS:
		var was: bool = bool(trigger_held[t])
		var now: bool = hysteresis(was, clampf(float(trig.get(t, 0.0)), 0.0, 1.0), press, release)
		trigger_held[t] = now
		if now and not was and trigger_action.has(t):
			_presses.append(str(trigger_action[t]))
	var best := Vector2.ZERO
	var dz: float = f("stick_dead_zone", 0.3)
	for s in raw.get("sticks", []):
		var v: Vector2 = dead_zone(s as Vector2, dz)
		if v.length() > best.length():
			best = v
	var keys: Vector2 = raw.get("keys", Vector2.ZERO)
	if best == Vector2.ZERO and keys.length() > 0.1:
		best = keys.normalized()
	aim_vec = best
	if best != Vector2.ZERO:
		source = AimSource.STICK
	elif source == AimSource.STICK:
		source = AimSource.NONE  # stick or key released: aim goes back to straight ahead


func note_mouse_motion(relative: Vector2) -> void:
	if relative.length() >= f("mouse_min_move_px", 2.0):
		source = AimSource.MOUSE


## True while the trigger bound to `action` is held (through the hysteresis gate).
func trigger_holds(action: String) -> bool:
	for t in TRIGGERS:
		if str(trigger_action.get(t, "")) == action and bool(trigger_held[t]):
			return true
	return false


## Actions whose trigger went down since the last call (each press once).
func take_presses() -> Array[String]:
	var out: Array[String] = _presses.duplicate()
	_presses.clear()
	return out


## The floor point to aim at. `to_floor` turns a screen-space direction into a floor direction,
## `mouse_point` is the mouse on the floor (or null).
func resolve_aim(base: Vector2, heading: Vector2, to_floor: Callable, mouse_point: Variant) -> Vector2:
	if source == AimSource.STICK and aim_vec != Vector2.ZERO:
		var d: Vector2 = to_floor.call(aim_vec)
		if d != Vector2.ZERO:
			return base + d * f("aim_stick_dist_m", 2.0)
	if source == AimSource.MOUSE and mouse_point != null:
		return mouse_point
	return base + heading * f("aim_forward_m", 1.5)
