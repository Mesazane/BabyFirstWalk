class_name SettingsPanel
extends ModalPanel
## Main menu > Settings (D-032): master volume and Reset Save Data. Reset asks first (Cancel has the
## focus, so a stray A press never wipes anything); it clears the best time, achievements and the
## tutorial flag through GameState.reset_save() and emits `save_reset` so the menu can refresh.
## Texts: data/house.json "settings_menu".

signal save_reset

var volume_slider: HSlider
var volume_value: Label
var reset_btn: Button
var confirm_row: HBoxContainer
var confirm_label: Label
var yes_btn: Button
var cancel_btn: Button
var close_btn: Button
var status_label: Label


func _build() -> void:
	title_label.text = "Settings"
	var vrow := HBoxContainer.new()
	vrow.add_theme_constant_override("separation", 14)
	vrow.add_child(make_label("Volume", 24))
	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(260, 32)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_slider.value_changed.connect(_on_volume)
	vrow.add_child(volume_slider)
	volume_value = make_label("100%", 20)
	volume_value.custom_minimum_size.x = 64
	vrow.add_child(volume_value)
	content.add_child(vrow)

	reset_btn = make_button("Reset Save Data", 260)
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_btn.pressed.connect(_ask_reset)
	content.add_child(reset_btn)
	confirm_label = make_label(str(_texts().get("reset_confirm", "Erase all save data?")), 18, Color("#B5524A"))
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_label.custom_minimum_size.x = 440
	content.add_child(confirm_label)
	confirm_row = HBoxContainer.new()
	confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_row.add_theme_constant_override("separation", 14)
	yes_btn = make_button("Yes, reset", 170)
	yes_btn.pressed.connect(_do_reset)
	cancel_btn = make_button("Cancel", 170)
	cancel_btn.pressed.connect(_cancel_reset)
	confirm_row.add_child(yes_btn)
	confirm_row.add_child(cancel_btn)
	content.add_child(confirm_row)
	status_label = make_label("", 18, Color("#3C8C6E"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(status_label)

	close_btn = make_button("Close", 200)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	first_focus = volume_slider


func _texts() -> Dictionary:
	return HouseConfig.section("settings_menu")


func _on_open() -> void:
	volume_slider.set_value_no_signal(GameState.master_volume)
	_show_volume(GameState.master_volume)
	status_label.text = ""
	_set_confirm(false)


func _on_volume(v: float) -> void:
	GameState.set_master_volume(v)
	_show_volume(v)


func _show_volume(v: float) -> void:
	volume_value.text = "%d%%" % roundi(v * 100.0)


func is_confirming() -> bool:
	return confirm_row.visible


func _set_confirm(on: bool) -> void:
	confirm_label.visible = on
	confirm_row.visible = on
	reset_btn.visible = not on


func _ask_reset() -> void:
	status_label.text = ""
	_set_confirm(true)
	UiFocus.grab_later(cancel_btn)


func _cancel_reset() -> void:
	_set_confirm(false)
	UiFocus.grab_later(reset_btn)


func _do_reset() -> void:
	GameState.reset_save()
	_set_confirm(false)
	status_label.text = str(_texts().get("reset_done", "Save data cleared."))
	UiFocus.grab_later(reset_btn)
	save_reset.emit()


## B / Esc backs out of the confirmation first, then closes.
func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and is_confirming():
		get_viewport().set_input_as_handled()
		_cancel_reset()
		return
	super._unhandled_input(event)
