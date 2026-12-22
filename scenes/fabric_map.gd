extends RefCounted
## Лекала в локальных метрах исходной сетки. Верх, низ, полуоси по X и Z,
## смещение центра по Z и предел отставания свободного края.
const CUT: Dictionary = {
	"noah": [0.705, 0.515, 0.178, 0.137, -0.010, 0.072],
	"goblin": [0.735, 0.335, 0.214, 0.143, -0.085, 0.148],
	"goblin_archer": [0.712, 0.43, 0.188, 0.131, -0.087, 0.121],
	"goblin_scavenger": [0.695, 0.37, 0.195, 0.145, -0.045, 0.123],
	"goblin_chief": [1.14, 0.18, 0.465, 0.122, -0.31, 0.39],
	"yon": [0.82, 0.40, 0.27, 0.055, 0.21, 0.16],
	"archer": [0.86, 0.58, 0.226, 0.182, -0.016, 0.103],
	"spearman": [0.89, 0.535, 0.248, 0.17, 0.0, 0.112],
	"beggar": [0.96, 0.65, 0.216, 0.168, 0.014, 0.11],
	"horst": [0.89, 0.675, 0.212, 0.146, -0.018, 0.076],
	"knight": [0.925, 0.662, 0.25, 0.167, -0.015, 0.051],
	"shchuka": [0.90, 0.616, 0.23, 0.155, 0.033, 0.094],
	"sivy": [0.97, 0.58, 0.285, 0.220, -0.022, 0.126],
	"agnes_1": [0.87, 0.215, 0.24, 0.198, 0.0, 0.22],
	"agnes_2": [0.87, 0.23, 0.24, 0.183, 0.0, 0.22],
	"hilda": [0.86, 0.195, 0.28, 0.2, 0.008, 0.215],
	"laska": [0.90, 0.14, 0.273, 0.216, 0.018, 0.238],
	"matilda": [0.865, 0.155, 0.286, 0.211, 0.028, 0.205],
	"pia": [0.86, 0.26, 0.27, 0.206, 0.02, 0.204],
	"veronika": [0.925, 0.16, 0.27, 0.184, 0.01, 0.236]
}
const WIDTH: int = 512
static var _maps: Dictionary[String, Texture2D] = {}
static var _fitted: Dictionary[ArrayMesh, ArrayMesh] = {}
var model: String
var cut: Array
var columns: int
var rows: int
var loop: bool
var skirt: bool
var rest: PackedVector3Array


func _init(key: String) -> void:
	model = key
	cut = CUT[key]
	loop = key not in ["goblin_chief", "yon"]
	skirt = loop and cut[1] < 0.3
	columns = 12 if loop else 9
	rows = 6 if skirt else (4 if loop else 8)
	for r: int in rows:
		var v: float = float(r) / (rows - 1)
		var y: float = lerpf(cut[0], cut[1], v)
		for c: int in columns:
			if loop:
				var a: float = TAU * c / columns
				var flare: float = lerpf(0.86, 1.10, v) if skirt else lerpf(0.96, 1.04, v)
				rest.append(Vector3(sin(a) * cut[2] * flare, y, cut[4] + cos(a) * cut[3] * flare))
			else:
				var u: float = 2.0 * c / (columns - 1) - 1.0
				rest.append(Vector3(u * cut[2], y, cut[4] + u * u * cut[3] * (-1 if key == "yon" else 1)))


## Тело и одежда импортированы одной поверхностью. Новые веса разделяют все
## экземпляры одной модели. Остальные поверхности и материалы остаются исходными.
func fit(node: MeshInstance3D) -> void:
	var source: ArrayMesh = node.mesh as ArrayMesh
	if source == null or source.get_blend_shape_count() != 0:
		return
	if _fitted.has(source):
		node.mesh = _fitted[source]
		return
	var path: String = "res://assets/characters/%s/fabric.res" % model
	if not ResourceLoader.exists(path):
		return
	var patch: Resource = load(path)
	var data: Array = source.surface_get_arrays(0)
	var names: Array[String] = []
	for i: int in node.skin.get_bind_count():
		names.append(node.skin.get_bind_name(i))
	var size: int = data[Mesh.ARRAY_VERTEX].size() * 16
	var bytes: PackedByteArray = patch.get_meta("weights")
	# Для совместимого изменения формы проверены точные UV, индексы, кости и веса.
	# Повторно используем утверждённые веса по тем же номерам вершин.
	var compatible: bool = node.get_meta(&"print_shape_changed", false)
	if bytes.size() != 2 * size or (not compatible and patch.get_meta("signature") != hash([
			data[Mesh.ARRAY_VERTEX], data[Mesh.ARRAY_BONES], data[Mesh.ARRAY_WEIGHTS], names])):
		push_warning("Обновите веса ткани через tools/bake_fabric.gd для " + model)
		return
	data[Mesh.ARRAY_BONES] = bytes.slice(0, size).to_int32_array()
	data[Mesh.ARRAY_WEIGHTS] = bytes.slice(size).to_float32_array()
	var fitted: ArrayMesh = ArrayMesh.new()
	for i: int in source.get_surface_count():
		fitted.add_surface_from_arrays(source.surface_get_primitive_type(i),
				data if i == 0 else source.surface_get_arrays(i))
		fitted.surface_set_material(i, source.surface_get_material(i))
		fitted.surface_set_name(i, source.surface_get_name(i))
	_fitted[source] = fitted
	node.mesh = fitted


## Таблица координат ткани по номеру вершины. Одна на все экземпляры модели.
## Сохраняет детализацию исходных складок и совпадает на швах UV.
func lookup(node: MeshInstance3D) -> Texture2D:
	if _maps.has(model):
		return _maps[model]
	var data: Array = node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var textile: Array[int] = []
	for i: int in node.skin.get_bind_count():
		if String(node.skin.get_bind_name(i)) in ClothBones.BONES:
			textile.append(i)
	var height: int = ceili(float(vertices.size()) / WIDTH)
	var table: PackedVector3Array
	table.resize(WIDTH * height)
	var span: float = cut[0] - cut[1]
	var influences: int = bones.size() / vertices.size()
	for i: int in vertices.size():
		var p: Vector3 = vertices[i]
		var v: float = (cut[0] - p.y) / span
		if v <= 0.0 or v >= 1.24:
			continue
		var x: float = p.x / cut[2]
		var z: float = (p.z - cut[4]) / cut[3]
		var strength: float = 0.0
		if textile.is_empty():
			# Где нет отдельных костей ткани, исключаем область ног и обуви.
			var radius: float = sqrt(x*x + z*z)
			strength = smoothstep(0.63, 0.97, radius) * (1.0 - smoothstep(0.69, 1.16, v))
			var leg: float = Vector2(absf(x) - 0.64, z).length()
			strength *= lerpf(1.0, smoothstep(0.23, 0.68, leg), smoothstep(0.17, 0.61, v))
		else:
			for j: int in range(i * influences, (i + 1) * influences):
				if bones[j] in textile:
					strength += weights[j]
			strength = smoothstep(0.04, 0.95, strength)
			if loop:
				# Внутри складки полярная координата скачет через ось юбки.
				strength *= smoothstep(0.06, 0.78, Vector2(x, z).length())
		if model == "sivy":
			# Широкие штанины входят в ту же поверхность, что и подол.
			# У колен оставляем посадку штанов, сохраняя движение центрального края.
			strength *= 1.0 - 0.88 * smoothstep(0.30, 0.71, v) * smoothstep(0.23, 0.62, absf(x))
		var u: float = fposmod(atan2(x, z) / TAU, 1.0) if loop else clampf(x * 0.5 + 0.5, 0.0, 1.0)
		table[i] = Vector3(u, minf(v, 1.0), strength * smoothstep(0.0, 0.20, v))
	var image: Image = Image.create_from_data(WIDTH, height, false, Image.FORMAT_RGBF, table.to_byte_array())
	image.convert(Image.FORMAT_RGBAH)
	_maps[model] = ImageTexture.create_from_image(image)
	return _maps[model]
