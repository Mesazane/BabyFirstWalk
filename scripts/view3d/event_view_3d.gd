class_name EventView3D
extends Node3D
## 3D marker for a TransitionEvent (pull-up / let-go): a pulsing gold floor ring across the
## lanes, hidden once the event is completed (mirrors the 2D MarkerVisual).

var event_node: TransitionEvent = null
var _ring: Node3D = null
var _t: float = 0.0


func bind(ev: TransitionEvent, mapper: ViewMapper, factory: PropFactory) -> void:
	event_node = ev
	name = "View_%s" % ev.name
	var r: float = factory.p("event_ring_m", 0.6)
	var c: Color = factory.col("event_marker")
	_ring = Node3D.new()
	for ln in range(mapper.lane_offsets_px.size()):
		var ring := Prim3D.torus(r * 0.42, r * 0.5, c, Vector3(0.0, 0.02, mapper.lane_to_z(ln)))
		ring.scale = Vector3(1.0, 0.15, 1.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.add_child(ring)
	add_child(_ring)
	var arrow := Prim3D.label("↑", c, int(factory.p("font_size", 96)), factory.p("label_pixel_size", 0.004))
	arrow.position = Vector3(0.0, 0.6, mapper.lane_to_z(0))
	_ring.add_child(arrow)
	position = Vector3(mapper.x_to_m(ev.world_x), 0.0, 0.0)


func _process(delta: float) -> void:
	if event_node == null or not is_instance_valid(event_node):
		return
	_t += delta
	_ring.visible = not event_node.completed
	if _ring.visible:
		var s: float = 1.0 + sin(_t * 4.0) * 0.08
		_ring.scale = Vector3(s, 1.0, s)
