extends GutTest

const Plate = preload("res://mezzotint/proof.gd")
const Pool = preload("res://field/pool.gd")
const Print = preload("res://intaglio/style.gd")

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func test_ink_layers_use_light_on_every_model() -> void:
	TestKit.reset()
	var sun := DirectionalLight3D.new()
	add_child_autofree(sun)
	sun.rotation_degrees = Vector3(-50., -33., 0.)
	var lamp := OmniLight3D.new()
	add_child_autofree(lamp)
	lamp.position = Vector3(1., .85, -2.)
	var seen := {}
	for key: String in Plate.Belt.measures:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, key, 0, true), key)
		assert_true(Print.hero(fig.model) if key == "noah" else Pool.prepare(fig, key, true), key)
		Plate.enable(fig.model, key, sun)
		var layer: Plate = fig.model.get_node("FootContact")
		var body: MeshInstance3D
		for part: MeshInstance3D in layer.parts:
			if part.has_meta(&"etched"):
				body = part
				break
		assert_not_null(body, key)
		var material: ShaderMaterial = body.get_active_material(0)
		seen[material.shader.resource_path] = true
		assert_true(material.shader.code.contains("engraving/detail.gdshaderinc"), key)
		assert_true(material.shader.code.contains("carve_detail("), key)
		var line := material.next_pass as ShaderMaterial
		assert_not_null(line, key)
		if line != null:
			assert_same(line.shader, preload("res://engraving/line.gdshader"), key)
			assert_true(line.shader.code.contains("plate_key"), key)
		var axis := sun.global_basis.z.normalized()
		assert_eq(layer.last_key, Vector4(axis.x, axis.y, axis.z, 0.), key)
		layer.set_mode(2, true, lamp)
		assert_eq(layer.last_key, Vector4(1., .85, -2., 1.), key)
		layer.set_mode(2, true, sun)
		assert_eq(layer.last_key, Vector4(axis.x, axis.y, axis.z, 0.), key)
		actor.free()
	assert_eq(seen.size(), 4)
	assert_eq(Plate.Belt.measures.size(), 19)
