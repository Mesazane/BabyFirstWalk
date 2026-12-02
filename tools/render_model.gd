extends SceneTree
## Dev helper: renders a GLB from 4 iso angles to PNGs. Usage: godot --path . -s res://tools/render_model.gd -- <res path> <out prefix> [max_extent]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0]
	var out: String = args[1]
	var ext: float = float(args[2]) if args.size() > 2 else 0.0
	var root := Node3D.new()
	get_root().add_child(root)
	var spec := {"path": path}
	if ext > 0.0: spec["max_extent_m"] = ext
	var m := ModelFit.build(spec)
	root.add_child(m)
	var sz: Vector3 = m.get_meta("fit_size")
	print("fit size ", sz)
	var light := DirectionalLight3D.new(); light.rotation_degrees = Vector3(-50, 30, 0); root.add_child(light)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.6,0.6); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.2,0.2,0.25); root.add_child(env)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(sz.x, sz.z) * 1.6; root.add_child(cam)
	var axes := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.5, 0.05, 0.05); axes.mesh = bm; axes.position = Vector3(0.25, 0.02, 0); var mat := StandardMaterial3D.new(); mat.albedo_color = Color.RED; bm.material = mat; root.add_child(axes)
	var axz := MeshInstance3D.new(); var bz := BoxMesh.new(); bz.size = Vector3(0.05, 0.05, 0.5); axz.mesh = bz; axz.position = Vector3(0, 0.02, 0.25); var mz := StandardMaterial3D.new(); mz.albedo_color = Color.BLUE; bz.material = mz; root.add_child(axz)
	var i := 0
	for yaw in [45.0, 135.0, 225.0, 315.0, -1.0]:
		if yaw < 0:
			cam.rotation_degrees = Vector3(-90, 0, 0); cam.position = Vector3(0, 20, 0)
		else:
			cam.rotation_degrees = Vector3(-35, yaw, 0)
			cam.position = Vector3(0, sz.y * 0.4, 0) + cam.global_transform.basis.z * 20.0
		for f in 3: await process_frame
		var img := get_root().get_texture().get_image()
		img.save_png("%s_%d.png" % [out, i])
		i += 1
	quit()
