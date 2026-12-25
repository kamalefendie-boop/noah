extends RefCounted
## Профили в порядке подол, талия, грудь, головной убор, высота верха (м), глубина корпуса, тушь.
const ACCENTS := {"noah":1,"agnes_2":2,"sivy":3,"knight":4}
static var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://intaglio/form.json"))
static var cache: Dictionary = {}

static func install(model: Node3D,key: String) -> bool:
	if not rows.has(key): return false
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.skin==null or part.mesh==null or part.has_meta("etched"): continue
		var body: ShaderMaterial = part.get_active_material(0) as ShaderMaterial
		if body==null: continue
		var cfg: Array = rows[key]
		var ident: int = part.mesh.get_instance_id()
		var dst: ArrayMesh = part.mesh if part.has_meta(&"shared_form") else (cache[ident].get_ref() if cache.has(ident) else null)
		if dst==null:
			dst=_print_mesh(part,key=="noah")
			cache[ident]=weakref(dst)
		var overrides: Array[Material]=[]
		for i: int in part.mesh.get_surface_count():
			overrides.append(part.get_surface_override_material(i))
		part.mesh=dst
		for i: int in overrides.size():
			part.set_surface_override_material(i,overrides[i])
		var tex: Texture2D=load("res://intaglio/"+key+".res")
		body.set_shader_parameter("engraving_mask",tex)
		body.set_shader_parameter("single_channel_ink",tex.resource_name=="seam_r8")
		body.set_shader_parameter("engraved",float(cfg[6]))
		if ACCENTS.has(key):
			body.set_shader_parameter("accents",load("res://engraving/"+key+"_accents.res"))
			body.set_shader_parameter("accent_id",ACCENTS[key])
		part.set_meta("etched",key)
		if DisplayServer.get_name()!="headless": preload("res://pace/render.gd").shadow(part,key)
		var anchors: Dictionary={}
		for j: int in part.skin.get_bind_count():
			anchors[String(part.skin.get_bind_name(j))]=part.skin.get_bind_pose(j).affine_inverse().origin
		preload("res://field/wear.gd").attach(model,body,anchors["Hips"],anchors["Head"])
		preload("res://polish/level.gd").install(model,part.skin,key)
		return true
	return false

static func _print_mesh(part: MeshInstance3D, hero_skin: bool = false) -> ArrayMesh:
	var src: ArrayMesh=part.mesh
	var dst:=ArrayMesh.new()
	for i: int in src.get_surface_count():
		var attrs: Array=src.surface_get_arrays(i)
		var flags: int=src.surface_get_format(i)
		if i==0:
			preload("res://sable/needle.gd").prepare(dst,attrs)
		if i==0 or hero_skin:
			var points: PackedVector3Array=attrs[Mesh.ARRAY_VERTEX]
			attrs[Mesh.ARRAY_CUSTOM1]=points.to_byte_array().to_float32_array()
			flags |= Mesh.ARRAY_FORMAT_CUSTOM1 | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i),attrs,[],{},flags)
		dst.surface_set_material(i,src.surface_get_material(i))
		dst.surface_set_name(i,src.surface_get_name(i))
	return dst

## В общей сцене не занимаем материал подсветки и трафарет. Контур идёт следующим проходом.
static func hero(model: Node3D) -> bool:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.skin==null or part.mesh==null or part.has_meta("etched"): continue
		var base: BaseMaterial3D=part.get_active_material(0) as BaseMaterial3D
		if base==null or base.albedo_texture==null or base.albedo_texture.resource_name!="Noah Color": continue
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://intaglio/hero.gdshader")
		mat.set_shader_parameter("pigment",preload("res://pace/render.gd").diffuse(base.albedo_texture))
		mat.set_shader_parameter("zones",load("res://intaglio/zones.res"))
		var line:=ShaderMaterial.new()
		line.shader=preload("res://engraving/line.gdshader")
		line.next_pass=base.next_pass
		mat.next_pass=line
		part.set_surface_override_material(0,mat)
		# На кистях отдельная развёртка. Оставляем их собственную краску,
		# но печатаем тем же светом и более тонкой линией вокруг пальцев.
		if part.mesh.get_surface_count()==2:
			var skin:=part.get_active_material(1) as BaseMaterial3D
			if skin and skin.albedo_texture:
				var hands:=ShaderMaterial.new()
				hands.shader=mat.shader
				hands.set_shader_parameter("pigment",skin.albedo_texture)
				hands.set_shader_parameter("hand_surface",true)
				hands.set_shader_parameter("print_mode",1)
				var outline:=ShaderMaterial.new()
				outline.shader=line.shader
				outline.next_pass=skin.next_pass
				outline.set_shader_parameter("width_px",.39)
				outline.set_shader_parameter("print_mode",1)
				hands.next_pass=outline
				part.set_surface_override_material(1,hands)
				# При снятии первого материала Godot ещё запрашивает параметры
				# второго. Сохраняем его до освобождения самого экземпляра.
				part.set_meta(&"hand_ink",hands)
		return install(model,"noah")
	return false
