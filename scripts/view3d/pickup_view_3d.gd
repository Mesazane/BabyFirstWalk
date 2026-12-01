class_name PickupView3D
extends Node3D
## 3D milk bottle (A-03) mirroring a MilkBottlePickup: bobs, spins, hides when collected.

var pickup: MilkBottlePickup = null
var _body: Node3D = null
var _t: float = 0.0
var _bob_m: float = 0.04
var _hover_m: float = 0.12


func bind(p: MilkBottlePickup, mapper: ViewMapper, factory: PropFactory) -> void:
	pickup = p
	name = "View_%s" % p.name
	_bob_m = factory.p("milk_bob_m", 0.04)
	_hover_m = factory.p("milk_hover_m", 0.12)
	var prop: Node3D = factory.milk_bottle()
	add_child(prop)
	_body = prop.get_node_or_null("Body") as Node3D
	position = Vector3(mapper.x_to_m(p.world_x), 0.0, mapper.lane_to_z(p.lane))
	_t = p.world_x
	visible = p.visible


func _process(delta: float) -> void:
	if pickup == null or not is_instance_valid(pickup):
		return
	visible = pickup.visible and not pickup.collected
	if not visible:
		return
	_t += delta
	if _body != null:
		_body.position.y = _hover_m + sin(_t * 3.5) * _bob_m
		_body.rotation.y = _t * 1.2
