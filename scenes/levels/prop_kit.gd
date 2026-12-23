extends RefCounted
## Мелкие предметы лагеря из одного набора (tools/art/props/kit.py): одна развёртка, два материала на всё.
## Имя вещи — имя узла в camp_kit.glb; начало координат у опоры, у инструментов — в ладони.
const SHEET := preload("res://assets/props/camp_kit.png")
const MODEL := preload("res://assets/props/camp_kit.glb")
const INK := preload("res://assets/props/prop_ink.gdshader")
static var _meshes: Dictionary[String, Mesh] = {}
static var _coats: Dictionary[float, ShaderMaterial] = {}
static var _outline: StandardMaterial3D


static func has(id: String) -> bool:
	_load()
	return _meshes.has(id)


static func names() -> Array:
	_load()
	return _meshes.keys()


## tone — насколько вещь темнее полного света: внутри палатки рисунок глуше, чем на дворе.
static func make(id: String, tone: float = 1.) -> MeshInstance3D:
	_load()
	var part := MeshInstance3D.new()
	part.mesh = _meshes[id]
	for i: int in part.mesh.get_surface_count():
		var coat: Material = _coat(tone)
		if part.mesh.surface_get_material(i).resource_name == "ink":
			coat = _outline
		part.set_surface_override_material(i, coat)
	return part


static func _coat(tone: float) -> ShaderMaterial:
	if not _coats.has(tone):
		var paint := ShaderMaterial.new()
		paint.shader = INK
		paint.set_shader_parameter("paint", SHEET)
		paint.set_shader_parameter("glow", tone)
		_coats[tone] = paint
	return _coats[tone]


static func _load() -> void:
	if not _meshes.is_empty():
		return
	_outline = StandardMaterial3D.new()
	_outline.albedo_color = Color(.012, .008, .006)
	_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var model := MODEL.instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_meshes[str(part.name)] = part.mesh
	model.free()
