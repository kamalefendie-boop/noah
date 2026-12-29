extends RefCounted
## Координаты в позе привязки остаются на материале при движении костей.
static var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://company/profiles.json"))
static var cache: Dictionary = {}

static func apply(fig: PersonFigure, key: String) -> bool:
	var config: Dictionary = rows[key]
	for part: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
		if part.skin==null or part.mesh==null or part.mesh.get_surface_count()<2:
			continue
		var body: ShaderMaterial = part.get_active_material(0) as ShaderMaterial
		if body==null or body.shader!=preload("res://ensemble/cast.gdshader"):
			continue
		var origin: Vector3
		for j: int in part.skin.get_bind_count():
			if part.skin.get_bind_name(j)==&"Head":
				origin = part.skin.get_bind_pose(j).affine_inverse().origin
		if origin.y<1.:
			return false
		var id: int = part.mesh.get_instance_id()
		var dst: ArrayMesh = part.mesh if part.has_meta(&"shared_form") else (cache[id].get_ref() if cache.has(id) else null)
		if dst==null:
			dst = _prepare(part.mesh,origin,[])
			cache[id] = weakref(dst)
		var extra: Array[Material] = []
		for i: int in range(1,part.mesh.get_surface_count()):
			extra.append(part.get_surface_override_material(i))
		var pigment: Texture2D = body.get_shader_parameter("pigment")
		var wrist: bool = body.get_shader_parameter("wrist_band")
		var gain: float = body.get_shader_parameter("gain")
		body.shader = preload("res://company/print.gdshader")
		var bounds: Array = config.face
		body.set_shader_parameter("pigment",pigment)
		body.set_shader_parameter("wrist_band",wrist)
		body.set_shader_parameter("gain",gain)
		body.set_shader_parameter("skull",origin)
		body.set_shader_parameter("bounds",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
		body.set_shader_parameter("profile",int(config.id))
		body.set_shader_parameter("complexion",float(config.value))
		body.set_shader_parameter("ink",float(config.ink))
		if key == "goblin_chief":
			# У кистей отдельная развёртка. Тон кожи общий с предплечьем.
			var palm := extra[0] as ShaderMaterial
			if palm and palm.shader == preload("res://ensemble/cast.gdshader"):
				palm.set_shader_parameter("palm_print", Vector2(config.value,config.ink))
			var line := body.next_pass as ShaderMaterial
			if line and line.shader == preload("res://engraving/line.gdshader"):
				line.set_shader_parameter("width_px",1.22)
		part.mesh = dst
		part.set_surface_override_material(0,body)
		for i: int in extra.size():
			part.set_surface_override_material(i+1,extra[i])
		return true
	return false

static func _prepare(src: ArrayMesh, origin: Vector3, brim: Array) -> ArrayMesh:
	var dst: ArrayMesh = ArrayMesh.new()
	for i: int in src.get_surface_count():
		var data: Array = src.surface_get_arrays(i)
		var flags: int = src.surface_get_format(i)
		if i==0:
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			data[Mesh.ARRAY_CUSTOM0] = points.to_byte_array().to_float32_array()
			flags |= Mesh.ARRAY_FORMAT_CUSTOM0 | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			if not brim.is_empty():
				# Подбираем только передний край волос, полей шлема или капюшона.
				for j: int in points.size():
					var p: Vector3 = points[j]-origin
					if p.y<brim[0] or p.y>brim[1] or p.z<brim[2]:
						continue
					var w: float = smoothstep(brim[0],brim[0]+.018,p.y)*(1.-smoothstep(brim[1]-.04,brim[1],p.y))
					w *= smoothstep(brim[2],brim[3],p.z)*(1.-smoothstep(.065,.15,absf(p.x)))
					points[j] += Vector3(0.,brim[4],-float(brim[5]))*w
				data[Mesh.ARRAY_VERTEX] = points
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i),data,[],{},flags)
		dst.surface_set_material(i,src.surface_get_material(i))
		dst.surface_set_name(i,src.surface_get_name(i))
	return dst
