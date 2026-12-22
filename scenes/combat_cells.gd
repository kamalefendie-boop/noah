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


func update(hover_cell: Vector2i, playing: bool, overview: bool = false) -> String:
	var on: bool = Combat.is_noah_turn() and not playing
	var key: String = "" if not on else str([CombatGrid.noah(), WorldState.noah_dir, WorldState.noah_heading,
			WorldState.combat["turn"], WorldState.combat["moves"], WorldState.combat["acted"],
			WorldState.sneak, WorldState.hidden, Combat.show_serial, WorldState.step])
	_plane.size = Vector2.ONE * (0.97 / CombatGrid.factor())
	var show_tiles: bool = on and CombatGrid.walkable(hover_cell)
	overview = overview and on
	focus = hover_cell if show_tiles else Vector2i(-1, -1)
	var path_key: String = key + str([focus, overview]) if show_tiles or overview else ""
	if _turn_key != key:
		_turn_key = key
		routes = Forecast.routes() if on else {}
		_threats.clear()
		if on:
			_threats = Combat.known_threat_cells()
	if _path_key == path_key and (on or _tiles.is_empty()):
		return _sector_uid
	_path_key = path_key
	_sector_uid = Combat.target_at(hover_cell) if show_tiles else ""
	hovering_move = show_tiles and routes.has(hover_cell)
	forecast = Forecast.movement(routes[hover_cell]) if hovering_move else {}
	turn_risks.clear()
	covers.clear()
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
		var reachable: bool = routes.has(cell)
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
