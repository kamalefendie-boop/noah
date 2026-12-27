extends RefCounted
## Мелкие движения над картой. Работаем по времени мира и не расходуем его ГСЧ.
const Flecks := preload("res://weather/airborne.gdshader")
const SIDE := 16
var air := ShaderMaterial.new()
var grains: MultiMeshInstance3D


static func _batch(parent: Node3D, title: String, mesh: Mesh, count: int, ink: ShaderMaterial) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.name = title
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3(-30,-5,-30),Vector3(320,24,320))
	n.multimesh = batch
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.material_override = ink
	n.ignore_occlusion_culling = true
	parent.add_child(n)
	return n


func setup(parent: Node3D, paint: ShaderMaterial) -> void:
	air.shader = Flecks
	air.render_priority = 12
	air.set_shader_parameter("side",SIDE)
	for key: String in ["land_size","crowns"]:
		air.set_shader_parameter(key,paint.get_shader_parameter(key))
	grains = _batch(parent,"Leaves",QuadMesh.new(),2*SIDE*SIDE+48,air)


func show_sky(paint: ShaderMaterial, t: float, wind: Vector4, dark: float, outside: float) -> void:
	if grains == null:
		return
	grains.visible = outside > .005
	if not grains.visible:
		return
	air.set_shader_parameter("air",Vector4(t,dark,outside,wind.z))
	air.set_shader_parameter("breeze",Vector2(wind.x,wind.y))
	for key: String in ["hearth_a","hearth_b"]:
		air.set_shader_parameter(key,paint.get_shader_parameter(key))
