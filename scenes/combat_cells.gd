class_name CombatCells
extends Node3D
## Клетка под мышью и соседи, по Alt — вся область хода. Полные пути и известные
## угрозы считаем раз за состояние хода, чтобы не обрезать прогноз маршрута.
const TILE: Shader = preload("res://scenes/combat_tile.gdshader")
const COLOR_UNREACHABLE: Color = Color(0.15, 0.12, 0.10, 0.14)
const COLOR_THREAT: Color = Color(0.82, 0.23, 0.12, 0.43)
const COLOR_REACH: Color = Color(0.9, 0.88, 0.8, 0.16)
const COLOR_REACH_COVER: Color = Color(0.45, 0.7, 0.45, 0.32)
const COLOR_FIELD_EDGE: Color = Color(0.9, 0.65, 0.3, 0.28)
const Forecast = preload("res://scenes/battle_forecast.gd")
var routes: Dictionary = {}
var covers: Array[Vector2i] = []
var forecast: Dictionary = {}
var turn_risks: Array[Vector2i] = []
var _path_key: String = ""
var _threats: Array[Vector2i] = []
## Сектора удара: 0 — нож не возьмёт, 1 — рана, 2 — две, 3 — три.
const SECTOR_COLORS: Array[Color] = [Color(0.35, 0.35, 0.38, 0.33), Color(0.85, 0.68, 0.25, 0.34),
		Color(0.85, 0.3, 0.2, 0.4), Color(0.6, 0.08, 0.08, 0.52)]


func _root() -> Node3D:
	var n: Node3D = Node3D.new()
	add_child(n)
	return n


var _plane: PlaneMesh = PlaneMesh.new()
var _sector_root: Node3D = _root()
var _turn_root: Node3D = _root()
var _turn_key: String = ""
var _sector_uid: String = ""
var hovering_move: bool = false


func _init() -> void:
	_plane.size = Vector2.ONE * 0.97


var _tiles: Dictionary[Vector2i, MeshInstance3D] = {}
var _opacity: Dictionary[Vector2i, float] = {}
var _outgoing: Node3D = _root()
var focus: Vector2i = Vector2i(-1, -1)
## Предметы на поле (#609): что можно сделать, какой под курсором, откуда дотянуться и где сработает.
var field: Array[Dictionary] = []
var field_hover: Dictionary = {}
var field_stand: Vector2i = Vector2i(-1, -1)
var field_cells: Array[Vector2i] = []


func _process(delta: float) -> void:
	for cell: Vector2i in _tiles.keys():
		var tile: MeshInstance3D = _tiles[cell]
		var leaving: bool = tile.get_parent() == _outgoing
		var alpha: float = _opacity[cell]
		if not leaving and alpha >= 1.0:
			continue
		alpha = move_toward(alpha, 0.0 if leaving else 1.0, delta / (0.11 if leaving else 0.085))
		if leaving and alpha <= 0.0:
			_drop(cell)
		else:
			_opacity[cell] = alpha
			(tile.material_override as ShaderMaterial).set_shader_parameter("opacity", alpha)


func _drop(cell: Vector2i) -> void:
	_tiles[cell].free()
	_tiles.erase(cell)
	_opacity.erase(cell)


## Докуда дойдёт Ной — тонкая линия по краю (#511). Клетки внутри не закрашиваем: поле остаётся чистым.
const COLOR_EDGE: Color = Color(1.0, 0.9, 0.62, 0.95)
const EDGE_WIDTH: float = 0.05
var _edge: MeshInstance3D
## Край поля боя рядом с Ноем — пунктир (#536): за ним бой для Ноя кончается или начинается погоня.
const COLOR_LEAVE: Color = Color(1.0, 0.45, 0.2, 0.9)
const LEAVE_WIDTH: float = 0.09
const LEAVE_NEAR: float = 6.0
var _leave: MeshInstance3D
## Стоящие на поле видимые бойцы — не дыры в области хода.
var _standing: Array[Vector2i] = []
## Кто достанет Ноя под курсором и как подойти к врагу под курсором.
var _reach: BattleReach = BattleReach.new()
var threats: Array[Dictionary] = []
var approach: Dictionary = {}
## Куда смотрят угрозы: клетка шага или своя, если курсор на Ное.
var threat_cell: Vector2i = Vector2i(-1, -1)


func sees_enemies() -> bool:
	return _reach.sees_enemies()


func _line(color: Color) -> MeshInstance3D:
	var line: MeshInstance3D = MeshInstance3D.new()
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	line.material_override = mat
	add_child(line)
	return line


## Шаг в эту клетку выводит Ноя за край боя.
static func leaves_field(cell: Vector2i) -> bool:
	var zone: String = str(WorldState.combat.get("zone", ""))
	return zone != "" and not Rules.in_zone(CombatGrid.world(cell), zone)


func _draw_leave(on: bool) -> void:
	if _leave == null:
		_leave = _line(COLOR_LEAVE)
	_leave.visible = false
	if not on or str(WorldState.combat.get("zone", "")) == "":
		return
	var me: Vector2i = CombatGrid.noah()
	var size: float = CombatGrid.size()
	var radius: int = ceili(LEAVE_NEAR / size)
	var verts: PackedVector3Array = []
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			var cell: Vector2i = me + Vector2i(x, y)
			if not CombatGrid.walkable(cell) or leaves_field(cell):
				continue
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				if CombatGrid.walkable(cell + d) and leaves_field(cell + d):
					_side(verts, cell, d, size * 0.62, LEAVE_WIDTH)
	_leave.visible = not verts.is_empty()
	if _leave.visible:
		_leave.mesh = _flat(verts)


static func _side(verts: PackedVector3Array, cell: Vector2i, d: Vector2i, length: float, width: float) -> void:
	var mid: Vector3 = CombatGrid.center(cell) + Vector3(d.x, 0, d.y) * CombatGrid.size() * 0.5 + Vector3.UP * 0.03
	var along: Vector3 = Vector3(d.y, 0, d.x).abs() * length * 0.5
	var across: Vector3 = Vector3(d.x, 0, d.y).abs() * width * 0.5
	for corner: Vector3 in [-along - across, along - across, along + across, -along - across, along + across, -along + across]:
		verts.append(mid + corner)


static func _flat(verts: PackedVector3Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _draw_edge() -> void:
	if _edge == null:
		_edge = _line(COLOR_EDGE)
	_edge.visible = not routes.is_empty()
	if routes.is_empty():
		return
	var me: Vector2i = CombatGrid.noah()
	var size: float = CombatGrid.size()
	var verts: PackedVector3Array = []
	var cells_in: Array = routes.keys()
	cells_in.append(me)
	for cell: Vector2i in cells_in:
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next: Vector2i = cell + d
			if next == me or routes.has(next) or _standing.has(next):
				continue
			_side(verts, cell, d, size + EDGE_WIDTH, EDGE_WIDTH)
	_edge.mesh = _flat(verts)


func _point_field(hover_cell: Vector2i, turn_changed: bool) -> void:
	var here: Dictionary = {}
	for fa: Dictionary in field:
		if CombatGrid.world(hover_cell) == fa["cell"] and Combat.target_at(hover_cell) == "":
			here = fa
	# Ной мог обойти предмет, пока курсор оставался на нём.
	if not turn_changed and here == field_hover:
		return
	field_hover = here
	field_stand = Forecast.field_stand(here, routes) if not here.is_empty() else Vector2i(-1, -1)
	field_cells.clear()
	if not here.is_empty():
		field_cells = Combat.field_cells(here["object"], here["action"], field_stand if field_stand.x >= 0 else CombatGrid.noah())


func update(hover_cell: Vector2i, playing: bool, overview: bool = false) -> String:
	var on: bool = Combat.is_noah_turn() and not playing
	var key: String = "" if not on else str([CombatGrid.noah(), WorldState.noah_dir, WorldState.noah_heading,
			WorldState.combat["turn"], WorldState.combat["moves"], WorldState.combat["acted"],
			WorldState.sneak, WorldState.hidden, Combat.show_serial, WorldState.step])
	_plane.size = Vector2.ONE * (0.97 * CombatGrid.size())
	var show_tiles: bool = on and CombatGrid.walkable(hover_cell)
	overview = overview and on
	focus = hover_cell if show_tiles else Vector2i(-1, -1)
	var path_key: String = key + str([focus, overview]) if show_tiles or overview else ""
	var turn_changed := _turn_key != key
	if turn_changed:
		_turn_key = key
		routes = Forecast.routes() if on else {}
		_threats.clear()
		if on:
			_threats = Combat.known_threat_cells()
		_standing = []
		if on:
			_standing = Forecast.visible_occupied(WorldState.combat)
		field = Combat.field_actions() if on else ([] as Array[Dictionary])
		_draw_edge()
		_draw_leave(on)
	_point_field(hover_cell, turn_changed)
	if _path_key == path_key and (on or _tiles.is_empty()):
		return _sector_uid
	_path_key = path_key
	_sector_uid = Combat.target_at(hover_cell) if show_tiles else ""
	# Нож под рукой Ной поднимет, не сходя с места (#548): путь туда не чертим.
	hovering_move = show_tiles and routes.has(hover_cell) and not Combat.can_pick(hover_cell)
	forecast = Forecast.movement(routes[hover_cell]) if hovering_move else {}
	if show_tiles and not hovering_move and _sector_uid == "" and not routes.has(hover_cell):
		var dash: Array[Vector2i] = Forecast.dash_path(hover_cell)
		hovering_move = not dash.is_empty()
		forecast = Forecast.movement(dash)
	turn_risks.clear()
	covers.clear()
	approach = BattleReach.approach(_sector_uid, routes) if _sector_uid != "" else {}
	threat_cell = hover_cell if hovering_move or (show_tiles and hover_cell == CombatGrid.noah()) else Vector2i(-1, -1)
	threats = []
	if threat_cell != Vector2i(-1, -1):
		threats = _reach.threats(threat_cell, key, int(forecast.get("force", 0)), int(forecast.get("heading", -1)))
	var wanted: Dictionary[Vector2i, bool] = {}
	if overview:
		for cell: Vector2i in routes:
			wanted[cell] = true
		for cell: Vector2i in _threats:
			wanted[cell] = true
	if show_tiles:
		turn_risks = Forecast.turn_risks(hover_cell)
		wanted[focus] = true
		for d: Vector2i in WorldState.DIRS:
			if CombatGrid.walkable(focus + d):
				wanted[focus + d] = true
	for cell: Vector2i in _tiles.keys():
		if not on:
			_drop(cell)
		elif not wanted.has(cell) and _tiles[cell].get_parent() != _outgoing:
			_tiles[cell].reparent(_outgoing, false)
	if not wanted.is_empty():
		_draw_tiles(focus, wanted)
	return _sector_uid


func _draw_tiles(center: Vector2i, wanted: Dictionary[Vector2i, bool]) -> void:
	var zone: String = str(WorldState.combat.get("zone", ""))
	var target: bool = _sector_uid != ""
	var preview: Dictionary = Combat.blow_preview(_sector_uid) if target else {}
	var facing: int = int(WorldState.combat["units"][_sector_uid]["dir"]) if target else 0
	for cell: Vector2i in wanted:
		var reachable: bool = routes.has(cell) or (hovering_move and cell == center)
		var cover: bool = (reachable or cell == CombatGrid.noah()) and CombatNoah.hide_spot(cell)
		if reachable and cover:
			covers.append(cell)
		var sector: bool = target and Rules.dist(center, cell) == 1
		var color: Color = COLOR_REACH if reachable else COLOR_UNREACHABLE
		if sector:
			var hits: int = int(preview.get(Combat.side_of(center, facing, cell), 0))
			color = SECTOR_COLORS[clampi(hits, 0, SECTOR_COLORS.size() - 1)]
		elif _threats.has(cell):
			color = COLOR_THREAT
		elif cover:
			color = COLOR_REACH_COVER
		elif _field_edge(cell, zone):
			color = COLOR_FIELD_EDGE
		_tile(_sector_root if sector else _turn_root, cell, color, cell == center, reachable or sector or (target and cell == center))


static func _field_edge(cell: Vector2i, zone: String) -> bool:
	if zone == "" or not Rules.in_zone(CombatGrid.world(cell), zone):
		return false
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if CombatGrid.walkable(cell + d) and not Rules.in_zone(CombatGrid.world(cell + d), zone):
			return true
	return false


func _tile(parent: Node3D, cell: Vector2i, color: Color, center: bool, available: bool) -> void:
	var rim: Color = Color("efdfbb78") if available else Color("b5a49462")
	if center:
		rim = Color("ffdc86") if available else Color("bcae9f")
	var mi: MeshInstance3D = _tiles.get(cell)
	if mi == null:
		mi = MeshInstance3D.new()
		mi.mesh = _plane
		var shader_mat: ShaderMaterial = ShaderMaterial.new()
		shader_mat.shader = TILE
		mi.material_override = shader_mat
		_opacity[cell] = 0.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = CombatGrid.center(cell) + Vector3.UP * 0.025
		parent.add_child(mi)
		_tiles[cell] = mi
	elif mi.get_parent() != parent:
		mi.reparent(parent, false)
	var mat: ShaderMaterial = mi.material_override
	mat.set_shader_parameter("fill", color)
	mat.set_shader_parameter("rim", rim)
	mat.set_shader_parameter("width", 0.028 if center else 0.012)
