extends GutTest

const Maps = preload("res://pigment81/maps.gd")

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func test_all_cast_profiles_have_full_resolution_ink() -> void:
	var supported := ["noah","agnes_2"]
	supported.append_array(preload("res://company/style.gd").rows.keys())
	supported.append_array(preload("res://four/style.gd").rows.keys())
	assert_eq(supported.size(), 19)
	assert_eq(Maps.cast.size(), supported.size())
	for key: String in supported:
		assert_true(Maps.cast.has(key), key)
		var ink := load("res://intaglio/" + key + ".res") as Texture2D
		assert_eq(ink.get_size(), Vector2(2048, 2048), key)
	for key: String in PersonFigure.table().values():
		assert_true(Maps.cast.has(key), key)
	for rule: Dictionary in PersonFigure.unit_rules():
		assert_true(Maps.cast.has(rule.model), rule.model)


func test_guarded_head_materials_use_the_shared_colour_path() -> void:
	for path: String in ["company/print","four/figure","agnes/dress"]:
		var shader := load("res://" + path + ".gdshader") as Shader
		assert_true(shader.code.contains("colour_scales(UV,raw,mid,broad)"), path)
		assert_true(shader.code.contains("head_tone(ALBEDO,rest_p,fit.y"), path)
		assert_false(shader.code.contains("texture(pigment,"), path)
		assert_true(shader.code.contains("if(compact_colour"), path)
	var hands := load("res://four/figure.gdshader") as Shader
	assert_true(hands.code.contains("compact_colour && !hands"))
