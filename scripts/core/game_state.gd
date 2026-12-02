extends Node
## Global run state (timer, falls, bonks, treasures), pause, settings and star scoring (D-025, D-026).

const SAVE_PATH := "user://save.cfg"

# Run state & telemetry
var run_active: bool = false
var is_paused: bool = false
var elapsed_time_sec: float = 0.0
var falls: int = 0
var bonks: int = 0
## Golden treasures found this run (pacifier, shoes).
var treasures: int = 0
var best_time_sec: float = 0.0

## False while tests run, so they never overwrite the player's save (SAVE_PATH).
var persistence_enabled: bool = true

# Settings
var master_volume: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_save()
	_apply_master_volume()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if run_active and not is_paused:
			set_paused(true)


func _process(delta: float) -> void:
	if run_active and not is_paused:
		elapsed_time_sec += delta


func start_new_run() -> void:
	run_active = true
	set_paused(false)
	elapsed_time_sec = 0.0
	falls = 0
	bonks = 0
	treasures = 0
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


## Ends the run at Mama's arms. Returns the star count.
func complete_goal() -> int:
	run_active = false
	if best_time_sec <= 0.0 or elapsed_time_sec < best_time_sec:
		best_time_sec = elapsed_time_sec
		_save_settings()
	EventBus.goal_reached.emit()
	return current_stars()


func current_stars() -> int:
	return compute_stars(falls, bonks, elapsed_time_sec, HouseConfig.section("scoring"))


## Pure star formula: reaching Mama = 1 star, +1 for few mishaps (falls + bonks), +1 for a quick time.
static func compute_stars(falls_count: int, bonks_count: int, time_sec: float, scoring_cfg: Dictionary) -> int:
	var stars: int = 1
	if falls_count + bonks_count <= int(scoring_cfg.get("max_mishaps", 3)):
		stars += 1
	if time_sec <= float(scoring_cfg.get("max_time_sec", 120.0)):
		stars += 1
	return stars


func set_master_volume(linear_val: float) -> void:
	master_volume = clampf(linear_val, 0.0, 1.0)
	_apply_master_volume()
	_save_settings()


func _apply_master_volume() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.0001, master_volume)))
		AudioServer.set_bus_mute(bus_idx, master_volume <= 0.001)


func _save_settings() -> void:
	if not persistence_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_time_sec", best_time_sec)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.save(SAVE_PATH)


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_time_sec = float(cfg.get_value("stats", "best_time_sec", 0.0))
	master_volume = float(cfg.get_value("settings", "master_volume", 1.0))
