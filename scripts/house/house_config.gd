class_name HouseConfig
extends RefCounted
## Loads data/house.json (D-025), the only source of house-mode numbers, and binds its input actions.

const JSON_PATH := "res://data/house.json"

static var _cache: Dictionary = {}


static func data() -> Dictionary:
	if _cache.is_empty():
		reload()
	return _cache


static func reload() -> Dictionary:
	var txt: String = FileAccess.get_file_as_string(JSON_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_error("HouseConfig: cannot parse %s" % JSON_PATH)
		return _cache
	# Keep the same Dictionary instance so sections handed out earlier stay valid.
	_cache.clear()
	_cache.merge(parsed as Dictionary)
	return _cache


static func section(name: String) -> Dictionary:
	return data().get(name, {}) as Dictionary


static func room(room_id: String) -> Dictionary:
	for r in data().get("rooms", []):
		if str((r as Dictionary).get("id", "")) == room_id:
			return r as Dictionary
	return {}


## Room rect as Rect2 on the floor plane: position = (x0, z0), size = (x1 - x0, z1 - z0).
static func room_rect(r: Dictionary) -> Rect2:
	var a: Array = r.get("rect", [0, 0, 1, 1])
	return Rect2(float(a[0]), float(a[1]), float(a[2]) - float(a[0]), float(a[3]) - float(a[1]))


## Room-local metres -> world floor point.
static func room_point(r: Dictionary, local: Variant) -> Vector2:
	var rect: Rect2 = room_rect(r)
	return rect.position + vec2(local)


static func vec2(v: Variant) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	if v is Vector2:
		return v
	return Vector2.ZERO


## Returns the id of the room whose rect holds `p` (first match), or "".
static func room_at(p: Vector2) -> String:
	for r in data().get("rooms", []):
		if room_rect(r as Dictionary).has_point(p):
			return str((r as Dictionary)["id"])
	return ""


## Adds the house actions to the InputMap (idempotent).
static func bind_input() -> void:
	var inp: Dictionary = section("input")
	for action in inp.keys():
		var spec: Dictionary = inp[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for k in spec.get("keys", []):
			var ev := InputEventKey.new()
			ev.physical_keycode = OS.find_keycode_from_string(str(k))
			InputMap.action_add_event(action, ev)
		for j in spec.get("joy", []):
			var name: String = str(j)
			if name in ["L2", "R2"]:
				var ax := InputEventJoypadMotion.new()
				ax.axis = JOY_AXIS_TRIGGER_LEFT if name == "L2" else JOY_AXIS_TRIGGER_RIGHT
				ax.axis_value = 1.0
				InputMap.action_add_event(action, ax)
			else:
				var jb := InputEventJoypadButton.new()
				jb.button_index = {
					"L1": JOY_BUTTON_LEFT_SHOULDER, "R1": JOY_BUTTON_RIGHT_SHOULDER,
					"A": JOY_BUTTON_A, "Start": JOY_BUTTON_START,
				}.get(name, JOY_BUTTON_A)
				InputMap.action_add_event(action, jb)
