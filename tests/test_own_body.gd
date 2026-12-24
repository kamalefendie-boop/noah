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
	assert_eq(copies.size(), 1)
	var bare: MeshInstance3D = copies[0]
	var left: int = (bare.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	assert_between(left, int(full * 0.3), full - 300, "без головы, но с телом")
	assert_eq(bare.layers, 1 << (LastSight.EYE_LAYER - 1), "копию видит только камера глаз")
	look.show(sk)
	assert_eq((look.get("_copies") as Array).size(), 1, "второй раз не копирует")
	look.clear()
	assert_eq(body.layers, layers)


func test_the_look_goes_to_the_own_body() -> void:
	for back: bool in [true, false]:
		var f: NoahFigure = await _figure()
		if f.get("_noah_anim") == null:
			pass_test("модели нет — капсула")
			return
		f.play_noah_death(back)
		(f.get("_noah_anim") as AnimationPlayer).seek(2.0, true)
		await get_tree().process_frame
		await get_tree().process_frame
		var own: OwnBody = f.get("_own_body")
		var limbs: Dictionary = own.get("_limbs")
		var eye: Node3D = Node3D.new()
		add_child_autofree(eye)
		eye.global_position = (limbs["Head"] as Node3D).global_position + Vector3.UP * 0.1
		# Убийца стоит у ног упавшего назад; ударили в спину — его не видно.
		var toes: Vector3 = (limbs["LeftFoot"] as Node3D).global_position
		var killer: Vector3 = Vector3.INF
		if back:
			killer = toes + (toes - (limbs["Head"] as Node3D).global_position) * Vector3(0.6, 0.0, 0.6) + Vector3.UP * 1.4
		var was: Transform3D = eye.global_transform
		own.look(eye, Look.FROM_KILLER if back else Look.FROM_START, back, killer, 0.0, true)
		assert_eq(eye.global_transform, was, "пока смотрит на убийцу — не мешает")
		own.look(eye, 2.0, back, killer, 0.0, true)
		var angle: float = 180.0
		for bone: String in (["LeftFoot", "RightFoot"] if back else ["LeftHand"]):
			var to: Vector3 = (limbs[bone] as Node3D).global_position
			angle = minf(angle, rad_to_deg((-eye.global_basis.z).angle_to(to - eye.global_position)))
		gut.p("до ступни или руки: %.1f°" % angle)
		assert_lt(angle, HALF_VIEW, "видит себя: хотя бы одну ступню или руку")
		if back:
			assert_lt(rad_to_deg((-eye.global_basis.z).angle_to(killer - eye.global_position)), 23.0, "и убийцу над собой, лицо не срезано краем")
		assert_gte(eye.global_position.y, Look.LOW - 0.001, "глаза не под землёй")


## У копии тела нет головы: пустой ворот не должен попасть в кадр, иначе он читается как увечье (#617).
func test_the_empty_collar_stays_out_of_sight() -> void:
	for back: bool in [true, false]:
		var f: NoahFigure = await _figure()
		if f.get("_noah_anim") == null:
			pass_test("модели нет — капсула")
			return
		f.play_noah_death(back)
		var own: OwnBody = f.get("_own_body")
		for t: float in [1.5, 1.7, 1.9]:
			(f.get("_noah_anim") as AnimationPlayer).seek(t, true)
			await get_tree().process_frame
			await get_tree().process_frame
			var head: Node3D = (own.get("_limbs") as Dictionary)["Head"]
			var sk: Skeleton3D = head.get_parent()
			var eye: Node3D = Node3D.new()
			add_child_autofree(eye)
			eye.global_position = head.global_position + Vector3.UP * 0.1
			own.set("_seen_t", -1.0)
			own.look(eye, t, back, Vector3.INF, 0.0, true)
			var collar: Vector3 = sk.to_global(sk.get_bone_global_pose(sk.find_bone("Neck")).origin)
			assert_gt(rad_to_deg((-eye.global_basis.z).angle_to(collar - eye.global_position)), HALF_VIEW + 8.0,
					"ворот вне кадра: назад %s, %.1f с" % [back, t])


func test_without_a_killer_the_look_comes_sooner() -> void:
	assert_eq(Look.weight(0.0, false), 0.0)
	assert_gt(Look.weight(0.5, false), 0.9)
	assert_eq(Look.weight(0.5, true), 0.0)
	assert_eq(Look.weight(1.0, true), 1.0)


## Рука рвётся — взгляд идёт за ней плавно (дрожь второго ролика, #617).
func test_the_look_follows_the_hand_without_jerks() -> void:
	var f: NoahFigure = await _figure()
	if f.get("_noah_anim") == null:
		pass_test("модели нет — капсула")
		return
	f.play_noah_death(false)
	await get_tree().process_frame
	await get_tree().process_frame
	var own: OwnBody = f.get("_own_body")
	var hand: Node3D = (own.get("_limbs") as Dictionary)["LeftHand"]
	var eye: Node3D = Node3D.new()
	add_child_autofree(eye)
	var start: Vector3 = (own.get("_limbs")["Head"] as Node3D).global_position + Vector3.UP * 0.1
	var was: Basis = Basis.IDENTITY
	var home: Transform3D = hand.global_transform
	for i: int in 12:
		eye.global_transform = Transform3D(Basis.IDENTITY, start)
		hand.global_transform = home.translated(Vector3.UP * (0.06 if i % 2 == 0 else -0.06))
		own.look(eye, 0.6 + float(i) * 0.02, false, Vector3.INF, 0.0, true)
		if i > 0:
			assert_lt(rad_to_deg(was.get_rotation_quaternion().angle_to(eye.global_basis.get_rotation_quaternion())), 4.0, "кадр %d" % i)
		was = eye.global_basis
