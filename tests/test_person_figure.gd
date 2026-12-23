extends GutTest
## Люди в лагере — модели вместо капсул и кости ткани (#286).

const GREY_NPCS: String = "res://data/grey/npcs.json"


func test_table_models_load_and_people_exist() -> void:
	var people: Dictionary = PersonFigure.table()
	assert_gt(people.size(), 0, "таблица data/figures.json не пуста")
	var npcs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GREY_NPCS))
	for d: Variant in (load("res://tools/each_arc.gd") as GDScript).call("drafts"):  # пробы (#566)
		npcs.merge(JSON.parse_string(FileAccess.get_file_as_string(str((d as Dictionary)["dir"]) + "npcs.json")))
	for code: String in people:
		assert_true(npcs.has(code), "%s есть среди людей арки" % code)
		var path: String = PersonFigure.model_path(code)
		assert_true(ResourceLoader.exists(path), path)
		var scene: PackedScene = load(path) as PackedScene
		assert_not_null(scene, path)
		if scene == null:
			continue
		var m: Node = scene.instantiate()
		assert_not_null(m.find_child("GeneralSkeleton", true, false), path + " GeneralSkeleton")
		m.free()
	assert_eq(PersonFigure.model_path("nobody"), "", "кого нет в таблице — капсула")


func test_field_equipment() -> void:
	var items: Dictionary = {"archer": "bow", "goblin_archer": "shortbow", "horst": "sword",
			"sivy": "heavy_axe", "beggar": "axe", "knight": "sword", "yon": "hunter"}
	for code: String in ["sivy", "horst", "matilda"]:
		assert_eq(PersonFigure.model_path(code), PersonFigure.path_of(code))
	for key: String in items:
		var node: Node3D = Node3D.new()
		add_child_autofree(node)
		var fig: PersonFigure = PersonFigure.new()
		assert_true(fig.build_model(node, key), key)
		var gear: PersonFigure.Gear = fig.skeleton.get_node("Equipment")
		assert_eq(gear.weapon, items[key], key)
		assert_eq(gear.offhand != null, key == "knight")
		assert_eq(gear.quiver != null, key.ends_with("archer"))


func test_fallen_faces_away_in_all_eight_directions_even_when_paused() -> void:
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.rotation_degrees = Vector3(-50, 45, 0)
	camera.make_current()
	for key: String in ["goblin", "goblin_archer", "knight"]:
		var node: Node3D = Node3D.new()
		add_child_autofree(node)
		var fig: PersonFigure = PersonFigure.new()
		assert_true(fig.build_model(node, key))
		fig.animate(0.0, true)
		var sk: Skeleton3D = fig.skeleton
		var head: int = sk.find_bone("Head")
		var fall: PersonFigure.FallPose = sk.get_node("FallPose")
		for i: int in 8:
			node.rotation.y = i * PI / 4.0
			fig._anim.seek(fig._anim.current_animation_length, true)
			fall._process_modification()
			var axes: Basis = sk.get_bone_global_pose(head).basis * sk.get_bone_global_rest(head).basis.inverse()
			var gaze: Vector3 = (sk.global_basis * axes.z).normalized()
			assert_lt(gaze.dot(camera.global_basis.z), 0.0, "%s, направление %d" % [key, i])
			assert_lt(gaze.y, 0.0)
			for joint: String in ["LeftLowerArm", "LeftHand", "RightLowerArm", "RightHand"]:
				assert_gt(sk.get_bone_global_pose(sk.find_bone(joint)).origin.y, 0.0)
			assert_lt(sk.get_bone_global_pose(sk.find_bone("LeftHand")).origin.y, 0.08)


func test_new_falls_face_down_and_side_hits_follow_opposite_directions() -> void:
	var node: Node3D = Node3D.new()
	add_child_autofree(node)
	var fig: PersonFigure = PersonFigure.new()
	assert_true(fig.build_model(node, "goblin"))
	var sk: Skeleton3D = fig.skeleton
	var head: int = sk.find_bone("Head")
	for weapon: String in ["knife", "arrow", "heavy"]:
		for side: int in 8:
			fig.freeze_fall({"impact":weapon, "impact_side":side})
			fig.fall._process_modification()
			var xf: Transform3D = sk.get_bone_global_pose(head)
			var gaze: Vector3 = (xf.basis * sk.get_bone_global_rest(head).basis.inverse()).z
			assert_lt(gaze.y, 0.0)
			assert_gt(xf.origin.y, 0.0)
			if side in [2, 6]:
				assert_gt(xf.origin.x * (1 if side == 2 else -1), 0.45)
			if side in [3, 4, 5]:
				assert_eq(fig.current_anim(), NoahFigure.ANIM_DEATH_FORWARD)


func test_anim_by_speed() -> void:
	assert_eq(PersonFigure.anim_for(0.0), NoahFigure.ANIM_IDLE)
	assert_eq(PersonFigure.anim_for(2.67), &"walk", "ходьба фигурки")
	assert_eq(PersonFigure.anim_for(5.33), &"run", "бег фигурки")


func _figure_with_cloth() -> Array:
	for code: String in PersonFigure.table():
		var node: Node3D = Node3D.new()
		add_child_autofree(node)
		var fig: PersonFigure = PersonFigure.new()
		if fig.build(node, code) and fig.cloth != null:
			return [node, fig]
	return []


func test_build_walk_and_dead() -> void:
	var got: Array = _figure_with_cloth()
	assert_false(got.is_empty(), "в таблице есть модель с костями ткани")
	if got.is_empty():
		return
	var node: Node3D = got[0]
	var fig: PersonFigure = got[1]
	assert_not_null(fig.glow, "материал подсветки")
	assert_eq(fig.current_anim(), NoahFigure.ANIM_IDLE)
	for i: int in range(30):
		node.position.z += 2.67 / 30.0
		fig.animate(1.0 / 30.0, false)
	assert_eq(fig.current_anim(), &"walk", "идёт — шаг")
	fig.animate(1.0 / 30.0, true)
	assert_eq(fig.current_anim(), NoahFigure.ANIM_DEATH_BACK, "убитый — смерть назад")


func test_cloth_follows_leg() -> void:
	var got: Array = _figure_with_cloth()
	if got.is_empty():
		fail_test("нет модели с костями ткани")
		return
	var fig: PersonFigure = got[1]
	var sk: Skeleton3D = fig.skeleton
	var hem: int = sk.find_bone("Hem.L")
	if hem < 0:
		pass_test("у первой модели с тканью нет подола — проверяется другой тест")
		return
	sk.reset_bone_poses()
	fig.cloth._process_modification_with_delta(0.0)
	var still: Quaternion = sk.get_bone_pose_rotation(hem)
	var leg: int = sk.find_bone("LeftUpperLeg")
	sk.set_bone_pose_rotation(leg, sk.get_bone_pose_rotation(leg) * Quaternion(Vector3.RIGHT, 0.8))
	fig.cloth._process_modification_with_delta(0.0)
	var moved: Quaternion = sk.get_bone_pose_rotation(hem)
	assert_gt(still.angle_to(moved), 0.1, "подол пошёл за ногой")


func test_unit_models_by_fields() -> void:
	# Правила data/figures.json → units: первое подходящее, чья модель есть в проекте (#292).
	assert_eq(PersonFigure.unit_model({"kind": "goblin", "ai": "ranged"}), "goblin_archer", "гоблин-стрелок")
	var melee: String = PersonFigure.unit_model({"kind": "goblin", "ai": "melee"})
	assert_eq(melee, "goblin", "рукопашник отличается от падальщика")
	assert_eq(PersonFigure.unit_model({"kind": "human", "armor": "plate"}), "knight", "латы — Латник")
	assert_eq(PersonFigure.unit_model({"kind": "human", "armor": "light", "weapon": "heavy"}), "spearman",
			"лёгкая броня — Копейщик")
	assert_eq(PersonFigure.unit_model({"kind": "human"}), "beggar", "без брони — Оборванец")
	var shooter: String = PersonFigure.unit_model({"kind": "human", "ai": "ranged", "armor": "light"})
	assert_eq(shooter, "archer", "дальний бой — лучник")
	assert_eq(PersonFigure.unit_model({"kind": "wolf"}), "", "вид без правила — капсула")


func test_unit_rule_models_are_known() -> void:
	# Опечатка в папке модели молча оставила бы капсулу: каждая модель правил — в каталоге моделей.
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/models.json"))
	var known: Dictionary = {}
	for entry: Dictionary in catalog:
		known[str(entry["file"]).get_base_dir().get_file()] = true
		known[str(entry["file"]).get_file().trim_suffix("_unrigged.glb")] = true
	for rule: Dictionary in PersonFigure.unit_rules():
		assert_true(known.has(str(rule["model"])), "модель %s есть в models.json" % rule["model"])


func test_figure_mark_beats_rules() -> void:
	# Пометка в данных боя главнее правил (#295): вожак — тот же гоблин, но своя модель.
	var goblin: Dictionary = {"kind": "goblin", "ai": "melee"}
	assert_eq(PersonFigure.unit_model(goblin, {"figure": "goblin_chief"}), "goblin_chief", "помечен — вожак")
	assert_ne(PersonFigure.unit_model(goblin), "goblin_chief", "без пометки — по правилам")
	assert_eq(PersonFigure.unit_model(goblin, {"figure": "no_such_model"}), PersonFigure.unit_model(goblin),
			"нет такой модели — по правилам")


func test_combat_figure_marks_are_known_models() -> void:
	# Опечатка в пометке молча оставила бы модель по правилам: в файлах боёв обеих арок только модели каталога.
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/models.json"))
	var known: Dictionary = {}
	for entry: Dictionary in catalog:
		known[str(entry["file"]).get_base_dir().get_file()] = true
		known[str(entry["file"]).get_file().trim_suffix("_unrigged.glb")] = true
	for dir: String in ["res://data/grey/combats/", "res://data/arc1/combats/"]:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".json"):
				continue
			var cd: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + f))
			if not cd is Dictionary:
				continue
			for u: Variant in (cd as Dictionary).get("units", []):
				if u is Dictionary and (u as Dictionary).has("figure"):
					assert_true(known.has(str(u["figure"])), "%s%s: figure «%s» — модель из models.json" % [dir, f, u["figure"]])
	pass_test("пометки проверены")


func test_definition_lookup() -> void:
	TestKit.reset()
	for cid: String in Combat.combats:
		for u: Dictionary in Combat.combats[cid]["units"]:
			assert_eq(str(PersonFigure.unit_definition(cid, str(u["id"]))["id"]), str(u["id"]))
			return
	pass_test("в арке нет боёв")
