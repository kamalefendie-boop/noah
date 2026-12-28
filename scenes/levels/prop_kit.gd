extends RefCounted
## Наборы предметов из Blender (tools/art/props/kit.py и food/food.py): лагерная мелочь, предметы боя с
## кострами, еда.
## У набора одна развёртка и два материала на всё. Имя вещи — имя узла в GLB; начало координат у опоры,
## у инструментов — в ладони, у висящих связок — у петли. «<вещь>_hot» — её угли: светят и ночью.
const SETS: Array[Array] = [
	[preload("res://assets/props/camp_kit.glb"), preload("res://assets/props/camp_kit.png")],
	[preload("res://assets/props/field_kit.glb"), preload("res://assets/props/field_kit.png")],
	[preload("res://assets/props/food_kit.glb"), preload("res://assets/props/food_kit.png")]]
const HOT := "_hot"
const HOT_GLOW := 1.7
const INK := preload("res://assets/props/prop_ink.gdshader")
static var _meshes: Dictionary[String, Mesh] = {}
static var _sheets: Dictionary[String, Texture2D] = {}
static var _coats: Dictionary[Array, ShaderMaterial] = {}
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
		var coat: Material = _coat(_sheets[id], HOT_GLOW if id.ends_with(HOT) else tone)
		if part.mesh.surface_get_material(i).resource_name == "ink":
			coat = _outline
		part.set_surface_override_material(i, coat)
	if _meshes.has(id + HOT):
		var coals := make(id + HOT)
		coals.name = "Hot"
		coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_child(coals)
	return part


static func _coat(sheet: Texture2D, tone: float) -> ShaderMaterial:
	var key := [sheet, tone]
	if not _coats.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = INK
		paint.set_shader_parameter("paint", sheet)
		paint.set_shader_parameter("glow", tone)
		_coats[key] = paint
	return _coats[key]


static func _load() -> void:
	if not _meshes.is_empty():
		return
	_outline = StandardMaterial3D.new()
	_outline.albedo_color = Color(.012, .008, .006)
	_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for row: Array in SETS:
		var model: Node = (row[0] as PackedScene).instantiate()
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			_meshes[str(part.name)] = part.mesh
			_sheets[str(part.name)] = row[1]
		model.free()
