extends Node
## Manages 3 synced music layers, pooled SFX playback, and the MC-14 parent audio compass.

const MUSIC_SILENT_DB := -60.0
const MUSIC_ACTIVE_DB := -8.0
const VOICE_BONUS_DURATION := 3.0
const SFX_POOL_SIZE := 12

const SFX_PATHS: Dictionary = {
	&"step_crawl": "res://assets/audio/step_crawl.wav",
	&"step_stand": "res://assets/audio/step_stand.wav",
	&"step_walk": "res://assets/audio/step_walk.wav",
	&"step_bad": "res://assets/audio/step_bad.wav",
	&"fall": "res://assets/audio/fall_boing.wav",
	&"bonk": "res://assets/audio/bonk.wav",
	&"spin": "res://assets/audio/spin.wav",
	&"milk": "res://assets/audio/milk_pop.wav",
	&"giggle": "res://assets/audio/giggle.wav",
	&"yawn": "res://assets/audio/yawn.wav",
	&"lane_shift": "res://assets/audio/lane_shift.wav",
	&"brace": "res://assets/audio/brace_sit.wav",
	&"event_tick": "res://assets/audio/event_tick.wav",
	&"event_fail": "res://assets/audio/event_fail.wav",
	&"event_complete": "res://assets/audio/event_complete.wav",
	&"camera_flash": "res://assets/audio/camera_flash.wav",
	&"tell_ball": "res://assets/audio/tell_ball.wav",
	&"tell_vacuum": "res://assets/audio/tell_vacuum.wav",
	&"tell_cat": "res://assets/audio/tell_cat.wav",
	&"tell_puddle": "res://assets/audio/tell_puddle.wav",
}

const PARENT_CALL_PATHS: Array[String] = [
	"res://assets/audio/parent_call_1.wav",
	"res://assets/audio/parent_call_2.wav",
	"res://assets/audio/parent_call_3.wav",
	"res://assets/audio/parent_call_4.wav",
	"res://assets/audio/parent_call_5.wav",
	"res://assets/audio/parent_call_6.wav",
]

const PARENT_CAPTIONS: Array[String] = [
	"Mama: \"Come on, Bean!\"",
	"Mama: \"You can do it, sweetie!\"",
	"Papa: \"Look at you go!\"",
	"Mama: \"Over here, little one!\"",
	"Papa: \"Camera's ready, Bean!\"",
	"Mama: \"Almost to our arms!\"",
]

var _streams: Dictionary = {}
var _parent_streams: Array[AudioStream] = []
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _music_bed: AudioStreamPlayer
var _music_hall: AudioStreamPlayer
var _music_kitch: AudioStreamPlayer
var _music_started: bool = false
var _current_stage: StringName = &"crawl"

var _voice_player: AudioStreamPlayer
var _compass_timer: float = 4.0
var _door_bonus_timer: float = 0.0
var _baby_world_x: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_preload_streams()
	_setup_players()
	_connect_events()


func _preload_streams() -> void:
	for k in SFX_PATHS.keys():
		var path: String = str(SFX_PATHS[k])
		if ResourceLoader.exists(path):
			_streams[k] = load(path)
	for p in PARENT_CALL_PATHS:
		if ResourceLoader.exists(p):
			var st: AudioStream = load(p)
			if st != null:
				_parent_streams.append(st)


func _setup_players() -> void:
	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

	_music_bed = _make_music_player("res://assets/audio/music_layer_bedroom.wav")
	_music_hall = _make_music_player("res://assets/audio/music_layer_hallway.wav")
	_music_kitch = _make_music_player("res://assets/audio/music_layer_kitchen.wav")

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = &"Voice"
	add_child(_voice_player)


func _make_music_player(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Music"
	p.volume_db = MUSIC_SILENT_DB
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.finished.connect(func() -> void:
		if _music_started and p.stream != null:
			p.play()
	)
	add_child(p)
	return p


func _connect_events() -> void:
	EventBus.run_started.connect(func() -> void:
		_current_stage = &"crawl"
		_door_bonus_timer = 0.0
		_compass_timer = 3.0
		start_music()
		_update_music_mix()
	)
	EventBus.title_requested.connect(func() -> void:
		_current_stage = &"crawl"
		_update_music_mix()
	)
	EventBus.stage_changed.connect(func(stage: StringName) -> void:
		_current_stage = stage
		_update_music_mix()
	)
	EventBus.room_entered.connect(func(_id: String, _disp: String) -> void:
		_door_bonus_timer = VOICE_BONUS_DURATION
		play(&"event_tick", 1.15, -4.0)
	)
	EventBus.step_taken.connect(_on_step_taken)
	EventBus.fell.connect(func(_s: StringName, _x: float, _c: String) -> void: play(&"fall"))
	EventBus.bonked.connect(func(_h: StringName) -> void: play(&"bonk"))
	EventBus.hazard_spun.connect(func(_h: StringName) -> void: play(&"spin"))
	EventBus.milk_collected.connect(func(_c: int) -> void: play(&"milk"))
	EventBus.lane_changed.connect(func(_l: int) -> void: play(&"lane_shift"))
	EventBus.sleepy.connect(func() -> void: play(&"yawn"))
	EventBus.event_progress_changed.connect(func(_p: int, _t: int, regressed: bool) -> void:
		play(&"event_fail" if regressed else &"event_tick")
	)
	EventBus.event_completed.connect(func(_e: StringName, _st: StringName) -> void:
		play(&"event_complete")
	)
	EventBus.goal_reached.connect(func() -> void:
		play(&"giggle", 1.05)
		play(&"camera_flash")
	)


func start_music() -> void:
	if _music_started:
		return
	_music_started = true
	if _music_bed.stream != null:
		_music_bed.play()
	if _music_hall.stream != null:
		_music_hall.play()
	if _music_kitch.stream != null:
		_music_kitch.play()
	_update_music_mix()


func _update_music_mix() -> void:
	if not _music_started:
		return
	var hall_target: float = MUSIC_ACTIVE_DB if _current_stage in [&"stand", &"walk"] else MUSIC_SILENT_DB
	var kitch_target: float = MUSIC_ACTIVE_DB if _current_stage == &"walk" else MUSIC_SILENT_DB
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_music_bed, "volume_db", MUSIC_ACTIVE_DB, 0.8)
	tw.tween_property(_music_hall, "volume_db", hall_target, 0.8)
	tw.tween_property(_music_kitch, "volume_db", kitch_target, 0.8)


func _on_step_taken(_side: int, grade: StringName, combo: int) -> void:
	if grade in [&"same_hand", &"too_fast"]:
		play(&"step_bad", _rng.randf_range(0.95, 1.05))
		return
	var key: StringName = &"step_%s" % String(_current_stage)
	if not _streams.has(key):
		key = &"step_crawl"
	var pitch: float = 1.0
	if grade == &"perfect":
		pitch = 1.12 + minf(float(combo), 10.0) * 0.015
		if combo > 0 and combo % 5 == 0:
			play(&"giggle", 1.0, -3.0)
	elif grade == &"early" or grade == &"late":
		pitch = 0.84
	play(key, pitch)


func play(sfx_name: StringName, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = pitch_scale
	p.volume_db = volume_db
	p.play()


func set_baby_world_x(world_x: float) -> void:
	_baby_world_x = world_x


func _process(delta: float) -> void:
	if not GameState.run_active or GameState.is_paused:
		return
	if _door_bonus_timer > 0.0:
		_door_bonus_timer = maxf(0.0, _door_bonus_timer - delta)
	_update_compass_bus()
	_compass_timer -= delta
	if _compass_timer <= 0.0:
		_trigger_parent_call()
		var interval: Array = Config.audio_compass()["call_interval_sec"]
		_compass_timer = _rng.randf_range(float(interval[0]), float(interval[1]))


func get_compass_clarity() -> float:
	var compass: Dictionary = Config.audio_compass()
	var dist_to_goal: float = maxf(0.0, Config.goal_world_x() - _baby_world_x)
	var audible_dist: float = float(compass["audible_start_distance"])
	return clampf(1.0 - dist_to_goal / audible_dist, 0.0, 1.0)


func _update_compass_bus() -> void:
	var compass: Dictionary = Config.audio_compass()
	var t: float = get_compass_clarity()
	var vol_db: float = lerpf(float(compass["volume_db_far"]), float(compass["volume_db_near"]), t)
	if _door_bonus_timer > 0.0:
		vol_db += float(compass["door_open_clarity_bonus_db"])
	var cutoff: float = lerpf(float(compass["lowpass_hz_far"]), float(compass["lowpass_hz_near"]), t)

	var voice_idx: int = AudioServer.get_bus_index("Voice")
	if voice_idx >= 0:
		AudioServer.set_bus_volume_db(voice_idx, vol_db)
		if AudioServer.get_bus_effect_count(voice_idx) > 0:
			var fx: AudioEffect = AudioServer.get_bus_effect(voice_idx, 0)
			if fx is AudioEffectLowPassFilter:
				(fx as AudioEffectLowPassFilter).cutoff_hz = cutoff


func _trigger_parent_call() -> void:
	if _parent_streams.is_empty():
		return
	var idx: int = _rng.randi_range(0, _parent_streams.size() - 1)
	_voice_player.stream = _parent_streams[idx]
	_voice_player.play()
	var caption: String = PARENT_CAPTIONS[idx % PARENT_CAPTIONS.size()]
	EventBus.parent_called.emit(caption, get_compass_clarity())
