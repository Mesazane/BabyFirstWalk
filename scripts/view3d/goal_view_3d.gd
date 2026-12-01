class_name GoalView3D
extends Node3D
## 3D parents at the goal (Kenney mini characters, CC0): idle until the hug, then emote-yes,
## with floating hearts and a warm light (ART_AND_UI_DIRECTION §4 "Parents").

var goal: GoalNode = null
var _mama: Node3D = null
var _papa: Node3D = null
var _hearts: Label3D = null
var _factory: PropFactory = null
var _t: float = 0.0


func bind(g: GoalNode, mapper: ViewMapper, factory: PropFactory, goal_cfg: Dictionary, light_cfg: Dictionary) -> void:
	goal = g
	_factory = factory
	name = "View_Goal"
	var off_m: float = mapper.px_to_m(float(goal_cfg.get("offset_x_px", 90.0)))
	_mama = factory.model("mama")
	_mama.position = Vector3(off_m, 0.0, mapper.lane_pos_to_z(float(goal_cfg.get("mama_lane_pos", 0.4))))
	add_child(_mama)
	_papa = factory.model("papa")
	_papa.position = Vector3(off_m, 0.0, mapper.lane_pos_to_z(float(goal_cfg.get("papa_lane_pos", 1.6))))
	add_child(_papa)
	_hearts = Prim3D.label("♥ ♥ ♥", factory.col("toy_red"), int(factory.p("font_size", 96)), factory.p("label_pixel_size", 0.004))
	_hearts.position = Vector3(off_m, 1.9, 0.0)
	_hearts.visible = false
	add_child(_hearts)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(str(light_cfg.get("goal_light_color", "#FFD9A0")))
	lamp.light_energy = float(light_cfg.get("goal_light_energy", 2.0))
	lamp.omni_range = float(light_cfg.get("goal_light_range_m", 5.0))
	lamp.position = Vector3(off_m + 0.5, 1.6, 0.0)
	add_child(lamp)
	position = Vector3(mapper.x_to_m(g.world_x), 0.0, 0.0)


func _process(delta: float) -> void:
	if goal == null or not is_instance_valid(goal):
		return
	_t += delta
	_hearts.visible = goal.triggered
	if goal.triggered:
		_hearts.position.y = 1.9 + fmod(_t * 0.3, 0.3)
	for pair in [[_mama, "mama"], [_papa, "papa"]]:
		var spec: Dictionary = _factory.models.get(str(pair[1]), {})
		var anim_key: String = "happy_anim" if goal.triggered else "anim"
		ModelFit.play_loop(pair[0] as Node3D, str(spec.get(anim_key, "idle")))
