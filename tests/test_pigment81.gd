extends GutTest

const Maps = preload("res://pigment81/maps.gd")
const Profile = preload("res://pigment81/profile.gd")

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func test_compact_is_scoped_to_camp_and_cast() -> void:
	assert_eq(Maps.users, 0)
	assert_false(Maps.active("noah"))
	var first := Profile.new()
	var second := Profile.new()
	add_child(first)
	add_child(second)
	assert_eq(Maps.users, 2)
	assert_false(Maps.active("agnes"))
	for key: String in ["noah","sivy","knight","goblin_archer"]:
		assert_true(Maps.cast.has(key))
	Maps.noah = PackedScene.new()
	first.free()
	assert_not_null(Maps.noah)
	second.free()
	assert_null(Maps.noah)
	assert_eq(Maps.users, 0)


func test_reduction_keeps_source_and_mipmaps() -> void:
	var image := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.25, 0.4, 0.1, 1.0))
	var src := ImageTexture.create_from_image(image)
	var small := Maps.reduce_map(src, 16)
	assert_eq(src.get_size(), Vector2(64, 32))
	assert_eq(small.get_size(), Vector2(16, 8))
	assert_true(small.get_image().has_mipmaps())
	assert_same(Maps.reduce_map(small, 16), small)
	assert_null(Maps.reduce_map(null, 16))


func test_sivy_mask_matches_generated_mip_chain() -> void:
	var mask := load("res://four/sivy_1.res") as Texture2D
	var stored := mask.get_image()
	var regenerated := mask.get_image()
	regenerated.clear_mipmaps()
	assert_eq(regenerated.generate_mipmaps(), OK)
	assert_eq(stored.get_size(), Vector2i(512, 512))
	assert_true(stored.get_data() == regenerated.get_data())


func test_default_shader_and_scene() -> void:
	assert_not_null(load("res://pigment81/live_camp.tscn"))
	for path: String in ["intaglio/hero", "four/figure", "company/print"]:
		var shader := load("res://" + path + ".gdshader") as Shader
		assert_not_null(shader)
		assert_true(shader.code.contains("colour_scales(UV,raw,mid,broad)"))
		assert_true(shader.code.contains("pigment81/swatch.gdshaderinc"))
