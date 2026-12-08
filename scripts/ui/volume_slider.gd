class_name VolumeSlider
extends HSlider
## Volume slider that never traps the focus (D-036): left / right (D-pad, stick, arrow keys) move the
## focus to the neighbour like on any other control, so landing on it by accident is harmless. The
## value changes only with LT / RT on a controller (each press, through the same hysteresis as the
## gameplay triggers) or - / + on the keyboard; the mouse can still drag it. Step per press:
## data/house.json "settings_menu.volume_step".

var _held: Dictionary = {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: false}


func press_step() -> float:
	return float(HouseConfig.section("settings_menu").get("volume_step", 0.1))


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var side: Side = SIDE_LEFT if event.is_action_pressed("ui_left") else SIDE_RIGHT
		var next: Control = find_valid_focus_neighbor(side)
		if next != null:
			next.grab_focus()
		accept_event()
		return
	if event.is_action("ui_left") or event.is_action("ui_right"):
		accept_event()  # releases / echoes must not reach the built-in slider either
		return
	if event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if _held.has(m.axis):
			var gp: Dictionary = HouseConfig.section("gamepad")
			var was: bool = bool(_held[m.axis])
			var now: bool = HouseInput.hysteresis(was, m.axis_value, float(gp.get("trigger_press", 0.55)), float(gp.get("trigger_release", 0.30)))
			_held[m.axis] = now
			if now and not was:
				nudge(-1 if m.axis == JOY_AXIS_TRIGGER_LEFT else 1)
			accept_event()
		return
	if event is InputEventKey and event.pressed:
		var k := event as InputEventKey
		if k.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			nudge(-1)
			accept_event()
		elif k.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			nudge(1)
			accept_event()


## One step down (-1) or up (+1).
func nudge(dir: int) -> void:
	value = clampf(value + press_step() * dir, min_value, max_value)
