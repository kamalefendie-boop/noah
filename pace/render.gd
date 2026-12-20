extends RefCounted

## У печатной версии поверхность тела использует только гравюру.
## Материалы меняются в частном экземпляре ресурса, обычный импорт не затрагивается.
static func scene(path: String,key: String) -> PackedScene:
	var private_scene:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if private_scene==null: return null
	var sample:=private_scene.instantiate()
	for part: MeshInstance3D in sample.find_children("*","MeshInstance3D",true,false):
		if part.skin==null or part.mesh==null: continue
		var material:=part.mesh.surface_get_material(0) as BaseMaterial3D
		if material==null or material.albedo_texture==null: continue
		var pigment:=load("res://intaglio/"+key+".res") as Texture2D
		if pigment==null: continue
		material.albedo_texture=pigment
		for i: int in part.mesh.get_surface_count():
			var base:=part.mesh.surface_get_material(i) as BaseMaterial3D
			if base==null: continue
			# Шейдеры персонажей читают только albedo.
			base.normal_texture=null
			base.roughness_texture=null
			base.metallic_texture=null
			base.ao_texture=null
		break
	sample.free()
	return private_scene

## Упрощённая оболочка невидима в основном проходе. Кости и поза те же.
static func shadow(part: MeshInstance3D,key: String) -> void:
	if part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON or part.has_node("PaceShadow"): return
	var path: String="res://pace/shadows/"+key+".res"
	if not ResourceLoader.exists(path): return
	var shell:=load(path) as ArrayMesh
	if not shell or shell.get_meta("binds",0)!=part.skin.get_bind_count() or shell.get_meta("points",0)!=part.mesh.surface_get_array_len(0): return
	var rig:=part.get_node_or_null(part.skeleton) as Skeleton3D
	if not rig: return
	var proxy:=MeshInstance3D.new()
	proxy.name="PaceShadow"
	proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	proxy.layers=part.layers
	proxy.mesh=shell
	proxy.skin=part.skin
	part.add_child(proxy)
	proxy.skeleton=proxy.get_path_to(rig)
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
