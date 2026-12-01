class_name CheckpointView3D
extends Node3D
## 3D checkpoint flag beside the back wall; turns green once reached (mirrors CheckpointNode).

var checkpoint: CheckpointNode = null
var _flag: MeshInstance3D = null
var _col_off: Color
var _col_on: Color


func bind(cp: CheckpointNode, mapper: ViewMapper, factory: PropFactory) -> void:
	checkpoint = cp
	name = "View_%s" % cp.name
	_col_off = factory.col("checkpoint_unreached")
	_col_on = factory.col("checkpoint_reached")
	var h: float = factory.p("checkpoint_pole_m", 0.9)
	add_child(Prim3D.cylinder(0.02, h, factory.col("outline"), Vector3(0.0, h * 0.5, 0.0)))
	_flag = Prim3D.box(Vector3(0.28, 0.18, 0.02), _col_off, Vector3(0.15, h - 0.1, 0.0))
	_flag.material_override = Prim3D.mat(_col_off)
	add_child(_flag)
	position = Vector3(mapper.x_to_m(cp.world_x), 0.0, mapper.lanes_min_z() - 0.15)


func _process(_delta: float) -> void:
	if checkpoint == null or not is_instance_valid(checkpoint) or _flag == null:
		return
	_flag.material_override = Prim3D.mat(_col_on if checkpoint.reached else _col_off)
