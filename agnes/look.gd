extends RefCounted
## Маски заданы в позе привязки и следуют за вершинами модели.
static var pose: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://agnes/pose.json"))
static var _cache: Dictionary = {}

static func apply(fig: PersonFigure) -> bool:
	for part: MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
		if part.skin == null or part.mesh == null or part.mesh.get_surface_count()!=2:
			continue
		var body: ShaderMaterial = part.get_active_material(0) as ShaderMaterial
		if body == null or body.shader!=preload("res://ensemble/cast.gdshader"):
			continue
		var id: int = part.mesh.get_instance_id()
		var fitted: ArrayMesh = _cache[id].get_ref() if _cache.has(id) else null
		if fitted == null:
			fitted = _shape(part.mesh)
			_cache[id] = weakref(fitted)
		var hands: Material = part.get_surface_override_material(1)
		var pigment: Texture2D = body.get_shader_parameter("pigment")
		body.shader = preload("res://agnes/dress.gdshader")
		body.set_shader_parameter("pigment",pigment)
		part.mesh = fitted
		part.set_surface_override_material(0,body)
		part.set_surface_override_material(1,hands)
		return true
	return false

static func _shape(src: ArrayMesh) -> ArrayMesh:
	var dst: ArrayMesh = ArrayMesh.new()
	for i: int in src.get_surface_count():
		var data: Array = src.surface_get_arrays(i)
		var flags: int = src.surface_get_format(i)
		if i==0:
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var zones: PackedByteArray = PackedByteArray()
			zones.resize(points.size()*4)
			for j: int in points.size():
				var p: Vector3 = points[j]
				var x: float = absf(p.x)
				var h: float = p.y-1.4157
				# Прибираем выступ чёлки над бровями. Не двигаем глаза и переносицу.
				var fringe: float = smoothstep(.103,.121,h)*(1.-smoothstep(.132,.197,h))
				fringe *= smoothstep(.101,.124,p.z)*(1.-smoothstep(.046,.075,x))
				points[j] += Vector3(0.,.014,-.010)*fringe
				var face: float = smoothstep(.048,.088,p.z)*(1.-smoothstep(.049,.078,x))
				face *= smoothstep(-.035,.016,h)*(1.-smoothstep(.101,.117,h))
				var hair: float = smoothstep(-.074,-.017,h)*(1.-smoothstep(.12,.177,x))
				hair *= 1.-face
				var skirt: float = smoothstep(.255,.337,p.y)*(1.-smoothstep(.84,.98,p.y))
				var torso: float = smoothstep(.82,.965,p.y)*(1.-smoothstep(1.28,1.36,p.y))
				var sleeve: float = smoothstep(.17,.215,x)*(1.-smoothstep(.298,.36,x))*torso
				var cloth: float = maxf(skirt,torso*(1.-smoothstep(.368,.426,x)))
				zones[4*j] = roundi(hair*255.)
				zones[4*j+1] = roundi(face*255.)
				zones[4*j+2] = roundi(cloth*255.)
				var eyes: float = (1.-smoothstep(.009,.025,absf(h-.094)))*smoothstep(.004,.019,x)*face
				zones[4*j+3] = roundi(maxf(eyes,maxf(skirt,sleeve))*255.)
			data[Mesh.ARRAY_VERTEX] = points
			data[Mesh.ARRAY_CUSTOM0] = zones
			flags |= Mesh.ARRAY_FORMAT_CUSTOM0
		dst.add_surface_from_arrays(src.surface_get_primitive_type(i),data,[],{},flags)
		dst.surface_set_material(i,src.surface_get_material(i))
		dst.surface_set_name(i,src.surface_get_name(i))
	return dst
