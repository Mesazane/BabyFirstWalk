class_name TouchControlsOverlay
extends CanvasLayer
## Automatic mobile / touchscreen controls (D-014).
## Binds the 5 concrete TouchPad nodes saved inside scenes/ui/touch_controls.tscn.

var _pads: Array[TouchPad] = []


func _ready() -> void:
	_collect_pads(self)
	refresh_visibility()
	EventBus.run_started.connect(refresh_visibility)
	EventBus.pause_requested.connect(func(_p: bool) -> void: refresh_visibility())


func _collect_pads(node: Node) -> void:
	for child in node.get_children():
		if child is TouchPad:
			_pads.append(child as TouchPad)
		else:
			_collect_pads(child)


func set_baby(baby_node: Baby) -> void:
	for pad in _pads:
		pad.baby_ref = baby_node


func refresh_visibility() -> void:
	visible = GameState.run_active and not GameState.is_paused and GameState.should_show_touch_controls()
