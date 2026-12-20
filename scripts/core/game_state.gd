extends Node
## Global run state (timer, falls, bonks, treasures), pause, settings and star scoring (D-025, D-026).
## Achievements (D-031): definitions in data/house.json "achievements"; unlocked ids are tracked here
## from EventBus gameplay signals and saved with the rest in user://save.cfg ([achievements] section).

const SAVE_PATH := "user://save.cfg"

# Run state & telemetry
var run_active: bool = false
var is_paused: bool = false
var elapsed_time_sec: float = 0.0
var falls: int = 0
var bonks: int = 0
## Golden treasures found this run (pacifier, shoes).
var treasures: int = 0
## Times Mochi the cat knocked Bean over this run (D-030).
var cat_bumps: int = 0
var play_bumps: int = 0  ## bumps from the playgroup balls and toy car this run (D-050)
## Milk bottles drunk this run (D-030).
var milk: int = 0
var best_time_sec: float = 0.0  ## the house's best (save key "best_time_sec")
var level_best: Dictionary = {}  ## other levels (D-044): id -> best seconds
var level_stars: Dictionary = {}  ## level id -> best star count (D-050)

## False while tests run, so they never overwrite the player's save (SAVE_PATH).
var persistence_enabled: bool = true
## Where the save lives (tests point it at a scratch file).
var save_path: String = SAVE_PATH

## Unlocked achievement ids -> unix time of the unlock (D-031).
var achievements: Dictionary = {}
## The How to Play slides (D-032) open by themselves before the first run, once; saved.
var tutorial_seen: bool = false

# Settings
var master_volume: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_save()
	_apply_master_volume()
	_connect_achievement_hooks()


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
	cat_bumps = 0
	play_bumps = 0
	milk = 0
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
	var best: float = best_for(HouseConfig.level_id)
	if elapsed_time_sec >= min_valid_time() and (best <= 0.0 or elapsed_time_sec < best):
		_set_best(HouseConfig.level_id, elapsed_time_sec)
	var stars: int = current_stars()
	if stars > int(level_stars.get(HouseConfig.level_id, 0)):
		level_stars[HouseConfig.level_id] = stars
	_save_settings()
	EventBus.goal_reached.emit()
	return current_stars()


## True once level `id` has been finished (reached Mama) at least once.
func is_level_finished(id: String) -> bool:
	return int(level_stars.get(id, 0)) > 0 or best_for(id) > 0.0


## A level with "requires" in house.json "levels" stays locked until that level is finished.
func is_level_unlocked(id: String) -> bool:
	var req: String = str(HouseConfig.level_info(id).get("requires", ""))
	return req == "" or is_level_finished(req)


## Best time of level `id` (0 = none yet).
func best_for(id: String) -> float:
	return best_time_sec if id == HouseConfig.DEFAULT_LEVEL else float(level_best.get(id, 0.0))


func _set_best(id: String, t: float) -> void:
	if id == HouseConfig.DEFAULT_LEVEL:
		best_time_sec = t
	else:
		level_best[id] = t


func current_stars() -> int:
	return compute_stars(falls, bonks, elapsed_time_sec, HouseConfig.section("scoring"), treasures)


## Pure star formula: reaching Mama = 1 star; "three_star" / "two_star" tiers in the level's "scoring"
## each need mishaps (falls + bonks) <= max_mishaps, golden items >= min_treasures and, when the tier
## has max_time_sec, a time below it. The best tier met wins.
static func compute_stars(falls_count: int, bonks_count: int, time_sec: float, scoring_cfg: Dictionary, treasures_found: int = 0) -> int:
	var mishaps: int = falls_count + bonks_count
	if _tier_met(scoring_cfg.get("three_star", {}) as Dictionary, mishaps, time_sec, treasures_found):
		return 3
	if _tier_met(scoring_cfg.get("two_star", {}) as Dictionary, mishaps, time_sec, treasures_found):
		return 2
	return 1


static func _tier_met(tier: Dictionary, mishaps: int, time_sec: float, treasures_found: int) -> bool:
	if tier.is_empty():
		return false
	if mishaps > int(tier.get("max_mishaps", 0)):
		return false
	if treasures_found < int(tier.get("min_treasures", 0)):
		return false
	if tier.has("max_time_sec") and time_sec >= float(tier["max_time_sec"]):
		return false
	return true


## Runs faster than this are not real (old test runs wrote ~0.27 s into the save, D-030).
static func min_valid_time() -> float:
	return float(HouseConfig.section("scoring").get("min_valid_best_time_sec", 3.0))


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
	for id in level_best.keys():
		cfg.set_value("stats", "best_time_%s" % str(id), float(level_best[id]))
	for id in level_stars.keys():
		cfg.set_value("stars", str(id), int(level_stars[id]))
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "tutorial_seen", tutorial_seen)
	for id in achievements.keys():
		cfg.set_value("achievements", str(id), int(achievements[id]))
	KeyBindings.write(cfg)
	cfg.save(save_path)


## Saves now (KeyBindings calls this after a rebind, D-034).
func save_settings() -> void:
	_save_settings()


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	best_time_sec = float(cfg.get_value("stats", "best_time_sec", 0.0))
	level_best.clear()
	level_stars.clear()
	if cfg.has_section("stars"):
		for id in cfg.get_section_keys("stars"):
			level_stars[str(id)] = int(cfg.get_value("stars", id, 0))
	for key in (cfg.get_section_keys("stats") if cfg.has_section("stats") else PackedStringArray()):
		if str(key).begins_with("best_time_") and key != "best_time_sec":
			level_best[str(key).trim_prefix("best_time_")] = float(cfg.get_value("stats", key, 0.0))
	master_volume = float(cfg.get_value("settings", "master_volume", 1.0))
	tutorial_seen = bool(cfg.get_value("settings", "tutorial_seen", false))
	achievements.clear()
	if cfg.has_section("achievements"):
		for id in cfg.get_section_keys("achievements"):
			if not achievement_def(id).is_empty():  # ignore ids that no longer exist
				achievements[id] = int(cfg.get_value("achievements", id, 0))
	KeyBindings.read(cfg)
	if sanitize_best_time():
		_save_settings()


func mark_tutorial_seen() -> void:
	if tutorial_seen:
		return
	tutorial_seen = true
	_save_settings()


## Settings > Reset Save Data (D-032): forgets the best time, every achievement and the tutorial flag;
## the volume setting and the keybinds (D-034) stay.
func reset_save() -> void:
	best_time_sec = 0.0
	level_best.clear()
	level_stars.clear()
	achievements.clear()
	tutorial_seen = false
	_save_settings()


# --- achievements (D-031) ---------------------------------------------------------------------------

## Achievement definitions in display order: [{id, title, desc, icon}].
static func achievement_defs() -> Array:
	return HouseConfig.data().get("achievements", []) as Array


static func achievement_def(id: String) -> Dictionary:
	for a in achievement_defs():
		if a is Dictionary and str((a as Dictionary).get("id", "")) == id:
			return a as Dictionary
	return {}


func is_unlocked(id: String) -> bool:
	return achievements.has(id)


## Unlocks `id` once: saves and emits EventBus.achievement_unlocked. Returns true when it is new.
func unlock(id: String) -> bool:
	if achievements.has(id) or achievement_def(id).is_empty():
		return false
	achievements[id] = int(Time.get_unix_time_from_system())
	_save_settings()
	EventBus.achievement_unlocked.emit(id)
	_check_all_others()
	return true


## "all_others" badges (Baby Genius!, D-052) unlock once every other achievement is unlocked.
func _check_all_others() -> void:
	for a in achievement_defs():
		var d: Dictionary = a
		if not bool(d.get("all_others", false)) or achievements.has(str(d["id"])):
			continue
		var done: bool = true
		for b in achievement_defs():
			var other: String = str((b as Dictionary).get("id", ""))
			if other != str(d["id"]) and not achievements.has(other):
				done = false
		if done:
			unlock(str(d["id"]))


func _connect_achievement_hooks() -> void:
	EventBus.room_entered.connect(_on_room_entered)
	EventBus.treasure_found.connect(_on_treasure_found)
	EventBus.exhausted.connect(func() -> void: unlock("bed_time"))
	EventBus.goal_reached.connect(_on_goal_reached)
	EventBus.cat_bumped.connect(func(_n: int) -> void: unlock("aw"))
	EventBus.play_bumped.connect(_on_play_bumped)


## Reaching Mama (D-031 / D-052): "mama", then every definition whose goal fields this run meets.
func _on_goal_reached() -> void:
	unlock("mama")
	for a in achievement_defs():
		var d: Dictionary = a
		var id: String = str(d.get("id", ""))
		if d.has("goal_level") and str(d["goal_level"]) == HouseConfig.level_id:
			unlock(id)
		if bool(d.get("no_falls", false)) and falls == 0:
			unlock(id)
		if bool(d.get("three_stars_all_levels", false)) and all_levels_three_stars():
			unlock(id)


## Best 3 stars saved for every level in house.json "levels".
func all_levels_three_stars() -> bool:
	for l in HouseConfig.levels():
		if int(level_stars.get(str((l as Dictionary).get("id", "")), 0)) < 3:
			return false
	return true


func _on_play_bumped(kind: StringName, _count: int) -> void:
	if kind != &"car":
		return
	for a in achievement_defs():
		if bool((a as Dictionary).get("car_bump", false)):
			unlock(str((a as Dictionary)["id"]))


func _on_room_entered(room_id: String, _display_name: String) -> void:
	if run_active and room_id == str(achievement_def("coming_mommy").get("room", "corridor")):
		unlock("coming_mommy")


## Every golden item of the level being played, in one run (D-052: one badge for any level).
func _on_treasure_found(_key: String, found: int, total: int) -> void:
	if total <= 0 or found < total:
		return
	for a in achievement_defs():
		if bool((a as Dictionary).get("all_treasures", false)):
			unlock(str((a as Dictionary)["id"]))


## Drops an impossible best time (below min_valid_best_time_sec). Returns true when it changed.
func sanitize_best_time() -> bool:
	if best_time_sec > 0.0 and best_time_sec < min_valid_time():
		best_time_sec = 0.0
		return true
	return false
