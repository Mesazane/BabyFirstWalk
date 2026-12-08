class_name KeyHint
extends Control
## A button prompt drawn as a badge (D-034), like console games show them:
##   keyboard  a cream keycap with an ink outline and a deeper bottom lip ("Q", "SPACE")
##   gamepad   Xbox-style glyphs: dark round A / B / X / Y with the letter in its colour, LB / RB
##             bumpers, LT / RT triggers, START / BACK, the stick and the D-pad
## Everything is drawn with polygons and the bundled font, so the web build shows it the same.
## `action` follows the last used device and the player's keybinds (InputDevice / KeyBindings) and
## redraws when either changes. "MOUSE / ARROWS" draws two badges with a slash between them.

const PAD_A := Color("#6CC24A")
const PAD_B := Color("#E8434B")
const PAD_X := Color("#3E8EEA")
const PAD_Y := Color("#F4C21B")
const FACE_COLORS: Dictionary = {"A": PAD_A, "B": PAD_B, "X": PAD_X, "Y": PAD_Y}
const GAP := 6.0

var action: String = ""
## -1 = the last used device, 0 = always keyboard, 1 = always controller.
var device: int = -1
## Only the first key of the action ("MOUSE" instead of "MOUSE / ARROWS").
var first_only: bool = false
## Fixed text instead of an action (with `device` 0 or 1).
var fixed_text: String = ""
var height: float = 30.0

var _parts: PackedStringArray = []
var _gamepad: bool = false


func _init(p_action: String = "", p_height: float = 30.0, p_device: int = -1) -> void:
	action = p_action
	height = p_height
	device = p_device
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	InputDevice.device_changed.connect(_on_device_changed)
	InputDevice.bindings_changed.connect(refresh)
	refresh()


func _on_device_changed(_gamepad: bool) -> void:
	refresh()


func is_gamepad() -> bool:
	return InputDevice.gamepad_active if device < 0 else device == 1


## The text this hint shows, e.g. "Q" or "MOUSE / ARROWS".
func text() -> String:
	if fixed_text != "":
		return fixed_text
	if action == "":
		return ""
	return InputDevice.label_for(action, is_gamepad())


## "[Q]" or "[MOUSE] [ARROWS]": the same prompt as plain text (tests, captions).
func plain() -> String:
	var out: Array[String] = []
	for p in _parts:
		out.append("[%s]" % p)
	return " ".join(out)


func refresh() -> void:
	_gamepad = is_gamepad()
	var t: String = text()
	_parts = t.split(" / ", false) if t != "" else PackedStringArray()
	if first_only and _parts.size() > 1:
		_parts = PackedStringArray([_parts[0]])
	var w: float = 0.0
	for i in _parts.size():
		w += _width(_parts[i]) + (_slash_w() if i > 0 else 0.0)
	custom_minimum_size = Vector2(w, height)
	update_minimum_size()
	queue_redraw()


func _font() -> Font:
	return UiKit.display_font()


func _fs() -> int:
	return int(height * 0.5)


func _text_w(s: String, fs: int) -> float:
	return _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


func _slash_w() -> float:
	return _text_w("/", _fs()) + GAP * 2.0


## How the part is drawn.
func _kind(p: String) -> String:
	if _gamepad:
		if FACE_COLORS.has(p):
			return "face"
		if p in ["LB", "RB"]:
			return "bumper"
		if p in ["LT", "RT"]:
			return "trigger"
		if p in ["START", "BACK", "STICK", "D-PAD"]:
			return p.to_lower()
		return "bumper"
	if p in ["ARROWS", "MOUSE"]:
		return p.to_lower()
	return "key"


func _width(p: String) -> float:
	var h: float = height
	match _kind(p):
		"face", "start", "back", "stick", "d-pad":
			return h
		"bumper":
			return maxf(h * 1.45, _text_w(p, _fs()) + h * 0.6)
		"trigger":
			return h * 1.2
		"arrows":
			return h * 1.4
		"mouse":
			return h * 0.8
	return maxf(h, _text_w(p, _fs()) + h * 0.55)


func _draw() -> void:
	var x: float = (size.x - custom_minimum_size.x) * 0.5
	for i in _parts.size():
		if i > 0:
			_text(Vector2(x + GAP, (size.y - height) * 0.5), _text_w("/", _fs()), "/", UiKit.MUTED)
			x += _slash_w()
		var w: float = _width(_parts[i])
		_draw_part(_parts[i], Rect2(x, (size.y - height) * 0.5, w, height))
		x += w


func _draw_part(p: String, r: Rect2) -> void:
	var c: Vector2 = r.get_center()
	var rad: float = r.size.y * 0.5
	match _kind(p):
		"key":
			_keycap(r)
			_text(r.position + Vector2(0, -2), r.size.x, p, UiKit.INK)
		"arrows":
			_keycap(r)
			_tri(c + Vector2(-rad * 0.42, -rad * 0.05), rad * 0.5, -PI * 0.5, UiKit.INK)
			_tri(c + Vector2(rad * 0.42, -rad * 0.2), rad * 0.5, PI * 0.5, UiKit.INK)
		"mouse":
			var body := Rect2(r.position + Vector2(2, 0), r.size - Vector2(4, 0))
			draw_style_box(_sb(UiKit.PAPER, body.size.x * 0.5, 2), body)
			draw_line(Vector2(c.x, body.position.y + 2), Vector2(c.x, c.y - 2), UiKit.INK, 2.0)
		"face":
			draw_circle(c, rad, UiKit.INK)
			draw_arc(c, rad - 2.0, 0.0, TAU, 32, Color(UiKit.PAPER, 0.25), 1.5, true)
			_text(r.position, r.size.x, p, FACE_COLORS[p], int(height * 0.6))
		"bumper":
			draw_style_box(_sb(UiKit.INK, rad * 0.7, 0), r.grow_individual(0, -2, 0, -2))
			_text(r.position, r.size.x, p, UiKit.PAPER, int(height * 0.56))
		"trigger":
			var sb := _sb(UiKit.INK, 4.0, 0)
			sb.corner_radius_top_left = int(rad)
			sb.corner_radius_top_right = int(rad)
			draw_style_box(sb, r)
			_text(r.position + Vector2(0, 2), r.size.x, p, UiKit.PAPER, int(height * 0.56))
		"start":
			draw_circle(c, rad, UiKit.INK)
			for k in [-1, 0, 1]:
				draw_line(c + Vector2(-rad * 0.42, k * rad * 0.3), c + Vector2(rad * 0.42, k * rad * 0.3), UiKit.PAPER, 2.0)
		"back":
			draw_circle(c, rad, UiKit.INK)
			var s: float = rad * 0.5
			draw_rect(Rect2(c + Vector2(-s * 0.9, -s * 0.9), Vector2(s, s)), UiKit.PAPER, false, 1.5)
			draw_rect(Rect2(c + Vector2(-s * 0.1, -s * 0.1), Vector2(s, s)), UiKit.PAPER, true)
		"stick":
			draw_circle(c, rad, UiKit.INK)
			draw_circle(c, rad * 0.62, Color("#6B5446"))
			draw_arc(c, rad * 0.62, 0.0, TAU, 28, UiKit.PAPER, 1.5, true)
		"d-pad":
			var a: float = rad * 0.36
			draw_rect(Rect2(c - Vector2(rad, a), Vector2(rad * 2.0, a * 2.0)), UiKit.INK)
			draw_rect(Rect2(c - Vector2(a, rad), Vector2(a * 2.0, rad * 2.0)), UiKit.INK)
			for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
				_tri(c + Vector2.from_angle(ang) * rad * 0.66, a * 0.55, ang, UiKit.PAPER)


## Keycap: ink body, cream top inset with a deeper lip at the bottom.
func _keycap(r: Rect2) -> void:
	draw_style_box(_sb(UiKit.INK, 6.0, 0), r)
	draw_style_box(_sb(UiKit.PAPER, 4.0, 0), r.grow_individual(-2, -2, -2, -5))


func _sb(fill: Color, radius: float, border: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	if border > 0:
		sb.border_color = UiKit.INK
		sb.set_border_width_all(border)
	return sb


func _text(pos: Vector2, w: float, s: String, col: Color, px: int = 0) -> void:
	var f: Font = _font()
	var fs: int = px if px > 0 else _fs()
	var asc: float = f.get_ascent(fs)
	var desc: float = f.get_descent(fs)
	var y: float = pos.y + (height + asc - desc) * 0.5
	draw_string(f, Vector2(pos.x, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, fs, col)


func _tri(c: Vector2, s: float, ang: float, col: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2.from_angle(ang) * s,
		c + Vector2.from_angle(ang + 2.4) * s,
		c + Vector2.from_angle(ang - 2.4) * s,
	])
	draw_colored_polygon(pts, col)
