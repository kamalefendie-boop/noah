extends RefCounted
## Грани и наклон скалы определяет место на карте. Размер препятствия в Grid не меняется.
const SIDES: int = 9


static func build(cell: Vector2i, w: float, h: float) -> ArrayMesh:
	var shape: SurfaceTool = SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	shape.set_smooth_group(-1)
	var phase: float = cell.x * 2.37 + cell.y * 4.65
	var height: float = 0.96 + 0.13 * sin(phase)
	var cap: Vector3 = Vector3(0.09 * cos(phase), height - 0.48, 0.08 * sin(phase))
	var base: PackedVector3Array = []
	var shoulder: PackedVector3Array = []
	var top: PackedVector3Array = []
	for i: int in SIDES:
		var a: float = TAU * i / SIDES + 0.17 * sin(phase + i)
		var p: Vector3 = Vector3(cos(a), 0, sin(a))
		p /= pow(pow(absf(p.x), 4) + pow(absf(p.z), 4), 0.25)
		p *= Vector3(w, 1, h) * (0.56 + 0.04 * sin(phase + i * 2.3))
		base.append(p + Vector3.DOWN * 0.53)
		shoulder.append(p * 0.92 + Vector3.UP * (height * 0.72 - 0.52 + 0.09 * sin(a * 3.0 + phase)))
		top.append(cap + p * (0.6 + 0.14 * cos(a * 2.0 + phase)) - Vector3.UP * (0.09 + 0.07 * sin(a + phase)))
	for i: int in SIDES:
		var j: int = (i + 1) % SIDES
		for v: Vector3 in [base[i], base[j], shoulder[i], shoulder[i], base[j], shoulder[j],
				shoulder[i], shoulder[j], top[i], top[i], shoulder[j], top[j], cap, top[i], top[j]]:
			shape.add_vertex(v)
	shape.generate_normals()
	return shape.commit()
