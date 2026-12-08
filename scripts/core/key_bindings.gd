class_name KeyBindings
extends RefCounted
## Player keybinds (D-034). The defaults are the first entry of each action's "keys" / "joy" list in
## data/house.json "input"; a rebind replaces only that first entry, so the other keys stay as
## fallbacks. Taking a key that another rebindable action uses swaps the two. Pause is Esc only on the
## keyboard and cannot be rebound there (D-035); its controller button can.
## Aim keys, the D-pad and Esc stay fixed (aiming and backing out of menus must always work).
## Overrides are saved by GameState in user://save.cfg ([keybinds]); a change re-binds the InputMap
## and tells InputDevice (bindings_changed) so every key hint updates.

const ACTIONS: Array[String] = ["limb_lh", "limb_rh", "limb_lk", "limb_rk", "call_mom", "pause"]
## Keyboard rebinds: Pause stays on Esc (D-035).
const KEY_ACTIONS: Array[String] = ["limb_lh", "limb_rh", "limb_lk", "limb_rk", "call_mom"]
const PAD_BUTTONS: Array[String] = ["A", "B", "X", "Y", "L1", "R1", "L2", "R2", "Start", "Back"]
const RESERVED_KEYS: Array[String] = ["Escape"]
const SECTION := "keybinds"

## Button names as players know them (Xbox layout).
const PAD_NAMES: Dictionary = {
	"A": "A", "B": "B", "X": "X", "Y": "Y", "L1": "LB", "R1": "RB", "L2": "LT", "R2": "RT",
	"Start": "START", "Back": "BACK",
	"DpadUp": "D-PAD", "DpadDown": "D-PAD", "DpadLeft": "D-PAD", "DpadRight": "D-PAD",
}
const KEY_NAMES: Dictionary = {"Escape": "ESC", "Space": "SPACE", "Enter": "ENTER"}

static var keys: Dictionary = {}  ## action -> key name (override of the first key)
static var pads: Dictionary = {}  ## action -> pad button name (override of the first button)


static func is_rebindable(action: String) -> bool:
	return action in ACTIONS


static func is_key_rebindable(action: String) -> bool:
	return action in KEY_ACTIONS


static func _spec(base: Dictionary, action: String) -> Dictionary:
	return base.get(action, {}) as Dictionary if base.get(action) is Dictionary else {}


static func _base() -> Dictionary:
	return HouseConfig.section("input")


static func default_key(action: String) -> String:
	var k: Array = _spec(_base(), action).get("keys", []) as Array
	return str(k[0]) if not k.is_empty() else ""


static func default_pad(action: String) -> String:
	var j: Array = _spec(_base(), action).get("joy", []) as Array
	return str(j[0]) if not j.is_empty() else ""


static func key(action: String) -> String:
	return str(keys.get(action, default_key(action)))


static func pad(action: String) -> String:
	return str(pads.get(action, default_pad(action)))


## `base` ("input" of house.json) with the player's overrides applied.
static func effective_input(base: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for a in ACTIONS:
		if not (out.get(a) is Dictionary):
			continue
		var spec: Dictionary = out[a]
		if keys.has(a) and not (spec.get("keys", []) as Array).is_empty():
			(spec["keys"] as Array)[0] = keys[a]
		if pads.has(a) and not (spec.get("joy", []) as Array).is_empty():
			(spec["joy"] as Array)[0] = pads[a]
	return out


## Keys that no rebind may take: Esc and every aim key.
static func reserved_keys() -> Array[String]:
	var out: Array[String] = RESERVED_KEYS.duplicate()
	var base: Dictionary = _base()
	for a in ["aim_up", "aim_down", "aim_left", "aim_right"]:
		for k in _spec(base, a).get("keys", []):
			out.append(str(k))
	return out


## Rebinds `action` to keyboard key `key_name` (an OS key string such as "Q" or "Space").
## Returns {"ok": bool, "swapped": other action or "", "error": text}.
static func set_key(action: String, key_name: String) -> Dictionary:
	if not is_key_rebindable(action):
		return {"ok": false, "swapped": "", "error": "not rebindable"}
	if OS.find_keycode_from_string(key_name) == KEY_NONE:
		return {"ok": false, "swapped": "", "error": "unknown key"}
	if key_name in reserved_keys():
		return {"ok": false, "swapped": "", "error": "reserved"}
	var old: String = key(action)
	var swapped: String = ""
	for other in KEY_ACTIONS:
		if other != action and key(other) == key_name:
			_store(keys, other, old, default_key(other))
			swapped = other
	_store(keys, action, key_name, default_key(action))
	_changed()
	return {"ok": true, "swapped": swapped, "error": ""}


## Rebinds `action` to controller button `button` (one of PAD_BUTTONS). Same result as set_key().
static func set_pad(action: String, button: String) -> Dictionary:
	if not is_rebindable(action):
		return {"ok": false, "swapped": "", "error": "not rebindable"}
	if not (button in PAD_BUTTONS):
		return {"ok": false, "swapped": "", "error": "reserved"}
	var old: String = pad(action)
	var swapped: String = ""
	for other in ACTIONS:
		if other != action and pad(other) == button:
			_store(pads, other, old, default_pad(other))
			swapped = other
	_store(pads, action, button, default_pad(action))
	_changed()
	return {"ok": true, "swapped": swapped, "error": ""}


## An override equal to the default is dropped, so the save only holds real changes.
static func _store(table: Dictionary, action: String, value: String, default: String) -> void:
	if value == default:
		table.erase(action)
	else:
		table[action] = value


static func reset_keys() -> void:
	keys.clear()
	_changed()


static func reset_pads() -> void:
	pads.clear()
	_changed()


## Name shown on a key hint: every key (keyboard) or button (controller) of the action, joined by " / ".
static func display(action: String, gamepad: bool) -> String:
	var spec: Dictionary = _spec(effective_input(_base()), action)
	var names: Array[String] = []
	for n in spec.get("joy" if gamepad else "keys", []):
		names.append(pad_name(str(n)) if gamepad else key_name_of(str(n)))
	return " / ".join(names)


static func pad_name(button: String) -> String:
	return str(PAD_NAMES.get(button, button.to_upper()))


static func key_name_of(k: String) -> String:
	return str(KEY_NAMES.get(k, k.to_upper()))


## Controller button name (PAD_BUTTONS) for an engine button index, or "".
static func pad_button_from_index(index: int) -> String:
	for n in PAD_BUTTONS:
		if HouseConfig.JOY_BUTTONS.has(n) and int(HouseConfig.JOY_BUTTONS[n]) == index:
			return n
	return ""


# --- save ---------------------------------------------------------------------------------------

static func write(cfg: ConfigFile) -> void:
	for a in keys.keys():
		cfg.set_value(SECTION, "key." + str(a), str(keys[a]))
	for a in pads.keys():
		cfg.set_value(SECTION, "pad." + str(a), str(pads[a]))


static func read(cfg: ConfigFile) -> void:
	keys.clear()
	pads.clear()
	if not cfg.has_section(SECTION):
		return
	for entry in cfg.get_section_keys(SECTION):
		var parts: PackedStringArray = str(entry).split(".", false, 1)
		if parts.size() != 2 or not is_rebindable(parts[1]):
			continue
		var v: String = str(cfg.get_value(SECTION, entry, ""))
		if parts[0] == "key" and is_key_rebindable(parts[1]) and OS.find_keycode_from_string(v) != KEY_NONE and not (v in reserved_keys()):
			keys[parts[1]] = v
		elif parts[0] == "pad" and v in PAD_BUTTONS:
			pads[parts[1]] = v


## Re-binds the InputMap, saves, and tells the UI.
static func _changed() -> void:
	HouseConfig.bind_input()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var gs: Node = tree.root.get_node_or_null("GameState")
	if gs != null and gs.has_method("save_settings"):
		gs.save_settings()
	var dev: Node = tree.root.get_node_or_null("InputDevice")
	if dev != null:
		dev.bindings_changed.emit()
