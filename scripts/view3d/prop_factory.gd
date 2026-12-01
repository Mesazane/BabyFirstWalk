class_name PropFactory
extends RefCounted
## Builds placeholder 3D props for hazards/pickups from primitives or the Kenney model library
## (asset IDs from ART_AND_UI_DIRECTION §9). Every size comes from `view_3d` in the JSON.

var colors: Dictionary = {}
var props: Dictionary = {}
var models: Dictionary = {}
var hazard_props: Dictionary = {}


func _init(view_cfg: Dictionary) -> void:
	colors = view_cfg.get("colors", {})
	props = view_cfg.get("props", {})
	models = view_cfg.get("models", {})
	hazard_props = view_cfg.get("hazard_props", {})


func col(key: String) -> Color:
	return Prim3D.color(colors, key)


func p(key: String, fallback: float) -> float:
	return float(props.get(key, fallback))


func model(model_id: String, extra_rot: Vector3 = Vector3.ZERO) -> Node3D:
	var spec: Variant = models.get(model_id, null)
	if not (spec is Dictionary):
		push_warning("PropFactory: unknown model id '%s'" % model_id)
		return Node3D.new()
	return ModelFit.build(spec, extra_rot)


## A-04 toy blocks: a little stacked tower of red/yellow/blue cubes spanning `w_m`.
func toy_blocks(w_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-04_toy_blocks"
	var s: float = p("toy_block_size_m", 0.2)
	var palette: Array[Color] = [col("toy_red"), col("toy_yellow"), col("toy_blue")]
	var per_row: int = maxi(1, int(w_m / (s * 1.05)))
	var i: int = 0
	for row in range(2):
		var count: int = maxi(1, per_row - row)
		for k in range(count):
			var x: float = (float(k) - float(count - 1) * 0.5) * s * 1.05
			var cube := Prim3D.box(Vector3.ONE * s, palette[i % palette.size()], Vector3(x, s * (0.5 + row), 0.0))
			cube.rotation.y = 0.15 * float((i % 3) - 1)
			root.add_child(cube)
			i += 1
	var top := Prim3D.box(Vector3.ONE * s, palette[(i + 1) % palette.size()], Vector3(0.0, s * 2.5, 0.0))
	top.rotation.y = 0.5
	root.add_child(top)
	return root


## A-05 shoe pile: a few brown shoes scattered across `w_m`.
func shoe_pile(w_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-04_shoe_pile"
	var l: float = p("shoe_length_m", 0.24)
	var c: Color = col("shoes")
	var n: int = maxi(2, int(w_m / (l * 0.6)))
	for k in range(n):
		var shoe := Node3D.new()
		var x: float = (float(k) - float(n - 1) * 0.5) * (w_m / float(n))
		shoe.position = Vector3(x, 0.0, (float(k % 2) - 0.5) * l * 0.6)
		shoe.rotation.y = 0.9 * float((k * 7) % 5 - 2) / 2.0
		shoe.add_child(Prim3D.box(Vector3(l, l * 0.3, l * 0.42), c, Vector3(0.0, l * 0.15, 0.0)))
		shoe.add_child(Prim3D.box(Vector3(l * 0.4, l * 0.35, l * 0.42), c.darkened(0.2), Vector3(-l * 0.3, l * 0.35, 0.0)))
		if k % 3 == 1:
			shoe.position.y = l * 0.3
		root.add_child(shoe)
	return root


func chair_legs() -> Node3D:
	var cfg: Dictionary = hazard_props.get("chair_legs", {})
	var m: Node3D = model(str(cfg.get("model", "chair")), ModelFit.rot_from_spec(cfg))
	m.name = "A-04_chair_legs"
	return m


## Zone of soft pillows spread along `len_m`, `depth_m` deep sideways (D-021).
func pillow_pile(len_m: float, depth_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-05_pillow_pile"
	var ids: Array = (hazard_props.get("pillow_pile", {}) as Dictionary).get("models", ["pillow"])
	var n: int = ids.size()
	for k in range(n):
		var m: Node3D = model(str(ids[k]), Vector3(0.0, 25.0 * float(k - 1), 0.0))
		m.position = Vector3((float(k) + 0.5) / float(n) * len_m - len_m * 0.5, 0.0, 0.0)
		root.add_child(m)
	var lav := Prim3D.box(Vector3(len_m * 0.9, 0.06, depth_m), col("pillow"), Vector3(0.0, 0.03, 0.0))
	root.add_child(lav)
	return root


## Puddle `len_m` long and `depth_m` deep sideways (D-021).
func puddle(len_m: float, depth_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-05_spill_puddle"
	var h: float = p("puddle_height_m", 0.012)
	var disc := Prim3D.cylinder(0.5, h, col("puddle"), Vector3(0.0, h * 0.5, 0.0), 0.08)
	disc.scale = Vector3(len_m * 0.95, 1.0, depth_m)
	disc.name = "AnimTarget"
	root.add_child(disc)
	var hi := Prim3D.cylinder(0.5, h, col("puddle_hi"), Vector3(-len_m * 0.15, h * 1.2, -depth_m * 0.1), 0.05)
	hi.scale = Vector3(len_m * 0.25, 1.0, depth_m * 0.24)
	root.add_child(hi)
	return root


func rug_edge(len_m: float, depth_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-05_rug_edge"
	var h: float = p("rug_height_m", 0.03)
	root.add_child(Prim3D.box(Vector3(len_m, h, depth_m), col("rug"), Vector3(0.0, h * 0.5, 0.0)))
	for k in range(3):
		var x: float = (float(k) - 1.0) * len_m * 0.28
		root.add_child(Prim3D.box(Vector3(len_m * 0.06, h * 1.1, depth_m * 0.98), col("rug_stripe"), Vector3(x, h * 0.55, 0.0)))
	var curl_r: float = p("rug_curl_radius_m", 0.07)
	var curl := Prim3D.cylinder(curl_r, depth_m, col("rug"), Vector3(-len_m * 0.5, curl_r, 0.0))
	curl.rotation.x = PI * 0.5
	root.add_child(curl)
	return root


func ball(radius_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-09_rolling_ball"
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position.y = radius_m
	spin.add_child(Prim3D.sphere(radius_m, col("toy_red"), Vector3.ZERO, 0.5))
	var band := Prim3D.torus(radius_m * 0.93, radius_m * 1.02, col("toy_yellow"))
	band.rotation.x = PI * 0.5
	spin.add_child(band)
	var band2 := Prim3D.torus(radius_m * 0.93, radius_m * 1.02, col("rug_stripe"))
	spin.add_child(band2)
	root.add_child(spin)
	root.add_child(Prim3D.blob_shadow(radius_m * 1.1, col("shadow"), 0.3))
	return root


func vacuum(radius_m: float) -> Node3D:
	var root := Node3D.new()
	root.name = "A-06_robot_vacuum"
	var h: float = p("vacuum_height_m", 0.1)
	root.add_child(Prim3D.cylinder(radius_m, h, col("vacuum"), Vector3(0.0, h * 0.5 + 0.01, 0.0), 0.4))
	root.add_child(Prim3D.cylinder(radius_m * 0.7, h * 0.2, col("vacuum").lightened(0.25), Vector3(0.0, h + 0.02, 0.0), 0.3))
	var led := Prim3D.sphere(radius_m * 0.12, col("vacuum_led_on"), Vector3(radius_m * 0.75, h + 0.01, 0.0))
	led.name = "Led"
	root.add_child(led)
	root.add_child(Prim3D.box(Vector3(radius_m * 0.3, h * 0.7, radius_m * 1.6), col("toy_yellow"), Vector3(radius_m * 0.82, h * 0.45, 0.0)))
	root.add_child(Prim3D.blob_shadow(radius_m * 1.05, col("shadow"), 0.3))
	return root


func milk_bottle() -> Node3D:
	var root := Node3D.new()
	root.name = "A-03_milk_bottle"
	var h: float = p("milk_height_m", 0.32)
	var body := Node3D.new()
	body.name = "Body"
	body.add_child(Prim3D.cylinder(h * 0.22, h * 0.62, col("milk"), Vector3(0.0, h * 0.31, 0.0), 0.3))
	body.add_child(Prim3D.cylinder(h * 0.235, h * 0.08, col("milk_cap"), Vector3(0.0, h * 0.2, 0.0)))
	body.add_child(Prim3D.cylinder(h * 0.2, h * 0.12, col("milk_cap"), Vector3(0.0, h * 0.68, 0.0)))
	body.add_child(Prim3D.capsule(h * 0.08, h * 0.24, col("toy_yellow"), Vector3(0.0, h * 0.82, 0.0)))
	var glow_c := col("milk")
	glow_c.a = 0.35
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = h * 0.55
	gm.height = h * 1.1
	gm.material = Prim3D.mat(glow_c, 1.0, true)
	glow.mesh = gm
	glow.position.y = h * 0.45
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(glow)
	root.add_child(body)
	root.add_child(Prim3D.blob_shadow(h * 0.3, col("shadow"), 0.25))
	return root


func tell_label(text: String) -> Label3D:
	var l := Prim3D.label(text, col("danger"), int(p("font_size", 96)), p("label_pixel_size", 0.004))
	l.position.y = p("tell_label_height_m", 0.75)
	l.visible = false
	return l
