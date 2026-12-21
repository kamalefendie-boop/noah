extends GutTest
## Перекрытие считаем по показанным телам, независимо от логической клетки прохожего.

var _view: WorldView
var _camera: Camera3D
var _locator: NoahLocator
var _first: Node3D
var _second: Node3D
var _front: Vector3
var _prop: MeshInstance3D


func before_each() -> void:
	TestKit.reset()
	var window: SubViewport = SubViewport.new()
	window.size = Vector2i(1152, 648)
	window.own_world_3d = true
	add_child_autofree(window)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation_degrees = Vector3(-50.0, 45.0, 0.0)
	window.add_child(_camera)
	_camera.make_current()
	_view = WorldView.new()
	_prop = MeshInstance3D.new()
	_prop.mesh = BoxMesh.new()
	_prop.hide()
	_view.add_child(_prop)
	window.add_child(_view)
	_view.set_process(false)
	# Пустой участок вне декораций карты, только показ.
	_view.noah.position = Vector3(-5.0, 0.0, -5.0)
	_camera.position = _view.noah.position + _camera.global_basis.z * 20.0
	_front = _view.noah.position + Vector3(0.45, 0.0, 0.45)
	_first = _view._people["patrol_1"]["node"]
	_second = _view._people["yon"]["node"]
	_first.position = _front
	_second.position = _front
	_first.hide()
	_second.hide()
	_prop.position = _front + Vector3.UP * 0.5
	_locator = _view.get_node("NoahLocator") as NoahLocator


func test_world_view_installs_one_marker_without_changing_the_world() -> void:
	var markers: int = 0
	for child: Node in _view.get_children():
		if child is NoahLocator:
			markers += 1
	assert_eq(markers, 1)
	assert_not_null(_locator)
	var before: String = WorldState.fingerprint()
	var head: Dictionary = Head.to_dict()
	_first.show()
	_locator._process(0.2)
	assert_eq(_locator.self_modulate.a, 1.0)
	_first.hide()
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)
	assert_eq(WorldState.fingerprint(), before)
	assert_eq(Head.to_dict(), head)


func test_waking_reveals_noah_then_restores_the_prop() -> void:
	_camera.rotation_degrees = Vector3(-40.0, 45.0, 0.0)
	_prop.show()
	_prop.transparency = 0.15
	_view.waking = true
	_prop.position = _view.noah.position - Vector3(0.9, 0.0, 0.9)
	_locator._process(0.3)
	assert_almost_eq(_prop.transparency, 0.15, 0.001)
	_prop.position = _front + Vector3.UP * 0.5
	_locator._process(0.3)
	assert_almost_eq(_prop.transparency, 0.90, 0.001)
	assert_eq(_locator.xray.get_shader_parameter("strength"), 0.0)
	assert_eq(_locator.self_modulate.a, 0.0)
	_view.waking = false
	_locator._process(0.3)
	assert_almost_eq(_prop.transparency, 0.15, 0.001)
	assert_eq(_locator.xray.get_shader_parameter("strength"), 1.0)


func test_hidden_and_behind_do_not_give_a_hint() -> void:
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)
	_first.position = _view.noah.position - Vector3(0.65, 0.0, 0.65)
	_first.show()
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)
	_first.position = _front + _camera.global_basis.x * 1.5
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)


func test_crossing_and_short_gap_between_people() -> void:
	_first.show()
	_locator._process(0.03)
	assert_between(_locator.self_modulate.a, 0.01, 0.99)
	_locator._process(0.1)
	assert_eq(_locator.self_modulate.a, 1.0)
	_first.hide()
	_locator._process(0.05)
	assert_eq(_locator.self_modulate.a, 1.0)
	_second.show()
	_locator._process(0.1)
	assert_eq(_locator.self_modulate.a, 1.0)
	_second.hide()
	_locator._process(0.18)
	assert_between(_locator.self_modulate.a, 0.01, 0.99)
	_locator._process(0.2)
	assert_eq(_locator.self_modulate.a, 0.0)


func test_object_and_camera_layers() -> void:
	_prop.show()
	_prop.layers = 4
	_camera.cull_mask = 1
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)
	_camera.cull_mask = 5
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 1.0)
	_prop.hide()
	_view._target.position = _view.noah.position
	_view._target.show()
	_locator._process(0.5)
	assert_eq(_locator.self_modulate.a, 0.0)


func test_zoom_and_camera_shift_keep_the_mark_on_a_crossing() -> void:
	_first.show()
	for size: float in [7.0, 11.0, 13.0]:
		_camera.size = size
		_camera.h_offset = 1.5
		_camera.v_offset = -0.5
		assert_true(_locator._covered(_camera))
		_first.position += _camera.global_basis.x * 2.0
		assert_false(_locator._covered(_camera))
		_first.position = _front


func test_hide_and_death_clear_immediately() -> void:
	_first.show()
	_locator._process(0.2)
	assert_eq(_locator.self_modulate.a, 1.0)
	_view.hide()
	_locator._process(0.01)
	assert_eq(_locator.self_modulate.a, 0.0)
	_view.show()
	_locator._process(0.2)
	assert_eq(_locator.self_modulate.a, 1.0)
	_view.held = true
	_locator._process(0.01)
	assert_eq(_locator.self_modulate.a, 0.0)


func test_two_moving_people_and_interpolated_player() -> void:
	var start: Vector3 = _view.noah.position
	_first.show()
	_second.show()
	var opacity: Array[float] = []
	for frame: int in range(61):
		var progress: float = float(frame) / 60.0
		var offset: Vector3 = Vector3.RIGHT * progress
		_view.noah.position = start + offset
		_first.position = _front + offset + _camera.global_basis.x * (progress * 4.0 - 1.5)
		_second.position = _front + offset + _camera.global_basis.x * (progress * 4.0 - 2.28)
		_locator._process(1.0 / 60.0)
		opacity.append(_locator.self_modulate.a)
	assert_eq(opacity[0], 0.0)
	assert_eq(opacity.slice(22, 39).min(), 1.0, "Отметка не гаснет между прохожими")
	assert_eq(opacity[-1], 0.0)


func test_model_box_follows_pose() -> void:
	var fig: PersonFigure = _view._people["yon"]["figure"]
	if fig == null:
		pending("модели людей нет (LFS не скачан) — проверка на капсуле выше")
		return
	assert_eq((_view._people["yon"]["body"] as MeshInstance3D).layers, 0, "капсула — только цель наведения")
	_second.show()
	assert_true(_locator._covered(_camera), "закрывает модель, не невидимая капсула")
	var stand: AABB = NoahLocator.pose_box(fig.skeleton)
	assert_between(stand.size.y, 1.3, 2.1, "стоит — рамка в рост")
	assert_lt(maxf(stand.size.x, stand.size.z), 1.2, "не поза «T»")
	fig.animate(0.0, true)
	assert_lt(NoahLocator.pose_box(fig.skeleton).size.y, 0.9, "убитый лежит — рамка низкая")


func test_noah_wears_xray_and_it_sleeps_while_held() -> void:
	assert_false(_locator._dressed.is_empty(), "силуэт надет на сетки Ноя")
	for mi: MeshInstance3D in _locator._dressed:
		var mark: ShaderMaterial = mi.material_overlay as ShaderMaterial
		assert_not_null(mark)
		assert_eq(mark.next_pass, _locator.xray, "метка трафарета, за ней силуэт")
		assert_lt(mark.render_priority, _locator.xray.render_priority)
	_locator._process(0.1)
	assert_eq(float(_locator.xray.get_shader_parameter("strength")), 1.0)
	_view.held = true
	_locator._process(0.1)
	assert_eq(float(_locator.xray.get_shader_parameter("strength")), 0.0, "миг смерти и камера глаз — без силуэта")
	_view.held = false


func test_combat_prop_fades_on_hero_or_destination_and_restores() -> void:
	_prop.show()
	_prop.transparency = 0.11
	_locator._reveal(_camera, 0.3, true)
	assert_gt(_prop.transparency, 0.6)
	_view.cells.focus = Vector2i(6, 37)
	_prop.position = WorldView.cell_center(_view.cells.focus) + Vector3(0.45, 0.5, 0.45)
	_locator._reveal(_camera, 0.3, true)
	assert_gt(_prop.transparency, 0.6)
	_view.cells.focus = Vector2i(-1, -1)
	_locator._reveal(_camera, 0.3, true)
	assert_almost_eq(_prop.transparency, 0.11, 0.001)
