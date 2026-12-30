extends RefCounted
## Один набор рисунков для дыма в лагере и на поле. Лёгкий дым фонарей и костра остаётся прежним.
const PAINT := preload("res://wash/ink_cloud.gdshader")


static func effect(id: String, key: String) -> String:
	if id == "smoke_loop" and key.begins_with("smoke/"):
		return "billows"
	return id


## Баланс соседей показывает, где внутренняя часть клубов. Смотрим только на
## четыре ближайшие клетки, чтобы не тянуть дым ко второй, далёкой шашке.
static func inward(cell: Vector2i, cells: Array) -> Vector2:
	var pull := Vector2.ZERO
	for row: Array in cells:
		var d := Vector2i(int(row[0]), int(row[1])) - cell
		if d.length_squared() == 1:
			pull += Vector2(d)
	return pull


static func prepare(fx: Node3D, mat: ShaderMaterial, host: Node3D, battle: bool, wisp: bool) -> void:
	mat.render_priority = 8 if battle else (9 if wisp else 8)
	mat.set_shader_parameter("wisp", wisp)
	mat.set_shader_parameter("battle", battle)
	if not battle:
		return
	# Нижний слой остаётся у земли на каждой занятой клетке. Верхние два
	# собираются к середине облака. Саму область действия задаёт Combat.
	var layer := host.get_child_count()
	var cell := CombatGrid.pick(fx.global_position)
	var width := CombatGrid.size()
	var pull := inward(cell, WorldState.combat.get("smoke", []))
	var edge := pull.length_squared() * .5
	var grain := float(posmod(cell.x * 37 + cell.y * 83 + layer * 53, 101)) / 101.
	var angle := grain * TAU
	var scatter := Vector2(cos(angle), sin(angle))
	var offset := scatter * (.09 if layer == 2 else .16)
	var scale := .90 + .28 * grain - .15 * edge
	var density := .45 - .21 * edge
	var height := .24 + .15 * grain
	# Уводим верхние клубы с осей клеток. Радиус и угол у каждого свои,
	# чтобы боковые клубы не складывались в четыре прямые стенки.
	if edge > 0.:
		var turn := .32 * (layer - 1) + .33 * (grain - .5)
		var radius := 1.14 if layer == 1 else (.81 + .34 * grain)
		offset = pull - pull.normalized().rotated(turn) * radius + scatter * .105
	if layer == 1:
		# Рыхлый след вместо рисок по углам сетки.
		scale = .86 + .17 * grain
		density = .21 - .06 * edge
		height = .06
		fx.set_process(false)
	else:
		if layer == 3:
			scale *= .74
			density *= .62
			height += .37 + .47 * grain + .28 * (1. - edge)
	# Отдельные вихри поднимаются с разной скоростью, подхваченные одним ветром.
	var pos := CombatGrid.center(cell)
	fx.global_position = pos + Vector3(offset.x, height, offset.y) * width
	mat.set_shader_parameter("cell_size", width)
	mat.set_shader_parameter("swirl", Vector3(scale, angle, float(layer - 1) * .5))
	mat.set_shader_parameter("gather", (pull - offset) * .86)
	mat.set_shader_parameter("opacity", density)
	mat.set_shader_parameter("appear", 0.)
	var roll := fx.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	roll.tween_method(_paint_amount.bind(mat, &"appear"), 0., 1.,
			.32 + edge * .51 + .10 * grain + .13 * (layer - 1))
	if layer >= 2:
		# После удаления клетки короткий выдох остаётся только в показе.
		var point:=fx.global_position
		# Каждый слой хранит свою точку. bind() одного метода Godot считает повторным подключением.
		host.tree_exiting.connect(func()->void: _release(host, point, mat), CONNECT_ONE_SHOT)


static func _paint_amount(value: float, mat: ShaderMaterial, param: StringName) -> void:
	mat.set_shader_parameter(param, value)


static func _release(host: Node3D, at: Vector3, mat: ShaderMaterial) -> void:
	var stage := host.get_parent() as Node3D
	if stage == null or not stage.is_inside_tree() or not host.is_queued_for_deletion() or stage.is_queued_for_deletion():
		return
	_tail.call_deferred(stage, at, mat)


static func _tail(stage: Node3D, at: Vector3, mat: ShaderMaterial) -> void:
	if not is_instance_valid(stage) or not stage.is_inside_tree() or stage.is_queued_for_deletion():
		return
	var tail := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE
	tail.mesh = plane
	tail.material_override = mat
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.extra_cull_margin = 2.
	stage.add_child(tail)
	tail.global_position = at
	var fade := tail.create_tween()
	fade.tween_method(_paint_amount.bind(mat, &"break_up"), 0., 1., .74)
	fade.tween_callback(tail.queue_free)
