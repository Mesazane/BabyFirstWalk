class_name HouseHud
extends CanvasLayer
## House-mode HUD (D-025): energy bar, golden items, room toast, captions and a control card for the
## current phase. ASCII text only (the web build has no glyph fallback font).
## Button names follow the last used device (InputDevice, D-029); a small drawn gamepad badge shows
## while a controller is connected (lit when it is the active device).

const BROWN := Color("#4A3428")
const CREAM := Color("#FFF4E0")

const CRAWL_HELP := "CRAWL  -  hold a button to lift that limb, release to put it down\n[{limb_lh}] left hand   [{limb_rh}] right hand   [{limb_lk}] left knee   [{limb_rk}] right knee\nThe lifted limb reaches toward the {aim}. Never lift two limbs on the same side!   [{call_mom}] call Mama"
const RUN_HELP := "RUN  -  tap [{limb_lk}] [{limb_rk}] in turn to stride, {aim} = where to run\nHold [{limb_lh}] / [{limb_rh}] to throw out the left / right arm and lean that way\nHold both to steady yourself (slower). Keep the dot inside the ring!   [{call_mom}] call Mama"
const STAND_HELP := "Bean is pulling up to stand..."

var _energy_bar: ProgressBar
var _energy_label: Label
var _items: Dictionary = {}
var _room_label: Label
var _caption: Label
var _help: Label
var _room_tw: Tween = null
var _cap_tw: Tween = null
var _phase: StringName = &"crawl"
var _pad_badge: GamepadBadge
var pause_btn: Button


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var energy_panel := _panel(root)
	_anchor(energy_panel, 0.0, 0.0, 18, 16, 290, 16)
	var ev := VBoxContainer.new()
	energy_panel.add_child(ev)
	_energy_label = _make_label("Energy", 18)
	ev.add_child(_energy_label)
	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(240, 18)
	_energy_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#E8D9C0")
	bg.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#8FD6C2")
	fill.set_corner_radius_all(8)
	_energy_bar.add_theme_stylebox_override("background", bg)
	_energy_bar.add_theme_stylebox_override("fill", fill)
	ev.add_child(_energy_bar)

	# Clickable pause (D-032), top-right; the treasures panel sits under it. No focus: Space / A must
	# keep calling Mama, never press this button.
	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.text = "|| Pause"
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 20)
	_anchor(pause_btn, 1.0, 0.0, -150, 16, -18, 60)
	pause_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause_btn.pressed.connect(GameState.toggle_pause)
	root.add_child(pause_btn)

	var items_panel := _panel(root)
	_anchor(items_panel, 1.0, 0.0, -330, 70, -18, 70)
	items_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var iv := VBoxContainer.new()
	items_panel.add_child(iv)
	iv.add_child(_make_label("Golden treasures", 18))
	for key in ["pacifier", "shoes"]:
		var l := _make_label("?  ???", 16)
		l.modulate = Color(1, 1, 1, 0.55)
		iv.add_child(l)
		_items[key] = l

	_room_label = _make_label("", 30)
	_anchor(_room_label, 0.5, 0.0, -300, 18, 300, 60)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_label.modulate.a = 0.0
	root.add_child(_room_label)

	_caption = _make_label("", 34)
	_anchor(_caption, 0.5, 0.5, -450, -200, 450, -140)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.modulate.a = 0.0
	root.add_child(_caption)

	var help_panel := _panel(root)
	_anchor(help_panel, 0.5, 1.0, -440, -16, 440, -16)
	help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help = _make_label("", 17)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_panel.add_child(_help)

	_pad_badge = GamepadBadge.new()
	_anchor(_pad_badge, 0.0, 0.0, 18, 98, 18 + GamepadBadge.SIZE.x, 98 + GamepadBadge.SIZE.y)
	root.add_child(_pad_badge)

	set_phase(_phase)
	refresh_device()
	InputDevice.device_changed.connect(func(_g: bool) -> void: refresh_device())
	InputDevice.pads_changed.connect(func(_n: int) -> void: refresh_device())


## Re-reads the active device: help text button names and the controller badge.
func refresh_device() -> void:
	set_phase(_phase)
	_pad_badge.visible = InputDevice.pad_count > 0
	_pad_badge.active = InputDevice.gamepad_active
	_pad_badge.queue_redraw()


func help_text() -> String:
	return _help.text


## Pins `c` to one anchor point with explicit offsets (the rect grows from there).
static func _anchor(c: Control, ax: float, ay: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


func _panel(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CREAM, 0.9)
	sb.border_color = BROWN
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", BROWN)
	l.add_theme_color_override("font_outline_color", CREAM)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func set_energy(value: float, max_value: float, resting: bool) -> void:
	_energy_bar.max_value = max_value
	_energy_bar.value = value
	_energy_label.text = "Energy  (resting...)" if resting else "Energy"
	var fill := _energy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = Color("#FF6B6B") if value < max_value * 0.25 else Color("#8FD6C2")


func set_phase(phase: StringName) -> void:
	_phase = phase
	var keys: Dictionary = InputDevice.labels()
	match phase:
		&"crawl":
			_help.text = CRAWL_HELP.format(keys)
		&"stand":
			_help.text = STAND_HELP
		&"run", &"call":
			_help.text = RUN_HELP.format(keys)
		&"goal":
			_help.text = "Hug!"


func set_item(key: String, label: String, effect: String) -> void:
	if _items.has(key):
		var l: Label = _items[key]
		l.text = "*  %s  (%s)" % [label, effect]
		l.modulate = Color("#C8961E")


func show_room(text: String) -> void:
	_room_label.text = text
	if _room_tw != null:
		_room_tw.kill()
	_room_tw = create_tween()
	_room_tw.tween_property(_room_label, "modulate:a", 1.0, 0.25)
	_room_tw.tween_interval(1.6)
	_room_tw.tween_property(_room_label, "modulate:a", 0.0, 0.6)


func show_caption(text: String, seconds: float = 2.4) -> void:
	_caption.text = text
	if _cap_tw != null:
		_cap_tw.kill()
	_cap_tw = create_tween()
	_cap_tw.tween_property(_caption, "modulate:a", 1.0, 0.2)
	_cap_tw.tween_interval(seconds)
	_cap_tw.tween_property(_caption, "modulate:a", 0.0, 0.5)
