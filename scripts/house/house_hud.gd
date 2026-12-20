class_name HouseHud
extends CanvasLayer
## House-mode HUD (D-025, look D-034): energy bar, golden items, room sticker, captions and a control
## card for the current phase: a row of key-hint badges (HintBar) over one line of rules. ASCII text
## only (the web build has no glyph fallback font). Badges follow the last used device and the
## keybinds (InputDevice / KeyBindings, D-029 / D-034); a small drawn gamepad badge shows while a
## controller is connected (lit when it is the active device).

const BROWN := UiKit.INK
const CREAM := UiKit.PAPER

const CRAWL_HINTS: Array = [["limb_lh", "left hand"], ["limb_rh", "right hand"], ["limb_lk", "left knee"], ["limb_rk", "right knee"], ["call_mom", "call Mama"]]
const CRAWL_RULE := "CRAWL  -  hold to lift a limb, let go to put it down. It reaches toward the {aim}. Never lift two limbs on the same side!"
const RUN_HINTS: Array = [[["limb_lk", "limb_rk"], "stride (in turn)"], [["limb_lh", "limb_rh"], "arm out / lean"], ["aim", "steer"], ["call_mom", "call Mama"]]
const RUN_RULE := "RUN  -  hold both arms to steady yourself (slower). Keep the dot inside the ring!"
const STAND_HELP := "Bean is pulling up to stand..."

var _energy_bar: ProgressBar
var _energy_label: Label
var _items: Dictionary = {}
var _room_stamp: Stamp
var _caption: Label
var _help: Label
var _hint_bar: HintBar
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
	_energy_label = UiKit.display_label("Energy", 18)
	ev.add_child(_energy_label)
	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(240, 18)
	_energy_bar.show_percentage = false
	_energy_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.MINT, UiKit.R_SMALL, UiKit.INK_SMALL, Vector2.ZERO, Vector2.ZERO))
	ev.add_child(_energy_bar)

	# Clickable pause (D-032), top-right, with the pause key badge (D-034); the treasures panel sits
	# under it. No focus: Space / A must keep calling Mama, never press this button.
	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.text = "Pause"
	pause_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.add_theme_font_size_override("font_size", 20)
	_anchor(pause_btn, 1.0, 0.0, -176, 14, -18, 60)
	pause_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pause_btn.pressed.connect(GameState.toggle_pause)
	root.add_child(pause_btn)
	var pause_key := KeyHint.new("pause", 26.0)
	pause_key.first_only = true
	pause_key.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	pause_key.offset_left = 10
	pause_key.offset_right = 74
	pause_btn.add_child(pause_key)

	var items_panel := _panel(root)
	_anchor(items_panel, 1.0, 0.0, -330, 74, -18, 74)
	items_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var iv := VBoxContainer.new()
	items_panel.add_child(iv)
	iv.add_child(UiKit.display_label("Golden treasures", 18))
	for key in HouseLevel.golden_keys(HouseConfig.section("golden_items")):  # every treasure of the level (D-050)
		var l := _make_label("?  ???", 16)
		l.modulate = Color(1, 1, 1, 0.55)
		iv.add_child(l)
		_items[key] = l

	_room_stamp = Stamp.new("", 28, UiKit.SKY, -2.0)
	_anchor(_room_stamp, 0.5, 0.0, -300, 14, 300, 74)
	_room_stamp.modulate.a = 0.0
	root.add_child(_room_stamp)

	_caption = UiKit.display_label("", 34, UiKit.PAPER, 12)
	_anchor(_caption, 0.5, 0.5, -450, -200, 450, -140)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.modulate.a = 0.0
	root.add_child(_caption)

	var help_panel := _panel(root)
	_anchor(help_panel, 0.5, 1.0, -460, -16, 460, -16)
	help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	help_panel.add_child(hv)
	_hint_bar = HintBar.new([], 16, 26.0)
	hv.add_child(_hint_bar)
	_help = UiKit.label("", 15, UiKit.MUTED.darkened(0.2))
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_help)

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


## The control card as plain text: "[Q] left hand   [E] right hand ...", then the rule line.
func help_text() -> String:
	var hints: String = _hint_bar.plain_text() if _hint_bar.visible else ""
	return _help.text if hints == "" else hints + "\n" + _help.text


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
	p.add_theme_stylebox_override("panel", UiKit.hud_box())
	parent.add_child(p)
	return p


func _make_label(text: String, size: int) -> Label:
	return UiKit.label(text, size, BROWN)


func set_energy(value: float, max_value: float, resting: bool) -> void:
	_energy_bar.max_value = max_value
	_energy_bar.value = value
	_energy_label.text = "Energy  (resting...)" if resting else "Energy"
	var fill := _energy_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = UiKit.CORAL if value < max_value * 0.25 else UiKit.MINT


func set_phase(phase: StringName) -> void:
	_phase = phase
	var keys: Dictionary = InputDevice.labels()
	keys["aim"] = str(keys.get("aim", "")).to_lower()
	match phase:
		&"crawl":
			_set_help(CRAWL_HINTS, CRAWL_RULE.format(keys))
		&"stand":
			_set_help([], STAND_HELP)
		&"run", &"call":
			_set_help(RUN_HINTS, RUN_RULE.format(keys))
		&"goal":
			_set_help([], "Hug!")


func _set_help(hints: Array, rule: String) -> void:
	if hints != _hint_bar.entries:
		_hint_bar.set_entries(hints)
	_hint_bar.visible = not hints.is_empty()
	_help.text = rule


func set_item(key: String, label: String, effect: String) -> void:
	if _items.has(key):
		var l: Label = _items[key]
		l.text = "*  %s  (%s)" % [label, effect]
		l.add_theme_color_override("font_color", UiKit.dark_of(UiKit.GOLD))
		l.modulate = Color.WHITE


func show_room(text: String) -> void:
	_room_stamp.set_text(text)
	if _room_tw != null:
		_room_tw.kill()
	_room_tw = create_tween()
	_room_tw.tween_property(_room_stamp, "modulate:a", 1.0, 0.25)
	_room_tw.tween_interval(1.6)
	_room_tw.tween_property(_room_stamp, "modulate:a", 0.0, 0.6)


func show_caption(text: String, seconds: float = 2.4) -> void:
	_caption.text = text
	if _cap_tw != null:
		_cap_tw.kill()
	_cap_tw = create_tween()
	_cap_tw.tween_property(_caption, "modulate:a", 1.0, 0.2)
	_cap_tw.tween_interval(seconds)
	_cap_tw.tween_property(_caption, "modulate:a", 0.0, 0.5)
