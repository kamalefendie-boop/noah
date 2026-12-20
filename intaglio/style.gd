extends RefCounted
## Профили в порядке подол, талия, грудь, головной убор, высота верха (м), глубина корпуса, тушь.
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
			dst=_shape(part,cfg)
			cache[ident]=weakref(dst)
		var overrides: Array[Material]=[]
		for i: int in part.mesh.get_surface_count():
			overrides.append(part.get_surface_override_material(i))
		part.mesh=dst
		for i: int in overrides.size():
			part.set_surface_override_material(i,overrides[i])
		var tex: Texture2D=load("res://intaglio/"+key+".res")
		body.set_shader_parameter("pigment",tex)
		body.set_shader_parameter("engraved",float(cfg[6]))
		part.set_meta("etched",key)
		if DisplayServer.get_name()!="headless": preload("res://pace/render.gd").shadow(part,key)
		var anchors: Dictionary={}
		for j: int in part.skin.get_bind_count():
			anchors[String(part.skin.get_bind_name(j))]=part.skin.get_bind_pose(j).affine_inverse().origin
		preload("res://field/wear.gd").attach(model,body,anchors["Hips"],anchors["Head"])
		preload("res://polish/level.gd").install(model,part.skin,key)
		return true
	return false

static func _shape(part: MeshInstance3D,c: Array) -> ArrayMesh:
	var src: ArrayMesh=part.mesh
	var dst:=ArrayMesh.new()
	var head:=Vector3.ZERO
	var belt: float = 0.
	var chest: float = 0.
	for j: int in part.skin.get_bind_count():
		var pos: Vector3=part.skin.get_bind_pose(j).affine_inverse().origin
		match String(part.skin.get_bind_name(j)):
			"Head": head=pos
			"Hips": belt=pos.y
			"UpperChest": chest=pos.y
	for i: int in src.get_surface_count():
		var attrs: Array=src.surface_get_arrays(i)
		var flags: int=src.surface_get_format(i)
		if i==0:
			var points: PackedVector3Array=attrs[Mesh.ARRAY_VERTEX]
			for j: int in points.size():
				var p: Vector3=points[j]
				var x: float=absf(p.x)
				var torso: float=(1.-smoothstep(.178,.39,x))*(1.-smoothstep(chest,head.y-.02,p.y))
				var hem: float=smoothstep(.038,.21,p.y)*(1.-smoothstep(belt*.60,belt*1.07,p.y))
				var upper: float=smoothstep(belt*1.03,chest,p.y)
				var waist: float=lerpf(float(c[1]),float(c[2]),upper)
				p.x*=1.+lerpf(waist,float(c[0]),hem)*torso*smoothstep(.03,.19,p.y)
				p.z+=float(c[5])*p.z*torso*smoothstep(belt*.59,belt,p.y)
				var crown: float=smoothstep(.082,.156,p.y-head.y)*(1.-smoothstep(.19,.35,x))
				p.x*=1.+crown*float(c[3])
				p.y+=crown*float(c[4])
				points[j]=p
			attrs[Mesh.ARRAY_VERTEX]=points
			preload("res://sable/needle.gd").prepare(dst,attrs)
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
		mat.set_shader_parameter("portrait",base.albedo_texture)
		mat.set_shader_parameter("zones",load("res://intaglio/zones.res"))
		var line:=ShaderMaterial.new()
		line.shader=preload("res://engraving/line.gdshader")
		line.next_pass=base.next_pass
		mat.next_pass=line
		part.set_surface_override_material(0,mat)
		return install(model,"noah")
	return false
