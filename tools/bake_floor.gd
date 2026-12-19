extends SceneTree
## Bakes data/floor_bake.res (D-027): the house FloorMap (rug heights + colliders for raised geometry)
## and the FloorContact hulls of Bean, Mama and Mochi the cat. Re-run after changing rooms, props, doors, walls or
## the floor settings in data/house.json, or the baby / Mama models (tests/house_tests.gd checks it).
## Run: godot --headless --path . -s res://tools/bake_floor.gd [-- <level id>]   (default: every level, D-044)


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var ids: Array = []
	for l in HouseConfig.levels():
		ids.append(str((l as Dictionary).get("id", "")))
	if args.size() > 0:
		ids = [args[0]]
	var ok: bool = true
	for id in ids:
		HouseConfig.set_level(str(id))
		ok = _bake_level() and ok
	quit(0 if ok else 1)


func _bake_level() -> bool:
	var data: Dictionary = HouseConfig.data()
	var builder := HouseBuilder.new()
	root.add_child(builder)
	builder.build_geometry(data)
	var key: int = FloorBake.layout_hash_of(data)
	var bake: FloorBake = FloorBake.from_floor_map(builder.compute_floor_map(key), key)
	var bean: Node3D = BabyAvatar.MODEL.instantiate()
	bake.contacts[BabyAvatar.MODEL.resource_path] = FloorContact.build(bean, BabyAvatar.POSE_BONES).to_data(bean)
	var mom_path: String = str((data.get("mom", {}) as Dictionary).get("model", ""))
	if ResourceLoader.exists(mom_path):
		var mom: Node3D = (load(mom_path) as PackedScene).instantiate()
		bake.contacts[mom_path] = FloorContact.build(mom, [], MomNpc.MOM_CLUSTER_VERTS).to_data(mom)
		mom.free()
	var cat_path: String = str(((data.get("hazards", {}) as Dictionary).get("cat", {}) as Dictionary).get("model", ""))
	if ResourceLoader.exists(cat_path):
		var cat: Node3D = (load(cat_path) as PackedScene).instantiate()
		bake.contacts[cat_path] = FloorContact.build(cat, [], CatNpc.CLUSTER_VERTS).to_data(cat)
		cat.free()
	var out: String = FloorBake.path()
	var err: int = ResourceSaver.save(bake, out, ResourceSaver.FLAG_COMPRESS)
	bean.free()
	builder.free()
	print("floor bake [%s]: %s  map %dx%d  extra colliders %d  contacts %s  -> %s" % [
		HouseConfig.level_id, error_string(err), bake.w, bake.h, bake.extra_rects.size(), bake.contacts.keys(), out])
	return err == OK
