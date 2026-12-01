class_name PauseMenu
extends CanvasLayer
## Pause menu with Resume, Assist Mode, Shake, Vignette, Subtitles, Touch Mode, Volume, Restart, Title.

@onready var resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var assist_check: CheckButton = $Center/Panel/VBox/AssistCheck
@onready var shake_check: CheckButton = $Center/Panel/VBox/ShakeCheck
@onready var vignette_check: CheckButton = $Center/Panel/VBox/VignetteCheck
@onready var subtitles_check: CheckButton = $Center/Panel/VBox/SubtitlesCheck
@onready var touch_btn: Button = $Center/Panel/VBox/TouchModeButton
@onready var volume_slider: HSlider = $Center/Panel/VBox/VolumeRow/VolumeSlider
@onready var restart_btn: Button = $Center/Panel/VBox/ActionRow/RestartButton
@onready var title_btn: Button = $Center/Panel/VBox/ActionRow/TitleButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	resume_btn.pressed.connect(func() -> void: GameState.set_paused(false))
	assist_check.toggled.connect(func(v: bool) -> void: GameState.set_assist_enabled(v))
	shake_check.toggled.connect(func(v: bool) -> void: GameState.screen_shake_enabled = v)
	vignette_check.toggled.connect(func(v: bool) -> void: GameState.vignette_enabled = v)
	subtitles_check.toggled.connect(func(v: bool) -> void: GameState.subtitles_enabled = v)
	touch_btn.pressed.connect(_cycle_touch_mode)
	volume_slider.value_changed.connect(func(val: float) -> void: GameState.set_master_volume(val))
	restart_btn.pressed.connect(func() -> void:
		GameState.set_paused(false)
		EventBus.restart_requested.emit()
	)
	title_btn.pressed.connect(func() -> void:
		GameState.stop_run()
		EventBus.title_requested.emit()
	)

	EventBus.pause_requested.connect(_on_pause_requested)


func _on_pause_requested(paused: bool) -> void:
	visible = paused and GameState.run_active
	if visible:
		_sync_ui()


func _cycle_touch_mode() -> void:
	var nxt: int = (GameState.touch_controls_mode + 1) % 3
	GameState.set_touch_controls_mode(nxt)
	_sync_ui()


func _sync_ui() -> void:
	assist_check.button_pressed = GameState.assist_enabled
	shake_check.button_pressed = GameState.screen_shake_enabled
	vignette_check.button_pressed = GameState.vignette_enabled
	subtitles_check.button_pressed = GameState.subtitles_enabled
	volume_slider.value = GameState.master_volume
	var mode_names: Array[String] = ["Auto", "On", "Off"]
	touch_btn.text = "Touch Controls: %s" % mode_names[GameState.touch_controls_mode]
