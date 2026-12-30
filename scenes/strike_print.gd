extends Node2D
## Два узких блика на стальной кромке. Начало привязано к контакту клинка,
## а не к центру клетки. Слой остаётся под игровыми кнопками и надписями.
var _point: Vector3
var _from: Vector3
var _metal: bool
var _strength := 0.0


func begin(at: Vector3, origin: Vector3, metal: bool) -> void:
	_point = at
	_from = Vector3(origin.x, at.y, origin.z)
	_metal = metal


func clear() -> void:
	_strength = 0.0
	hide()


func advance(camera: Camera3D, strength: float) -> void:
	_strength = strength
	if not _metal or strength <= .001:
		clear()
		return
	position = camera.unproject_position(_point)
	var line := position - camera.unproject_position(_from)
	rotation = line.angle()
	var pixels := get_viewport_rect().size.y / camera.size
	scale = Vector2.ONE * pixels * (1.0 + .44 * (1.0 - smoothstep(68.,125.,pixels)))
	show()
	queue_redraw()


func _draw() -> void:
	if _strength <= 0.0:
		return
	var color := Color("ffe3a1")
	color.a = .88 * smoothstep(.23, .95, _strength)
	var dark := Color("340e09")
	dark.a = color.a * .92
	var travel := 1.0 - _strength
	var expansion := 1.0 - (1.0 - travel) * (1.0 - travel)
	var lengths := Vector2(.29,.16)
	for i: int in 2:
		var axis := Vector2.RIGHT.rotated(Vector2(-.94,1.15)[i])
		var nose := axis * (lengths[i] * (.45 + expansion))
		var tail := axis * (.025 + travel * lengths[i] * 1.25)
		var normal := axis.orthogonal() * (.005 + .009 * _strength)
		var at := tail.lerp(nose, .26)
		draw_colored_polygon(PackedVector2Array([tail,at-normal,nose,at+normal*1.3]), dark)
		draw_colored_polygon(PackedVector2Array([tail,at-normal*.67,nose,at+normal*.52]), color)
