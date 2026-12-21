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
	return camera.unproject_position(WorldView.cell_center(cell) + Vector3.UP * 0.05)


func paint(layer: Control, cam: Camera3D, cells: CombatCells) -> void:
	canvas = layer
	camera = cam
	scale = clampf(layer.get_viewport_rect().size.y / 930.0, 0.8, 1.35)
	var me: Vector2i = WorldState.noah_cell()
	var move: Dictionary = cells.forecast
	for cell: Vector2i in cells.covers:
		if move.is_empty() or cell != move.steps.back():
			_shield(point(cell), 7.0 * scale, false)
	if not move.is_empty():
		var last: Vector2 = point(me)
		for cell: Vector2i in move.steps:
			var next: Vector2 = point(cell)
			var dir: Vector2 = last.direction_to(next)
			var tint: Color = RED if move.risks.values().has(cell) else GOLD
			canvas.draw_line(last + dir * 9, next - dir * 5, INK, 5.0 * scale, true)
			canvas.draw_dashed_line(last + dir * 9, next - dir * 5, tint, 2.6 * scale, 7.0 * scale, true, true)
			canvas.draw_circle(next, 6.0 * scale, INK, true, -1, true)
			canvas.draw_circle(next, 3.5 * scale, tint, true, -1, true)
			last = next
		var end: Vector2i = move.steps.back()
		var facing: Vector2 = last.direction_to(point(end + WorldState.DIRS[move.heading]))
		var tint: Color = RED if move.oil else GOLD
		canvas.draw_arc(last, 16 * scale, 0, TAU, 40, INK, 5 * scale, true)
		canvas.draw_arc(last, 16 * scale, 0, TAU, 40, tint, 2 * scale, true)
		_arrow(last, facing, tint)
		if move.hide:
			_shield(last, 11 * scale, true)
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
