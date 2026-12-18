extends GutTest

const Shell = preload("res://scenes/levels/tent/shell.gd")
const Demo = preload("res://scenes/levels/tent_test.gd")
const Scene: PackedScene = preload("res://scenes/levels/tent_test.tscn")


func test_scene_and_figure() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	assert_eq(scene.floor_view.camera.rotation_degrees.round(),Vector3(-50,45,0))
	assert_true(scene.player.has_animation(&"idle"))
	assert_true(scene.player.has_animation(&"walk"))
	assert_gt(scene.stride,0.)
	assert_eq(scene.shelter.fades.size(),3)
	assert_false(scene.shelter.contains(scene.actor.position))
	assert_almost_eq(scene.shelter.position,Vector3(65.8,0,75.4),Vector3.ONE*.001)


func test_cut_uses_outer_normals() -> void:
	var view: Vector3 = Vector3(1.,1.68,1.).normalized()
	for angle: float in [0.,90.]:
		var axes: Basis = Basis(Vector3.UP,deg_to_rad(angle))
		assert_true(Shell.camera_side(Vector3.BACK,axes,view))
		assert_false(Shell.camera_side(Vector3.FORWARD,axes,view))
		assert_eq(Shell.camera_side(Vector3.RIGHT,axes,view),angle==0.)
		assert_eq(Shell.camera_side(Vector3.LEFT,axes,view),angle==90.)


func test_threshold_and_reversal() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	var tent: Shell = scene.shelter
	assert_true(tent.contains(tent.to_global(Vector3(2.24,0,-1.69))))
	assert_false(tent.contains(tent.to_global(Vector3(2.26,0,0))))
	assert_false(tent.contains(tent.to_global(Vector3(0,0,1.71))))
	tent.advance(true,.15)
	assert_almost_eq(tent.cut,.5,.001)
	tent.advance(false,.075)
	assert_almost_eq(tent.cut,.25,.001)
	tent.advance(true,.3)
	for mat: ShaderMaterial in tent.fades:
		assert_eq(mat.get_shader_parameter("cut"),1.)
	tent.advance(false,.3)
	assert_eq(tent.cut,0.)


func test_items_have_real_sizes() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	var room: Node3D = scene.shelter.interior
	var count: int = 0
	for child: Node in room.get_children():
		if child is MeshInstance3D:
			var quad: QuadMesh = child.mesh as QuadMesh
			assert_gt(quad.size.x,.10,str(child.name))
			assert_gt(quad.size.y,.10,str(child.name))
			assert_lte(quad.size.x,2.)
			assert_lte(quad.size.y,2.)
			assert_not_null(child.material_override.albedo_texture)
			count += 1
	assert_eq(count,19)
	assert_eq(room.get_node("Chest").get_child_count(),6)


func test_walk_into_tent_and_stop() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	scene.place(Vector3(2.42,0,.32))
	for i: int in 10:
		scene._step(Vector2.LEFT,.05)
	assert_eq(scene.player.current_animation,"walk")
	assert_true(scene.shelter.contains(scene.actor.position))
	scene._step(Vector2.ZERO,.3)
	assert_eq(scene.shelter.cut,1.)
	assert_eq(scene.player.current_animation,"idle")
