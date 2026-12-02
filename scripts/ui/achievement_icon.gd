class_name AchievementIcon
extends Control
## Achievement badge drawn with polygons (D-031): no emoji or icon font, which the web build would show
## as empty boxes. Kinds: "door", "sparkle", "moon", "heart", "paw". Locked badges are greyed out.

const BROWN := Color("#4A3428")
const FILLS: Dictionary = {
	"door": Color("#8FD6C2"), "sparkle": Color("#F5C84C"), "moon": Color("#AFC3F0"),
	"heart": Color("#F7A8B8"), "paw": Color("#F2B27A"),
}
const LOCKED_FILL := Color("#E3D8C8")
const LOCKED_LINE := Color("#A8998A")

var kind: String = "sparkle"
var unlocked: bool = true


func _init(icon_kind: String = "sparkle", is_unlocked: bool = true, px: float = 56.0) -> void:
	kind = icon_kind
	unlocked = is_unlocked
	custom_minimum_size = Vector2(px, px)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_badge(self, size * 0.5, minf(size.x, size.y) * 0.5 - 2.0, kind, unlocked)


static func draw_badge(ci: CanvasItem, c: Vector2, r: float, icon_kind: String, is_unlocked: bool) -> void:
	var fill: Color = FILLS.get(icon_kind, Color("#F5C84C")) if is_unlocked else LOCKED_FILL
	var line: Color = BROWN if is_unlocked else LOCKED_LINE
	ci.draw_circle(c, r, fill)
	ci.draw_arc(c, r, 0.0, TAU, 40, line, maxf(2.0, r * 0.08), true)
	var g: PackedVector2Array
	match icon_kind:
		"door":
			# Door frame, the door swung open, and a knob.
			var w: float = r * 0.62
			var h: float = r * 1.05
			var tl: Vector2 = c + Vector2(-w * 0.5, -h * 0.5)
			ci.draw_rect(Rect2(tl, Vector2(w, h)), line, false, maxf(2.0, r * 0.08))
			g = PackedVector2Array([tl, tl + Vector2(w * 0.62, h * 0.1), tl + Vector2(w * 0.62, h * 0.98), tl + Vector2(0, h)])
			ci.draw_colored_polygon(g, line)
			ci.draw_circle(tl + Vector2(w * 0.48, h * 0.55), r * 0.07, fill)
		"sparkle":
			_star4(ci, c + Vector2(-r * 0.08, r * 0.06), r * 0.62, r * 0.16, line)
			_star4(ci, c + Vector2(r * 0.42, -r * 0.4), r * 0.24, r * 0.07, line)
		"moon":
			ci.draw_colored_polygon(_crescent(c + Vector2(-r * 0.06, 0.0), r * 0.58, Vector2(r * 0.28, -r * 0.14), r * 0.5), line)
			_star4(ci, c + Vector2(r * 0.42, r * 0.3), r * 0.18, r * 0.05, line)
		"heart":
			g = PackedVector2Array()
			for k in range(40):
				var t: float = TAU * float(k) / 40.0
				var x: float = 16.0 * pow(sin(t), 3)
				var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				g.append(c + Vector2(x, -y - 1.5) * (r * 0.036))
			ci.draw_colored_polygon(g, line)
		"paw":
			ci.draw_set_transform(c + Vector2(0, r * 0.2), 0.0, Vector2(1.15, 0.9))
			ci.draw_circle(Vector2.ZERO, r * 0.3, line)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
			for a in [-0.95, -0.33, 0.33, 0.95]:
				var toe: Vector2 = c + Vector2(sin(a) * r * 0.48, -cos(a) * r * 0.42 - r * 0.05)
				ci.draw_circle(toe, r * 0.13, line)
		_:
			ci.draw_circle(c, r * 0.3, line)


static func _star4(ci: CanvasItem, c: Vector2, outer: float, inner: float, col: Color) -> void:
	var g := PackedVector2Array()
	for k in range(8):
		var a: float = -PI * 0.5 + PI * float(k) / 4.0
		g.append(c + Vector2(cos(a), sin(a)) * (outer if k % 2 == 0 else inner))
	ci.draw_colored_polygon(g, col)


## Disc (c, r) minus the disc (c + off, r2) as one polygon (the two circles must intersect):
## the outer arc away from the offset, then the inner arc back.
static func _crescent(c: Vector2, r: float, off: Vector2, r2: float, seg: int = 24) -> PackedVector2Array:
	var d: float = off.length()
	var al: float = off.angle()
	var a: float = (r * r - r2 * r2 + d * d) / (2.0 * d)  # distance from c to the chord
	var beta: float = acos(clampf(a / r, -1.0, 1.0))
	var gamma: float = acos(clampf((d - a) / r2, -1.0, 1.0))
	var c2: Vector2 = c + off
	var g := PackedVector2Array()
	for k in range(seg + 1):  # outer: from al + beta, ccw through al + PI, to al + TAU - beta
		g.append(c + Vector2.from_angle(lerpf(al + beta, al + TAU - beta, float(k) / float(seg))) * r)
	for k in range(1, seg):  # inner: from al + PI + gamma back to al + PI - gamma
		g.append(c2 + Vector2.from_angle(lerpf(al + PI + gamma, al + PI - gamma, float(k) / float(seg))) * r2)
	return g
