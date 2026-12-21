extends RefCounted
## Поверхность кистей в позе привязки. Меняем только поперечник, затухание до основания пальцев.
const BLEND: Array[String] = ["yon","hilda","agnes_1","agnes_2","pia","goblin_archer","goblin_scavenger"]
static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://wrists/fit.json"))
static var _cache: Dictionary = {}

static func apply(model: Node3D, key: String) -> bool:
	if not profiles.has(key):
		return false
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.skin == null or part.mesh == null or part.mesh.get_surface_count() < 2:
			continue
		if part.has_meta(&"wrist_fit"):
			return false
		var src: ArrayMesh = part.mesh as ArrayMesh
		if src == null or src.get_blend_shape_count() > 0:
			continue
		var hands: int = -1
		for i: int in src.get_surface_count():
			var material: Material = src.surface_get_material(i)
			if material != null and material.resource_name.ends_with(" Hands"):
				hands = i
				break
		if hands < 0:
			continue
		var id: String = key + str(src.get_instance_id())
		var fitted: ArrayMesh = _cache[id].get_ref() if _cache.has(id) else null
		if fitted == null:
			fitted = build(src,part.skin,hands,profiles[key],key)
			if fitted == null:
				return false
			_cache[id] = weakref(fitted)
		var overrides: Array[Material] = []
		for i: int in src.get_surface_count():
			overrides.append(part.get_surface_override_material(i))
		part.mesh = fitted
		for i: int in src.get_surface_count():
			part.set_surface_override_material(i,overrides[i])
		part.set_meta(&"wrist_fit",key)
		return true
	return false

static func build(src: ArrayMesh, skin: Skin, hands: int, gains: Array, key: String) -> ArrayMesh:
	var bones: Dictionary = {}
	for i: int in skin.get_bind_count():
		bones[String(skin.get_bind_name(i))] = skin.get_bind_pose(i).affine_inverse().origin
	var data: Array = src.surface_get_arrays(hands)
	var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	for side: String in ["Left","Right"]:
		if not bones.has(side+"Hand") or not bones.has(side+"MiddleProximal"):
			return null
		var gain: float = gains[0 if side=="Left" else 1]
		var wrist: Vector3 = bones[side+"Hand"]
		var axis: Vector3 = bones[side+"MiddleProximal"]-wrist
		var span: float = axis.length()
		axis = axis.normalized()
		var start: float = lerpf(-.18,-.39,smoothstep(1.15,1.51,gain))
		var touched: int = 0
		for i: int in xyz.size():
			var delta: Vector3 = xyz[i]-wrist
			var t: float = delta.dot(axis)/span
			if t < -.85 or t >= .56:
				continue
			var radial: Vector3 = delta.slide(axis)
			if radial.length_squared() > span*span*1.8:
				continue
			# Коэффициент постоянен под манжетой и плавно уходит в единицу на ладони.
			var u: float = clampf((t-start)/(.56-start),0.,1.)
			var factor: float = 1.+(gain-1.)*(1.-u*u*(3.-2.*u))
			var slope: float = -6.*u*(1.-u)*(gain-1.)/((.56-start)*span)
			xyz[i] += radial*(factor-1.)
			var n: Vector3 = normals[i]
			var cross_n: Vector3 = n.slide(axis)/factor
			normals[i] = (cross_n+axis*(n.dot(axis)-slope*cross_n.dot(radial))).normalized()
			if not tangents.is_empty():
				var j: int = 4*i
				var dir: Vector3 = Vector3(tangents[j],tangents[j+1],tangents[j+2])
				dir = (dir+dir.slide(axis)*(factor-1.)+radial*slope*dir.dot(axis)).normalized()
				tangents[j] = dir.x
				tangents[j+1] = dir.y
				tangents[j+2] = dir.z
			touched += 1
		if touched == 0:
			return null
	data[Mesh.ARRAY_VERTEX] = xyz
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents
	var result: ArrayMesh = ArrayMesh.new()
	for i: int in src.get_surface_count():
		var attrs: Array = data if i==hands else src.surface_get_arrays(i)
		if i == 0 and key == "goblin_scavenger":
			_taper(attrs,bones)
		if i in [0,hands] and key in BLEND:
			_wrist_color(attrs,bones,key)
		result.add_surface_from_arrays(src.surface_get_primitive_type(i),attrs,[],{},src.surface_get_format(i))
		result.surface_set_material(i,src.surface_get_material(i))
		result.surface_set_name(i,src.surface_get_name(i))
	return result

## В исходной модели у среза предплечья остался широкий раструб.
## Сужаем его вокруг оси кости с плавным переходом к локтю.
static func _taper(attrs: Array, bones: Dictionary) -> void:
	var points: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = attrs[Mesh.ARRAY_NORMAL]
	for side: String in ["Left","Right"]:
		var wrist: Vector3 = bones[side+"Hand"]
		var axis: Vector3 = (wrist-Vector3(bones[side+"LowerArm"])).normalized()
		for i: int in points.size():
			var delta: Vector3 = points[i]-wrist
			var radial: Vector3 = delta.slide(axis)
			var t: float = delta.dot(axis)
			if radial.length_squared()>.0081 or t < -.112 or t > 0.:
				continue
			var u: float = clampf((t+.112)/.061,0.,1.)
			var factor: float = 1.-.36*u*u*(3.-2.*u)
			var slope: float = -.36*6.*u*(1.-u)/.061
			points[i] += (factor-1.)*radial
			var n: Vector3 = normals[i]
			var cross_n: Vector3 = n.slide(axis)/factor
			normals[i] = (cross_n+axis*(n.dot(axis)-slope*cross_n.dot(radial))).normalized()
	attrs[Mesh.ARRAY_VERTEX] = points
	attrs[Mesh.ARRAY_NORMAL] = normals

## Задаём общий полутон обеим сторонам шва до освещения. Маска следует за кожей.
static func _wrist_color(attrs: Array, bones: Dictionary, key: String) -> void:
	var band: Color
	match key:
		"yon": band = Color(.227,.148,.09)
		"hilda": band = Color(.241,.142,.085)
		"agnes_1","agnes_2": band = Color(.239,.151,.10)
		"pia": band = Color(.361,.215,.141)
		"goblin_archer": band = Color(.158,.094,.049)
		"goblin_scavenger": band = Color(.177,.099,.058)
	var points: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(points.size())
	colors.fill(Color.TRANSPARENT)
	for side: String in ["Left","Right"]:
		var wrist: Vector3 = bones[side+"Hand"]
		var axis: Vector3 = (wrist-Vector3(bones[side+"LowerArm"])).normalized()
		for i: int in points.size():
			var delta: Vector3 = points[i]-wrist
			if delta.length_squared()>.011:
				continue
			var d: float = absf(delta.dot(axis)+.029)
			band.a = .84*(1.-smoothstep(.008,.046,d))
			colors[i] = band
	attrs[Mesh.ARRAY_COLOR] = colors
