extends RefCounted
## Ограничение для ткани, волос и прочих частей общей сетки персонажа.
const SURFACE = preload("res://shaders/fall_contact.gdshader")
var _saved: Array[Dictionary] = []


func restore() -> void:
	for entry: Dictionary in _saved:
		if is_instance_valid(entry.mesh):
			entry.mesh.set_surface_override_material(entry.slot, entry.previous)
	_saved.clear()


func apply(sk: Skeleton3D, room: Rect2) -> void:
	restore()
	var origin: Vector2 = Vector2(sk.global_position.x, sk.global_position.z)
	var low: Vector2 = origin + room.position + Vector2.ONE * 0.008
	var high: Vector2 = origin + room.end - Vector2.ONE * 0.008
	for node: MeshInstance3D in sk.get_parent().find_children("*", "MeshInstance3D", true, false):
		if node.skin == null or node.material_override != null or node.get_node_or_null(node.skeleton) != sk:
			continue
		for i: int in node.mesh.get_surface_count():
			var base: StandardMaterial3D = node.get_active_material(i) as StandardMaterial3D
			if base == null:
				continue
			_saved.append({"mesh":node, "slot":i, "previous":node.get_surface_override_material(i)})
			var mat: ShaderMaterial = material(base)
			mat.set_shader_parameter("edges", Vector4(low.x, low.y, high.x, high.y))
			node.set_surface_override_material(i, mat)


static func material(base: StandardMaterial3D) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("fallen", true)
	mat.set_shader_parameter("diffuse", base.albedo_texture)
	mat.set_shader_parameter("tint", base.albedo_color)
	mat.set_shader_parameter("metal", base.metallic)
	mat.set_shader_parameter("rough", base.roughness)
	mat.set_shader_parameter("metal_map", base.metallic_texture)
	mat.set_shader_parameter("rough_map", base.roughness_texture)
	mat.set_shader_parameter("normals", base.normal_texture)
	mat.set_shader_parameter("strength", base.normal_scale if base.normal_enabled else 0.0)
	return mat
