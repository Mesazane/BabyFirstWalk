class_name Stamp
extends Control
## A tilted sticker label (D-034): coloured fill, ink outline, hard shadow, display font. Containers
## reset the rotation of their direct children, so the sticker sits inside this plain holder, which
## reports the sticker's size to its container and keeps it centred.

var panel: PanelContainer
var label: Label
var tilt_deg: float = 0.0


func _init(text: String = "", px: int = 30, fill: Color = UiKit.PAPER, tilt: float = -2.0) -> void:
	tilt_deg = tilt
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	label = UiKit.display_label(text, px, UiKit.dark_of(fill))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	set_fill(fill)
	panel.minimum_size_changed.connect(_fit)
	resized.connect(_place)
	_fit()


func set_fill(fill: Color) -> void:
	panel.add_theme_stylebox_override("panel", UiKit.stamp_box(fill))
	label.add_theme_color_override("font_color", UiKit.dark_of(fill))


func set_text(text: String) -> void:
	label.text = text
	_fit()


## Room for the sticker plus its tilt and shadow.
func _fit() -> void:
	var s: Vector2 = panel.get_combined_minimum_size()
	panel.size = s
	panel.pivot_offset = s * 0.5
	panel.rotation = deg_to_rad(tilt_deg)
	var lean: float = absf(sin(deg_to_rad(tilt_deg)))
	custom_minimum_size = Vector2(s.x + s.y * lean + 8.0, s.y + s.x * lean + 8.0)
	_place()


func _place() -> void:
	panel.position = (size - panel.size) * 0.5
