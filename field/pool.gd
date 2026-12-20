extends RefCounted

## Повторно используем только геометрию, все параметры ран, красок и скелета остаются у владельца.
const Print=preload("res://intaglio/style.gd")
const Company=preload("res://company/style.gd")
const Wrist=preload("res://wrists/fit.gd")
const Palm=preload("res://palms/scale.gd")
const Cast=preload("res://ensemble/cast.gd")
const Four=preload("res://four/style.gd")
static var units: Dictionary={}

static func prepare(fig: PersonFigure,key: String,draw: bool,shared: bool=true) -> bool:
	var part: MeshInstance3D
	for child: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
		if child.skin!=null and child.mesh!=null:
			part=child
			break
	if part==null: return false
	var id: String=key+":"+str(part.mesh.get_instance_id())
	var reuse: bool=shared and draw and Company.rows.has(key)
	var prepared: ArrayMesh=units[id].get_ref() if reuse and units.has(id) else null
	if prepared!=null:
		var overrides: Array[Material]=[]
		for i: int in part.mesh.get_surface_count():
			overrides.append(part.get_surface_override_material(i))
		part.mesh=prepared
		for i: int in overrides.size():
			part.set_surface_override_material(i,overrides[i])
		if prepared.has_meta(&"fitted"): part.set_meta(&"wrist_fit",key)
		part.set_meta(&"shared_form",true)
	else:
		Wrist.apply(fig.model,key)
	Palm.install(fig.skeleton,key,shared)
	if not draw: return true
	if Cast.apply(fig,key,shared)==0: return false
	if not Four.install(fig,key): return false
	if not Print.install(fig.model,key): return false
	preload("res://burin/gear.gd").install(fig.model)
	if reuse and prepared==null:
		if part.has_meta(&"wrist_fit"): part.mesh.set_meta(&"fitted",true)
		units[id]=weakref(part.mesh)
	return true
