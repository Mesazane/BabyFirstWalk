class_name HazardView3D
extends Node3D
## 3D presentation of one HazardBase (D-017). Reads the 2D hazard's public state every frame;
## never writes back. Static blocks and zones get one prop per occupied lane, sized sideways
## from the same lateral_width_px the sim collides with (D-021).

var hazard: HazardBase = null
var mapper: ViewMapper = null
var factory: PropFactory = null

var _lane_props: Array[Node3D] = []
var _mover: Node3D = null
var _tell: Label3D = null
var _t: float = 0.0
var _jiggle_m: float = 0.02


func bind(h: HazardBase, view_mapper: ViewMapper, prop_factory: PropFactory) -> void:
	hazard = h
	mapper = view_mapper
	factory = prop_factory
	name = "View_%s" % h.name
	_jiggle_m = factory.p("jiggle_m", 0.02)
	_build()
	_sync()


func _build() -> void:
	match hazard.behavior:
		&"static_block":
			_build_per_lane(func() -> Node3D: return _static_prop())
		&"slow_zone", &"slide_zone":
			_build_per_lane(func() -> Node3D: return _zone_prop())
		&"trip_zone":
			_build_rug()
		&"approaching_projectile":
			_mover = factory.ball(mapper.px_to_m(float(hazard.cfg.get("radius", 40.0))))
		&"patrol":
			_mover = factory.vacuum(mapper.px_to_m(PatrolVacuumHazard.BODY_RADIUS))
		&"lane_crossing":
			_mover = _cat_prop()
	if _mover != null:
		add_child(_mover)
		if hazard.behavior != &"patrol":
			_tell = factory.tell_label("!")
			_mover.add_child(_tell)


func _span_px() -> float:
	if hazard is StaticBlockHazard:
		return (hazard as StaticBlockHazard).block_width
	if hazard is ZoneHazard:
		return (hazard as ZoneHazard).zone_length
	return 0.0


func _build_per_lane(maker: Callable) -> void:
	for ln in hazard.lanes:
		var prop: Node3D = maker.call()
		prop.position = Vector3(0.0, 0.0, mapper.lane_to_z(ln))
		add_child(prop)
		_lane_props.append(prop)


func _static_prop() -> Node3D:
	var w_m: float = mapper.px_to_m(_span_px())
	match hazard.hazard_type:
		&"shoe_pile":
			return factory.shoe_pile(w_m)
		&"chair_legs":
			return factory.chair_legs()
	return factory.toy_blocks(w_m)


func _zone_prop() -> Node3D:
	var len_m: float = mapper.px_to_m(_span_px())
	var depth_m: float = mapper.lane_y_to_z(hazard.lateral_half_px * 2.0)
	if hazard.hazard_type == &"pillow_pile":
		return factory.pillow_pile(len_m, depth_m)
	return factory.puddle(len_m, depth_m)


func _build_rug() -> void:
	var centres: Array[float] = hazard.lateral_centres()
	centres.sort()
	var z0: float = mapper.lane_y_to_z(centres[0] - hazard.lateral_half_px)
	var z1: float = mapper.lane_y_to_z(centres[centres.size() - 1] + hazard.lateral_half_px)
	var rug: Node3D = factory.rug_edge(mapper.px_to_m(_span_px()), z1 - z0)
	rug.position.z = (z0 + z1) * 0.5
	add_child(rug)
	_lane_props.append(rug)


func _cat_prop() -> Node3D:
	var cat := hazard as CatCrossingHazard
	var yaw: float = 0.0 if cat == null or cat.to_lane >= cat.from_lane else 180.0
	var root := Node3D.new()
	root.name = "A-09_cat"
	var m: Node3D = factory.model("cat", Vector3(0.0, yaw, 0.0))
	m.name = "Model"
	root.add_child(m)
	root.add_child(Prim3D.blob_shadow(0.22, factory.col("shadow"), 0.28))
	return root


func _process(delta: float) -> void:
	if hazard == null or not is_instance_valid(hazard):
		return
	_t += delta
	_sync()


func _sync() -> void:
	visible = hazard.visible
	if not visible:
		return
	var centre_px: float = hazard.world_x + _span_px() * 0.5
	position = Vector3(mapper.x_to_m(centre_px), 0.0, 0.0)
	match hazard.behavior:
		&"static_block":
			_sync_static()
		&"slow_zone":
			for prop in _lane_props:
				prop.position.y = -(hazard as ZoneHazard).get_bounce_amount() * _jiggle_m
		&"approaching_projectile":
			_sync_ball()
		&"patrol":
			_sync_vacuum()
		&"lane_crossing":
			_sync_cat()


func _sync_static() -> void:
	var block := hazard as StaticBlockHazard
	var jig: float = sin(_t * 14.0) * _jiggle_m if block.is_telling() and hazard.hazard_type == &"toy_blocks" else 0.0
	for prop in _lane_props:
		prop.position.y = maxf(0.0, jig)


func _sync_ball() -> void:
	var ball := hazard as RollingBallHazard
	_mover.position = Vector3(0.0, 0.0, mapper.lane_to_z(hazard.lanes[0]))
	var spin := _mover.get_node_or_null("Spin") as Node3D
	if spin != null:
		spin.rotation.z = -ball.get_roll_angle()
	_tell.visible = ball.is_triggered() and fmod(_t, 0.4) < 0.28


func _sync_vacuum() -> void:
	var vac := hazard as PatrolVacuumHazard
	_mover.position = Vector3(0.0, 0.0, mapper.lane_to_z(hazard.lanes[0]))
	_mover.rotation.y = 0.0 if vac.get_direction() >= 0.0 else PI
	var led := _mover.get_node_or_null("Led") as MeshInstance3D
	if led != null:
		led.visible = vac.is_led_on()


func _sync_cat() -> void:
	var cat := hazard as CatCrossingHazard
	_mover.position = Vector3(0.0, 0.0, mapper.lane_y_to_z(cat.get_lane_y_offset()))
	_tell.visible = cat.is_telling()
	var m := _mover.get_node_or_null("Model") as Node3D
	if m != null:
		var spec: Dictionary = factory.models.get("cat", {})
		ModelFit.play_loop(m, str(spec.get("anim", "walk")) if cat.is_crossing() else str(spec.get("idle_anim", "idle")))
