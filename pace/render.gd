extends RefCounted

static var diffuse_cache: Dictionary = {}

## Для игровой камеры сохраняем палитру исходной карты и уменьшаем мелкий шум.
## Кисти и тело используют собственные текстуры. Импортированные ресурсы не меняются.
static func diffuse(source: Texture2D) -> Texture2D:
	var large := maxi(source.get_width(),source.get_height())>2048
	if not large and source.has_mipmaps(): return source
	var id := source.get_instance_id()
	var cached: Texture2D = diffuse_cache[id].get_ref() if diffuse_cache.has(id) else null
	if cached!=null: return cached
	var image:=source.get_image()
	if image==null: return source
	if image.is_compressed():
		if source.has_mipmaps(): return source
		if image.decompress()!=OK: return source
	while image.get_width()>2048 or image.get_height()>2048:
		image.resize(maxi(1,image.get_width()/2),maxi(1,image.get_height()/2),Image.INTERPOLATE_BILINEAR)
	image.generate_mipmaps()
	var result:=ImageTexture.create_from_image(image)
	result.resource_name=source.resource_name
	diffuse_cache[id]=weakref(result)
	return result


## Материалы меняются в частном экземпляре ресурса, обычный импорт не затрагивается.
static func scene(path: String,_key: String) -> PackedScene:
	const Cache = preload("res://auto84/cache.gd")
	var active:=Cache.Maps.active(_key)
	if active:
		var prepared:=Cache.current(path,_key)
		if prepared:return prepared
	var private_scene:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if private_scene==null:
		return Cache.read_scene(Cache.ROOT+_key+".scn") if active else null
	var sample:=private_scene.instantiate()
	if active:
		var model:=Cache.Layout.body(sample)
		var problem:=Cache.check(model,_key)
		if not problem.is_empty() or not Cache.prepare(model,_key):
			push_error("PRINT84 incompatible "+_key+" "+problem)
			sample.free()
			return Cache.read_scene(Cache.ROOT+_key+".scn")
		# В сборке без .godot передаём признак изменённой геометрии экземплярам.
		if model.get_meta(Cache.CHANGED,false) and private_scene.pack(sample)!=OK:
			sample.free()
			return null
		sample.free()
		return private_scene
	for part: MeshInstance3D in sample.find_children("*","MeshInstance3D",true,false):
		if part.skin==null or part.mesh==null: continue
		var material:=part.mesh.surface_get_material(0) as BaseMaterial3D
		if material==null or material.albedo_texture==null: continue
		material.albedo_texture=diffuse(material.albedo_texture)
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
	var changed:bool=part.get_meta(&"print_shape_changed",false)
	if not changed and not ResourceLoader.exists(path):return
	var shell:ArrayMesh=preload("res://auto84/geometry.gd").shell(part) if changed else load(path) as ArrayMesh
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
