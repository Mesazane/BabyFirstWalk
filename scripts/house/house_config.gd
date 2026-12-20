class_name HouseConfig
extends RefCounted
## Loads data/house.json (D-025), the only source of house-mode numbers, and binds its input actions.
## Levels (D-044): house.json "levels" lists them; a level with a "file" (e.g. data/levels/playground.json)
## replaces whole top-level sections of house.json (rooms, doors, start, mom, hazards, ...) while it is
## the current level. set_level() switches; the main menu always runs on the house ("house").

const JSON_PATH := "res://data/house.json"
const DEFAULT_LEVEL := "house"

static var _cache: Dictionary = {}
static var level_id: String = DEFAULT_LEVEL


## Makes `id` the current level (unknown ids fall back to the house). Sections handed out before stay
## valid dictionaries but belong to the old level: callers re-read after switching.
static func set_level(id: String) -> void:
	if level_info(id).is_empty():
		id = DEFAULT_LEVEL
	if id == level_id and not _cache.is_empty():
		return
	level_id = id
	reload()


## The "levels" entry for `id` ({} when unknown).
static func level_info(id: String) -> Dictionary:
	for l in _base().get("levels", []):
		if str((l as Dictionary).get("id", "")) == id:
			return l as Dictionary
	return {}


static func levels() -> Array:
	return _base().get("levels", []) as Array


static var _base_cache: Dictionary = {}


static func _base() -> Dictionary:
	if _base_cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
		if parsed is Dictionary:
			_base_cache = parsed as Dictionary
	return _base_cache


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
	_base_cache = parsed as Dictionary
	var merged: Dictionary = (parsed as Dictionary).duplicate()
	var file: String = str(level_info(level_id).get("file", ""))
	if file != "":
		var lv: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if lv is Dictionary:
			for k in (lv as Dictionary).keys():
				if not str(k).begins_with("_"):
					merged[k] = lv[k]  # whole sections: a level never mixes its rooms with the house's
		else:
			push_error("HouseConfig: cannot parse level file %s" % file)
	# Keep the same Dictionary instance so sections handed out earlier stay valid.
	_cache.clear()
	_cache.merge(merged)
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


const JOY_BUTTONS: Dictionary = {
	"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y,
	"L1": JOY_BUTTON_LEFT_SHOULDER, "R1": JOY_BUTTON_RIGHT_SHOULDER,
	"Start": JOY_BUTTON_START, "Back": JOY_BUTTON_BACK,
	"DpadUp": JOY_BUTTON_DPAD_UP, "DpadDown": JOY_BUTTON_DPAD_DOWN,
	"DpadLeft": JOY_BUTTON_DPAD_LEFT, "DpadRight": JOY_BUTTON_DPAD_RIGHT,
}


## Adds the house actions to the InputMap (idempotent). L2 / R2 are not bound here: HouseInput reads
## the trigger axes itself with hysteresis (D-029). "ui_input" adds gamepad buttons to Godot's ui_*
## actions (ui_accept has no gamepad button by default) without removing the built-in keys.
## Player keybinds (KeyBindings, D-034) replace the first key / button of each rebindable action.
static func bind_input() -> void:
	var inp: Dictionary = KeyBindings.effective_input(section("input"))
	for action in inp.keys():
		if str(action).begins_with("_"):
			continue
		var spec: Dictionary = inp[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		_add_events(action, spec)
	var ui: Dictionary = section("ui_input")
	for action in ui.keys():
		if str(action).begins_with("_"):
			continue
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		_add_events(action, ui[action])


static func _add_events(action: String, spec: Dictionary) -> void:
	for k in spec.get("keys", []):
		var ev := InputEventKey.new()
		ev.physical_keycode = OS.find_keycode_from_string(str(k))
		if not InputMap.action_has_event(action, ev):
			InputMap.action_add_event(action, ev)
	for j in spec.get("joy", []):
		var name: String = str(j)
		if name in HouseInput.TRIGGERS or not JOY_BUTTONS.has(name):
			continue
		var jb := InputEventJoypadButton.new()
		jb.button_index = JOY_BUTTONS[name]
		if not InputMap.action_has_event(action, jb):
			InputMap.action_add_event(action, jb)
