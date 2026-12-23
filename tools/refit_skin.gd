extends SceneTree
## Новый риг у модели при прежней сетке и UV: переносит веса на запечённые из неё сетки — уровни
## детализации (lean80) и тень (pace/shadows). Каждая их точка — точка исходной сетки, веса берутся у неё.
## Порядок: положить GLB → --headless --import → tools/bake_fabric.gd → эта команда → записать
## отпечаток в auto84/approved.json (печатает последней строкой).
## godot_console --headless -s res://tools/refit_skin.gd -- noah [--check]
## --check ничего не пишет: сколько точек уже совпадает с моделью.

const Layout = preload("res://auto84/layout.gd")
## Вид дополнительных каналов (разряды 13–24) и сжатие; какие каналы есть, сетка поймёт по данным.
const FLAGS: int = 0x7FFFFE000


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Укажите модель после --")
		quit(1)
		return
	var key: String = args[0]
	var check: bool = args.has("--check")
	var scene: Node = (load("res://assets/characters/%s/%s_rigged.glb" % [key, key]) as PackedScene).instantiate()
	var part: MeshInstance3D = Layout.body(scene)
	var skins: Array[Array] = []
	for i: int in part.mesh.get_surface_count():
		skins.append(part.mesh.surface_get_arrays(i))
	var cloth: String = "res://assets/characters/%s/fabric.res" % key
	if ResourceLoader.exists(cloth):  # в игре тело носит веса ткани, а не исходные
		var bytes: PackedByteArray = load(cloth).get_meta("weights")
		var half: int = bytes.size() / 2
		skins[0][Mesh.ARRAY_BONES] = bytes.slice(0, half).to_int32_array()
		skins[0][Mesh.ARRAY_WEIGHTS] = bytes.slice(half).to_float32_array()
	for path: String in ["res://lean80/%s0.res" % key, "res://lean80/%s1.res" % key, "res://pace/shadows/%s.res" % key]:
		if ResourceLoader.exists(path):
			_refit(path, skins, check)
	print("approved ", key, " ", JSON.stringify(Layout.fingerprint(part)))
	scene.free()
	quit()


func _refit(path: String, skins: Array[Array], check: bool) -> void:
	var old: ArrayMesh = load(path)
	var out: ArrayMesh = ArrayMesh.new()
	for i: int in old.get_surface_count():
		var a: Array = old.surface_get_arrays(i)
		var near: PackedInt32Array = _nearest(skins[i], a)
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES].duplicate()
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS].duplicate()
		var far: float = 0.0
		var same: int = 0
		for v: int in near.size():
			var from: int = near[v]
			far = maxf(far, (a[Mesh.ARRAY_VERTEX][v] as Vector3).distance_to(skins[i][Mesh.ARRAY_VERTEX][from]))
			var diff: float = 0.0
			for b: int in 4:
				var mine: float = 0.0
				for c: int in 4:
					if bones[v * 4 + c] == skins[i][Mesh.ARRAY_BONES][from * 4 + b]:
						mine += weights[v * 4 + c]
				diff += absf(mine - skins[i][Mesh.ARRAY_WEIGHTS][from * 4 + b])
			if diff < 0.02:
				same += 1
			for b: int in 4:
				bones[v * 4 + b] = skins[i][Mesh.ARRAY_BONES][from * 4 + b]
				weights[v * 4 + b] = skins[i][Mesh.ARRAY_WEIGHTS][from * 4 + b]
		print("%s, поверхность %d: точек %d, до модели не дальше %.2f мм, веса уже те же у %.1f%%" % [
				path.get_file(), i, near.size(), far * 1000.0, 100.0 * same / near.size()])
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(old.surface_get_primitive_type(i), a, [], {},
				old.surface_get_format(i) & FLAGS)
		out.surface_set_material(i, old.surface_get_material(i))
		out.surface_set_name(i, old.surface_get_name(i))
	for m: StringName in old.get_meta_list():
		out.set_meta(m, old.get_meta(m))
	if not check and ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Не записать " + path)


## Номер ближайшей точки модели для каждой точки запечённой сетки.
static func _nearest(from: Array, to: Array) -> PackedInt32Array:
	const CELL: float = 0.012
	var grid: Dictionary = {}
	var xyz: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	for v: int in xyz.size():
		var k: Vector3i = Vector3i((xyz[v] / CELL).floor())
		if not grid.has(k):
			grid[k] = PackedInt32Array()
		grid[k].append(v)
	var out: PackedInt32Array = PackedInt32Array()
	for p: Vector3 in to[Mesh.ARRAY_VERTEX]:
		var k: Vector3i = Vector3i((p / CELL).floor())
		var best: int = 0
		var least: float = INF
		for r: int in range(1, 6):
			for x: int in range(-r, r + 1):
				for y: int in range(-r, r + 1):
					for z: int in range(-r, r + 1):
						for v: int in grid.get(k + Vector3i(x, y, z), PackedInt32Array()):
							var d: float = p.distance_squared_to(xyz[v])
							if d < least:
								least = d
								best = v
			if least < pow(CELL * r, 2.0):
				break
		out.append(best)
	return out
