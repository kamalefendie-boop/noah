extends GutTest

const CAMP: PackedScene = preload("res://scenes/levels/combined_camp.tscn")
const Fabric = preload("res://scenes/fabric.gd")


func test_layers_follow_one_hero_and_ink_keeps_fabric() -> void:
	TestKit.reset()
	var scene: Node3D = add_child_autofree(CAMP.instantiate())
	var camera: Camera3D = scene.get_node("Floor/Camera3D")
	assert_true(camera.rotation_degrees.is_equal_approx(Vector3(-40, 45, 0)))
	assert_eq(camera.size, 11.0)
	var actor: Node3D = scene.get_node("Noah")
	assert_same(scene.get_node("Forest").hero, actor)
	assert_same(scene.get_node("Grass").hero, actor)
	var model: Node3D = actor.get_node("Model")
	assert_true(model.has_node("FootContact"))
	var rig: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	var cloth: Fabric = rig.get_node("Fabric")
	assert_true(cloth._bind())
	var mat: ShaderMaterial = model.get_meta(&"field_material")
	assert_same(cloth._material, mat)
	assert_not_null(mat.get_shader_parameter("fabric_uv"))
	assert_same(mat.get_shader_parameter("fabric_uv"), mat.next_pass.get_shader_parameter("fabric_uv"))
