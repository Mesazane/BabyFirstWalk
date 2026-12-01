extends Node
## Loads and validates data/balance_and_levels.json, provides typed accessors,
## and binds InputMap actions from the JSON input specification.

const JSON_PATH := "res://data/balance_and_levels.json"
const REQUIRED_TOP_KEYS: Array[String] = [
	"_meta",
	"viewport",
	"input",
	"energy",
	"step",
	"stages",
	"brace",
	"lane",
	"movement",
	"assist_mode",
	"transition_events",
	"hazard_common",
	"hazards",
	"pickups",
	"audio_compass",
	"rooms",
	"scoring",
	"targets",
	"view_3d",
]
const REQUIRED_STAGES: Array[String] = ["crawl", "stand", "walk"]
const REQUIRED_STAGE_BALANCE_KEYS: Array[String] = [
	"lateral_speed", "lateral_lean", "pitch_instability", "momentum_ref_speed",
	"pitch_lean_at_ref", "pitch_early_kick", "pitch_late_kick", "lean_back_rate",
]
const NO_HAZARD_START_BUFFER_PX := 400.0

var schema_version: int = 0
var _d: Dictionary = {}
var _room_start_xs: Array[float] = []
var _total_world_length: float = 0.0
var _validation_errors: Array[String] = []


func _ready() -> void:
	load_and_validate()
	bind_input_map()


## Loads balance_and_levels.json, runs full schema validation, and computes room offsets.
func load_and_validate() -> bool:
	_validation_errors.clear()
	if not FileAccess.file_exists(JSON_PATH):
		_fail_loud("Missing config JSON at %s" % JSON_PATH)
		return false

	var txt: String = FileAccess.get_file_as_string(JSON_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		_fail_loud("Invalid JSON dictionary in %s" % JSON_PATH)
		return false

	_d = parsed as Dictionary
	_validation_errors = validate_dict(_d)
	if not _validation_errors.is_empty():
		_fail_loud("Config validation failed:\n - " + "\n - ".join(_validation_errors))
		return false

	schema_version = int(_d["_meta"]["schema_version"])
	_compute_room_offsets()
	return true


## Reloads JSON at runtime (used by debug F5 hotkey) and rebinds input.
func reload() -> bool:
	var ok: bool = load_and_validate()
	if ok:
		bind_input_map()
		if has_node("/root/EventBus"):
			EventBus.config_reloaded.emit()
	return ok


func get_validation_errors() -> Array[String]:
	return _validation_errors.duplicate()


## Validates a parsed balance dictionary against TECH_STACK §7 & balance_check rules.
func validate_dict(d: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	for key in REQUIRED_TOP_KEYS:
		if not d.has(key):
			errs.append("Missing required top-level key: %s" % key)
	if not errs.is_empty():
		return errs

	if not d["_meta"].has("schema_version"):
		errs.append("Missing _meta.schema_version")

	var stages_dict: Dictionary = d["stages"]
	for st in REQUIRED_STAGES:
		if not stages_dict.has(st):
			errs.append("Missing stage config: %s" % st)
		else:
			var g: Dictionary = stages_dict[st]
			var good: Array = g.get("good", [])
			var perf: Array = g.get("perfect", [])
			if good.size() != 2 or perf.size() != 2:
				errs.append("Stage %s invalid good/perfect array length" % st)
			elif not (float(good[0]) <= float(perf[0]) and float(perf[1]) <= float(good[1])):
				errs.append("Stage %s perfect window must sit inside good window" % st)
			for bk in REQUIRED_STAGE_BALANCE_KEYS:
				if not g.has(bk):
					errs.append("Stage %s missing balance key %s" % [st, bk])

	var lane_cfg: Dictionary = d["lane"]
	var lane_count_val: int = int(lane_cfg.get("count", 0))
	var y_offsets: Array = lane_cfg.get("y_offsets_px", [])
	if lane_count_val <= 0 or y_offsets.size() != lane_count_val:
		errs.append("lane.y_offsets_px length must match lane.count")

	var hazards_dict: Dictionary = d["hazards"]
	var pickups_dict: Dictionary = d["pickups"]
	for ht in hazards_dict.keys():
		if float((hazards_dict[ht] as Dictionary).get("lateral_width_px", 0.0)) <= 0.0:
			errs.append("hazards.%s.lateral_width_px must be > 0 (D-021)" % ht)
	if float((pickups_dict.get("milk_bottle", {}) as Dictionary).get("lateral_width_px", 0.0)) <= 0.0:
		errs.append("pickups.milk_bottle.lateral_width_px must be > 0 (D-021)")
	var events_dict: Dictionary = d["transition_events"]
	var rooms_arr: Array = d["rooms"]
	if rooms_arr.is_empty():
		errs.append("rooms array must not be empty")
		return errs

	for room_v in rooms_arr:
		var r: Dictionary = room_v
		var rid: String = str(r.get("id", "unknown"))
		var r_stage: String = str(r.get("stage", ""))
		if not stages_dict.has(r_stage):
			errs.append("%s: unknown stage %s" % [rid, r_stage])

		var ev_var: Variant = r.get("transition_event_at_entry", null)
		if ev_var is Dictionary:
			var ev_dict: Dictionary = ev_var
			var ev_name: String = str(ev_dict.get("event", ""))
			if not events_dict.has(ev_name):
				errs.append("%s: unknown transition event %s" % [rid, ev_name])

		var r_len: float = float(r.get("length", 0.0))
		var spawns: Array = r.get("spawns", [])
		for sp_v in spawns:
			var sp: Dictionary = sp_v
			var t: String = str(sp.get("type", ""))
			var is_hazard: bool = hazards_dict.has(t)
			var is_pickup: bool = pickups_dict.has(t)
			if not is_hazard and not is_pickup:
				errs.append("%s: unknown spawn type %s" % [rid, t])
			var spawn_lanes: Array[int] = _extract_spawn_lanes(sp)
			for ln in spawn_lanes:
				if ln < 0 or ln >= lane_count_val:
					errs.append("%s: lane %d out of range for %s" % [rid, ln, t])
			var sx: float = float(sp.get("x", 0.0))
			if sx < NO_HAZARD_START_BUFFER_PX and not is_pickup:
				errs.append("%s: hazard %s at x=%.1f inside first 400 px" % [rid, t, sx])
			if sx > r_len:
				errs.append("%s: %s beyond room length %.1f" % [rid, t, r_len])
			if is_hazard and str(hazards_dict[t].get("behavior", "")) == "static_block":
				if spawn_lanes.size() >= lane_count_val:
					errs.append("%s: %s at x=%.1f blocks all lanes" % [rid, t, sx])

	var last_room: Dictionary = rooms_arr[rooms_arr.size() - 1]
	if not (last_room.get("goal", null) is Dictionary):
		errs.append("Last room must define goal")

	return errs


func _extract_spawn_lanes(sp: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if sp.has("lanes"):
		for ln in sp["lanes"]:
			var i: int = int(ln)
			if not result.has(i):
				result.append(i)
	if sp.has("lane"):
		var i: int = int(sp["lane"])
		if not result.has(i):
			result.append(i)
	for key in ["from_lane", "to_lane"]:
		if sp.has(key):
			var i: int = int(sp[key])
			if not result.has(i):
				result.append(i)
	return result


func _compute_room_offsets() -> void:
	_room_start_xs.clear()
	var acc: float = 0.0
	for r_v in rooms():
		var r: Dictionary = r_v
		_room_start_xs.append(acc)
		acc += float(r["length"])
	_total_world_length = acc


func _fail_loud(msg: String) -> void:
	push_error(msg)
	if OS.is_debug_build() and not Engine.is_editor_hint():
		# Do not crash test runner abruptly if validating intentionally; print clearly.
		printerr("[Config FATAL] ", msg)


## Binds InputMap actions from JSON input.* section (MC-01).
func bind_input_map() -> void:
	var action_map: Dictionary = {
		"step": "step",
		"lean_back": "lean_back",
		"move_left": "move_left",
		"move_right": "move_right",
		"brace": "brace",
		"pause": "pause",
	}
	var inp: Dictionary = input_cfg()
	for action_name in action_map.keys():
		var json_key: String = action_map[action_name]
		if InputMap.has_action(action_name):
			InputMap.action_erase_events(action_name)
		else:
			InputMap.add_action(action_name)
		if not inp.has(json_key):
			continue
		var entry: Dictionary = inp[json_key]
		for k_str in entry.get("keyboard", []):
			var keycode: Key = _key_from_name(str(k_str))
			if keycode != KEY_NONE:
				var ev := InputEventKey.new()
				ev.physical_keycode = keycode
				ev.keycode = keycode
				InputMap.action_add_event(action_name, ev)
		for g_str in entry.get("gamepad", []):
			var btn: JoyButton = _joy_button_from_name(str(g_str))
			if btn != JOY_BUTTON_INVALID:
				var jev := InputEventJoypadButton.new()
				jev.button_index = btn
				InputMap.action_add_event(action_name, jev)


func _key_from_name(key_name: String) -> Key:
	match key_name:
		"A": return KEY_A
		"D": return KEY_D
		"W": return KEY_W
		"S": return KEY_S
		"Left": return KEY_LEFT
		"Right": return KEY_RIGHT
		"Up": return KEY_UP
		"Down": return KEY_DOWN
		"Space": return KEY_SPACE
		"Escape": return KEY_ESCAPE
		_:
			return OS.find_keycode_from_string(key_name)


func _joy_button_from_name(btn_name: String) -> JoyButton:
	match btn_name:
		"L1": return JOY_BUTTON_LEFT_SHOULDER
		"R1": return JOY_BUTTON_RIGHT_SHOULDER
		"A": return JOY_BUTTON_A
		"DPadUp": return JOY_BUTTON_DPAD_UP
		"DPadDown": return JOY_BUTTON_DPAD_DOWN
		"DPadLeft": return JOY_BUTTON_DPAD_LEFT
		"DPadRight": return JOY_BUTTON_DPAD_RIGHT
		"Start": return JOY_BUTTON_START
		_:
			return JOY_BUTTON_INVALID


# --- Typed JSON accessors ---

func viewport() -> Dictionary:
	return _d["viewport"]

func input_cfg() -> Dictionary:
	return _d["input"]

func energy() -> Dictionary:
	return _d["energy"]

func step() -> Dictionary:
	return _d["step"]

func first_step_grade() -> StringName:
	return StringName(str(_d["step"]["first_step_grade"]))

func stage(stage_name: String) -> Dictionary:
	return _d["stages"][stage_name]

func brace() -> Dictionary:
	return _d["brace"]

func lane() -> Dictionary:
	return _d["lane"]

func lane_count() -> int:
	return int(_d["lane"]["count"])

func movement() -> Dictionary:
	return _d["movement"]

## Half the spacing between hazard rows: a row "covers" lane_y ± this.
func lane_band_half_px() -> float:
	var offsets: Array = _d["lane"]["y_offsets_px"]
	if offsets.size() < 2:
		return 1000.0
	return absf(float(offsets[1]) - float(offsets[0])) * 0.5

func lane_y_offset(lane_idx: int) -> float:
	var offsets: Array = _d["lane"]["y_offsets_px"]
	var clamped: int = clampi(lane_idx, 0, offsets.size() - 1)
	return float(offsets[clamped])

func assist_mode() -> Dictionary:
	return _d["assist_mode"]

func assist_window_mult() -> float:
	return float(_d["assist_mode"]["window_mult"])

func transition_event(event_name: String) -> Dictionary:
	return _d["transition_events"][event_name]

func hazard_common() -> Dictionary:
	return _d["hazard_common"]

func hazard(hazard_type: String) -> Dictionary:
	return _d["hazards"][hazard_type]

func has_hazard(hazard_type: String) -> bool:
	return _d["hazards"].has(hazard_type)

func has_pickup(pickup_type: String) -> bool:
	return _d["pickups"].has(pickup_type)

func pickup(pickup_type: String) -> Dictionary:
	return _d["pickups"][pickup_type]

func audio_compass() -> Dictionary:
	return _d["audio_compass"]

func rooms() -> Array:
	return _d["rooms"]

func scoring() -> Dictionary:
	return _d["scoring"]

func targets() -> Dictionary:
	return _d["targets"]

func total_world_length() -> float:
	return _total_world_length

func room_start_x(room_idx: int) -> float:
	if room_idx < 0 or room_idx >= _room_start_xs.size():
		return 0.0
	return _room_start_xs[room_idx]

func room_start_x_by_id(room_id: String) -> float:
	var all_rooms: Array = rooms()
	for i in range(all_rooms.size()):
		if str(all_rooms[i]["id"]) == room_id:
			return _room_start_xs[i]
	return 0.0

func room_index_at_world_x(world_x: float) -> int:
	var all_rooms: Array = rooms()
	for i in range(all_rooms.size() - 1, -1, -1):
		if world_x >= _room_start_xs[i]:
			return i
	return 0

func room_at_world_x(world_x: float) -> Dictionary:
	return rooms()[room_index_at_world_x(world_x)]

## Computes canonical stage at world_x per MC-12.
func stage_at_world_x(world_x: float) -> StringName:
	var all_rooms: Array = rooms()
	var idx: int = room_index_at_world_x(world_x)
	var r: Dictionary = all_rooms[idx]
	var ev_var: Variant = r.get("transition_event_at_entry", null)
	if ev_var is Dictionary:
		var ev_x: float = _room_start_xs[idx] + float((ev_var as Dictionary)["x"])
		if world_x < ev_x:
			if idx > 0:
				return StringName(str(all_rooms[idx - 1]["stage"]))
			return StringName(str(r["stage"]))
	return StringName(str(r["stage"]))

func goal_world_x() -> float:
	var all_rooms: Array = rooms()
	var last_idx: int = all_rooms.size() - 1
	var goal_dict: Dictionary = all_rooms[last_idx]["goal"]
	return _room_start_xs[last_idx] + float(goal_dict["x"])

func goal_cfg() -> Dictionary:
	var all_rooms: Array = rooms()
	return all_rooms[all_rooms.size() - 1]["goal"]

## 3D view section (D-017); the only renderer since D-020.
func view_3d() -> Dictionary:
	var v: Variant = _d.get("view_3d", {})
	return v if v is Dictionary else {}

