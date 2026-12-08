class_name GamepadBadge
extends Control
## Small "controller connected" badge drawn with polygons (D-029): no icon font or emoji, which the
## web build cannot show. `active` = the controller is the last used device (filled + label lit).

const SIZE := Vector2(132, 40)
const BROWN := UiKit.INK
const CREAM := UiKit.PAPER
const MINT := UiKit.MINT

var active: bool = false


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_style_box(_box(), Rect2(Vector2.ZERO, SIZE))
	draw_gamepad(self, Vector2(26, SIZE.y * 0.5), 1.0, MINT if active else Color(MINT, 0.45), BROWN)
	var col: Color = BROWN if active else Color(BROWN, 0.55)
	draw_string(UiKit.display_font(), Vector2(52, SIZE.y * 0.5 + 6), "Controller", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)


func _box() -> StyleBoxFlat:
	return UiKit.box(Color(CREAM, 0.95), 10, UiKit.INK_SMALL, UiKit.SHADOW_SMALL if active else Vector2.ZERO)


## A gamepad silhouette centred on `c` (about 36 x 22 px at scale 1), reusable by other screens.
static func draw_gamepad(ci: CanvasItem, c: Vector2, px_scale: float, fill: Color, line: Color) -> void:
	var pts := PackedVector2Array()
	var outline: Array = [
		Vector2(-12, -9), Vector2(12, -9), Vector2(17, -5), Vector2(19, 6), Vector2(16, 11),
		Vector2(11, 10), Vector2(7, 5), Vector2(-7, 5), Vector2(-11, 10), Vector2(-16, 11),
		Vector2(-19, 6), Vector2(-17, -5),
	]
	for p in outline:
		pts.append(c + (p as Vector2) * px_scale)
	ci.draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, line, 2.0 * px_scale, true)
	# D-pad (left) and two face buttons (right)
	ci.draw_rect(Rect2(c + Vector2(-13, -2) * px_scale, Vector2(8, 3) * px_scale), line)
	ci.draw_rect(Rect2(c + Vector2(-10.5, -4.5) * px_scale, Vector2(3, 8) * px_scale), line)
	ci.draw_circle(c + Vector2(9, -3) * px_scale, 2.2 * px_scale, line)
	ci.draw_circle(c + Vector2(13, 1) * px_scale, 2.2 * px_scale, line)
