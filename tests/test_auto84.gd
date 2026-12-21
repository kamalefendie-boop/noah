extends GutTest

const Cache = preload("res://auto84/cache.gd")
const Layout = preload("res://auto84/layout.gd")

func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()


func test_import_is_attached_to_the_entire_cast() -> void:
	assert_eq(Cache.Maps.cast.size(), 19)
	for key: String in Cache.Maps.cast:
		var file := "res://assets/characters/%s/%s_rigged.glb" % [key, key]
		var cfg := ConfigFile.new()
		assert_eq(cfg.load(file + ".import"), OK, key)
		assert_eq(cfg.get_value("params", "import_script/path"), "res://auto84/import.gd", key)
		assert_true(Cache.approved(key).has("shape"), key)


func test_geometry_edit_with_the_same_count_invalidates_only_shape() -> void:
	var model := (load("res://assets/characters/sivy/sivy_rigged.glb") as PackedScene).instantiate()
	add_child_autofree(model)
	var part := Layout.body(model)
	var source := part.mesh as ArrayMesh
	var mesh := ArrayMesh.new()
	for i: int in source.get_surface_count():
		var a := source.surface_get_arrays(i)
		if i == 0:
			var p: PackedVector3Array = a[0]
			p[10].z += .01
			a[0] = p
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(i),a,[],{},source.surface_get_format(i))
		mesh.surface_set_material(i,source.surface_get_material(i))
	part.mesh = mesh
	assert_eq(Cache.check(part, "sivy"), "")
	assert_true(part.get_meta(Cache.CHANGED))
	assert_eq(source.surface_get_array_len(0), mesh.surface_get_array_len(0))


func test_uv_weights_and_skeleton_are_not_accepted_as_paint() -> void:
	var baseline := Cache.approved("noah")
	for field: String in ["layout","rig","uv_skin"]:
		var other := baseline.duplicate()
		other[field] = "changed"
		assert_eq(Layout.conflict(other, baseline),field)
	assert_eq(Layout.conflict({}, baseline), "model")
	assert_false(Cache.Maps.cast.has("agnes_1"))


func test_correct_character_maps_survive_preparation() -> void:
	var path := "res://assets/characters/noah/noah_rigged.glb"
	var private_scene := ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	var model := private_scene.instantiate()
	add_child_autofree(model)
	var part := Layout.body(model)
	assert_eq(Cache.check(part,"noah"),"")
	assert_false(part.get_meta(Cache.CHANGED))
	assert_true(Cache.prepare(part,"noah"))
	var body := part.mesh.surface_get_material(0) as BaseMaterial3D
	var hands := part.mesh.surface_get_material(1) as BaseMaterial3D
	assert_eq(body.albedo_texture.resource_name,"Noah Color")
	assert_eq(body.albedo_texture.get_width(),1024)
	assert_eq(hands.albedo_texture.get_width(),512)
	assert_not_null(hands.normal_texture)
	assert_null(body.normal_texture)

func test_game_and_live_camp_load_the_optimised_cast_once() -> void:
	for path: String in ["res://scenes/main.tscn","res://scenes/levels/live_camp.tscn"]:
		var scene: Node = load(path).instantiate()
		assert_eq(scene.get_node("CompactColour").get_script(),preload("res://pigment81/profile.gd"))
		assert_eq(scene.get_node("CameraBudget").get_script(),preload("res://lean80/attach.gd"))
		scene.free()
