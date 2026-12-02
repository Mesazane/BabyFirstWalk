class_name PauseMenu
extends CanvasLayer
## Pause menu: Resume, Volume, Restart Run, Quit to Title.

@onready var resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var volume_slider: HSlider = $Center/Panel/VBox/VolumeRow/VolumeSlider
@onready var restart_btn: Button = $Center/Panel/VBox/ActionRow/RestartButton
@onready var title_btn: Button = $Center/Panel/VBox/ActionRow/TitleButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	resume_btn.pressed.connect(func() -> void: GameState.set_paused(false))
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


## Esc closes the menu again: gameplay nodes stop receiving input while the tree is paused.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		GameState.set_paused(false)
		get_viewport().set_input_as_handled()


func _on_pause_requested(paused: bool) -> void:
	visible = paused and GameState.run_active
	if visible:
		volume_slider.set_value_no_signal(GameState.master_volume)
