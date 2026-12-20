class_name BalanceGizmo
extends MeshInstance3D
## Floor overlay that shows the balance state (D-025), so the player can see which side is about to give.
## Crawl: a disc per limb with its key letter (filled = planted, ring + line = lifted and reaching)
## and the centre of mass (green = safe, red = tipping). The support-polygon lines between the limbs
## were removed (D-035). A half circle around Bean (D-051) faces the aim: where the next lifted limb
## will reach, following the mouse, the stick or the aim keys ("aim_arc" in house.json).
## Run: a ring around the feet with a dot that drifts the way the body leans.
## Limb labels follow the last used device (Q/E/A/D or LB/RB/LT/RT, D-029). Mama's answer to a call
## draws a short floor arrow pointing the way (show_hint).

const SAFE := Color("#6FCF7F")
const WARN := Color("#F5C84C")
const DANGER := Color("#FF6B6B")
const LIMB_COLORS: Array[Color] = [Color("#5C8DE6"), Color("#E8575A"), Color("#8FD6C2"), Color("#F2A04B")]
const Y := 0.015
const LIMB_ACTIONS: Array[String] = ["limb_lh", "limb_rh", "limb_lk", "limb_rk"]
const HINT_COLOR := Color("#FFB347")

var _im := ImmediateMesh.new()
var _labels: Array[Label3D] = []
var _hint_from: Vector2 = Vector2.ZERO
var _hint_to: Vector2 = Vector2.ZERO
var _hint_len: float = 0.9
var hint_t: float = 0.0
var arc_angle: float = NAN  ## shown direction of the aim arc (radians in the floor plane)


func _ready() -> void:
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 10
	material_override = mat
	for i in range(CrawlSim.LIMB_COUNT):
		var l := Label3D.new()
		l.text = CrawlSim.LIMB_KEYS[i]
		l.font_size = 34
		l.pixel_size = 0.004
		l.modulate = LIMB_COLORS[i].lightened(0.25)
		l.outline_modulate = Color("#2B2024")
		l.outline_size = 12
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 11
		add_child(l)
		_labels.append(l)
	refresh_labels()
	InputDevice.device_changed.connect(func(_g: bool) -> void: refresh_labels())


func refresh_labels() -> void:
	for i in range(_labels.size()):
		_labels[i].text = InputDevice.label(LIMB_ACTIONS[i])


## Floor arrow from `from` toward `to` for `seconds` (Mama's hint after a call).
func show_hint(from: Vector2, to: Vector2, seconds: float, length_m: float) -> void:
	_hint_from = from
	_hint_to = to
	_hint_len = length_m
	hint_t = seconds


func _process(delta: float) -> void:
	hint_t = maxf(0.0, hint_t - delta)


func _draw_hint(at: Vector2) -> void:
	if hint_t <= 0.0:
		return
	var d: Vector2 = _hint_to - at
	if d.length() < 0.05:
		return
	d = d.normalized()
	var a: float = clampf(hint_t / 0.4, 0.0, 1.0) * 0.9
	var col := Color(HINT_COLOR, a)
	var start: Vector2 = at + d * 0.3
	var tip: Vector2 = start + d * _hint_len
	var n := Vector2(-d.y, d.x)
	_line(start, tip - d * 0.12, 0.07, col)
	_tri(tip, tip - d * 0.2 + n * 0.13, tip - d * 0.2 - n * 0.13, col)


func set_labels_visible(on: bool) -> void:
	for l in _labels:
		l.visible = on


func clear() -> void:
	_im.clear_surfaces()
	set_labels_visible(false)


func draw_crawl(c: CrawlSim, aim: Vector2) -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var danger: float = clampf((c.support_outside + 0.03) / 0.05, 0.0, 1.0)
	var tilt: float = clampf(c.tilt.length() / maxf(0.001, float(c.cfg.get("fall_dist", 0.1))), 0.0, 1.0)
	var col: Color = _danger_color(maxf(danger, tilt))
	# No lines between the limbs (D-035): the limb discs, the reach of a lifted limb and the centre of
	# mass (green -> red as Bean tips) carry the balance state.
	_draw_aim_arc(c, aim)
	var com: Vector2 = c.com_point()
	_disc(com, 0.04, col, 12)
	_disc(com, 0.022, Color.WHITE, 10)
	for i in range(CrawlSim.LIMB_COUNT):
		var p: Vector2 = c.limb_pos[i]
		var lc: Color = LIMB_COLORS[i]
		if c.limb_planted[i]:
			_disc(p, 0.05, Color(lc, 0.85), 14)
		else:
			_ring(p, 0.06, 0.016, lc, 16)
			var t: Vector2 = c.limb_target(i, aim)
			_line(p, t, 0.01, Color(lc, 0.6))
			_ring(t, 0.035, 0.01, Color(lc, 0.6), 12)
		_labels[i].visible = true
		var outward: Vector2 = (p - c.com_point()).normalized() * 0.09
		_labels[i].position = Vector3(p.x + outward.x, 0.05 + c.limb_lift_height(i), p.y + outward.y) - global_position
	_draw_hint(c.pos)
	_im.surface_end()


## D-051: half circle on the floor around the body, centred on the aim direction, with an arrowhead in
## the middle and a thin ink outline (the end arrows were dropped: distracting, D-053). Turns smoothly
## toward a new aim (follow_rate).
func _draw_aim_arc(c: CrawlSim, aim: Vector2) -> void:
	var cfg: Dictionary = HouseConfig.section("aim_arc")
	if cfg.is_empty():
		return
	var centre: Vector2 = (c.pos + c.chest_point()) * 0.5
	var to_aim: Vector2 = aim - centre
	var target: float = to_aim.angle() if to_aim.length() > 0.05 else c.forward().angle()
	if is_nan(arc_angle):
		arc_angle = target
	arc_angle = lerp_angle(arc_angle, target, clampf(float(cfg.get("follow_rate", 14.0)) * get_process_delta_time(), 0.0, 1.0))
	var base := Color(str(cfg.get("color", "#FFFFFF")), float(cfg.get("alpha", 0.85)))
	var ink := Color(str(cfg.get("outline_color", "#4A3428")), float(cfg.get("outline_alpha", 0.45)))
	var ow: float = float(cfg.get("outline_m", 0.012))
	_arc_pass(cfg, centre, ow, ink)  # outline first, the white band on top
	_arc_pass(cfg, centre, 0.0, base)


## One layer of the aim arc: band + middle arrowhead, grown by `grow` metres (the outline layer).
func _arc_pass(cfg: Dictionary, centre: Vector2, grow: float, col: Color) -> void:
	var r: float = float(cfg.get("radius_m", 0.4))
	var w: float = float(cfg.get("width_m", 0.045))
	var half: float = deg_to_rad(float(cfg.get("span_deg", 180.0))) * 0.5
	var end_a: float = float(cfg.get("end_alpha", 0.55))
	var r_out: float = r + grow
	var r_in: float = r - w - grow
	var seg: int = 24
	for k in range(seg):
		var t0: float = float(k) / float(seg)
		var t1: float = float(k + 1) / float(seg)
		var a0: float = arc_angle - half + 2.0 * half * t0
		var a1: float = arc_angle - half + 2.0 * half * t1
		var o0 := Vector2(cos(a0), sin(a0))
		var o1 := Vector2(cos(a1), sin(a1))
		var c0 := Color(col, col.a * lerpf(end_a, 1.0, sin(t0 * PI)))  # strongest in the middle
		var c1 := Color(col, col.a * lerpf(end_a, 1.0, sin(t1 * PI)))
		_quad(centre + o0 * r_in, centre + o0 * r_out, centre + o1 * r_out, centre + o1 * r_in, c0, c0, c1, c1)
	var mid_r: float = r - w * 0.5
	# Middle arrowhead: points out, away from Bean.
	var d := Vector2(cos(arc_angle), sin(arc_angle))
	var am: float = float(cfg.get("arrow_m", 0.09)) + grow * 2.0
	_tri(centre + d * (r + am * 0.9), centre + d * mid_r + Vector2(-d.y, d.x) * am * 0.8, centre + d * mid_r - Vector2(-d.y, d.x) * am * 0.8, col)


## Quad a-b-c-d with a colour per corner (for fades).
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	for pc in [[a, ca], [b, cb], [c, cc], [a, ca], [c, cc], [d, cd]]:
		_im.surface_set_color(pc[1])
		_im.surface_add_vertex(_v(pc[0]))


func draw_run(r: RunSim) -> void:
	_im.clear_surfaces()
	set_labels_visible(false)
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var mag: float = clampf(maxf(absf(r.lean.x), absf(r.lean.y)), 0.0, 1.0)
	var col: Color = _danger_color(clampf((mag - 0.25) / 0.55, 0.0, 1.0))
	var radius: float = 0.42
	_ring(r.pos, radius, 0.02, Color(col, 0.75), 32)
	var off: Vector2 = (r.forward() * r.lean.x + r.right() * r.lean.y) * radius
	_line(r.pos, r.pos + off, 0.02, Color(col, 0.8))
	_disc(r.pos + off, 0.055, col, 14)
	_draw_hint(r.pos)
	_im.surface_end()


static func _danger_color(t: float) -> Color:
	return SAFE.lerp(WARN, clampf(t * 2.0, 0.0, 1.0)) if t < 0.5 else WARN.lerp(DANGER, clampf(t * 2.0 - 1.0, 0.0, 1.0))


func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, Y, p.y) - global_position


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	for p in [a, b, c]:
		_im.surface_set_color(col)
		_im.surface_add_vertex(_v(p))


func _line(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d: Vector2 = b - a
	if d.length() < 0.0001:
		return
	var n: Vector2 = Vector2(-d.y, d.x).normalized() * w * 0.5
	_tri(a - n, a + n, b + n, col)
	_tri(a - n, b + n, b - n, col)


func _disc(c: Vector2, r: float, col: Color, seg: int) -> void:
	for k in range(seg):
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		_tri(c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r, col)


func _ring(c: Vector2, r: float, w: float, col: Color, seg: int) -> void:
	for k in range(seg):
		var a0: float = TAU * float(k) / float(seg)
		var a1: float = TAU * float(k + 1) / float(seg)
		var o0 := Vector2(cos(a0), sin(a0))
		var o1 := Vector2(cos(a1), sin(a1))
		_tri(c + o0 * (r - w), c + o0 * r, c + o1 * r, col)
		_tri(c + o0 * (r - w), c + o1 * r, c + o1 * (r - w), col)
