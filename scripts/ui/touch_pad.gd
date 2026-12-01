class_name TouchPad
extends Control
## Individual interactive mobile/touch button bound directly inside scenes/ui/touch_controls.tscn.
## Left thumb: STEP (tap) / LEAN BACK (hold). Right thumb: LEFT / RIGHT (hold) (D-019).
## Enum order keeps the int values already saved in the scene.

enum ActionKind { MOVE_LEFT, MOVE_RIGHT, STEP, LEAN_BACK, BRACE }

@export var action_kind: int = ActionKind.MOVE_LEFT

var baby_ref: Baby = null
var _pressed: bool = false
var _touch_idx: int = -1

@onready var bg_panel: Panel = get_node_or_null("Bg") as Panel


func _gui_input(event: InputEvent) -> void:
	if baby_ref == null or GameState.is_paused or not GameState.run_active:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			if _touch_idx == -1:
				_touch_idx = te.index
				_trigger_press()
				accept_event()
		elif te.index == _touch_idx:
			_touch_idx = -1
			_trigger_release()
			accept_event()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION or mb.button_index != MOUSE_BUTTON_LEFT or mb.is_echo():
			return
		if mb.pressed:
			_trigger_press()
			accept_event()
		else:
			_trigger_release()
			accept_event()


func _trigger_press() -> void:
	_pressed = true
	if bg_panel != null:
		bg_panel.modulate = Color(0.86, 0.86, 0.86, 1.0)
	EventBus.input_device_changed.emit(&"touch")
	match action_kind:
		ActionKind.MOVE_LEFT:
			baby_ref.touch_lateral_axis = -1.0
		ActionKind.MOVE_RIGHT:
			baby_ref.touch_lateral_axis = 1.0
		ActionKind.STEP:
			baby_ref.press_step()
		ActionKind.LEAN_BACK:
			baby_ref.touch_lean_back = 1.0
		ActionKind.BRACE:
			baby_ref.set_brace_held(true)


func _trigger_release() -> void:
	_pressed = false
	if bg_panel != null:
		bg_panel.modulate = Color.WHITE
	match action_kind:
		ActionKind.MOVE_LEFT, ActionKind.MOVE_RIGHT:
			baby_ref.touch_lateral_axis = 0.0
		ActionKind.LEAN_BACK:
			baby_ref.touch_lean_back = 0.0
		ActionKind.BRACE:
			baby_ref.set_brace_held(false)
