extends GutTest
## Крупный план из камеры глаз. На границе материалов обе стороны шва
## должны следовать одной кости, даже когда кисть сгибается.


func test_hands_join_forearms_and_have_independent_finger_weights() -> void:
	var scene: PackedScene = load(NoahFigure.NOAH_MODEL) as PackedScene
	var model: Node3D = scene.instantiate() as Node3D
	add_child_autofree(model)
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh: Mesh = body.mesh
	assert_eq(mesh.get_surface_count(), 2, "тело и новые кисти")
	if mesh.get_surface_count() != 2:
		return
	var joints: Dictionary = {}
	var fingers: Dictionary = {}
	var shared: Dictionary = {}
	var mismatches: int = 0
	for surface: int in 2:
		var data: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		var stride: int = bones.size() / points.size()
		for i: int in points.size():
			var pos: Vector3 = points[i]
			var bind: int = -1
			for k: int in range(i * stride, (i + 1) * stride):
				if weights[k] > 0.99:
					bind = bones[k]
				if surface == 1 and weights[k] > 0.5:
					fingers[body.skin.get_bind_name(bones[k])] = true
			if surface == 0:
				joints[pos] = bind
			elif joints.has(pos):
				if bind < 0 or bind != int(joints[pos]):
					mismatches += 1
				else:
					shared[body.skin.get_bind_name(bind)] = true
	assert_eq(mismatches, 0, "одинаковая привязка вершин на стыках")
	for side: String in ["Left", "Right"]:
		assert_true(shared.has(StringName(side + "LowerArm")), side + " — стык на предплечье")
		for digit: String in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			var tip: StringName = StringName(side + digit + "Distal")
			assert_true(fingers.has(tip), "свой вес у кончика пальца %s" % tip)


func test_woodcut_keeps_hand_texture_and_rest_coordinates() -> void:
	var model := (load(NoahFigure.NOAH_MODEL) as PackedScene).instantiate() as Node3D
	add_child_autofree(model)
	var body := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var original := body.get_active_material(1) as BaseMaterial3D
	assert_true(preload("res://intaglio/style.gd").hero(model))
	var skin := body.get_active_material(1) as ShaderMaterial
	assert_not_null(skin)
	if skin == null:
		return
	assert_true(skin.get_shader_parameter("hand_surface"))
	assert_same(skin.get_shader_parameter("pigment"), original.albedo_texture)
	assert_not_null(skin.next_pass)
	for i: int in 2:
		var surface := body.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var rest: PackedFloat32Array = surface[Mesh.ARRAY_CUSTOM1]
		assert_eq(rest.size(), points.size() * 3)
		assert_almost_eq(rest[0], points[0].x, .0001)
