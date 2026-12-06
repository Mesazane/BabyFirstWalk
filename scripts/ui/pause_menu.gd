class_name PauseMenu
extends CanvasLayer
## Pause menu: Resume, How to Play (D-032), Volume, Restart Run, Quit to Title. Fully usable with a
## controller (D-029): Resume takes focus when it opens, D-pad / stick move, A presses, B or
## Start / Esc / P resumes. How to Play opens the tutorial slides on top; closing them returns here.

@onready var resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var volume_slider: HSlider = $Center/Panel/VBox/VolumeRow/VolumeSlider
@onready var restart_btn: Button = $Center/Panel/VBox/ActionRow/RestartButton
@onready var title_btn: Button = $Center/Panel/VBox/ActionRow/TitleButton

var howto_btn: Button
var tutorial: TutorialPopup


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

	howto_btn = Button.new()
	howto_btn.name = "HowToPlayButton"
	howto_btn.text = "How to Play"
	howto_btn.custom_minimum_size = Vector2(0, 46)
	howto_btn.add_theme_font_size_override("font_size", 22)
	resume_btn.add_sibling(howto_btn)
	tutorial = TutorialPopup.new()
	add_child(tutorial)
	howto_btn.pressed.connect(tutorial.open)
	tutorial.closed.connect(func() -> void:
		GameState.mark_tutorial_seen()
		if visible:
			UiFocus.grab_later(howto_btn)
	)

	EventBus.pause_requested.connect(_on_pause_requested)


## Esc / P / Start or B (ui_cancel) closes the menu again: gameplay nodes stop receiving input while
## the tree is paused.
func _unhandled_input(event: InputEvent) -> void:
	if tutorial.visible:
		return  # the slides handle B / Esc themselves; Start must not resume underneath them
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		GameState.set_paused(false)
		get_viewport().set_input_as_handled()


func _on_pause_requested(paused: bool) -> void:
	visible = paused and GameState.run_active
	if not visible:
		tutorial.close()
	if visible:
		volume_slider.set_value_no_signal(GameState.master_volume)
		UiFocus.grab_later(resume_btn)
	elif is_inside_tree():
		# A hidden button must not keep focus: Space / A would press it instead of calling Mama.
		get_viewport().gui_release_focus()
