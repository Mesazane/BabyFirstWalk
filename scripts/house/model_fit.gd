class_name ModelFit
extends RefCounted
## Instances a GLB, measures its merged AABB, scales it (scale | height_m | max_extent_m),
## moves its origin to the bottom-centre and applies rot_deg (D-017).
## The returned wrapper carries meta "fit_size" (Vector3, metres, after rotation).


static func merged_aabb(root: Node) -> AABB:
	var acc: Array[AABB] = []
	_collect(root, Transform3D.IDENTITY, acc, true)
	return acc[0] if not acc.is_empty() else AABB(Vector3.ZERO, Vector3.ONE * 0.01)


static func _collect(n: Node, xf: Transform3D, acc: Array[AABB], is_root: bool) -> void:
	var t: Transform3D = xf
	if n is Node3D and not is_root:
		t = xf * (n as Node3D).transform
	if n is VisualInstance3D:
		var box: AABB = t * (n as VisualInstance3D).get_aabb()
		if acc.is_empty():
			acc.append(box)
		else:
			acc[0] = acc[0].merge(box)
	for c in n.get_children():
		_collect(c, t, acc, false)


static func fit_scale(aabb: AABB, spec: Dictionary) -> float:
	if spec.has("height_m"):
		return float(spec["height_m"]) / maxf(0.0001, aabb.size.y)
	if spec.has("max_extent_m"):
		return float(spec["max_extent_m"]) / maxf(0.0001, maxf(aabb.size.x, aabb.size.z))
	return float(spec.get("scale", 1.0))


static func rot_from_spec(spec: Dictionary) -> Vector3:
	var r: Variant = spec.get("rot_deg", [0, 0, 0])
	if r is Array and (r as Array).size() >= 3:
		var a: Array = r
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if r is float or r is int:
		return Vector3(0.0, float(r), 0.0)
	return Vector3.ZERO


## Builds the fitted wrapper. `extra_rot` (degrees) is added to the spec rotation.
static func build(spec: Dictionary, extra_rot: Vector3 = Vector3.ZERO) -> Node3D:
	var wrapper := Node3D.new()
	var path: String = str(spec.get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("ModelFit: missing model '%s'" % path)
		wrapper.set_meta("fit_size", Vector3.ZERO)
		return wrapper
	var packed := load(path) as PackedScene
	var model := packed.instantiate() as Node3D
	var box: AABB = merged_aabb(model)
	var s: float = fit_scale(box, spec)
	model.scale = Vector3.ONE * s
	var centre: Vector3 = box.get_center()
	model.position = -Vector3(centre.x, box.position.y, centre.z) * s
	wrapper.add_child(model)
	var rot: Vector3 = rot_from_spec(spec) + extra_rot
	wrapper.rotation_degrees = rot
	wrapper.set_meta("fit_size", rotated_size(box.size * s, rot.y))
	wrapper.set_meta("anim_player", find_anim_player(model))
	var anim: String = str(spec.get("anim", ""))
	if not anim.is_empty():
		play_loop(wrapper, anim)
	return wrapper


## Footprint of a box rotated around Y (axis-aligned bounds).
static func rotated_size(size: Vector3, yaw_deg: float) -> Vector3:
	var c: float = absf(cos(deg_to_rad(yaw_deg)))
	var s: float = absf(sin(deg_to_rad(yaw_deg)))
	return Vector3(size.x * c + size.z * s, size.y, size.x * s + size.z * c)


static func find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found: AnimationPlayer = find_anim_player(c)
		if found != null:
			return found
	return null


## Plays `anim_name` looping on the wrapper's AnimationPlayer (no-op if absent).
static func play_loop(wrapper: Node3D, anim_name: String) -> void:
	var ap: Variant = wrapper.get_meta("anim_player", null)
	if not (ap is AnimationPlayer):
		return
	var player := ap as AnimationPlayer
	if not player.has_animation(anim_name):
		return
	var anim: Animation = player.get_animation(anim_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	if player.current_animation != anim_name:
		player.play(anim_name)


## Bounds of a skinned model in its CURRENT pose (CPU skinning of every vertex), in `root`'s space.
## Needed for models whose bind pose differs from how they stand (e.g. a Z-up armature, D-030).
static func posed_aabb(root: Node) -> AABB:
	var acc := AABB()
	var first: bool = true
	for mi_n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_n as MeshInstance3D
		if mi.mesh == null:
			continue
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		var mi_xf: Transform3D = _rel_xform(mi, root)
		var sk_xf: Transform3D = _rel_xform(sk, root) if sk != null else Transform3D.IDENTITY
		for si in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var mats: Array[Transform3D] = []
			var bones: PackedInt32Array = PackedInt32Array()
			var weights: PackedFloat32Array = PackedFloat32Array()
			var per: int = 0
			if sk != null and arr[Mesh.ARRAY_BONES] != null:
				bones = arr[Mesh.ARRAY_BONES]
				weights = arr[Mesh.ARRAY_WEIGHTS]
				@warning_ignore("integer_division")  # whole bones per vertex, on purpose
				per = bones.size() / maxi(1, verts.size())
				for k in range(mi.skin.get_bind_count()):
					var bi: int = mi.skin.get_bind_bone(k)
					if bi < 0:
						bi = sk.find_bone(mi.skin.get_bind_name(k))
					mats.append(sk_xf * sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(k))
			for vi in range(verts.size()):
				var p: Vector3
				if per > 0:
					p = Vector3.ZERO
					for j in range(per):
						var w: float = weights[vi * per + j]
						if w > 0.0:
							p += (mats[bones[vi * per + j]] * verts[vi]) * w
				else:
					p = mi_xf * verts[vi]
				if first:
					acc = AABB(p, Vector3.ZERO)
					first = false
				else:
					acc = acc.expand(p)
	return acc


## Transform of `n` relative to its ancestor `root` (works outside the scene tree).
static func _rel_xform(n: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
