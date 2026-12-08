extends Node
## Last active input device (D-029): keyboard/mouse or gamepad, so the HUD, the balance gizmo and the
## menus show the right button names (`prompts` in data/house.json; rebindable actions read KeyBindings,
## D-034). Also tracks connected controllers.

signal device_changed(gamepad: bool)
signal pads_changed(count: int)
## A keybind changed (KeyBindings, D-034): key hints must re-read their names.
signal bindings_changed

const KEYBOARD := 0
const GAMEPAD := 1
const NONE := -1

## Mouse motion shorter than this (pixels) does not count: browsers send tiny moves on their own.
const MOUSE_MIN_MOVE := 4.0
## Stick / trigger motion below this does not count (resting noise).
const AXIS_MIN := 0.5

var gamepad_active: bool = false
var pad_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pad_count = Input.get_connected_joypads().size()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	note_event(event)


## Which device an event comes from, or NONE when it is too small to mean anything.
static func classify(event: InputEvent) -> int:
	if event is InputEventKey:
		return KEYBOARD if (event as InputEventKey).pressed else NONE
	if event is InputEventMouseButton:
		return KEYBOARD if (event as InputEventMouseButton).pressed else NONE
	if event is InputEventMouseMotion:
		return KEYBOARD if (event as InputEventMouseMotion).relative.length() >= MOUSE_MIN_MOVE else NONE
	if event is InputEventJoypadButton:
		return GAMEPAD if (event as InputEventJoypadButton).pressed else NONE
	if event is InputEventJoypadMotion:
		return GAMEPAD if absf((event as InputEventJoypadMotion).axis_value) >= AXIS_MIN else NONE
	return NONE


func note_event(event: InputEvent) -> void:
	var kind: int = classify(event)
	if kind == NONE:
		return
	set_gamepad_active(kind == GAMEPAD)


func set_gamepad_active(on: bool) -> void:
	if on == gamepad_active:
		return
	gamepad_active = on
	device_changed.emit(on)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	pad_count = Input.get_connected_joypads().size()
	if not connected and pad_count == 0:
		set_gamepad_active(false)
	pads_changed.emit(pad_count)


## Button name for an action on the active device, from data/house.json "prompts".
func label(action: String) -> String:
	return label_for(action, gamepad_active)


static func label_for(action: String, gamepad: bool) -> String:
	if KeyBindings.is_rebindable(action):
		return KeyBindings.display(action, gamepad)
	var p: Dictionary = HouseConfig.section("prompts")
	var table: Dictionary = p.get("gamepad" if gamepad else "keyboard", {}) as Dictionary
	return str(table.get(action, action))


## Every prompt of the active device, for String.format() templates such as "[{limb_lh}]".
func labels() -> Dictionary:
	var p: Dictionary = HouseConfig.section("prompts")
	var out: Dictionary = (p.get("gamepad" if gamepad_active else "keyboard", {}) as Dictionary).duplicate()
	for a in KeyBindings.ACTIONS:
		out[a] = KeyBindings.display(a, gamepad_active)
	return out
