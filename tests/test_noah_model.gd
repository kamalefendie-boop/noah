extends GutTest
## Модель Ноя вместо капсулы (вид, не мир): импорт с ретаргетом на профиль гуманоида,
## общая библиотека анимаций, точка глаз на голове, выбор позы по состоянию мира.
## Картинку здесь не видно (рендер-заглушка) — проверки структурные.

const NOAH: String = NoahFigure.NOAH_MODEL
const LIB: String = NoahFigure.HUMANOID_ANIMS
## Кости профиля SkeletonProfileHumanoid, которые нужны всем анимациям.
const PROFILE_BONES: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm",
		"LeftHand", "RightUpperArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
		"RightUpperLeg", "RightFoot"]
const LOOPS: Array[StringName] = [&"idle", &"walk", &"run", &"sneak", &"carry"]
const DEATHS: Array[StringName] = [&"death_back", &"death_forward"]
const MIXAMO: Dictionary = {
	"idle": "breathing_idle", "walk": "unarmed_walk_forward", "run": "unarmed_run_forward",
	"sneak": "crouched_walking", "carry": "holding_walk",
	"death_back": "falling_back_death", "death_forward": "falling_forward_death",
}

var _view: WorldView


func before_each() -> void:
	TestKit.reset()


func _model() -> Node3D:
	var model: Node3D = (load(NOAH) as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	return model


func _skeleton(root: Node) -> Skeleton3D:
	return root.find_child("GeneralSkeleton", true, false) as Skeleton3D


func _bones_of(anim: Animation) -> Dictionary:
	var out: Dictionary = {}
	for t: int in range(anim.get_track_count()):
		var path: NodePath = anim.track_get_path(t)
		if path.get_subname_count() > 0:
			out[str(path.get_subname(0))] = true
	return out


func _with_view() -> WorldView:
	_view = WorldView.new()
	add_child_autofree(_view)
	return _view


func test_model_loads_with_profile_skeleton_and_head() -> void:
	var sk: Skeleton3D = _skeleton(_model())
	assert_not_null(sk, "скелет переименован в GeneralSkeleton (BoneMap, make_unique)")
	if sk == null:
		return
	for b: String in PROFILE_BONES:
		assert_gt(sk.find_bone(b), -1, "у модели кость профиля %s" % b)
	assert_eq(sk.find_bone("mixamorig_Head"), -1, "имена Mixamo заменены именами профиля")
	assert_gt(sk.get_bone_global_rest(sk.find_bone("Head")).origin.y, 1.1, "голова наверху, стопы на нуле")


func test_every_animation_is_retargeted_to_profile_and_has_tracks() -> void:
	var lib: AnimationLibrary = load(LIB) as AnimationLibrary
	assert_not_null(lib, "библиотека анимаций")
	var sk: Skeleton3D = _skeleton(_model())
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		assert_true(lib.has_animation(anim_name), "в библиотеке «%s»" % anim_name)
		if not lib.has_animation(anim_name):
			continue
		var anim: Animation = lib.get_animation(anim_name)
		assert_gt(anim.get_track_count(), 0, "у «%s» есть дорожки" % anim_name)
		var bones: Dictionary = _bones_of(anim)
		for b: String in PROFILE_BONES:
			assert_true(bones.has(b), "«%s» двигает кость профиля %s" % [anim_name, b])
		for b: String in bones:
			assert_gt(sk.find_bone(b), -1, "кость «%s» из «%s» есть у Ноя" % [b, anim_name])
		var path: String = str(anim.track_get_path(0))
		assert_true(path.begins_with("%GeneralSkeleton:"), "дорожки «%s» — на скелет профиля: %s" % [anim_name, path])
	for anim_name: StringName in LOOPS:
		assert_eq(lib.get_animation(anim_name).loop_mode, Animation.LOOP_LINEAR, "«%s» по кругу" % anim_name)
	for anim_name: StringName in DEATHS:
		assert_eq(lib.get_animation(anim_name).loop_mode, Animation.LOOP_NONE, "«%s» один раз" % anim_name)
		assert_gt(lib.get_animation(anim_name).length, 1.0, "«%s» — падение, не кадр" % anim_name)


func test_mixamo_sources_import_to_the_same_profile_skeleton() -> void:
	for anim_name: String in MIXAMO:
		var path: String = "res://assets/anim/mixamo/%s.fbx" % MIXAMO[anim_name]
		var src: Node = (load(path) as PackedScene).instantiate()
		var sk: Skeleton3D = _skeleton(src)
		assert_not_null(sk, "%s: скелет профиля" % path)
		if sk != null:
			assert_gt(sk.find_bone("Head"), -1, "%s: кость Head" % path)
			assert_gt(sk.find_bone("LeftHand"), -1, "%s: кость LeftHand" % path)
		src.free()


func test_view_uses_model_with_eye_anchor_on_the_head() -> void:
	var view: WorldView = _with_view()
	var model: Node3D = view.noah.get_node_or_null("Model") as Node3D
	assert_not_null(model, "вместо капсулы — модель")
	for ch: Node in view.noah.get_children():
		assert_false(ch is MeshInstance3D, "капсулы и «носа» нет: %s" % ch.name)
	var eye: Node3D = view.noah_eye_anchor()
	assert_not_null(eye, "точка глаз")
	if eye == null or model == null:
		return
	assert_eq(eye.name, &"EyeAnchor")
	var head: BoneAttachment3D = eye.get_parent() as BoneAttachment3D
	assert_not_null(head, "EyeAnchor — на BoneAttachment3D")
	assert_eq(head.bone_name, "Head")
	assert_true(model.is_ancestor_of(head), "кость головы — у модели Ноя")
	var noah_xf: Transform3D = view.noah.global_transform
	var local: Transform3D = noah_xf.affine_inverse() * eye.global_transform
	assert_almost_eq(local.origin.y, NoahFigure.NOAH_EYE_REST.y, 0.05, "на уровне глаз")
	assert_gt(local.origin.z, 0.15, "перед лицом (лицо — +Z узла noah, как «нос»)")
	assert_almost_eq(local.origin.x, 0.0, 0.05, "по середине лица")
	assert_almost_eq((-local.basis.z).dot(Vector3(0, 0, 1)), 1.0, 0.05, "−Z точки — туда, куда смотрит Ной")
	var player: AnimationPlayer = model.get_node("NoahAnim") as AnimationPlayer
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		assert_true(player.has_animation(anim_name), "Ною доступна «%s»" % anim_name)
	# Контур paper_post — по глубине и нормалям: материалы должны быть непрозрачными; тень — как у всех.
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	assert_gt(meshes.size(), 0, "меш Ноя")
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		assert_ne(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s отбрасывает тень" % mesh.name)
		for s: int in range(mesh.get_surface_override_material_count()):
			var mat: BaseMaterial3D = mesh.get_active_material(s) as BaseMaterial3D
			assert_not_null(mat, "%s: материал %d" % [mesh.name, s])
			if mat != null:
				assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED,
						"%s: непрозрачный — пишет глубину для контура" % mesh.name)


## Модель стоит как надо: стопы на нуле, рост около 1,5 м, лицом к +Z (носки впереди пяток, левая
## рука — на +X). Лишние кости авторигера (концевые …4, HeadTop_End, …Toe_End, neutral_bone) без
## пары в профиле — не мешают.
func test_model_stands_on_zero_faces_plus_z() -> void:
	var sk: Skeleton3D = _skeleton(_model())
	if sk == null:
		fail_test("нет скелета")
		return
	var top: int = sk.find_bone("mixamorig_HeadTop_End")
	var head_y: float = sk.get_bone_global_rest(sk.find_bone("Head")).origin.y
	if top >= 0:
		assert_almost_eq(sk.get_bone_global_rest(top).origin.y, 1.5, 0.1, "рост около 1,5 м")
	else:
		assert_between(head_y, 1.1, 1.45, "голова на высоте взрослого роста 1,5 м")
	for side: String in ["Left", "Right"]:
		var foot: Vector3 = sk.get_bone_global_rest(sk.find_bone(side + "Foot")).origin
		var toes: Vector3 = sk.get_bone_global_rest(sk.find_bone(side + "Toes")).origin
		assert_lt(foot.y, 0.2, "%s: стопа у земли" % side)
		assert_gt(toes.z, foot.z, "%s: носок впереди пятки — лицом к +Z" % side)
	assert_gt(sk.get_bone_global_rest(sk.find_bone("LeftUpperArm")).origin.x, 0.0, "левая рука — на +X")


## Пальцы модели срослись в кулак: Ною анимации пальцев не играются, кисть и остальное — да.
func test_noah_plays_no_finger_tracks() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	for anim_name: StringName in NoahFigure.NOAH_ANIMS:
		var bones: Dictionary = _bones_of(player.get_animation(anim_name))
		for b: String in bones:
			assert_false(NoahFigure.is_finger_bone(b), "«%s»: дорожка пальца %s" % [anim_name, b])
		assert_true(bones.has("LeftHand") and bones.has("Head"), "«%s»: кисть и голова двигаются" % anim_name)
	var lib: AnimationLibrary = load(LIB) as AnimationLibrary
	assert_true(_bones_of(lib.get_animation(&"run")).has("LeftIndexProximal"), "общая библиотека не тронута")


func test_face_looks_where_the_nose_looked() -> void:
	var view: WorldView = _with_view()
	WorldState.noah_dir = 0  # стоящий Ной повёрнут телом к взгляду (#367)
	view._facing = Vector3(1, 0, 0)
	view._update_noah()
	var eye: Node3D = view.noah_eye_anchor()
	var ahead: Vector3 = eye.global_position - view.noah.global_position
	assert_gt(ahead.x, 0.15, "лицо — по взгляду Ноя")
	assert_almost_eq(ahead.z, 0.0, 0.05)
	assert_almost_eq((-eye.global_transform.basis.z).dot(Vector3(1, 0, 0)), 1.0, 0.05, "взгляд вдоль _facing")


func test_state_to_animation() -> void:
	assert_eq(NoahFigure.noah_anim_for(false, "walk", false, false), &"idle", "стоит")
	assert_eq(NoahFigure.noah_anim_for(false, "run", true, true), &"idle", "стоит — что бы ни нёс")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", false, false), &"walk", "идёт")
	assert_eq(NoahFigure.noah_anim_for(true, "run", false, false), &"run", "бежит")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", true, false), &"sneak", "крадётся")
	assert_eq(NoahFigure.noah_anim_for(true, "run", true, false), &"sneak", "крадётся и бегом — крадком (8 шагов)")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", false, true), &"carry", "с ношей")
	assert_eq(NoahFigure.noah_anim_for(true, "run", false, true), &"carry", "с ношей бегом — с ношей (6 шагов)")
	assert_eq(NoahFigure.noah_anim_for(true, "walk", true, true), &"sneak", "крадётся с ношей — крадком")


func test_heavy_in_hands_is_read_from_items() -> void:
	WorldState.items["hands"] = ""
	assert_false(NoahFigure.noah_carries_heavy(), "пустые руки")
	WorldState.items["hands"] = "bucket"
	assert_true(NoahFigure.noah_carries_heavy(), "ведро — heavy")
	WorldState.items["hands"] = "tray"
	assert_false(NoahFigure.noah_carries_heavy(), "поднос — не heavy")


func test_view_follows_world_without_writing_it() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var before: String = WorldState.fingerprint()
	view._process(0.016)
	assert_eq(player.current_animation, "idle", "стоит — стойка")
	assert_eq(WorldState.fingerprint(), before, "вид в мир не пишет")
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.path = [Vector2i(cell.x + 1, cell.y)]
	WorldState.gait = "run"
	view._process(0.016)
	assert_eq(player.current_animation, "run", "бежит — бег")
	WorldState.sneak = true
	view._process(0.016)
	assert_eq(player.current_animation, "sneak", "крадётся — крадком")
	WorldState.sneak = false
	WorldState.items["hands"] = "bucket"
	view._process(0.016)
	assert_eq(player.current_animation, "carry", "с ношей")
	WorldState.items["hands"] = ""
	WorldState.path = []
	WorldState.gait = "walk"
	view._process(0.016)
	assert_eq(player.current_animation, "idle")


func test_walk_speed_matches_cells() -> void:
	# Скорость шага анимаций измерена по стопам; при скорости фигурки (клетка / шаги мира) коэффициент
	# не уходит в крайности — иначе ноги заметно скользят или мельтешат.
	var view: WorldView = _with_view()
	var cell_m: float = 1.0  # клетка 1×1 м (шапка world_view.gd)
	for anim_name: StringName in [&"walk", &"run", &"sneak", &"carry"]:
		var stride: float = view.figure._stride(anim_name)
		assert_gt(stride, 0.1, "«%s»: опорная стопа уходит назад" % anim_name)
		var steps: int = int(Grid.STEPS_PER_CELL[anim_name])
		var speed: float = cell_m * Clock.STEPS_PER_SECOND / float(steps)
		var k: float = speed / stride
		assert_between(k, 0.3, 4.0, "«%s»: %.2f м/с при шаге анимации %.2f м/с — ×%.2f" % [anim_name, speed, stride, k])
		gut.p("%s: фигурка %.2f м/с, анимация %.2f м/с → скорость ×%.2f" % [anim_name, speed, stride, k])


func test_death_plays_once_and_stops_gait() -> void:
	var view: WorldView = _with_view()
	var player: AnimationPlayer = view.noah.get_node("Model/NoahAnim") as AnimationPlayer
	var length: float = view.play_noah_death(true)
	assert_gt(length, 1.0, "падение назад")
	assert_eq(player.current_animation, "death_back")
	var cell: Vector2i = WorldState.noah_cell()
	WorldState.path = [Vector2i(cell.x + 1, cell.y)]
	view._process(0.016)
	assert_eq(player.current_animation, "death_back", "походка смерть не перебивает")
	assert_gt(view.play_noah_death(false), 1.0, "падение вперёд")
	assert_eq(player.current_animation, "death_forward")
