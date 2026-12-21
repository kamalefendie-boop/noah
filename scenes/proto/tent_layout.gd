class_name TentLayout
## Пробная сцена «гибрид»: кусок земли, одна палатка, вещи вокруг. Только вид, без логики мира.
## Одна раскладка на всё: по ней снимаются серые кадры для перерисовки и собирается сама сцена.
##
## Палатка занимает клетки x 8–14, z 6–11; стены идут по середине крайних клеток, вход — клетка (11, 11).
## Камера смотрит с юго-востока (как в игре: наклон −50°, поворот 45°), поэтому к ней повёрнуты
## южная и восточная стены — их верх и крыша стираются, когда Ной внутри.

## Группы для перерисовки: ground — земля; static — вещи снаружи; tent — тело палатки (остаётся);
## erase — что стирается (крыша, фронтоны, верх передних стен); inside — вещи внутри.
const GROUND_SIZE: Vector2 = Vector2(44.0, 40.0)
const GROUND_CENTER: Vector2 = Vector2(11.0, 9.0)
const INTERIOR: Rect2i = Rect2i(9, 7, 5, 4)
const DOOR: Vector2i = Vector2i(11, 11)
const WALL_H: float = 2.0
const KNEE: float = 0.5
const RIDGE_H: float = 3.2

## Камера кадров для перерисовки: куда смотрит и сколько метров по высоте кадра.
const BAKE_TARGET: Vector3 = Vector3(11.2, 0.8, 9.6)
const BAKE_SIZE: float = 11.0
const BAKE_W: int = 1536
const BAKE_H: int = 1024
const CAMERA_ROT: Vector3 = Vector3(-50.0, 45.0, 0.0)
const CAMERA_DISTANCE: float = 40.0

const C_GROUND: Color = Color(0.48, 0.42, 0.33)
const C_CANVAS: Color = Color(0.74, 0.68, 0.55)
const C_ROOF: Color = Color(0.66, 0.6, 0.47)
const C_WOOD: Color = Color(0.45, 0.32, 0.2)
const C_CLOTH: Color = Color(0.5, 0.2, 0.17)
const C_IRON: Color = Color(0.4, 0.4, 0.42)
const C_LEAF: Color = Color(0.3, 0.36, 0.24)


## Части сцены: [{id, name, group, color, mesh, xform}]. id — номер части в карте «что видно на кадре A».
static func parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var x0: float = 8.5
	var x1: float = 14.5
	var z0: float = 6.5
	var z1: float = 11.5
	var door0: float = float(DOOR.x)
	var door1: float = float(DOOR.x) + 1.0
	_add(out, "ground", "ground", C_GROUND, _box(Vector3(GROUND_SIZE.x, 0.02, GROUND_SIZE.y)), Vector3(GROUND_CENTER.x, -0.01, GROUND_CENTER.y))
	# Задние стены — целиком; передние — низ до колена и верх, который стирается.
	_add(out, "wall_n", "tent", C_CANVAS, _box(Vector3(x1 - x0, WALL_H, 0.08)), Vector3((x0 + x1) / 2.0, WALL_H / 2.0, z0))
	_add(out, "wall_w", "tent", C_CANVAS, _box(Vector3(0.08, WALL_H, z1 - z0)), Vector3(x0, WALL_H / 2.0, (z0 + z1) / 2.0))
	for seg: Vector2 in [Vector2(x0, door0), Vector2(door1, x1)]:
		var w: float = seg.y - seg.x
		var cx: float = (seg.x + seg.y) / 2.0
		_add(out, "wall_s_low", "tent", C_CANVAS, _box(Vector3(w, KNEE, 0.08)), Vector3(cx, KNEE / 2.0, z1))
		_add(out, "wall_s_up", "erase", C_CANVAS, _box(Vector3(w, WALL_H - KNEE, 0.08)), Vector3(cx, KNEE + (WALL_H - KNEE) / 2.0, z1))
	_add(out, "wall_e_low", "tent", C_CANVAS, _box(Vector3(0.08, KNEE, z1 - z0)), Vector3(x1, KNEE / 2.0, (z0 + z1) / 2.0))
	_add(out, "wall_e_up", "erase", C_CANVAS, _box(Vector3(0.08, WALL_H - KNEE, z1 - z0)), Vector3(x1, KNEE + (WALL_H - KNEE) / 2.0, (z0 + z1) / 2.0))
	# Полог над входом: перекладина выше колена тоже стирается.
	_add(out, "door_top", "erase", C_CANVAS, _box(Vector3(1.0, 0.5, 0.08)), Vector3(door0 + 0.5, WALL_H - 0.25, z1))
	# Крыша: два ската от карнизов к коньку вдоль x, и два фронтона.
	var zr: float = (z0 + z1) / 2.0
	var eave: float = WALL_H - 0.1
	for side: float in [-1.0, 1.0]:
		var ze: float = zr + side * ((z1 - z0) / 2.0 + 0.2)
		var run: float = absf(ze - zr)
		var rise: float = RIDGE_H - eave
		var length: float = sqrt(run * run + rise * rise)
		var t: Transform3D = Transform3D(Basis(Vector3.RIGHT, side * atan2(rise, run)), Vector3((x0 + x1) / 2.0, (eave + RIDGE_H) / 2.0, (ze + zr) / 2.0))
		_add_x(out, "roof", "erase", C_ROOF, _box(Vector3(x1 - x0 + 0.4, 0.06, length)), t)
	for gx: float in [x0, x1]:
		_add(out, "gable", "erase", C_CANVAS, _gable(z0, z1, WALL_H, RIDGE_H), Vector3(gx, 0.0, 0.0))
	_add(out, "pole", "erase", C_WOOD, _cyl(0.06, RIDGE_H), Vector3((x0 + x1) / 2.0, RIDGE_H / 2.0, zr))
	# Внутри: лежанка, сундук, стол со свечой.
	_add(out, "cot", "inside", C_CLOTH, _box(Vector3(1.8, 0.4, 0.8)), Vector3(10.0, 0.2, 7.4))
	_add(out, "chest", "inside", C_WOOD, _box(Vector3(0.9, 0.6, 0.6)), Vector3(13.5, 0.3, 7.3))
	_add(out, "table", "inside", C_WOOD, _box(Vector3(1.2, 0.8, 0.8)), Vector3(11.5, 0.4, 9.5))
	_add(out, "candle", "inside", C_IRON, _cyl(0.05, 0.2), Vector3(11.3, 0.9, 9.4))
	# Снаружи: бочка, ящики, бревно, дерево.
	_add(out, "barrel", "static", C_WOOD, _cyl(0.4, 0.9), Vector3(7.0, 0.45, 13.5))
	_add(out, "crate_1", "static", C_WOOD, _box(Vector3(0.7, 0.7, 0.7)), Vector3(16.5, 0.35, 9.5))
	_add(out, "crate_2", "static", C_WOOD, _box(Vector3(0.6, 0.6, 0.6)), Vector3(16.6, 0.3, 10.5))
	_add_x(out, "log", "static", C_WOOD, _cyl(0.22, 1.8), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(10.0, 0.22, 14.5)))
	_add(out, "trunk", "static", C_WOOD, _cyl(0.25, 3.0), Vector3(4.5, 1.5, 11.0))
	_add(out, "crown", "static", C_LEAF, _sphere(1.4), Vector3(4.5, 3.6, 11.0))
	return out


## Клетки, по которым нельзя ходить: стены палатки (кроме входа) и вещи.
static func blocked() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x: int in range(INTERIOR.position.x - 1, INTERIOR.end.x + 1):
		for z: int in range(INTERIOR.position.y - 1, INTERIOR.end.y + 1):
			var cell: Vector2i = Vector2i(x, z)
			if not INTERIOR.has_point(cell) and cell != DOOR:
				out.append(cell)
	out.append_array([Vector2i(9, 7), Vector2i(10, 7), Vector2i(13, 7), Vector2i(11, 9),
			Vector2i(7, 13), Vector2i(16, 9), Vector2i(16, 10), Vector2i(9, 14), Vector2i(10, 14), Vector2i(4, 11)])
	return out


static func inside(cell: Vector2i) -> bool:
	return INTERIOR.has_point(cell)


static func camera_basis() -> Basis:
	return Basis.from_euler(CAMERA_ROT * PI / 180.0)


## Матрица «мир → кадр перерисовки»: по ней рисунок натягивается обратно на модели.
static func bake_view_projection() -> Projection:
	var cam: Transform3D = Transform3D(camera_basis(), BAKE_TARGET + camera_basis().z * CAMERA_DISTANCE)
	var proj: Projection = Projection.create_orthogonal_aspect(BAKE_SIZE, float(BAKE_W) / float(BAKE_H), 0.1, 200.0, false)
	return proj * Projection(cam.affine_inverse())


static func _add(out: Array[Dictionary], name: String, group: String, color: Color, mesh: Mesh, pos: Vector3) -> void:
	_add_x(out, name, group, color, mesh, Transform3D(Basis.IDENTITY, pos))


static func _add_x(out: Array[Dictionary], name: String, group: String, color: Color, mesh: Mesh, xform: Transform3D) -> void:
	out.append({"id": (out.size() + 1) * 8, "name": name, "group": group, "color": color, "mesh": mesh, "xform": xform})


static func _box(size: Vector3) -> Mesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return m


static func _cyl(radius: float, height: float) -> Mesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	return m


static func _sphere(radius: float) -> Mesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 1.7
	return m


## Фронтон: треугольник над стеной от z0 до z1, конёк посередине (плоскость x = 0, сдвиг — в xform).
static func _gable(z0: float, z1: float, base: float, top: float) -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [Vector3(0.0, base, z0), Vector3(0.0, top, (z0 + z1) / 2.0), Vector3(0.0, base, z1)]
	for side: float in [1.0, -1.0]:
		st.set_normal(Vector3(side, 0.0, 0.0))
		if side > 0.0:
			for p: Vector3 in pts:
				st.add_vertex(p)
		else:
			for i: int in [2, 1, 0]:
				st.add_vertex(pts[i])
	return st.commit()
