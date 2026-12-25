extends GutTest
const Needle = preload("res://sable/needle.gd")
const Wear = preload("res://field/wear.gd")
const Wash = preload("res://wash/effects.gd")
const Strike = preload("res://impact/strike.gd")


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func _actor() -> Node3D:
	var model := Node3D.new()
	add_child_autofree(model)
	var rig := Skeleton3D.new()
	rig.name = "GeneralSkeleton"
	model.add_child(rig)
	rig.add_bone("Chest")
	rig.set_bone_pose_position(0, Vector3.RIGHT)
	var part := MeshInstance3D.new()
	part.name = "Cloth"
	part.set_meta(&"etched", true)
	part.skin = Skin.new()
	part.skin.add_named_bind("Chest", Transform3D.IDENTITY)
	rig.add_child(part)
	var original := ArrayMesh.new()
	var attrs := []
	attrs.resize(Mesh.ARRAY_MAX)
	attrs[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.UP])
	attrs[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1., 0., 0., 0.])
	attrs[Mesh.ARRAY_BONES] = PackedInt32Array([0, 0, 0, 0])
	Needle.prepare(original, attrs)
	part.set_meta(&"folio_source", original)
	part.mesh = ArrayMesh.new()
	Wear.attach(model, ShaderMaterial.new(), Vector3.ZERO, Vector3.UP)
	return model


func test_pin_uses_bind_coordinates_after_changing_detail() -> void:
	var model := _actor()
	var part := model.get_node("GeneralSkeleton/Cloth") as MeshInstance3D
	var at := Vector3(1., 1., 0.)
	for mesh: Mesh in [part.mesh, ArrayMesh.new(), part.get_meta(&"folio_source")]:
		part.mesh = mesh
		var pin := Needle.pin(model, at)
		assert_eq(pin.get("rest"), Vector3.UP)
		assert_eq(pin.get("world"), at)
		assert_eq(pin.get("gap"), 0.)
	part.remove_meta(&"folio_source")
	assert_eq(Needle.pin(model, at).get("world"), at)


func test_contact_on_printed_cast_and_both_game_detail_levels() -> void:
	const Plate = preload("res://mezzotint/proof.gd")
	const Budget = preload("res://lean80/budget.gd")
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.rotation_degrees = Vector3(-50, 45, 0)
	add_child_autofree(lens)
	assert_eq(Plate.Belt.measures.size(), 19)
	for key: String in Plate.Belt.measures:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, key, 0, true), key)
		if key == "noah":
			assert_true(preload("res://intaglio/style.gd").hero(fig.model), key)
		else:
			assert_true(preload("res://field/pool.gd").prepare(fig, key, true), key)
		Plate.enable(fig.model, key, sun)
		var body := preload("res://auto84/layout.gd").body(fig.model)
		assert_true(preload("res://engraving/editions.gd").apply_to(body, 1), key)
		var chest := fig.skeleton.find_bone("Chest")
		var at := fig.skeleton.to_global(fig.skeleton.get_bone_global_pose(chest).origin)
		var near := Needle.pin(fig.model, at)
		assert_lt(float(near.get("gap", INF)), .32, key)
		if key in Budget.KEYS:
			var lod := Budget.new()
			lens.size = 7.
			lod.setup(fig.model, body, key, null, lens)
			if lod.get_parent() == null:
				lod.free()
				fail_test("Нет сетки для смены детализации " + key)
			else:
				for size: float in [7., 13.]:
					lens.size = size
					lod.rescale()
					assert_eq(lod.level, 0 if size == 7. else 1, key)
					assert_eq_deep(Needle.pin(fig.model, at), near)
		actor.free()


func test_three_cuts_at_most_then_healing_cleans_boots_and_cloth() -> void:
	var model := _actor()
	var before := WorldState.fingerprint()
	Wear.sync(model, 1)
	Needle.stitch(weakref(model), Vector3.ZERO, "knife", "far")
	assert_false(model.has_meta(Needle.CUTS))
	for i: int in 4:
		Needle.stitch(weakref(model), Vector3(1., 1., 0.), "knife", str(i))
	assert_eq(model.get_meta(Needle.CUTS, []).size(), 3)
	assert_eq(model.get_meta(&"sable_blood", 0), 3)
	Wear.sync(model, 0)
	assert_eq(model.get_meta(Needle.CUTS, []).size(), 0)
	assert_false(model.has_meta(&"sable_blood"))
	assert_eq(WorldState.fingerprint(), before)


func test_prints_dry_on_steps_and_wash_off_in_water() -> void:
	var model := _actor()
	model.set_meta(&"sable_blood", 3)
	assert_eq(Wash.blood_step(model, false, false), 0)
	for left: int in [3, 2, 1, 0]:
		assert_eq(Wash.blood_step(model, false, true), left)
	assert_lt(Wash.SOLES[0].a, Wash.SOLES[1].a)
	assert_lt(Wash.SOLES[1].a, Wash.SOLES[2].a)
	model.set_meta(&"sable_blood", 3)
	assert_eq(Wash.blood_step(model, true, true), 0)
	assert_eq(Wash.blood_step(model, false, true), 0)


func test_three_flash_colours_and_repeat_without_stacking() -> void:
	var model := _actor()
	for kind: String in ["pin", "miss", "push"]:
		Strike.Flash.hit(model, kind)
	assert_false(model.has_node("InkContact"))
	for kind: String in ["armor", "blunt", "blood"]:
		Strike.Flash.hit(model, kind)
		var flash := model.get_node("InkContact") as Strike.Flash
		assert_eq(flash.paint, Strike.Flash.PAINT[kind])
		assert_eq(flash.meshes.size(), 1)
		assert_true(flash.is_processing())
	assert_eq(model.get_child_count(), 2)
	var final := model.get_node("InkContact") as Strike.Flash
	final._process(.15)
	assert_false(final.is_processing())
	assert_true(final.meshes.is_empty())


func test_close_group_and_return_to_duel() -> void:
	var formation := preload("res://watch/formation.gd").new()
	var a := _actor()
	var b := _actor()
	var c := _actor()
	c.position.x = 3.
	formation.sync([a, b, c])
	assert_eq(a.get_meta(&"watch_density"), 0.)
	c.position.x = 1.
	for i: int in 4: formation.sync([a, b, c])
	assert_eq(a.get_meta(&"watch_density"), 1.)
	for i: int in 4: formation.sync([a, b])
	assert_eq(a.get_meta(&"watch_density"), 0.)
	assert_eq(c.get_meta(&"watch_density"), 0.)


func test_five_drawings_and_no_mark_after_180_ms() -> void:
	for kind: String in ["blood", "armor", "blunt"]:
		var mark := Strike.Notch.new()
		add_child_autofree(mark)
		mark.prepare(kind)
		for i: int in 5:
			mark._process(0. if i == 0 else Strike.Notch.LENGTHS[i - 1] - mark.age)
			assert_eq(mark.shown, i)
			assert_gt(mark.mesh.get_surface_count(), 0)
		mark._process(.046)
		assert_false(mark.visible)
		assert_true(mark.is_queued_for_deletion())
