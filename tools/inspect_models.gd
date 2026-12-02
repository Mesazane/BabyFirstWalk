extends SceneTree
## Dev helper: prints AABB, meshes, skeleton and animations of GLBs. Usage: godot --headless -s res://tools/inspect_models.gd
func _init() -> void:
	for p in ["res://assets/models/rooms/low_poly_bedroom_parent.glb", "res://assets/models/rooms/low_poly_living_room.glb", "res://assets/models/mom/mom.glb", "res://assets/models/gold/pacifier_emas.glb", "res://assets/models/gold/sepatu_bayi_emas.glb", "res://assets/models/baby/baby_bean.glb"]:
		var ps := load(p) as PackedScene
		if ps == null:
			print("FAIL ", p); continue
		var n := ps.instantiate()
		print("== ", p, " aabb=", ModelFit.merged_aabb(n))
		var meshes := n.find_children("*", "MeshInstance3D", true, false)
		print("  meshes: ", meshes.size())
		var tri := 0
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh: 
				for s in mi.mesh.get_surface_count():
					var arr = mi.mesh.surface_get_arrays(s)
					if arr[Mesh.ARRAY_INDEX] != null: tri += arr[Mesh.ARRAY_INDEX].size() / 3
		print("  tris: ", tri)
		for a in n.find_children("*", "AnimationPlayer", true, false):
			print("  anims: ", (a as AnimationPlayer).get_animation_list())
		for s in n.find_children("*", "Skeleton3D", true, false):
			var names := []
			for i in (s as Skeleton3D).get_bone_count(): names.append((s as Skeleton3D).get_bone_name(i))
			print("  bones: ", names.size(), " ", names.slice(0, 40))
		if meshes.size() < 40:
			for m in meshes: print("   - ", m.name, " ", (m as MeshInstance3D).get_aabb())
		n.free()
	quit()
