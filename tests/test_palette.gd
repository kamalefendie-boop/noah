extends GutTest

const Plate = preload("res://mezzotint/proof.gd")
const Pool = preload("res://field/pool.gd")
const Print = preload("res://intaglio/style.gd")

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func test_all_models_retain_source_colour_and_a_separate_ink_mask() -> void:
	TestKit.reset()
	var count := 0
	for key: String in Plate.Belt.measures:
		var actor := Node3D.new()
		add_child(actor)
		var fig := PersonFigure.new()
		assert_true(fig.build_model(actor, key, 0, true), key)
		var body: MeshInstance3D
		for part: MeshInstance3D in fig.model.find_children("*", "MeshInstance3D", true, false):
			if part.skin != null and part.mesh != null:
				body = part
				break
		var base := body.get_active_material(0) as BaseMaterial3D
		var atlas := base.albedo_texture
		var press: Texture2D = load("res://intaglio/" + key + ".res")
		assert_ne(atlas, press, key)
		assert_true(Print.hero(fig.model) if key == "noah" else Pool.prepare(fig, key, true), key)
		var material := body.get_active_material(0) as ShaderMaterial
		var dye: Texture2D = material.get_shader_parameter("pigment")
		assert_not_null(dye, key)
		assert_ne(dye, press, key)
		assert_same(material.get_shader_parameter("engraving_mask"), press, key)
		assert_eq(press.resource_name,"seam_r8",key)
		assert_true(material.get_shader_parameter("single_channel_ink"),key)
		if DisplayServer.get_name()!="headless":
			assert_eq(press.get_image().get_format(), Image.FORMAT_R8,key)
		var original:=preload("res://pace/render.gd").diffuse(atlas)
		assert_same(dye, original, key)
		assert_eq(dye.resource_name, atlas.resource_name, key)
		assert_true(material.shader.code.contains("seam_ink(UV)"), key)
		assert_true(material.shader.code.contains("carve_detail("), key)
		assert_false(material.shader.code.contains("COLOR.rgb"), key)
		assert_false(material.shader.code.contains("shadow_ink("), key)
		assert_gt(float(material.get_shader_parameter("engraved")), 0., key)
		var hand := body.get_active_material(1)
		if hand is ShaderMaterial:
			var hand_map: Texture2D = hand.get_shader_parameter("pigment")
			assert_not_null(hand_map, key)
			assert_ne(hand_map, press, key)
			assert_false(hand.shader.code.contains("shadow_ink("), key)
		print("PALETTE ", key, " ", dye.get_size(), " ", press.resource_path)
		count += 1
		actor.free()
	assert_eq(count, 19)

func test_ink_uses_alpha_without_a_grid() -> void:
	TestKit.reset()
	var plate := FileAccess.get_file_as_string("res://mezzotint/plate.gdshaderinc")
	var detail := FileAccess.get_file_as_string("res://engraving/detail.gdshaderinc")
	assert_false(plate.contains("incise("))
	assert_false(plate.contains("crosscut"))
	assert_true(detail.contains("single_channel_ink ? coverage.r : coverage.a"))
	assert_false(detail.contains("texture(engraving_mask,uv,.38).rgb"))
	assert_true(detail.contains("crease"))
	assert_true(detail.contains("seam"))
