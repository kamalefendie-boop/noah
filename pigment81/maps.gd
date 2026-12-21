@tool
extends RefCounted
## Отдельная сцена включает профиль до сборки моделей. Основные GLB остаются прежними.
# Единый список моделей с гравюрой, включая боевые роли и близнецов.
static var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://intaglio/form.json"))
static var users := 0
static var masks: Dictionary = {}
# Модель нужна и для съёмки силуэтов, и для живого Ноя.
static var noah: PackedScene

static func release() -> void:
	users-=1
	if users==0:
		noah=null
		masks.clear()

static func active(key:String) -> bool:
	return users>0 and cast.has(key) and DisplayServer.get_name()!="headless"

static func reduce_map(t:Texture2D, limit:int, normal:bool=false) -> Texture2D:
	if not t:return null
	if maxi(t.get_width(),t.get_height())<=limit and t.has_mipmaps():return t
	var im:=t.get_image()
	if im==null or (im.is_compressed() and im.decompress()!=OK):return t
	if maxi(im.get_width(),im.get_height())<=limit and im.has_mipmaps():return t
	im.clear_mipmaps()
	while maxi(im.get_width(),im.get_height())>limit:
		im.resize(maxi(1,im.get_width()/2),maxi(1,im.get_height()/2),Image.INTERPOLATE_BILINEAR)
	im.generate_mipmaps(normal)
	var result:=ImageTexture.create_from_image(im)
	result.resource_name=t.resource_name
	return result

static func prepare(part: MeshInstance3D, key:String) -> void:
	for i:int in part.mesh.get_surface_count():
		var base:=part.mesh.surface_get_material(i) as BaseMaterial3D
		if not base:continue
		base.albedo_texture=reduce_map(base.albedo_texture,1024 if i==0 else 512)
		# У кистей Ноя стандартный материал. Сохраняем рельеф и карту ORM.
		if key=="noah" and i==1:
			var orm:=base.roughness_texture
			var compact:=reduce_map(orm,512)
			base.metallic_texture=compact if base.metallic_texture==orm else reduce_map(base.metallic_texture,512)
			base.ao_texture=compact if base.ao_texture==orm else reduce_map(base.ao_texture,512)
			base.roughness_texture=compact
			base.normal_texture=reduce_map(base.normal_texture,512,true)
		else:
			base.normal_texture=null
			base.roughness_texture=null
			base.metallic_texture=null
			base.ao_texture=null

static func bind(mat:ShaderMaterial,key:String) -> void:
	if not active(key):return
	var path:=mat.shader.resource_path
	if path not in ["res://intaglio/hero.gdshader","res://company/print.gdshader","res://four/figure.gdshader","res://agnes/dress.gdshader"]:return
	mat.set_shader_parameter(&"compact_colour",true)
	var name:=&"zones" if key=="noah" else &"regions"
	if key!="noah" and path!="res://four/figure.gdshader":return
	var src:=mat.get_shader_parameter(name) as Texture2D
	if not src:return
	var id:=src.resource_path
	if id.is_empty():return
	var mask:Texture2D=masks[id].get_ref() if masks.has(id) else null
	if not mask:
		mask=reduce_map(src,512)
		masks[id]=weakref(mask)
	mat.set_shader_parameter(name,mask)
