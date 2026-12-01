class_name HudOverlay
extends CanvasLayer
## In-game HUD driving concrete nodes inside scenes/ui/hud.tscn (no runtime-only _draw).

const COL_OUTLINE := Color("#4A3428")
const COL_WARN := Color("#FF6B6B")
const WORRIED_WOBBLE := 0.7
const BOTTLE_FILL_HEIGHT := 70.0

@onready var milk_meter: Control = $Root/MilkMeter
@onready var milk_bottle_root: Control = $Root/MilkMeter/BottleVisual
@onready var milk_fill: ColorRect = $Root/MilkMeter/BottleVisual/FillClip/BottleFill
@onready var energy_label: Label = $Root/MilkMeter/EnergyLabel
@onready var combo_box: Control = $Root/ComboBox
@onready var combo_label: Label = $Root/ComboBox/ComboLabel
@onready var pause_btn: Button = $Root/PauseButton
@onready var parent_heart: Control = $Root/ParentHeart
@onready var parent_heart_poly: Polygon2D = $Root/ParentHeart/HeartPoly
@onready var subtitle_panel: PanelContainer = $Root/SubtitlePanel
@onready var subtitle_label: Label = $Root/SubtitlePanel/SubtitleLabel
@onready var vignette: Control = $Root/WobbleVignette
@onready var room_toast: PanelContainer = $Root/RoomToast
@onready var room_toast_label: Label = $Root/RoomToast/RoomToastLabel
@onready var door_sweep: ColorRect = $Root/DoorSweep
@onready var onboard_prompt: Label = $Root/OnboardPrompt
@onready var lane_hint: PanelContainer = $Root/LaneHint
@onready var lane_hint_label: Label = $Root/LaneHint/LaneHintLabel
@onready var event_panel: PanelContainer = $Root/EventPanel
@onready var event_prompt_label: Label = $Root/EventPanel/VBox/EventPrompt
@onready var event_hearts_label: Label = $Root/EventPanel/VBox/EventHearts
@onready var sleepy_overlay: ColorRect = $Root/SleepyOverlay
@onready var flash_overlay: ColorRect = $Root/FlashOverlay

var _baby_ref: Baby = null
var _energy_ratio: float = 1.0
var _wobble: float = 0.0
var _combo: int = 0
var _device_kind: StringName = &"keyboard"
var _milk_pop: float = 0.0
var _t: float = 0.0
var _toast_timer: float = 0.0
var _hint_timer: float = 0.0
var _subtitle_timer: float = 0.0


func _ready() -> void:
	_style_panels()
	_connect_signals()
	pause_btn.pressed.connect(func() -> void: GameState.toggle_pause())
	reset_hud()


func set_baby(baby_node: Baby) -> void:
	_baby_ref = baby_node


func reset_hud() -> void:
	_energy_ratio = 1.0
	_wobble = 0.0
	_combo = 0
	_milk_pop = 0.0
	_toast_timer = 0.0
	_hint_timer = 0.0
	_subtitle_timer = 0.0
	combo_box.visible = false
	room_toast.visible = false
	lane_hint.visible = false
	event_panel.visible = false
	subtitle_panel.visible = false
	sleepy_overlay.modulate.a = 0.0
	sleepy_overlay.visible = false
	flash_overlay.modulate.a = 0.0
	flash_overlay.visible = false
	door_sweep.visible = false
	onboard_prompt.visible = true
	_sync_milk_visual()
	_sync_vignette()
	show_room_toast(str(Config.rooms()[0]["display_name"]))


func _connect_signals() -> void:
	EventBus.energy_changed.connect(func(val: float, max_val: float) -> void:
		_energy_ratio = clampf(val / maxf(1.0, max_val), 0.0, 1.0)
		_sync_milk_visual()
	)
	EventBus.milk_collected.connect(func(_c: int) -> void:
		_milk_pop = 1.0
	)
	EventBus.wobble_changed.connect(func(v: float) -> void:
		_wobble = v
		_sync_vignette()
	)
	EventBus.step_taken.connect(func(_s: int, grade: StringName, new_combo: int) -> void:
		_combo = new_combo
		combo_box.visible = _combo >= 3
		combo_label.text = "%d" % _combo
		if grade == &"perfect" and combo_box.visible:
			var tw := create_tween()
			combo_box.scale = Vector2(1.22, 1.22)
			tw.tween_property(combo_box, "scale", Vector2.ONE, 0.16)
	)
	EventBus.fell.connect(func(_s: StringName, _x: float, _c: String) -> void:
		_combo = 0
		combo_box.visible = false
	)
	EventBus.bonked.connect(func(_h: StringName) -> void:
		_combo = 0
		combo_box.visible = false
	)
	EventBus.room_entered.connect(func(_id: String, disp: String) -> void:
		show_room_toast(disp)
		_play_door_sweep()
	)
	EventBus.lane_hint_requested.connect(func(txt: String) -> void:
		lane_hint_label.text = txt
		lane_hint.visible = true
		_hint_timer = 3.2
	)
	EventBus.event_started.connect(func(_ev: StringName, prompt: String, target: int) -> void:
		event_prompt_label.text = prompt
		event_panel.visible = true
		_update_event_hearts(0, target)
	)
	EventBus.event_progress_changed.connect(func(prog: int, target: int, _reg: bool) -> void:
		_update_event_hearts(prog, target)
	)
	EventBus.event_completed.connect(func(_ev: StringName, _st: StringName) -> void:
		event_panel.visible = false
	)
	EventBus.sleepy.connect(func() -> void:
		event_panel.visible = false
		sleepy_overlay.visible = true
		sleepy_overlay.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(sleepy_overlay, "modulate:a", 0.92, 1.2)
	)
	EventBus.respawned.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(sleepy_overlay, "modulate:a", 0.0, 0.45)
		tw.finished.connect(func() -> void: sleepy_overlay.visible = false)
	)
	EventBus.goal_reached.connect(func() -> void:
		flash_overlay.visible = true
		flash_overlay.modulate.a = 0.95
		var tw := create_tween()
		tw.tween_property(flash_overlay, "modulate:a", 0.0, 0.75)
		tw.finished.connect(func() -> void: flash_overlay.visible = false)
	)
	EventBus.parent_called.connect(func(caption: String, _clarity: float) -> void:
		if GameState.subtitles_enabled:
			subtitle_label.text = caption
			subtitle_panel.visible = true
			_subtitle_timer = 2.4
	)
	EventBus.input_device_changed.connect(func(dev: StringName) -> void:
		_device_kind = dev
	)


func show_room_toast(title_text: String) -> void:
	room_toast_label.text = title_text
	room_toast.visible = true
	_toast_timer = 1.5


func _play_door_sweep() -> void:
	door_sweep.visible = true
	door_sweep.modulate.a = 0.45
	var tw := create_tween()
	tw.tween_property(door_sweep, "modulate:a", 0.0, 0.65)
	tw.finished.connect(func() -> void: door_sweep.visible = false)


func _update_event_hearts(prog: int, target: int) -> void:
	var txt := ""
	for i in range(target):
		txt += "♥ " if i < prog else "♡ "
	event_hearts_label.text = txt.strip_edges()


func _process(delta: float) -> void:
	_t += delta
	_milk_pop = maxf(0.0, _milk_pop - delta * 2.5)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			room_toast.visible = false
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			lane_hint.visible = false
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			subtitle_panel.visible = false

	if _baby_ref != null and _baby_ref.valid_steps_count < 4 and _baby_ref.stage == &"crawl":
		onboard_prompt.visible = true
		var pulse_left: bool = fmod(_t * 2.0, 2.0) < 1.0
		var key: String = "W"
		if _device_kind == &"gamepad":
			key = "R1"
		elif _device_kind == &"touch":
			key = "STEP"
		onboard_prompt.text = ("[%s]  tap in rhythm" if pulse_left else " %s   tap in rhythm") % key
	else:
		onboard_prompt.visible = false

	_sync_milk_visual()
	_sync_parent_heart()


func _sync_milk_visual() -> void:
	if milk_bottle_root == null:
		return
	var low: bool = _energy_ratio < 0.25
	var shake := Vector2(sin(_t * 36.0) * 3.0, cos(_t * 28.0) * 2.0) if low else Vector2.ZERO
	milk_bottle_root.position = Vector2(18.0, 12.0) + shake
	milk_bottle_root.scale = Vector2.ONE * (1.0 + _milk_pop * 0.14)
	if milk_fill != null:
		var fill_h: float = BOTTLE_FILL_HEIGHT * _energy_ratio
		milk_fill.position.y = BOTTLE_FILL_HEIGHT - fill_h
		milk_fill.size.y = fill_h
		milk_fill.color = COL_WARN if low else Color.WHITE
	if energy_label != null:
		energy_label.text = "%d%%" % roundi(_energy_ratio * 100.0)


func _sync_parent_heart() -> void:
	if parent_heart_poly == null:
		return
	var clarity: float = AudioDirector.get_compass_clarity()
	var pulse_hz: float = lerpf(1.2, 4.0, clarity)
	var pulse: float = 1.0 + maxf(0.0, sin(_t * pulse_hz * TAU)) * (0.12 + clarity * 0.16)
	parent_heart_poly.scale = Vector2.ONE * pulse
	parent_heart_poly.color = Color("#E8575A", lerpf(0.45, 0.95, clarity))


func _sync_vignette() -> void:
	if vignette == null:
		return
	if not GameState.vignette_enabled or absf(_wobble) <= WORRIED_WOBBLE:
		vignette.visible = false
		return
	vignette.visible = true
	var norm: float = clampf((absf(_wobble) - WORRIED_WOBBLE) / (1.0 - WORRIED_WOBBLE), 0.0, 1.0)
	vignette.modulate.a = norm * 0.50


func _style_panels() -> void:
	for p in [room_toast, lane_hint, event_panel, subtitle_panel]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1.0, 0.96, 0.88, 0.94)
		sb.border_color = COL_OUTLINE
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		p.add_theme_stylebox_override("panel", sb)
