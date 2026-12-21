extends GutTest

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func test_noah_keeps_print_and_both_lighting_modes() -> void:
	var hero := load("res://intaglio/hero.gdshader") as Shader
	assert_not_null(hero)
	assert_true(hero.code.contains("rest_p.y-fit.y"))
	assert_true(hero.code.contains("smoothstep(.06,.68,locks)"))
	assert_true(hero.code.contains("seam_ink(UV)"))
	assert_true(hero.code.contains("carve_detail("))
	assert_eq(hero.code.count("SPECULAR_LIGHT+=crown_reflection*"), 2)
	for path: String in ["company/print", "four/figure"]:
		var other := load("res://" + path + ".gdshader") as Shader
		assert_false(other.code.contains("crown_reflection"))
