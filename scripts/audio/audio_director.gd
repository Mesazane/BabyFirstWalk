extends Node
## Three synced music layers (crawl -> run), the main-menu lullaby (D-041), pooled SFX playback and
## Mama's voice lines.

const MUSIC_SILENT_DB := -60.0
const MUSIC_ACTIVE_DB := -8.0
const SFX_POOL_SIZE := 12

const SFX_PATHS: Dictionary = {
	&"step_crawl": "res://assets/audio/step_crawl.wav",
	&"step_walk": "res://assets/audio/step_walk.wav",
	&"step_bad": "res://assets/audio/step_bad.wav",
	&"fall": "res://assets/audio/fall_boing.wav",
	&"bonk": "res://assets/audio/bonk.wav",
	&"milk": "res://assets/audio/milk_pop.wav",
	&"giggle": "res://assets/audio/giggle.wav",
	&"yawn": "res://assets/audio/yawn.wav",
	&"event_tick": "res://assets/audio/event_tick.wav",
	&"event_complete": "res://assets/audio/event_complete.wav",
	&"camera_flash": "res://assets/audio/camera_flash.wav",
	&"cat_meow": "res://assets/audio/cat_meow.wav",
	&"cat_hiss": "res://assets/audio/cat_hiss.wav",
}

const PARENT_CALL_PATHS: Array[String] = [
	"res://assets/audio/parent_call_1.wav",
	"res://assets/audio/parent_call_2.wav",
	"res://assets/audio/parent_call_4.wav",
	"res://assets/audio/parent_call_6.wav",
]

var _streams: Dictionary = {}
var _parent_streams: Array[AudioStream] = []
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _music_bed: AudioStreamPlayer
var _music_hall: AudioStreamPlayer
var _music_kitch: AudioStreamPlayer
var _music_started: bool = false
var _music_menu: AudioStreamPlayer
var _menu_tween: Tween
var _menu_on: bool = false
var _layers_out_tween: Tween
## Headless runs (smoke test, unit tests) hear nothing, and a stream still playing at quit shows up as a
## leak there, so the lullaby only plays with a real display; _menu_on still follows the menu.
var _menu_audible: bool = DisplayServer.get_name() != "headless"
var _current_stage: StringName = &"crawl"

var _voice_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_preload_streams()
	_setup_players()
	_open_voice_bus()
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

	_music_menu = AudioStreamPlayer.new()
	_music_menu.bus = &"Music"
	_music_menu.volume_db = MUSIC_SILENT_DB
	var menu_path: String = str(HouseConfig.section("main_menu").get("music", ""))
	if menu_path != "" and ResourceLoader.exists(menu_path):
		_music_menu.stream = load(menu_path)  # imported with loop_mode forward: loops on its own
	add_child(_music_menu)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = &"Voice"
	add_child(_voice_player)


## The Voice bus keeps a low-pass from the old distance compass; Mama is always heard clearly now.
func _open_voice_bus() -> void:
	var voice_idx: int = AudioServer.get_bus_index("Voice")
	if voice_idx < 0:
		return
	AudioServer.set_bus_volume_db(voice_idx, 0.0)
	for i in range(AudioServer.get_bus_effect_count(voice_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(voice_idx, i)
		if fx is AudioEffectLowPassFilter:
			(fx as AudioEffectLowPassFilter).cutoff_hz = 20000.0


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
		_fade_menu_music(false)
		start_music()
		_update_music_mix()
	)
	EventBus.stage_changed.connect(func(stage: StringName) -> void:
		_current_stage = stage
		_update_music_mix()
	)
	EventBus.room_entered.connect(func(_id: String, _disp: String) -> void:
		play(&"event_tick", 1.15, -4.0)
	)
	EventBus.goal_reached.connect(func() -> void:
		play(&"giggle", 1.05)
		play(&"camera_flash")
	)


func start_music() -> void:
	if _music_started:
		return
	_music_started = true
	if _layers_out_tween != null and _layers_out_tween.is_valid():
		_layers_out_tween.kill()  # back into a run before the menu fade-out finished
	for p in [_music_bed, _music_hall, _music_kitch]:
		if (p as AudioStreamPlayer).stream != null:
			(p as AudioStreamPlayer).play()
	_update_music_mix()


## Main menu: the game layers fade out and stop, the lullaby fades in (from the top if it was off).
func play_menu_music() -> void:
	_current_stage = &"crawl"
	if _music_started:
		_music_started = false
		_layers_out_tween = create_tween().set_parallel(true)
		for p: AudioStreamPlayer in [_music_bed, _music_hall, _music_kitch]:
			_layers_out_tween.tween_property(p, "volume_db", MUSIC_SILENT_DB, _menu_fade_sec())
		_layers_out_tween.chain().tween_callback(func() -> void:
			if not _music_started:
				for p: AudioStreamPlayer in [_music_bed, _music_hall, _music_kitch]:
					p.stop()
		)
	_fade_menu_music(true)


## True while the main menu wants its lullaby (and has the file).
func menu_music_playing() -> bool:
	return _menu_on


func _fade_menu_music(on: bool) -> void:
	_menu_on = on and _music_menu.stream != null
	if _music_menu.stream == null or not _menu_audible:
		return
	if _menu_tween != null and _menu_tween.is_valid():
		_menu_tween.kill()
	if on and not _music_menu.playing:
		_music_menu.volume_db = MUSIC_SILENT_DB
		_music_menu.play()
	if not on and not _music_menu.playing:
		return
	var target: float = float(HouseConfig.section("main_menu").get("music_db", MUSIC_ACTIVE_DB)) if on else MUSIC_SILENT_DB
	_menu_tween = create_tween()
	_menu_tween.tween_property(_music_menu, "volume_db", target, _menu_fade_sec())
	if not on:
		_menu_tween.tween_callback(_music_menu.stop)


func _menu_fade_sec() -> float:
	return float(HouseConfig.section("main_menu").get("music_fade_sec", 1.0))


## Bedroom layer always; the hallway layer joins while standing/running, the kitchen layer while running.
func _update_music_mix() -> void:
	if not _music_started:
		return
	var hall_target: float = MUSIC_ACTIVE_DB if _current_stage in [&"stand", &"walk"] else MUSIC_SILENT_DB
	var kitch_target: float = MUSIC_ACTIVE_DB if _current_stage == &"walk" else MUSIC_SILENT_DB
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_music_bed, "volume_db", MUSIC_ACTIVE_DB, 0.8)
	tw.tween_property(_music_hall, "volume_db", hall_target, 0.8)
	tw.tween_property(_music_kitch, "volume_db", kitch_target, 0.8)


func play(sfx_name: StringName, pitch_scale: float = 1.0, volume_db: float = 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = _streams[sfx_name]
	p.pitch_scale = pitch_scale
	p.volume_db = volume_db
	p.play()


## Plays one of Mama's voice lines.
func play_parent_voice() -> void:
	if _parent_streams.is_empty():
		return
	_voice_player.stream = _parent_streams[_rng.randi_range(0, _parent_streams.size() - 1)]
	_voice_player.play()
