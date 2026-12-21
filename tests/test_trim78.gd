extends GutTest

const Plate = preload("res://mezzotint/proof.gd")

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()

func test_inspection_is_paid_only_while_active() -> void:
	var actor := Node3D.new()
	add_child_autofree(actor)
	var person := PersonFigure.new()
	assert_true(person.build_model(actor, "knight", 0, true))
	var body: MeshInstance3D
	for part: MeshInstance3D in person.model.find_children("*", "MeshInstance3D", true, false):
		if part.skin != null:
			body = part
			break
	assert_not_null(body)
	assert_null(body.material_overlay)
	var prop := person.equipment.main.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var scars := StandardMaterial3D.new()
	prop.material_overlay = scars
	var view := WorldView.new()
	view._zones = Node3D.new()
	view.add_child(view._zones)
	view._zones.hide()
	view._people["actor"] = {"figure":person}
	view._glow.append(person.glow)
	view.inspect_all = true
	view._update_highlights()
	assert_same(body.material_overlay, person.glow)
	assert_true(person.glow.emission_enabled)
	assert_same(prop.material_overlay, scars)
	view.inspect_all = false
	view._update_highlights()
	assert_null(body.material_overlay)
	assert_same(prop.material_overlay, scars)
	view.free()

func test_contact_projection_releases_hidden_and_lifted_weapon() -> void:
	var shadow := Plate.new()
	add_child_autofree(shadow)
	shadow.mat = ShaderMaterial.new()
	shadow.mat.shader = preload("res://mezzotint/sole.gdshader")
	var handle := Node3D.new()
	add_child_autofree(handle)
	var steel := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(.04, .71, .04)
	steel.mesh = shape
	handle.add_child(steel)
	for i: int in 2:
		handle.show()
		handle.position = Vector3(.3, .36, .44)
		assert_true(shadow.project_item(handle, i, 0.))
		assert_true(shadow.contact_active[i])
		if i == 0:
			handle.position.y = 1.15
		else:
			handle.hide()
		assert_false(shadow.project_item(handle, i, 0.))
		assert_false(shadow.contact_active[i])
		assert_eq(shadow.mat.get_shader_parameter("weapon" if i == 0 else "shield"),Vector4.ZERO)
		assert_false(shadow.project_item(handle, i, 0.))
