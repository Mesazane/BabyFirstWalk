class_name PauseMenu
extends CanvasLayer
## Pause menu: Resume, How to Play (D-032), Settings (keybinds, D-034), Volume, Restart Run, Quit to
## Title. Fully usable with a controller (D-029): Resume takes focus when it opens, D-pad / stick move,
## A presses, B or Start / Esc resumes. How to Play and Settings open on top; closing them returns
## here. Look (D-034): paper card, sticker title, mint Resume, key hints under the buttons.

@onready var resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var volume_slider: VolumeSlider = $Center/Panel/VBox/VolumeRow/VolumeSlider
@onready var restart_btn: Button = $Center/Panel/VBox/ActionRow/RestartButton
@onready var title_btn: Button = $Center/Panel/VBox/ActionRow/TitleButton

var howto_btn: Button
var settings_btn: Button
var tutorial: TutorialPopup
var settings_panel: SettingsPanel
var hint_bar: HintBar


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

	howto_btn = _add_button("HowToPlayButton", "How to Play", resume_btn)
	settings_btn = _add_button("SettingsButton", "Settings", howto_btn)
	tutorial = TutorialPopup.new()
	add_child(tutorial)
	howto_btn.pressed.connect(tutorial.open)
	tutorial.closed.connect(func() -> void:
		GameState.mark_tutorial_seen()
		if visible:
			UiFocus.grab_later(howto_btn)
	)
	settings_panel = SettingsPanel.new()
	settings_panel.layer = 26  # above this menu (20)
	add_child(settings_panel)
	settings_btn.pressed.connect(settings_panel.open)
	settings_panel.closed.connect(func() -> void:
		volume_slider.set_value_no_signal(GameState.master_volume)
		if visible:
			UiFocus.grab_later(settings_btn)
	)
	_restyle()

	EventBus.pause_requested.connect(_on_pause_requested)


## Esc / Start or B (ui_cancel) closes the menu again: gameplay nodes stop receiving input while
## the tree is paused.
func _add_button(node_name: String, text: String, after: Control) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	after.add_sibling(b)
	return b


## D-034 look on the nodes of pause_menu.tscn: paper card, sticker title, key hints at the bottom.
func _restyle() -> void:
	($Backdrop as ColorRect).color = UiKit.BACKDROP
	var panel := $Center/Panel as PanelContainer
	panel.add_theme_stylebox_override("panel", UiKit.panel_box())
	var vbox := $Center/Panel/VBox as VBoxContainer
	vbox.add_theme_constant_override("separation", 14)
	var old_title := $Center/Panel/VBox/Title as Label
	var stamp := Stamp.new(old_title.text, 34, UiKit.PAPER, -2.0)
	stamp.name = "TitleStamp"
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(stamp)
	vbox.move_child(stamp, 0)
	old_title.queue_free()
	resume_btn.theme_type_variation = UiKit.PRIMARY
	for b: Button in [resume_btn, howto_btn, settings_btn, restart_btn, title_btn]:
		b.remove_theme_font_size_override("font_size")
	($Center/Panel/VBox/VolumeRow/Label as Label).add_theme_color_override("font_color", UiKit.INK)
	vbox.add_child(UiKit.divider())
	hint_bar = HintBar.new([["pause", "resume"], ["nav", "move"], ["adjust", "volume"], ["accept", "select"]], 16, 26.0)
	vbox.add_child(hint_bar)


func _unhandled_input(event: InputEvent) -> void:
	if tutorial.visible or settings_panel.visible:
		return  # the modal handles B / Esc itself; Start must not resume underneath it
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		GameState.set_paused(false)
		get_viewport().set_input_as_handled()


func _on_pause_requested(paused: bool) -> void:
	visible = paused and GameState.run_active
	if not visible:
		tutorial.close()
		settings_panel.close()
	if visible:
		volume_slider.set_value_no_signal(GameState.master_volume)
		UiFocus.grab_later(resume_btn)
	elif is_inside_tree():
		# A hidden button must not keep focus: Space / A would press it instead of calling Mama.
		get_viewport().gui_release_focus()
