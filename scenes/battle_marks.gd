extends RefCounted
## Знаки на поле привязаны к клеткам, толщина линий — к экрану.
const GOLD: Color = Color("ffdd8a")
const RED: Color = Color("ff7555")
const JADE: Color = Color("8de1c0")
const INK: Color = Color("251912e8")
var canvas: Control
var camera: Camera3D
var scale: float


func point(cell: Vector2i) -> Vector2:
	return camera.unproject_position(CombatGrid.center(cell) + Vector3.UP * 0.05)


func paint(layer: Control, cam: Camera3D, cells: CombatCells) -> void:
	canvas = layer
	camera = cam
	scale = clampf(layer.get_viewport_rect().size.y / 930.0, 0.8, 1.35)
	var me: Vector2i = CombatGrid.noah()
	var move: Dictionary = cells.forecast
	for t: Dictionary in cells.threats:
		_reach_line(point(t["from"]), point(cells.threat_cell), t)
	var knives: Vector2i = CombatNoah.pick_stand(cells.focus, cells.routes) if cells.focus.x >= 0 else Vector2i(-1, -1)
	if knives.x >= 0 and move.is_empty():
		UiSigns.stamp(canvas, "take", point(cells.focus) + Vector2.UP * 34 * scale, 24 * scale, JADE)
	if not cells.approach.is_empty():
		_approach(point(me), cells.approach)
	_field(cells)
	for cell: Vector2i in cells.covers:
		if move.is_empty() or cell != move.steps.back():
			_shield(point(cell), 7.0 * scale, false)
	if not move.is_empty():
		var last: Vector2 = point(me)
		var own: int = Combat.noah_cells_left()
		for cell: Vector2i in move.steps:
			own -= 1
			var next: Vector2 = point(cell)
			var dir: Vector2 = last.direction_to(next)
			# Дальше своих шагов — рывок за силы (#585, #640).
			var tint: Color = RED if move.risks.values().has(cell) else (GOLD if own >= 0 else JADE)
			canvas.draw_line(last + dir * 9, next - dir * 5, INK, 5.0 * scale, true)
			canvas.draw_dashed_line(last + dir * 9, next - dir * 5, tint, 2.6 * scale, 7.0 * scale, true, true)
			canvas.draw_circle(next, 6.0 * scale, INK, true, -1, true)
			canvas.draw_circle(next, 3.5 * scale, tint, true, -1, true)
			last = next
		var end: Vector2i = move.steps.back()
		var facing: Vector2 = last.direction_to(point(end + WorldState.DIRS[move.heading]))
		var tint: Color = RED if move.oil else (JADE if move.dashes else GOLD)
		canvas.draw_arc(last, 16 * scale, 0, TAU, 40, INK, 5 * scale, true)
		canvas.draw_arc(last, 16 * scale, 0, TAU, 40, tint, 2 * scale, true)
		_arrow(last, facing, tint)
		# Что ждёт на этой клетке — знаком над ней, слова — по Alt (#548).
		var signs: Array[Array] = []
		if move.dashes:
			signs.append(["breath", RED if int(move.force) >= CombatForce.left(WorldState.combat) else GOLD])
		if CombatCells.leaves_field(end):
			signs.append(["exit", RED])
		if move.oil:
			signs.append(["oil", RED])
		elif move.hide:
			signs.append(["hide", JADE])
		elif move.cover:
			signs.append(["shield", JADE])
		if move.embers:
			signs.append(["flame", RED])
		if knives.x >= 0:
			signs.append(["take", JADE])
		var over: Vector2 = last + Vector2(-21.0 * (signs.size() - 1), -74) * scale
		for mark: Array in signs:
			UiSigns.stamp(canvas, mark[0], over, 26 * scale, mark[1])
			over.x += 42 * scale
		for source: Vector2i in move.blocked:
			var dir: Vector2 = last.direction_to(point(source))
			var at: Vector2 = last + dir * 39 * scale
			var start: Vector2 = point(source) - dir * 24 * scale
			canvas.draw_dashed_line(at, start, INK, 4 * scale, 8.0, true, true)
			canvas.draw_dashed_line(at, start, JADE, 2 * scale, 8.0, true, true)
			_shield(at, 10 * scale, true)
		for source: Vector2i in move.risks:
			_warning(point(move.risks[source]), point(source))
	for source: Vector2i in cells.turn_risks:
		if move.is_empty() or move.risks.get(source) != me:
			_warning(point(me), point(source))


## Конец хода под курсором (#646): кто достанет Ноя на его клетке.
func paint_end(layer: Control, cam: Camera3D, threats: Array[Dictionary]) -> void:
	canvas = layer
	camera = cam
	scale = clampf(layer.get_viewport_rect().size.y / 930.0, 0.8, 1.35)
	for t: Dictionary in threats:
		_reach_line(point(t["from"]), point(CombatGrid.noah()), t)


## Чем кончится действие с предметом — знаком (#609).
const FIELD_SIGNS: Dictionary[String, String] = {
	"oil": "oil", "smoke": "cloud", "down": "fall", "embers": "flame", "": "night"}


## Над каждым предметом, с которым можно что-то сделать, — знак; под курсором — где сработает и путь к нему.
func _field(cells: CombatCells) -> void:
	for fa: Dictionary in cells.field:
		var hot: bool = cells.field_hover.get("object", "") == fa["object"]
		if hot:
			var stand: Vector2i = cells.field_stand
			if stand.x >= 0:
				var last: Vector2 = point(CombatGrid.noah())
				for cell: Vector2i in cells.routes.get(stand, []):
					var next: Vector2 = point(cell)
					canvas.draw_dashed_line(last, next, INK, 5.0 * scale, 7.0 * scale, true, true)
					canvas.draw_dashed_line(last, next, GOLD, 2.6 * scale, 7.0 * scale, true, true)
					last = next
			for cell: Vector2i in cells.field_cells:
				canvas.draw_arc(point(cell), 9.0 * scale, 0, TAU, 20, INK, 4.5 * scale, true)
				canvas.draw_arc(point(cell), 9.0 * scale, 0, TAU, 20, RED, 2.2 * scale, true)
		var over: Vector2 = camera.unproject_position(WorldView.cell_center(fa["cell"]) + Vector3.UP * 1.25)
		if over.y > canvas.get_viewport_rect().size.y - 130.0:
			continue  # под полосой Ноя предмета не видно
		UiSigns.stamp(canvas, FIELD_SIGNS[str(fa["area"])], over, (26.0 if hot else 19.0) * scale, JADE if hot or bool(fa["near"]) else GOLD)


## Враг достанет Ноя здесь: тонкая линия от него, у выстрела — пунктир. Предупреждение о верном
## ответном ударе (_warning) толще и со знаком. Хватит сил увернуться — линия золотая и знак уворота (#646).
func _reach_line(from: Vector2, to: Vector2, threat: Dictionary) -> void:
	var shot: bool = threat["shot"]
	var safe: bool = threat["answer"] == BattleReach.DODGE
	var dir: Vector2 = from.direction_to(to)
	var a: Vector2 = from + dir * 14 * scale
	var b: Vector2 = to - dir * 20 * scale
	if a.distance_to(b) < 6.0 or dir.dot(b - a) <= 0.0:
		return
	# Враг под нижней панелью или за краем: линию обрываем у края поля, поверх кнопок не чертим.
	var floor_y: float = canvas.get_viewport_rect().size.y - 118.0
	if a.y > floor_y and b.y < floor_y:
		a = b.lerp(a, (floor_y - b.y) / (a.y - b.y))
	var tint: Color = Color(GOLD if safe else RED, 0.8)
	canvas.draw_line(a, b, Color(INK, 0.55), 4.0 * scale, true)
	if shot:
		canvas.draw_dashed_line(a, b, tint, 1.8 * scale, 9.0 * scale, true, true)
	else:
		canvas.draw_line(a, b, tint, 1.8 * scale, true)
	var ortho: Vector2 = dir.orthogonal() * 5 * scale
	canvas.draw_colored_polygon(PackedVector2Array([b + dir * 7 * scale, b + ortho, b - ortho]), tint)
	if a.distance_to(b) > 60 * scale:
		UiSigns.stamp(canvas, "miss" if safe else ("shoot" if shot else "strike"), a.lerp(b, 0.42), 20 * scale, JADE if safe else RED)


## Куда Ной встанет, чтобы ударить этого врага (ПКМ).
func _approach(from: Vector2, plan: Dictionary) -> void:
	var path: Array[Vector2i] = plan["path"]
	if path.is_empty():
		return
	var last: Vector2 = from
	var tint: Color = JADE if plan["risks"].is_empty() else RED
	for cell: Vector2i in path:
		var next: Vector2 = point(cell)
		canvas.draw_dashed_line(last, next, INK, 4.5 * scale, 6.0 * scale, true, true)
		canvas.draw_dashed_line(last, next, tint, 2.0 * scale, 6.0 * scale, true, true)
		last = next
	canvas.draw_circle(last, 8 * scale, INK, true, -1, true)
	canvas.draw_arc(last, 8 * scale, 0, TAU, 28, tint, 2.2 * scale, true)
	for source: Vector2i in plan["risks"]:
		_warning(point(plan["risks"][source]), point(source))


func _arrow(p: Vector2, dir: Vector2, color: Color) -> void:
	var tip: Vector2 = p + dir * 34 * scale
	var ortho: Vector2 = dir.orthogonal() * 9 * scale
	var back: Vector2 = tip - dir * 10 * scale
	var pts: PackedVector2Array = PackedVector2Array([back - ortho, tip, back + ortho])
	canvas.draw_polyline(pts, INK, 8 * scale, true)
	canvas.draw_polyline(pts, color, 4 * scale, true)


func _warning(p: Vector2, enemy: Vector2) -> void:
	var pos: Vector2 = p.lerp(enemy, 0.46)
	var unit: float = 13 * scale
	var pts: PackedVector2Array = PackedVector2Array([pos + Vector2.UP * unit, pos + Vector2.RIGHT * unit,
			pos + Vector2.DOWN * unit, pos + Vector2.LEFT * unit, pos + Vector2.UP * unit])
	canvas.draw_line(p, enemy, Color("872925"), 5 * scale, true)
	canvas.draw_dashed_line(p, enemy, RED, 2.5 * scale, 5.0, true, true)
	canvas.draw_colored_polygon(pts, Color("651b13"))
	canvas.draw_polyline(pts, RED, 2.2 * scale, true)
	canvas.draw_line(pos - Vector2.DOWN * 6 * scale, pos + Vector2.DOWN * 2 * scale, GOLD, 3 * scale, true)
	canvas.draw_circle(pos + Vector2.DOWN * 6 * scale, 1.55 * scale, GOLD)


func _shield(p: Vector2, radius: float, strong: bool) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for local: Vector2 in [Vector2(0,-1), Vector2(.77,-.72), Vector2(.68,.38), Vector2(0,1),
			Vector2(-.68,.38), Vector2(-.77,-.72), Vector2(0,-1)]:
		points.append(p + local * radius)
	canvas.draw_colored_polygon(points, Color("17312b") if strong else Color("152b248c"))
	canvas.draw_polyline(points, JADE if strong else Color("c4f2d09e"), 1.7 * scale, true)
	canvas.draw_line(p - Vector2.DOWN * radius * .65, p + Vector2.DOWN * radius * .55, JADE, 1.3 * scale, true)
