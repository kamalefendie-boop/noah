extends RefCounted
## Мягкая тень вдоль нижней кромки. Узкая у жерди, шире под чашей.
const Shade = preload("res://scenes/field_contact.gdshader")
var _mat := ShaderMaterial.new()


func _init(parent: Node3D, at: Vector3, dimensions: Vector2, width: float) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = dimensions
	sheet.center_offset = at + Vector3.UP*.023
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sheet.get_mesh_arrays())
	var contact := MeshInstance3D.new()
	contact.mesh = mesh
	contact.name = "Contact"
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shader = Shade
	_mat.set_shader_parameter("width",width)
	_mat.render_priority = -3
	contact.material_override = _mat
	parent.add_child(contact)


func place(a: Vector3, b: Vector3, amount: float) -> void:
	_mat.set_shader_parameter("start",a)
	_mat.set_shader_parameter("finish",b)
	_mat.set_shader_parameter("opacity",amount)
