class_name UiFocus
extends RefCounted
## Gamepad / keyboard focus helpers for menus (D-029).


## Focuses `c` on the next idle frame, if it is still in the tree and visible by then
## (screens are often swapped in the same frame they are created).
static func grab_later(c: Control) -> void:
	_grab_if_alive.call_deferred(weakref(c))


static func _grab_if_alive(ref: WeakRef) -> void:
	var c: Control = ref.get_ref() as Control
	if c != null and c.is_inside_tree() and c.is_visible_in_tree():
		c.grab_focus()
