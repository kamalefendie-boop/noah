extends GutTest
## Смерть глазами Ноя: Ной видит своё тело (#596) — ноги и руку в падении, себя до ступней с земли.
## Голова в кадр не попадает; главный вид и модель после показа остаются прежними.

const Look = preload("res://scenes/own_body.gd")


## Половина поля зрения камеры глаз (DeathShow.EYE_FOV — 75°).
const HALF_VIEW: float = 37.5


func _figure() -> NoahFigure:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	await get_tree().process_frame
	return view.figure


func _body(sk: Skeleton3D) -> MeshInstance3D:
	for n: Node in sk.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = n
		if m.skin != null and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			return m
	return null


func before_each() -> void:
	TestKit.reset()


func test_head_is_cut_only_for_the_eyes_and_comes_back() -> void:
	var f: NoahFigure = await _figure()
	var sk: Skeleton3D = f.get("_noah_skeleton")
	if sk == null:
		pass_test("модели нет — капсула")
		return
	var body: MeshInstance3D = _body(sk)
	var layers: int = body.layers
	var full: int = (body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var look: OwnBody = Look.new()
	var began: int = Time.get_ticks_msec()
	look.show(sk)
	gut.p("копия без головы: %d мс" % (Time.get_ticks_msec() - began))
	assert_eq(body.layers, 1 << (WorldView.DARK_LAYER - 1), "камера глаз прежнюю модель не видит")
	var copies: Array = look.get("_copies")
	assert_eq(copies[0].name, &"OwnBody")
	assert_true(copies.slice(1).all(func(c: MeshInstance3D) -> bool: return c.layers == 1 << (LastSight.EYE_LAYER - 1) and c.skin == null), "вещи на теле — теми же красками")
	var bare: MeshInstance3D = copies[0]
	var left: int = (bare.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	assert_between(left, int(full * 0.3), full - 300, "без головы, но с телом")
	assert_eq(bare.layers, 1 << (LastSight.EYE_LAYER - 1), "копию видит только камера глаз")
	look.show(sk)
	assert_eq((look.get("_copies") as Array).size(), copies.size(), "второй раз не копирует")
	look.clear()
	assert_eq(body.layers, layers)


## Второе падение может начаться до конца кадра, пока движок ещё хранит первую копию.
func test_restarting_in_one_frame_only_copies_original_body_and_gear() -> void:
	var node := Node3D.new()
	add_child_autofree(node)
	var f := NoahFigure.new()
	f.build(node, StandardMaterial3D.new(), StandardMaterial3D.new())
	var sk: Skeleton3D = f._noah_skeleton
	assert_not_null(sk)
	if sk == null:
		return
	var own: OwnBody = f._own_body
	var body: MeshInstance3D = _body(sk)
	var original_layers: int = body.layers
	f.play_noah_death(true)
	var retired: Array[MeshInstance3D] = own._copies.duplicate()
	var hand: LastSightHand = own._hand
	assert_gt(retired.size(), 0)
	f.restart_memory()
	assert_false(hand.active)
	assert_eq(body.layers, original_layers)
	for copy: MeshInstance3D in retired:
		assert_true(copy.is_queued_for_deletion())
		assert_false(copy.is_visible_in_tree())
		for i: int in copy.get_surface_override_material_count():
			assert_null(copy.get_surface_override_material(i))
	f.play_noah_death(false)
	assert_eq(own._copies.size(), retired.size())
	for copy: MeshInstance3D in own._copies:
		assert_false(copy.is_queued_for_deletion())
		assert_false(copy.get_parent().is_queued_for_deletion())
		assert_eq(copy.layers, 1 << (LastSight.EYE_LAYER - 1))
		assert_true(copy.get_surface_override_material(0) is ShaderMaterial)


## Точка кости после всех поправок позы: поза скелета вне обработки их не знает.
func _track(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var place: BoneAttachment3D = BoneAttachment3D.new()
	place.bone_name = bone
	sk.add_child(place)
	return place


func _at(f: NoahFigure, t: float) -> void:
	(f.get("_noah_anim") as AnimationPlayer).seek(t, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _off(eye: Transform3D, to: Vector3) -> float:
	return rad_to_deg((-eye.basis.z).angle_to(to - eye.origin))


## Насколько точка внутри широкого кадра: меньше 1 — видна (квадрат камеры глаз режется до 16:9), сзади — INF.
func _in_frame(eye: Transform3D, p: Vector3) -> float:
	var at: Vector3 = eye.orthonormalized().affine_inverse() * p
	if at.z >= 0.0:
		return INF
	var half: float = tan(deg_to_rad(HALF_VIEW))
	return maxf(absf(at.x / at.z) / half, absf(at.y / at.z) / (half * 9.0 / 16.0))


func test_falling_back_he_sees_himself_and_the_killer() -> void:
	var f: NoahFigure = await _figure()
	if f.get("_noah_anim") == null:
		pass_test("модели нет — капсула")
		return
	f.play_noah_death(true)
	await _at(f, 2.0)
	var own: OwnBody = f.get("_own_body")
	var limbs: Dictionary = own.get("_limbs")
	var eye: Node3D = Node3D.new()
	add_child_autofree(eye)
	eye.global_position = (limbs["Head"] as Node3D).global_position + Vector3.UP * 0.1
	# Убийца стоит у ног упавшего.
	var toes: Vector3 = (limbs["LeftFoot"] as Node3D).global_position
	var killer: Vector3 = toes + (toes - (limbs["Head"] as Node3D).global_position) * Vector3(0.6, 0.0, 0.6) + Vector3.UP * 1.4
	var was: Transform3D = eye.global_transform
	own.look(eye, Look.FROM_KILLER, true, killer, 0.0, true)
	assert_eq(eye.global_transform, was, "пока смотрит на убийцу — не мешает")
	own.look(eye, 2.0, true, killer, 0.0, true)
	var foot: float = minf(_off(eye.global_transform, toes), _off(eye.global_transform, (limbs["RightFoot"] as Node3D).global_position))
	gut.p("до ступни: %.1f°" % foot)
	assert_lt(foot, HALF_VIEW, "видит себя: хотя бы одну ступню")
	assert_lt(_off(eye.global_transform, killer), 23.0, "и убийцу над собой, лицо не срезано краем")
	assert_gte(eye.global_position.y, Look.LOW - 0.001, "глаза не под землёй")


## Вперёд: глаза всё время на своём месте, взгляд — на землю, куда падает лицо, а лёжа — куда повёрнута
## голова: перед ней упавшая рука (#617).
func test_falling_forward_the_eyes_stay_in_the_head() -> void:
	var f: NoahFigure = await _figure()
	if f.get("_noah_anim") == null:
		pass_test("модели нет — капсула")
		return
	f.play_noah_death(false)
	var own: OwnBody = f.get("_own_body")
	var last: Basis = Basis.IDENTITY
	for i: int in 15:
		var t: float = 0.3 + 0.05 * float(i)
		await _at(f, t)
		var eye: Node3D = f.noah_eye_anchor()
		var from: Vector3 = eye.global_position
		f.look_at_own_body(eye, Vector3.INF, true)
		assert_true(eye.global_position.is_equal_approx(from), "%.2f с: место глаз не меняется" % t)
		var now: Basis = eye.global_basis.orthonormalized()
		assert_lt(-now.z.y, -0.3, "%.2f с: видит землю, а не даль" % t)
		if i > 0:
			assert_lt(rad_to_deg(last.get_rotation_quaternion().angle_to(now.get_rotation_quaternion())), 14.0, "%.2f с: без рывка" % t)
		last = now
	for t: float in [f.landing + 0.35, 2.0]:
		await _at(f, t)
		var eye: Node3D = f.noah_eye_anchor()
		var before: Transform3D = eye.global_transform
		f.look_at_own_body(eye, Vector3.INF, true)
		assert_true(eye.global_transform.is_equal_approx(before), "лёжа — только голова")
		assert_lt(_off(before, (own.get("_limbs")["LeftHand"] as Node3D).global_position), HALF_VIEW, "рука перед глазами")


## У копии тела нет головы: пустой ворот не должен попасть в кадр, иначе он читается как увечье (#617).
func test_the_empty_collar_stays_out_of_sight() -> void:
	for back: bool in [true, false]:
		var f: NoahFigure = await _figure()
		if f.get("_noah_anim") == null:
			pass_test("модели нет — капсула")
			return
		f.play_noah_death(back)
		var own: OwnBody = f.get("_own_body")
		var neck: BoneAttachment3D = _track(f.get("_noah_skeleton"), "Neck")
		for t: float in [0.6, 0.9, 1.5, 1.7, 1.9]:
			await _at(f, t)
			var eye: Node3D = f.noah_eye_anchor()
			own.set("_seen_t", -1.0)
			f.look_at_own_body(eye, Vector3.INF, true)
			assert_gt(_in_frame(eye.global_transform, neck.global_position), 1.25, "ворот вне кадра: назад %s, %.1f с" % [back, t])


func test_without_a_killer_the_look_comes_sooner() -> void:
	assert_eq(Look.weight(0.0, false), 0.0)
	assert_gt(Look.weight(0.5, false), 0.9)
	assert_eq(Look.weight(0.5, true), 0.0)
	assert_eq(Look.weight(1.0, true), 1.0)


## Нога рвётся — взгляд идёт за ней плавно (дрожь второго ролика, #617).
func test_the_look_follows_the_body_without_jerks() -> void:
	var f: NoahFigure = await _figure()
	if f.get("_noah_anim") == null:
		pass_test("модели нет — капсула")
		return
	f.play_noah_death(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var own: OwnBody = f.get("_own_body")
	var foot: Node3D = (own.get("_limbs") as Dictionary)["LeftFoot"]
	var eye: Node3D = Node3D.new()
	add_child_autofree(eye)
	var start: Vector3 = (own.get("_limbs")["Head"] as Node3D).global_position + Vector3.UP * 0.1
	var was: Basis = Basis.IDENTITY
	var home: Transform3D = foot.global_transform
	for i: int in 12:
		eye.global_transform = Transform3D(Basis.IDENTITY, start)
		foot.global_transform = home.translated(Vector3.UP * (0.06 if i % 2 == 0 else -0.06))
		own.look(eye, 0.6 + float(i) * 0.02, true, Vector3.INF, 0.0, true)
		if i > 0:
			assert_lt(rad_to_deg(was.get_rotation_quaternion().angle_to(eye.global_basis.get_rotation_quaternion())), 4.0, "кадр %d" % i)
		was = eye.global_basis


## Лужа ложится под рану, а не под ноги: место раны — над телом лежащего (#626).
func test_the_wound_is_in_the_middle_of_the_lying_body() -> void:
	for back: bool in [true, false]:
		var f: NoahFigure = await _figure()
		if f.get("_noah_anim") == null:
			pass_test("модели нет — капсула")
			return
		assert_false(f.wound().is_finite())
		f.play_noah_death(back)
		await _at(f, 2.0)
		var limbs: Dictionary = (f.get("_own_body") as OwnBody).get("_limbs")
		var flat: Vector3 = Vector3(1.0, 0.0, 1.0)
		var at: Vector3 = f.wound() * flat
		assert_lt(at.distance_to((limbs["Hips"] as Node3D).global_position * flat), 0.2, "у пояса")
		assert_gt(at.distance_to((limbs["LeftFoot"] as Node3D).global_position * flat), 0.35, "не под ногами")
