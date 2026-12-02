class_name TutorialArt
extends Control
## Animated diagrams for the How to Play slides (D-032), drawn with polygons and lines only (no emoji
## or icon font: the web build would show empty boxes). Kinds: "crawl" (crossing limb pairs, and the
## same-side mistake), "turn" (the lifted limb reaches toward the aim; a golden treasure), "run"
## (alternating strides, arm out to lean, the balance ring) and "care" (energy + milk, Mochi, Mama).
## `labels` holds the button names of the current device (InputDevice.labels()).

const BROWN := Color("#4A3428")
const PANEL := Color("#F7EBDD")
const SKIN := Color("#F6CDB0")
const SUIT := Color("#8FD6C2")
const SUIT_DARK := Color("#5FB8A2")
const GOLD := Color("#F5C84C")
const RED := Color("#D9726A")
const GREEN := Color("#3C8C6E")
const MILK := Color("#FFFFFF")
const GAIT_SEC := 1.6

## Top-down limb anchors (baby faces up the screen): LH, RH, LK, RK.
const LIMBS: Array[Vector2] = [Vector2(-40, -30), Vector2(40, -30), Vector2(-30, 44), Vector2(30, 44)]
const LIMB_ACTIONS: Array[String] = ["limb_lh", "limb_rh", "limb_lk", "limb_rk"]

var kind: String = "crawl"
var labels: Dictionary = {}
var t: float = 0.0
var _chip_box: StyleBoxFlat
var _panel_box: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_box = StyleBoxFlat.new()
	_chip_box.set_corner_radius_all(7)
	_chip_box.set_border_width_all(2)
	_chip_box.border_color = BROWN
	_panel_box = StyleBoxFlat.new()
	_panel_box.bg_color = PANEL
	_panel_box.set_corner_radius_all(14)


func set_kind(k: String) -> void:
	kind = k
	t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		t += delta
		queue_redraw()


func _draw() -> void:
	draw_style_box(_panel_box, Rect2(Vector2.ZERO, size))
	match kind:
		"crawl":
			_draw_crawl()
		"turn":
			_draw_turn()
		"run":
			_draw_run()
		"care":
			_draw_care()


## Which diagonal pair is lifted now (0 = LH + RK, 1 = RH + LK) and how high (0..1).
func _gait() -> Array:
	var k: int = int(t / (GAIT_SEC * 0.5)) % 2
	var ph: float = fmod(t, GAIT_SEC * 0.5) / (GAIT_SEC * 0.5)
	return [k, sin(clampf(ph / 0.7, 0.0, 1.0) * PI)]


func _lifted_for(pair: int, amount: float) -> Array[float]:
	var out: Array[float] = [amount, 0.0, 0.0, amount]
	if pair == 1:
		out = [0.0, amount, amount, 0.0]
	return out


# --- slides -------------------------------------------------------------------------------------------

func _draw_crawl() -> void:
	var g: Array = _gait()
	var lift: Array[float] = _lifted_for(int(g[0]), float(g[1]))
	var c := Vector2(size.x * 0.33, size.y * 0.52)
	var xf := Transform2D(0.0, c)
	_baby_top(xf, lift, true, true)
	_text(Vector2(c.x, size.y - 18), "Crossing pairs keep Bean steady", 18, GREEN)
	# The mistake: both left limbs up, Bean tips over.
	var c2 := Vector2(size.x * 0.78, size.y * 0.48)
	var tip: float = 0.35 * clampf(sin(fmod(t, 2.4) / 2.4 * PI) * 1.6, 0.0, 1.0)
	var xf2 := Transform2D(tip, c2) * Transform2D(0.0, Vector2.ONE * 0.72, 0.0, Vector2.ZERO)
	var same_side: Array[float] = [1.0, 0.0, 1.0, 0.0]
	_baby_top(xf2, same_side, false)
	_cross(c2 + Vector2(48, -58), 16.0, RED)
	_text(Vector2(c2.x, size.y - 18), "Same side = tip over!", 18, RED)


func _draw_turn() -> void:
	var c := Vector2(size.x * 0.3, size.y * 0.5)
	var ang_of := func(tt: float) -> float: return -PI * 0.5 + sin(tt * 0.8) * 1.9
	var aim_ang: float = ang_of.call(t)
	var head_ang: float = ang_of.call(t - 0.55)
	var aim: Vector2 = c + Vector2.from_angle(aim_ang) * 104.0
	var xf := Transform2D(head_ang + PI * 0.5, c) * Transform2D(0.0, Vector2.ONE * 0.8, 0.0, Vector2.ZERO)
	var g: Array = _gait()
	_baby_top(xf, _lifted_for(int(g[0]), float(g[1])), false)
	# Curved arrow from the facing direction toward the aim.
	var pts := PackedVector2Array()
	for k in range(13):
		pts.append(c + Vector2.from_angle(lerp_angle(head_ang, aim_ang, float(k) / 12.0)) * 78.0)
	if absf(angle_difference(head_ang, aim_ang)) > 0.12:
		draw_polyline(pts, GOLD.darkened(0.25), 4.0, true)
		var tip: Vector2 = pts[pts.size() - 1]
		var dir: Vector2 = (tip - pts[pts.size() - 2]).normalized()
		draw_colored_polygon(PackedVector2Array([tip + dir * 10.0, tip + dir.orthogonal() * 7.0, tip - dir.orthogonal() * 7.0]), GOLD.darkened(0.25))
	# Aim cursor.
	draw_arc(aim, 14.0, 0.0, TAU, 28, BROWN, 3.0, true)
	draw_line(aim + Vector2(-22, 0), aim + Vector2(-8, 0), BROWN, 3.0, true)
	draw_line(aim + Vector2(8, 0), aim + Vector2(22, 0), BROWN, 3.0, true)
	draw_line(aim + Vector2(0, -22), aim + Vector2(0, -8), BROWN, 3.0, true)
	draw_line(aim + Vector2(0, 8), aim + Vector2(0, 22), BROWN, 3.0, true)
	_text(Vector2(c.x, size.y - 40), "aim with", 16, Color(BROWN, 0.7))
	_chip(Vector2(c.x, size.y - 24), str(labels.get("aim", "MOUSE")), true)
	# Golden treasure with a pulsing halo.
	var gp := Vector2(size.x * 0.78, size.y * 0.45)
	var pulse: float = 0.5 + 0.5 * sin(t * 3.0)
	draw_circle(gp, 46.0 + pulse * 8.0, Color(GOLD, 0.25 + pulse * 0.15))
	draw_circle(gp, 34.0, Color(GOLD, 0.45))
	_pacifier(gp + Vector2(0, -2 + sin(t * 4.0) * 3.0), 22.0)
	var bonus: int = int(HouseConfig.section("scoring").get("golden_time_bonus_sec", 20))
	_text(Vector2(gp.x, gp.y + 80), "+%d s on the clock, -1 mishap" % bonus, 18, BROWN)


func _draw_run() -> void:
	var lean: float = sin(t * 1.25) * 0.8
	var stride: float = sin(t * 7.0)
	var arm_left: bool = lean > 0.3   # leaning right: throw out the left arm to lean back
	var arm_right: bool = lean < -0.3
	var c := Vector2(size.x * 0.3, size.y * 0.62)
	var body_lean: float = lean * 0.22 - (0.15 if arm_left else 0.0) + (0.15 if arm_right else 0.0)
	var xf := Transform2D(body_lean, c)
	_baby_front(xf, stride, arm_left, arm_right)
	_chip(c + Vector2(-48, 74), str(labels.get("limb_lk", "A")), stride > 0.0)
	_chip(c + Vector2(48, 74), str(labels.get("limb_rk", "D")), stride <= 0.0)
	_chip(c + Vector2(-110, -40), str(labels.get("limb_lh", "Q")), arm_left)
	_chip(c + Vector2(110, -40), str(labels.get("limb_rh", "E")), arm_right)
	# Balance ring: the dot drifts with the lean and comes back when an arm is out.
	var rc := Vector2(size.x * 0.74, size.y * 0.46)
	var r: float = 62.0
	draw_circle(rc, r, Color(SUIT, 0.25))
	draw_arc(rc, r, 0.0, TAU, 48, BROWN, 3.0, true)
	draw_arc(rc, r * 0.55, 0.0, TAU, 40, Color(BROWN, 0.35), 2.0, true)
	var off: float = lean * r * 0.62
	if arm_left or arm_right:
		off *= 0.6
	draw_circle(rc + Vector2(off, 0), 11.0, GOLD.darkened(0.15))
	draw_arc(rc + Vector2(off, 0), 11.0, 0.0, TAU, 20, BROWN, 2.0, true)
	_text(Vector2(rc.x, rc.y + r + 34), "Keep the dot inside the ring", 18, BROWN)


func _draw_care() -> void:
	var w: float = size.x / 3.0
	# Energy bar draining, then a milk bottle refills it.
	var cyc: float = fmod(t, 4.0)
	var fill: float = 1.0 - cyc / 3.0 if cyc < 3.0 else lerpf(0.0, 1.0, (cyc - 3.0))
	var bar := Rect2(Vector2(w * 0.5 - 80, 70), Vector2(160, 26))
	draw_rect(bar, Color(BROWN, 0.15))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)), GREEN if fill > 0.3 else RED)
	draw_rect(bar, BROWN, false, 3.0)
	_text(Vector2(w * 0.5, 58), "Energy", 18, BROWN)
	var bump: float = 1.0 + (0.18 * sin((cyc - 3.0) * PI) if cyc >= 3.0 else 0.0)
	_bottle(Vector2(w * 0.5, 170), 1.25 * bump)
	_text(Vector2(w * 0.5, size.y - 18), "Milk refills energy", 18, BROWN)
	# Mochi crossing back and forth, with a warning mark.
	var cx: float = w * 1.5 + sin(t * 0.9) * 60.0
	var face: float = signf(cos(t * 0.9))
	_cat(Vector2(cx, 160), face if face != 0.0 else 1.0)
	_text(Vector2(w * 1.5, 92), "!", 40, RED)
	_text(Vector2(w * 1.5, size.y - 18), "Mochi bumps Bean over", 18, RED)
	# Calling Mama: speech bubble and the call button.
	var mc := Vector2(w * 2.5, 150)
	_mama(mc + Vector2(30, 10))
	var bub := Rect2(mc + Vector2(-110, -92), Vector2(96, 40))
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color.WHITE
	bsb.border_color = BROWN
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(12)
	if fmod(t, 2.0) < 1.4:
		draw_style_box(bsb, bub)
		_text(bub.get_center() + Vector2(0, 7), "Mama?", 18, BROWN)
	_heart(mc + Vector2(30, -88 - fmod(t, 2.0) * 6.0), 13.0)
	_chip(mc + Vector2(-62, 30), str(labels.get("call_mom", "SPACE")), fmod(t, 2.0) < 0.4)
	_text(Vector2(w * 2.5, size.y - 18), "Call Mama for a hint", 18, BROWN)


# --- figures ------------------------------------------------------------------------------------------

## Bean from above, facing -Y in `xf` space. `lift[i]` 0..1 per limb (LH, RH, LK, RK).
## show_pairs draws the two crossing pairs (LH-RK, RH-LK) over the body; the planted pair is bold.
func _baby_top(xf: Transform2D, lift: Array[float], show_keys: bool, show_pairs: bool = false) -> void:
	for i in range(4):
		var a: Vector2 = LIMBS[i]
		var shoulder := Vector2(signf(a.x) * 16.0, a.y * 0.55)
		var tip: Vector2 = a + Vector2(0, -16.0 * lift[i])
		draw_line(xf * shoulder, xf * tip, SKIN.darkened(0.1), 13.0 * xf.get_scale().x, true)
	_ell(xf, Vector2(0, 8), 30, 46, SUIT)
	_ell(xf, Vector2(0, 8), 30, 46, SUIT_DARK, true)
	_ell(xf, Vector2(0, -50), 24, 24, SKIN)
	_ell(xf, Vector2(0, -56), 18, 13, Color("#8A5A3C"))  # hair, seen from above
	if show_pairs:
		var up: int = 0
		for v in lift:
			up += 1 if v > 0.05 else 0
		for pair in [[0, 3], [1, 2]]:
			var holding: bool = up == 2 and lift[pair[0]] < 0.05 and lift[pair[1]] < 0.05
			_dash(xf * LIMBS[pair[0]], xf * LIMBS[pair[1]], GREEN if holding else Color(GREEN, 0.35), 4.0 if holding else 2.0)
	for i in range(4):
		var tip: Vector2 = xf * (LIMBS[i] + Vector2(0, -16.0 * lift[i]))
		var s: float = xf.get_scale().x
		if lift[i] > 0.05:
			draw_circle(xf * LIMBS[i], 9.0 * s, Color(BROWN, 0.18))  # shadow where it was
			draw_circle(tip, 12.0 * s, GOLD)
			draw_arc(tip, 12.0 * s, 0.0, TAU, 20, BROWN, 2.5, true)
		else:
			draw_circle(tip, 10.0 * s, SKIN)
			draw_arc(tip, 10.0 * s, 0.0, TAU, 20, BROWN, 2.0, true)
		if show_keys:
			var out := Vector2(signf(LIMBS[i].x) * 52.0, 0.0)
			_chip(tip + out, str(labels.get(LIMB_ACTIONS[i], "?")), lift[i] > 0.05)


## Bean standing, seen from the front. stride -1..1 swings the legs; arms out on request.
func _baby_front(xf: Transform2D, stride: float, arm_left: bool, arm_right: bool) -> void:
	var hip_l := Vector2(-12, 20)
	var hip_r := Vector2(12, 20)
	draw_line(xf * hip_l, xf * (hip_l + Vector2(-4, 44 - maxf(0.0, stride) * 12.0)), SKIN.darkened(0.1), 14.0, true)
	draw_line(xf * hip_r, xf * (hip_r + Vector2(4, 44 - maxf(0.0, -stride) * 12.0)), SKIN.darkened(0.1), 14.0, true)
	var sh_l := Vector2(-22, -18)
	var sh_r := Vector2(22, -18)
	var hand_l: Vector2 = sh_l + (Vector2(-46, -14) if arm_left else Vector2(-8, 34))
	var hand_r: Vector2 = sh_r + (Vector2(46, -14) if arm_right else Vector2(8, 34))
	draw_line(xf * sh_l, xf * hand_l, SKIN.darkened(0.1), 12.0, true)
	draw_line(xf * sh_r, xf * hand_r, SKIN.darkened(0.1), 12.0, true)
	draw_circle(xf * hand_l, 8.0, GOLD if arm_left else SKIN)
	draw_circle(xf * hand_r, 8.0, GOLD if arm_right else SKIN)
	_ell(xf, Vector2(0, 2), 28, 36, SUIT)
	_ell(xf, Vector2(0, 2), 28, 36, SUIT_DARK, true)
	_ell(xf, Vector2(0, -50), 24, 24, SKIN)
	_ell(xf, Vector2(0, -50), 24, 24, BROWN, true)
	draw_circle(xf * Vector2(-8, -52), 3.0, BROWN)
	draw_circle(xf * Vector2(8, -52), 3.0, BROWN)
	draw_arc(xf * Vector2(0, -44), 6.0, 0.3, PI - 0.3, 10, BROWN, 2.0, true)


func _cat(c: Vector2, face: float) -> void:
	var coat := Color("#E8A25E")
	var xf := Transform2D(0.0, Vector2(face, 1.0), 0.0, c)
	var tail := PackedVector2Array()
	for k in range(10):
		var a: float = float(k) / 9.0
		tail.append(xf * Vector2(-44 - a * 22.0, -6 - sin(a * PI * 0.9 + t * 3.0) * 14.0 - a * 18.0))
	draw_polyline(tail, coat.darkened(0.2), 8.0, true)
	var step: float = sin(t * 7.0) * 6.0
	for lx in [-30.0, -18.0, 18.0, 30.0]:
		var sw: float = step if lx in [-30.0, 18.0] else -step  # diagonal pairs swing together
		draw_line(xf * Vector2(lx, 6), xf * Vector2(lx + sw, 30), coat.darkened(0.15), 8.0, true)
	_ell(xf, Vector2(0, 0), 44, 20, coat)
	_ell(xf, Vector2(46, -18), 18, 16, coat)
	draw_colored_polygon(PackedVector2Array([xf * Vector2(36, -28), xf * Vector2(40, -46), xf * Vector2(48, -32)]), coat)
	draw_colored_polygon(PackedVector2Array([xf * Vector2(50, -32), xf * Vector2(58, -46), xf * Vector2(62, -26)]), coat)
	draw_circle(xf * Vector2(52, -20), 2.5, BROWN)
	for sx in [-20.0, 0.0, 20.0]:
		draw_line(xf * Vector2(sx - 4, -18), xf * Vector2(sx + 4, -6), coat.darkened(0.3), 3.0, true)


func _mama(c: Vector2) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(-34, 62), c + Vector2(34, 62), c + Vector2(16, -10), c + Vector2(-16, -10)]), Color("#D98BA0"))
	draw_rect(Rect2(c + Vector2(-12, 10), Vector2(24, 30)), Color("#FFF4E0"))  # apron
	draw_circle(c + Vector2(0, -30), 20.0, SKIN)
	draw_arc(c + Vector2(0, -34), 22.0, PI * 0.95, TAU + 0.05, 20, Color("#6B3F2A"), 10.0, true)
	draw_circle(c + Vector2(-7, -30), 2.5, BROWN)
	draw_circle(c + Vector2(7, -30), 2.5, BROWN)
	draw_arc(c + Vector2(0, -24), 6.0, 0.3, PI - 0.3, 10, BROWN, 2.0, true)
	draw_line(c + Vector2(-16, 0), c + Vector2(-40, 18), SKIN.darkened(0.1), 9.0, true)
	draw_line(c + Vector2(16, 0), c + Vector2(40, 18), SKIN.darkened(0.1), 9.0, true)


func _bottle(c: Vector2, s: float) -> void:
	var body := Rect2(c + Vector2(-16, -20) * s, Vector2(32, 52) * s)
	var sb := StyleBoxFlat.new()
	sb.bg_color = MILK
	sb.border_color = BROWN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(8 * s))
	draw_style_box(sb, body)
	draw_rect(Rect2(c + Vector2(-18, -30) * s, Vector2(36, 10) * s), SUIT)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -30) * s, c + Vector2(10, -30) * s, c + Vector2(4, -46) * s, c + Vector2(-4, -46) * s]), Color("#F2C48A"))
	for k in range(3):
		draw_line(c + Vector2(-16, -8 + k * 12) * s, c + Vector2(-8, -8 + k * 12) * s, Color(BROWN, 0.5), 2.0)


func _pacifier(c: Vector2, r: float) -> void:
	draw_arc(c + Vector2(0, -r * 0.9), r * 0.55, 0.0, TAU, 24, GOLD.darkened(0.3), r * 0.18, true)
	_ell(Transform2D.IDENTITY, c, r * 1.1, r * 0.6, GOLD)
	_ell(Transform2D.IDENTITY, c, r * 1.1, r * 0.6, BROWN, true)
	draw_circle(c + Vector2(0, r * 0.55), r * 0.38, GOLD.lightened(0.2))
	draw_arc(c + Vector2(0, r * 0.55), r * 0.38, 0.0, TAU, 20, BROWN, 2.0, true)


func _heart(c: Vector2, r: float) -> void:
	var g := PackedVector2Array()
	for k in range(32):
		var a: float = TAU * float(k) / 32.0
		var x: float = 16.0 * pow(sin(a), 3)
		var y: float = 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		g.append(c + Vector2(x, -y) * (r / 16.0))
	draw_colored_polygon(g, RED)


# --- primitives ---------------------------------------------------------------------------------------

func _ell(xf: Transform2D, c: Vector2, rx: float, ry: float, col: Color, outline: bool = false) -> void:
	var g := PackedVector2Array()
	for k in range(28):
		var a: float = TAU * float(k) / 28.0
		g.append(xf * (c + Vector2(cos(a) * rx, sin(a) * ry)))
	if outline:
		g.append(g[0])
		draw_polyline(g, col, 2.5, true)
	else:
		draw_colored_polygon(g, col)


func _dash(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var n: int = maxi(1, int(a.distance_to(b) / 12.0))
	for k in range(0, n, 2):
		draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(mini(k + 1, n)) / n), col, w, true)


func _cross(c: Vector2, r: float, col: Color) -> void:
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), col, 6.0, true)
	draw_line(c + Vector2(-r, r), c + Vector2(r, -r), col, 6.0, true)


func _text(at: Vector2, s: String, px: int, col: Color) -> void:
	var font: Font = get_theme_default_font()
	var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(at.x - w * 0.5, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## A key / button name in a rounded chip, gold when that input is "pressed" in the animation.
func _chip(center: Vector2, s: String, lit: bool) -> void:
	var font: Font = get_theme_default_font()
	var px: int = 16
	var w: float = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 16.0
	var r := Rect2(center - Vector2(w * 0.5, 13), Vector2(w, 26))
	_chip_box.bg_color = GOLD if lit else Color.WHITE
	draw_style_box(_chip_box, r)
	draw_string(font, Vector2(r.position.x + 8, r.position.y + 19), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, BROWN)
