class_name SettingsPanel
extends ModalPanel
## Settings (D-032, tabs and keybinds D-034), from the main menu and the pause menu. Tabs on the left,
## the page on the right:
##   General     master volume (LT / RT or - / +, D-036) and Reset Save Data (asks first; Cancel focused)
##   Keyboard    one row per rebindable action: press the key badge, then the new key (Esc cancels)
##   Controller  the same for controller buttons (any button cancels after listen_timeout_sec)
## Focusing a tab shows its page (D-pad up / down in the tab column); right moves into the page.
## Reset Keys / Reset Buttons restore the defaults of that page only. Texts: data/house.json
## "settings_menu".

signal save_reset

const TABS: Array[String] = ["General", "Keyboard", "Controller"]
const GENERAL := 0
const KEYBOARD := 1
const CONTROLLER := 2

var tabs: Array[Button] = []
var pages: Array[VBoxContainer] = []
var active_tab: int = GENERAL

var volume_slider: VolumeSlider
var volume_value: Label
var reset_btn: Button
var confirm_row: HBoxContainer
var confirm_label: Label
var yes_btn: Button
var cancel_btn: Button
var close_btn: Button
var status_label: Label

var key_buttons: Dictionary = {}  ## action -> Button (keyboard page)
var pad_buttons: Dictionary = {}  ## action -> Button (controller page)
var key_status: Label
var pad_status: Label
var reset_keys_btn: Button
var reset_pads_btn: Button

## Rebind in progress: the action, and whether it waits for a controller button.
var listening: String = ""
var listening_pad: bool = false
var _listen_t: float = 0.0


func _init() -> void:
	card_min_width = 860.0


func _texts() -> Dictionary:
	return HouseConfig.section("settings_menu")


func _hints() -> Array:
	return [["nav", "move"], ["accept", "select / rebind"], ["adjust", "volume"], ["back", "close"]]


func _build() -> void:
	title_label.text = "Settings"
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	content.add_child(body)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size.x = 200
	body.add_child(col)
	var well := PanelContainer.new()
	well.add_theme_stylebox_override("panel", UiKit.well_box())
	well.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	well.custom_minimum_size = Vector2(560, 440)  # fixed: the card keeps its size between tabs
	body.add_child(well)
	var stack := MarginContainer.new()  # pages overlap; only the active one is visible
	well.add_child(stack)
	for i in TABS.size():
		var t := make_button(TABS[i], 200)
		t.name = "Tab" + TABS[i]
		t.focus_entered.connect(show_tab.bind(i))
		t.pressed.connect(show_tab.bind(i))
		col.add_child(t)
		tabs.append(t)
		var p := VBoxContainer.new()
		p.add_theme_constant_override("separation", 8)
		stack.add_child(p)
		pages.append(p)
	_build_general(pages[GENERAL])
	_build_bindings(pages[KEYBOARD], false)
	_build_bindings(pages[CONTROLLER], true)

	close_btn = make_button("Close", 200, true)
	close_btn.pressed.connect(close)
	footer.add_child(close_btn)
	first_focus = volume_slider
	InputDevice.bindings_changed.connect(_refresh_bindings)
	InputDevice.pads_changed.connect(_on_pads_changed)
	show_tab(GENERAL)


func _heading(page: VBoxContainer, text: String) -> void:
	page.add_child(UiKit.display_label(text, 26))


func _row(page: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := make_label(title, 20)
	l.custom_minimum_size.x = 230
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	page.add_child(row)
	return row


# --- General -------------------------------------------------------------------------------------

func _build_general(page: VBoxContainer) -> void:
	_heading(page, "General")
	var vrow := _row(page, "Volume")
	volume_slider = VolumeSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.custom_minimum_size = Vector2(200, 34)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume_slider.value_changed.connect(_on_volume)
	vrow.add_child(volume_slider)
	volume_value = UiKit.display_label("100%", 20)
	volume_value.custom_minimum_size.x = 64
	volume_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vrow.add_child(volume_value)

	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	page.add_child(gap)
	reset_btn = make_button("Reset Save Data", 260)
	reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset_btn.pressed.connect(_ask_reset)
	page.add_child(reset_btn)
	confirm_label = make_label(str(_texts().get("reset_confirm", "Erase all save data?")), 18, UiKit.CORAL_PRESSED)
	confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_label.custom_minimum_size.x = 440
	page.add_child(confirm_label)
	confirm_row = HBoxContainer.new()
	confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_row.add_theme_constant_override("separation", 16)
	yes_btn = make_button("Yes, reset", 170)
	yes_btn.theme_type_variation = UiKit.DANGER
	yes_btn.pressed.connect(_do_reset)
	cancel_btn = make_button("Cancel", 170)
	cancel_btn.pressed.connect(_cancel_reset)
	confirm_row.add_child(yes_btn)
	confirm_row.add_child(cancel_btn)
	page.add_child(confirm_row)
	status_label = make_label("", 18, UiKit.MINT_PRESSED.darkened(0.3))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(status_label)
	page.add_child(make_label(str(_texts().get("general_note", "")), 16, UiKit.MUTED))
	(page.get_child(page.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


# --- Keyboard / Controller -----------------------------------------------------------------------

func _build_bindings(page: VBoxContainer, pad: bool) -> void:
	_heading(page, "Controller" if pad else "Keyboard")
	var status := make_label("", 16, UiKit.MUTED)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(status)
	var names: Dictionary = _texts().get("actions", {}) as Dictionary
	for a in (KeyBindings.ACTIONS if pad else KeyBindings.KEY_ACTIONS):
		var row := _row(page, str(names.get(a, a)))
		var b := make_button("", 220)
		b.name = ("Pad_" if pad else "Key_") + a
		b.custom_minimum_size = Vector2(220, 40)
		var hint := KeyHint.new(a, 30.0, 1 if pad else 0)
		hint.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(hint)
		b.pressed.connect(begin_listen.bind(a, pad))
		row.add_child(b)
		(pad_buttons if pad else key_buttons)[a] = b
	var reset := make_button("Reset Buttons" if pad else "Reset Keys", 220)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reset.pressed.connect(_reset_page.bind(pad))
	page.add_child(reset)
	if pad:
		pad_status = status
		reset_pads_btn = reset
	else:
		key_status = status
		reset_keys_btn = reset


func _reset_page(pad: bool) -> void:
	cancel_listen()
	if pad:
		KeyBindings.reset_pads()
	else:
		KeyBindings.reset_keys()
	_set_status(pad, str(_texts().get("reset_binds_done", "Back to the default buttons.")))


func _set_status(pad: bool, text: String) -> void:
	(pad_status if pad else key_status).text = text


func _idle_status(pad: bool) -> String:
	if pad:
		var key: String = "pad_connected" if InputDevice.pad_count > 0 else "pad_missing"
		return str(_texts().get(key, ""))
	return str(_texts().get("key_note", ""))


func _on_pads_changed(_n: int) -> void:
	if listening == "":
		_set_status(true, _idle_status(true))


## Waits for the next key (or controller button) for `action`.
func begin_listen(action: String, pad: bool) -> void:
	if listening != "":
		return
	if pad and InputDevice.pad_count == 0:
		_set_status(true, str(_texts().get("pad_missing", "")))
		return
	listening = action
	listening_pad = pad
	_listen_t = 0.0
	var b: Button = (pad_buttons if pad else key_buttons)[action]
	(b.get_child(0) as KeyHint).visible = false
	b.text = "Press..."
	var names: Dictionary = _texts().get("actions", {}) as Dictionary
	_set_status(pad, str(_texts().get("listen_pad" if pad else "listen_key", "")).format({"action": names.get(action, action)}))


func cancel_listen() -> void:
	if listening == "":
		return
	_end_listen()
	_set_status(listening_pad, _idle_status(listening_pad))


func _end_listen() -> void:
	var b: Button = (pad_buttons if listening_pad else key_buttons)[listening]
	b.text = ""
	(b.get_child(0) as KeyHint).visible = true
	listening = ""
	UiFocus.grab_later(b)
	_refresh_bindings()


## Applies a key / button chosen while listening (also called by tests).
func apply_listen(value: String) -> void:
	if listening == "":
		return
	var pad: bool = listening_pad
	var action: String = listening
	var res: Dictionary = KeyBindings.set_pad(action, value) if pad else KeyBindings.set_key(action, value)
	_end_listen()
	var names: Dictionary = _texts().get("actions", {}) as Dictionary
	if not bool(res["ok"]):
		_set_status(pad, str(_texts().get("bind_reserved", "That key is taken.")))
	elif str(res["swapped"]) != "":
		_set_status(pad, str(_texts().get("bind_swapped", "")).format({"other": names.get(res["swapped"], res["swapped"])}))
	else:
		_set_status(pad, _idle_status(pad))


func _process(delta: float) -> void:
	if listening == "":
		return
	_listen_t += delta
	if _listen_t > float(_texts().get("listen_timeout_sec", 5.0)):
		cancel_listen()


## While listening, every input goes to the rebind (the menu does not move or close).
func _input(event: InputEvent) -> void:
	if not visible or listening == "":
		return
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()
	if _listen_t < float(_texts().get("listen_grace_sec", 0.15)):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE:
			cancel_listen()
		elif not listening_pad:
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			apply_listen(OS.get_keycode_string(code))
		return
	if not listening_pad:
		return
	if event is InputEventJoypadButton and event.pressed:
		var n: String = KeyBindings.pad_button_from_index((event as InputEventJoypadButton).button_index)
		if n != "":
			apply_listen(n)
	elif event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis_value >= float(HouseConfig.section("gamepad").get("trigger_press", 0.55)):
			if m.axis == JOY_AXIS_TRIGGER_LEFT:
				apply_listen("L2")
			elif m.axis == JOY_AXIS_TRIGGER_RIGHT:
				apply_listen("R2")


func _refresh_bindings() -> void:
	for d in [key_buttons, pad_buttons]:
		for a in d.keys():
			((d[a] as Button).get_child(0) as KeyHint).refresh()


# --- tabs ----------------------------------------------------------------------------------------

func show_tab(i: int) -> void:
	if i != active_tab:
		cancel_listen()
	active_tab = i
	for k in pages.size():
		pages[k].visible = k == i
		tabs[k].theme_type_variation = UiKit.PRIMARY if k == i else &""
	var first: Control = _first_item(i)
	for t in tabs:
		t.focus_neighbor_right = t.get_path_to(first) if first != null else NodePath()
	# Left from anything in the page goes back to its tab: a geometric search could otherwise land on
	# a menu button behind this modal (D-036).
	for c in _page_items(i):
		c.focus_neighbor_left = c.get_path_to(tabs[i])
	volume_slider.focus_neighbor_right = NodePath(".")
	if i == GENERAL:
		_set_confirm(false)
	else:
		_set_status(i == CONTROLLER, _idle_status(i == CONTROLLER))


func _page_items(i: int) -> Array[Control]:
	var out: Array[Control] = []
	match i:
		GENERAL:
			out.append_array([volume_slider, reset_btn, yes_btn])  # Cancel's left stays Yes
		KEYBOARD:
			for b in key_buttons.values():
				out.append(b)
			out.append(reset_keys_btn)
		CONTROLLER:
			for b in pad_buttons.values():
				out.append(b)
			out.append(reset_pads_btn)
	return out


func _first_item(i: int) -> Control:
	match i:
		GENERAL:
			return volume_slider
		KEYBOARD:
			return key_buttons.get(KeyBindings.KEY_ACTIONS[0])
		CONTROLLER:
			return pad_buttons.get(KeyBindings.ACTIONS[0])
	return null


func _on_open() -> void:
	volume_slider.set_value_no_signal(GameState.master_volume)
	_show_volume(GameState.master_volume)
	status_label.text = ""
	show_tab(GENERAL)
	_refresh_bindings()


func close() -> void:
	cancel_listen()
	super.close()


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
