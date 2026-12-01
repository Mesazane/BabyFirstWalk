extends Node
## Global run state, EnergyModel owner, checkpoint tracking, settings, and star scoring.

const SAVE_PATH := "user://save.cfg"

enum TouchMode { AUTO, ON, OFF }

var energy_model := EnergyModel.new()
var _last_emitted_rounded_energy: int = -1

# Run state & telemetry
var run_active: bool = false
var is_paused: bool = false
var elapsed_time_sec: float = 0.0
var falls: int = 0
var bonks: int = 0
var milk_collected: int = 0
var retries: int = 0
var best_time_sec: float = 0.0

## False while headless tests run, so they never overwrite the player's save (SAVE_PATH).
var persistence_enabled: bool = true

# Checkpoint & persistent pickup tracking
var last_checkpoint: Dictionary = {"room_id": "bedroom", "world_x": 0.0}
var collected_milk_ids: Dictionary = {}  # String id -> float world_x
var entered_rooms: Dictionary = {}  # String room_id -> bool

# Settings
var assist_enabled: bool = false
var screen_shake_enabled: bool = true
var vignette_enabled: bool = true
var subtitles_enabled: bool = true
var touch_controls_mode: int = TouchMode.AUTO
var master_volume: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	energy_model.configure(Config.energy())
	_load_save()
	_apply_master_volume()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if run_active and not is_paused:
			set_paused(true)


func _process(delta: float) -> void:
	if run_active and not is_paused:
		elapsed_time_sec += delta


## Starts a fresh run from Bedroom x = 0.
func start_new_run() -> void:
	energy_model.reset_full(Config.energy())
	run_active = true
	set_paused(false)
	elapsed_time_sec = 0.0
	falls = 0
	bonks = 0
	milk_collected = 0
	retries = 0
	last_checkpoint = {"room_id": str(Config.rooms()[0]["id"]), "world_x": 0.0}
	collected_milk_ids.clear()
	entered_rooms.clear()
	entered_rooms[str(Config.rooms()[0]["id"])] = true
	_emit_energy(true)
	EventBus.run_started.emit()


func stop_run() -> void:
	run_active = false
	set_paused(false)


func set_paused(paused: bool) -> void:
	is_paused = paused
	get_tree().paused = paused
	EventBus.pause_requested.emit(paused)


func toggle_pause() -> void:
	if not run_active:
		return
	set_paused(not is_paused)


func spend_energy(amount: float) -> void:
	energy_model.spend(amount)
	_emit_energy(false)


func drain_idle_energy(dt: float, is_braced: bool) -> void:
	var assist_mult: float = float(Config.assist_mode()["idle_drain_mult"])
	energy_model.drain_idle(dt, Config.energy(), is_braced, assist_enabled, assist_mult)
	_emit_energy(false)


func collect_milk(milk_id: String, world_x: float) -> void:
	var restore_amt: float = float(Config.energy()["milk_restore"])
	energy_model.restore(restore_amt)
	collected_milk_ids[milk_id] = world_x
	milk_collected += 1
	_emit_energy(true)
	EventBus.milk_collected.emit(milk_collected)


func is_milk_collected(milk_id: String) -> bool:
	return collected_milk_ids.has(milk_id)


func on_room_entered(room_id: String, display_name: String) -> void:
	if not entered_rooms.has(room_id):
		entered_rooms[room_id] = true
		var floor_val: float = float(Config.energy()["room_entry_floor"])
		energy_model.apply_room_entry_floor(floor_val)
		_emit_energy(true)
		EventBus.room_entered.emit(room_id, display_name)


func set_checkpoint(room_id: String, world_x: float) -> void:
	if world_x >= float(last_checkpoint["world_x"]):
		last_checkpoint = {"room_id": room_id, "world_x": world_x}
		EventBus.checkpoint_reached.emit(room_id, world_x)


## Performs Sleepy respawn state reset (MC-12): restores milk at/after checkpoint and increments retries.
func apply_sleepy_respawn() -> Dictionary:
	retries += 1
	var cp_x: float = float(last_checkpoint["world_x"])
	energy_model.apply_respawn(float(Config.energy()["respawn_energy"]))
	_emit_energy(true)
	var to_restore: Array[String] = []
	for mid in collected_milk_ids.keys():
		if float(collected_milk_ids[mid]) >= cp_x:
			to_restore.append(str(mid))
	for mid in to_restore:
		collected_milk_ids.erase(mid)
	EventBus.respawned.emit()
	return last_checkpoint.duplicate()


func is_sleepy() -> bool:
	return energy_model.is_sleepy()


func record_fall(stage: StringName, world_x: float, cause: String) -> void:
	falls += 1
	spend_energy(float(Config.energy()["fall_cost"]))
	EventBus.fell.emit(stage, world_x, cause)


func record_bonk(hazard_type: StringName, energy_cost: float) -> void:
	bonks += 1
	spend_energy(energy_cost)
	EventBus.bonked.emit(hazard_type)


func record_spin(hazard_type: StringName, energy_cost: float) -> void:
	bonks += 1
	spend_energy(energy_cost)
	EventBus.hazard_spun.emit(hazard_type)


func complete_goal() -> int:
	run_active = false
	var stars: int = compute_stars(retries, falls, bonks, elapsed_time_sec, Config.scoring())
	if best_time_sec <= 0.0 or elapsed_time_sec < best_time_sec:
		best_time_sec = elapsed_time_sec
		_save_settings()
	EventBus.goal_reached.emit()
	return stars


## Pure star scoring formula (MC-13, AT-15).
static func compute_stars(
	retries_count: int,
	falls_count: int,
	bonks_count: int,
	time_sec: float,
	scoring_cfg: Dictionary
) -> int:
	if retries_count > 0:
		return 1
	var max_events: int = int(scoring_cfg["three_star_max_hazard_events"])
	var max_time: float = float(scoring_cfg["three_star_max_time_sec"])
	if (falls_count + bonks_count) <= max_events and time_sec <= max_time:
		return 3
	return 2


func set_assist_enabled(enabled: bool) -> void:
	assist_enabled = enabled
	EventBus.assist_toggled.emit(enabled)


func set_touch_controls_mode(mode: int) -> void:
	touch_controls_mode = mode
	_save_settings()


func should_show_touch_controls() -> bool:
	match touch_controls_mode:
		TouchMode.ON:
			return true
		TouchMode.OFF:
			return false
		_:
			return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func set_master_volume(linear_val: float) -> void:
	master_volume = clampf(linear_val, 0.0, 1.0)
	_apply_master_volume()
	_save_settings()


func _apply_master_volume() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.0001, master_volume)))
		AudioServer.set_bus_mute(bus_idx, master_volume <= 0.001)


func _emit_energy(force: bool) -> void:
	var rounded: int = roundi(energy_model.value)
	if force or rounded != _last_emitted_rounded_energy:
		_last_emitted_rounded_energy = rounded
		EventBus.energy_changed.emit(energy_model.value, energy_model.max_value)


func _save_settings() -> void:
	if not persistence_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_time_sec", best_time_sec)
	cfg.set_value("settings", "screen_shake", screen_shake_enabled)
	cfg.set_value("settings", "vignette", vignette_enabled)
	cfg.set_value("settings", "subtitles", subtitles_enabled)
	cfg.set_value("settings", "touch_mode", touch_controls_mode)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.save(SAVE_PATH)


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_time_sec = float(cfg.get_value("stats", "best_time_sec", 0.0))
	screen_shake_enabled = bool(cfg.get_value("settings", "screen_shake", true))
	vignette_enabled = bool(cfg.get_value("settings", "vignette", true))
	subtitles_enabled = bool(cfg.get_value("settings", "subtitles", true))
	touch_controls_mode = int(cfg.get_value("settings", "touch_mode", TouchMode.AUTO))
	master_volume = float(cfg.get_value("settings", "master_volume", 1.0))
