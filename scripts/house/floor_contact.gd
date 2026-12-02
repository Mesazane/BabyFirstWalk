class_name FloorContact
extends RefCounted
## Floor collider built from a model's own mesh (D-027). The game has no engine physics, so "touching
## the floor" means: the lowest point of the posed mesh must not go below y = 0.
## Skinned meshes are split into rigid clusters per bone (a vertex joins every bone that carries at least
## MIN_WEIGHT of it; bones with few vertices, e.g. fingers and toes, merge into their parent), and each
## cluster keeps only a simplified convex hull. lowest_y() then costs ~20 hulls x 32 points per call,
## cheap enough for every frame on the web build. Static meshes keep one hull per MeshInstance3D.
## Building the hulls is slow (seconds for Bean's 15k vertices), so for_model() loads them from
## FloorBake (tools/bake_floor.gd) and only builds them at runtime when no matching bake exists.

const MIN_WEIGHT := 0.3
const MIN_CLUSTER_VERTS := 300

var skel: Skeleton3D = null
var _cluster_bones: PackedInt32Array = []
var _cluster_pts: Array[PackedVector3Array] = []
var _static_nodes: Array[MeshInstance3D] = []
var _static_pts: Array[PackedVector3Array] = []


## Hulls from the bake when they match this model, else built now (with a warning: run the bake tool).
static func for_model(root: Node, model_path: String, keep_bones: Array = [], min_cluster_verts: int = MIN_CLUSTER_VERTS) -> FloorContact:
	var bake: FloorBake = FloorBake.get_bake()
	var sk: Skeleton3D = _find_skeleton(root)
	if bake != null and bake.contacts.has(model_path) and sk != null:
		var d: Dictionary = bake.contacts[model_path]
		if int(d.get("verts", -1)) == vertex_count(root):
			return from_data(sk, d)
	push_warning("FloorContact: no up-to-date bake for %s, building hulls now (run tools/bake_floor.gd)" % model_path)
	return build(root, keep_bones, min_cluster_verts)


static func vertex_count(root: Node) -> int:
	var n: int = 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		for s in range(m.get_surface_count()):
			n += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


## Skinned clusters as plain data (bone names + hull points) for FloorBake.
func to_data(root: Node) -> Dictionary:
	var names := PackedStringArray()
	for bi in _cluster_bones:
		names.append(skel.get_bone_name(bi))
	var pts: Array[PackedVector3Array] = []
	pts.assign(_cluster_pts)
	return {"verts": vertex_count(root), "bones": names, "points": pts}


static func from_data(sk: Skeleton3D, d: Dictionary) -> FloorContact:
	var fc := FloorContact.new()
	fc.skel = sk
	var names: PackedStringArray = d.get("bones", PackedStringArray())
	var pts: Array = d.get("points", [])
	for i in range(names.size()):
		var bi: int = sk.find_bone(names[i])
		if bi >= 0:
			fc._cluster_bones.append(bi)
			fc._cluster_pts.append(pts[i] as PackedVector3Array)
	return fc


## `keep_bones` (optional): bone names that always stay their own cluster (the bones the caller poses).
## `min_cluster_verts`: smaller bones merge into their parent (lower it for models animated bone by bone).
static func build(root: Node, keep_bones: Array = [], min_cluster_verts: int = MIN_CLUSTER_VERTS) -> FloorContact:
	var fc := FloorContact.new()
	var raw: Dictionary = {}  # bone idx -> PackedVector3Array (bone-local points)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var sk: Skeleton3D = null
		if mi.skin != null:
			sk = mi.get_node_or_null(mi.skeleton) as Skeleton3D
			if sk == null:
				sk = _find_skeleton(root)
		if sk == null:
			var pts := PackedVector3Array()
			for s in range(mi.mesh.get_surface_count()):
				pts.append_array(mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
			fc._static_nodes.append(mi)
			fc._static_pts.append(hull(pts))
			continue
		fc.skel = sk
		for s in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			if verts.is_empty() or bones.is_empty():
				continue
			@warning_ignore("integer_division")  # whole bones per vertex, on purpose
			var per: int = bones.size() / verts.size()
			var bind_bone: PackedInt32Array = []
			for k in range(mi.skin.get_bind_count()):
				var bi: int = mi.skin.get_bind_bone(k)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(k))
				bind_bone.append(bi)
			var bind_xf: Array[Transform3D] = []
			for k in range(mi.skin.get_bind_count()):
				bind_xf.append(mi.skin.get_bind_pose(k))
			var local: Dictionary = {}  # bone idx -> Array of points (Arrays are shared, Packed arrays are copied)
			for vi in range(verts.size()):
				for j in range(per):
					if weights[vi * per + j] < MIN_WEIGHT:
						continue
					var k: int = bones[vi * per + j]
					var bi: int = bind_bone[k]
					if bi < 0:
						continue
					if not local.has(bi):
						local[bi] = []
					# Bind pose: mesh space -> bone space, so global = bone_global_pose * p.
					(local[bi] as Array).append(bind_xf[k] * verts[vi])
			for bi in local.keys():
				var acc: PackedVector3Array = raw.get(bi, PackedVector3Array())
				acc.append_array(PackedVector3Array(local[bi]))
				raw[bi] = acc
	if fc.skel != null:
		fc._merge_clusters(raw, keep_bones, min_cluster_verts)
	return fc


static func _find_skeleton(root: Node) -> Skeleton3D:
	var found: Array[Node] = root.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Moves small clusters into their nearest kept ancestor (points re-expressed in that bone's rest space;
## exact as long as the merged bones are not posed on their own).
func _merge_clusters(raw: Dictionary, keep_bones: Array, min_cluster_verts: int) -> void:
	var keep: Dictionary = {}
	for bi in raw.keys():
		var name: String = skel.get_bone_name(bi)
		if name in keep_bones or (raw[bi] as PackedVector3Array).size() >= min_cluster_verts:
			keep[bi] = true
	var merged: Dictionary = {}
	for bi in raw.keys():
		var target: int = bi
		while not keep.has(target) and skel.get_bone_parent(target) >= 0:
			target = skel.get_bone_parent(target)
		var to_target: Transform3D = skel.get_bone_global_rest(target).affine_inverse() * skel.get_bone_global_rest(bi)
		if not merged.has(target):
			merged[target] = PackedVector3Array()
		var dst: PackedVector3Array = merged[target]
		for p in (raw[bi] as PackedVector3Array):
			dst.append(to_target * p)
		merged[target] = dst
	for bi in merged.keys():
		_cluster_bones.append(bi)
		_cluster_pts.append(hull(merged[bi]))


## Simplified convex hull of a point cloud (the lowest point of a rigid cluster is always a hull point).
static func hull(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 4:
		return pts
	var tri := pts.duplicate()
	while tri.size() % 3 != 0:
		tri.append(tri[0])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tri
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shape: ConvexPolygonShape3D = am.create_convex_shape(true, true)
	return shape.points if shape != null and shape.points.size() > 0 else pts


func cluster_count() -> int:
	return _cluster_bones.size() + _static_nodes.size()


## Lowest world-space y of the mesh in its current pose.
func lowest_y() -> float:
	var lo: float = INF
	if skel != null and skel.is_inside_tree():
		var sg: Transform3D = skel.global_transform
		for c in range(_cluster_bones.size()):
			lo = minf(lo, _lowest(sg * skel.get_bone_global_pose(_cluster_bones[c]), _cluster_pts[c]))
	for c in range(_static_nodes.size()):
		var mi: MeshInstance3D = _static_nodes[c]
		if is_instance_valid(mi) and mi.is_visible_in_tree():
			lo = minf(lo, _lowest(mi.global_transform, _static_pts[c]))
	return lo


## Lowest world y of the cluster on `bone` (or INF if it is not a cluster root).
func lowest_y_of(bone: String) -> float:
	if skel == null:
		return INF
	var bi: int = skel.find_bone(bone)
	var c: int = _cluster_bones.find(bi)
	if c < 0:
		return INF
	return _lowest(skel.global_transform * skel.get_bone_global_pose(bi), _cluster_pts[c])


static func _lowest(xf: Transform3D, pts: PackedVector3Array) -> float:
	# Only the world y of each point matters: y = row . p + origin.y
	var row := Vector3(xf.basis.x.y, xf.basis.y.y, xf.basis.z.y)
	var lo: float = INF
	for p in pts:
		lo = minf(lo, row.dot(p))
	return lo + xf.origin.y
