class_name Cutout
extends RefCounted
## Swaps the materials of house geometry for the cutaway shader (D-025) and drives its global uniforms.
## Converted materials are cached per source material, so every model shares as few as possible.

const SHADER := preload("res://shaders/world_cutout.gdshader")

static var _cache: Dictionary = {}


static func make(color: Color, wall: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("wall_mode", 1.0 if wall else 0.0)
	return m


## Converts every BaseMaterial3D under `root` (surface, override and mesh materials).
## `front_cut_h` > 0: parts of this model in front of the baby's room are cut above that height.
static func apply(root: Node, front_cut_h: float = 0.0) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src: Material = mi.get_active_material(s)
			var conv: Material = convert_material(src, front_cut_h)
			if conv != null:
				mi.set_surface_override_material(s, conv)
		mi.material_override = null
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func convert_material(src: Material, front_cut_h: float = 0.0) -> Material:
	if src == null:
		return make(Color(0.85, 0.82, 0.78))
	if src is ShaderMaterial:
		return null
	var key: String = "%d/%.3f" % [src.get_instance_id(), front_cut_h]
	if _cache.has(key):
		return _cache[key]
	var m := make(Color.WHITE)
	if front_cut_h > 0.0:
		m.set_shader_parameter("front_cut_h", front_cut_h)
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		m.set_shader_parameter("albedo_color", b.albedo_color)
		if b.albedo_texture != null:
			m.set_shader_parameter("albedo_tex", b.albedo_texture)
			m.set_shader_parameter("use_tex", 1.0)
		if b.vertex_color_use_as_albedo:
			m.set_shader_parameter("use_vcol", 1.0)
		m.set_shader_parameter("roughness_v", clampf(b.roughness, 0.4, 1.0))
		if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			m.set_shader_parameter("alpha_scissor", b.alpha_scissor_threshold)
		elif b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.set_shader_parameter("alpha_scissor", 0.5)
	_cache[key] = m
	return m


## Updates the cutaway: baby focus point, camera direction and the baby's room rect.
static func set_focus(focus: Vector3, to_camera: Vector3, room: Rect2, params: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(&"cut_focus", focus)
	RenderingServer.global_shader_parameter_set(&"cut_to_camera", to_camera.normalized())
	RenderingServer.global_shader_parameter_set(&"cut_room", Vector4(room.position.x, room.position.y, room.end.x, room.end.y))
	RenderingServer.global_shader_parameter_set(&"cut_params", params)


static func disable() -> void:
	RenderingServer.global_shader_parameter_set(&"cut_params", Vector4(0.0, 0.0, 0.0, 0.0))
