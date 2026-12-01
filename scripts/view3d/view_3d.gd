class_name View3D
extends Node3D
## Root of the 3D third-person view layer (D-017). Instanced in world.tscn; WorldBuilder calls
## bind() after it has bound the 2D sim, and snap() after reset / respawn / teleport.
## The 2D world keeps running (physics + logic) but is hidden; this layer only reads it.

const BABY_SCENE := preload("res://scenes/view3d/baby_3d.tscn")

var cfg: Dictionary = {}
var mapper: ViewMapper = null
var factory: PropFactory = null
var world: WorldBuilder = null
var bound: bool = false

@onready var camera: ChaseCamera3D = $ChaseCamera3D
@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var rooms_root: Node3D = $Rooms
@onready var actors_root: Node3D = $Actors


func bind(world_node: WorldBuilder) -> void:
	world = world_node
	cfg = Config.view_3d()
	var offsets: Array = Config.lane()["y_offsets_px"]
	mapper = ViewMapper.new(cfg, offsets)
	factory = PropFactory.new(cfg)
	_apply_lighting(cfg.get("lighting", {}))
	_build_rooms()
	_build_actors()
	camera.configure(cfg.get("camera", {}))
	camera.follow(_baby_view())
	bound = true


func snap() -> void:
	if not bound:
		return
	var b: Baby3D = _baby_view()
	if b != null:
		b.snap()
	camera.snap_to_target()


func _baby_view() -> Baby3D:
	return actors_root.get_node_or_null("Baby3D") as Baby3D


func _apply_lighting(light_cfg: Dictionary) -> void:
	var rot: Array = light_cfg.get("sun_rot_deg", [-55, -30, 0])
	sun.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	sun.light_energy = float(light_cfg.get("sun_energy", 1.0))
	sun.light_color = Color(str(light_cfg.get("sun_color", "#FFFFFF")))
	sun.shadow_enabled = bool(light_cfg.get("shadows", true))
	sun.directional_shadow_max_distance = float(light_cfg.get("shadow_max_distance_m", 14.0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(str(light_cfg.get("bg_color", "#FFF4E0")))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(light_cfg.get("ambient_color", "#FFF4E0")))
	env.ambient_light_energy = float(light_cfg.get("ambient_energy", 0.6))
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world_env.environment = env


func _build_rooms() -> void:
	var all_rooms: Array = Config.rooms()
	for i in range(all_rooms.size()):
		var rv := RoomView3D.new()
		rooms_root.add_child(rv)
		rv.build(all_rooms[i], Config.room_start_x(i), cfg, mapper, factory)
	_build_end_wall()


func _build_end_wall() -> void:
	var h: float = float(cfg.get("wall_height_m", 2.6))
	var z_back: float = mapper.lanes_min_z() - float(cfg.get("floor_back_margin_m", 1.5))
	var z_front: float = mapper.lanes_max_z() + float(cfg.get("floor_front_margin_m", 1.2))
	var t: float = float(cfg.get("wall_thickness_m", 0.12))
	var x_end: float = mapper.x_to_m(Config.total_world_length())
	var wall := Prim3D.box(Vector3(t, h, z_front - z_back), factory.col("wall"), Vector3(x_end + t * 0.5, h * 0.5, (z_back + z_front) * 0.5))
	wall.name = "EndWall"
	rooms_root.add_child(wall)


func _build_actors() -> void:
	for c in world.checkpoints_container.get_children():
		if c is CheckpointNode:
			var cv := CheckpointView3D.new()
			actors_root.add_child(cv)
			cv.bind(c as CheckpointNode, mapper, factory)
	for c in world.pickups_container.get_children():
		if c is MilkBottlePickup:
			var pv := PickupView3D.new()
			actors_root.add_child(pv)
			pv.bind(c as MilkBottlePickup, mapper, factory)
	for c in world.hazards_container.get_children():
		if c is HazardBase:
			var hv := HazardView3D.new()
			actors_root.add_child(hv)
			hv.bind(c as HazardBase, mapper, factory)
	for c in world.events_container.get_children():
		if c is TransitionEvent:
			var ev := EventView3D.new()
			actors_root.add_child(ev)
			ev.bind(c as TransitionEvent, mapper, factory)
		elif c is GoalNode:
			var gv := GoalView3D.new()
			actors_root.add_child(gv)
			gv.bind(c as GoalNode, mapper, factory, cfg.get("goal", {}), cfg.get("lighting", {}))
	var baby_view := BABY_SCENE.instantiate() as Baby3D
	baby_view.name = "Baby3D"
	actors_root.add_child(baby_view)
	baby_view.bind(world.baby, mapper, cfg.get("baby", {}))


func count_views() -> int:
	return actors_root.get_child_count()


## One-line summary for the F1 debug overlay.
func debug_line() -> String:
	if not bound:
		return "3d: off"
	var b: Baby3D = _baby_view()
	var cam: Vector3 = camera.global_position
	return "3d: %s | cam(%.1f, %.1f, %.1f) pitch %.0f° yaw %.0f° | views %d" % [
		b.debug_summary() if b != null else "-", cam.x, cam.y, cam.z,
		camera.pitch_deg, camera.yaw_deg, count_views(),
	]
