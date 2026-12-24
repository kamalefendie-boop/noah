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
		if child is MeshInstance3D and child.name != &"Chest":
			var quad: QuadMesh = child.mesh as QuadMesh
			assert_gt(quad.size.x,.10,str(child.name))
			assert_gt(quad.size.y,.10,str(child.name))
			assert_lte(quad.size.x,2.)
			assert_lte(quad.size.y,2.)
			assert_not_null(child.material_override.albedo_texture)
			count += 1
	assert_eq(count,19)
	assert_true((room.get_node("Chest") as MeshInstance3D).mesh is ArrayMesh, "сундук — модель, а не коробки")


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


func test_cut_preserves_full_shadow_meshes() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	var tent: Shell = scene.shelter
	var panels: int = 0
	for part: Node in tent.get_children():
		if not part is MeshInstance3D:
			continue
		var mesh: MeshInstance3D = part as MeshInstance3D
		if mesh.mesh is ArrayMesh:
			panels += 1
		elif not mesh.material_override is ShaderMaterial:
			continue
		elif mesh.material_override != tent.post and mesh.material_override not in tent.fades:
			continue
		var caster: MeshInstance3D = mesh.get_node("FullShadow") as MeshInstance3D
		assert_eq(mesh.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(caster.cast_shadow,GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert_same(caster.mesh,mesh.mesh)
		assert_eq(caster.transform,Transform3D.IDENTITY)
		assert_true(caster.material_override is StandardMaterial3D)
		assert_eq(caster.material_override.cull_mode,BaseMaterial3D.CULL_DISABLED)
	assert_eq(panels,4)


func test_transmitted_light_only_reaches_interior() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	var light: OmniLight3D = scene.get_node("Shelter/CanvasLight")
	var sun: DirectionalLight3D = scene.get_node("Sun")
	assert_false(light.shadow_enabled)
	assert_gt(light.light_energy,0.)
	assert_gt(light.light_color.r,light.light_color.b)
	assert_eq(light.light_cull_mask & sun.light_cull_mask,0)
	for path: String in ["Receiver","Floor/Land","Floor/Details"]:
		var surface: VisualInstance3D = scene.get_node(path)
		assert_eq(light.light_cull_mask & surface.layers,0)
	for item: MeshInstance3D in scene.shelter.interior.find_children("*","MeshInstance3D",true,false):
		assert_ne(item.layers & light.light_cull_mask,0)
		assert_eq(item.layers & sun.light_cull_mask,0)
	assert_false(scene.figure_parts.is_empty())
	scene.place(Vector3.ZERO)
	for part: MeshInstance3D in scene.figure_parts:
		assert_ne(part.layers & light.light_cull_mask,0)
	scene.place(Vector3(2.32,0,-.33))
	for part: MeshInstance3D in scene.figure_parts:
		assert_eq(part.layers & light.light_cull_mask,0)


func test_post_fades_separately_at_door() -> void:
	var scene: Demo = add_child_autofree(Scene.instantiate()) as Demo
	var tent: Shell = scene.shelter
	var door: Vector3 = tent.to_global(Vector3(2.32,0,-.33))
	tent.follow_actor(door,.15)
	assert_almost_eq(tent.post_cut,.5,.001)
	tent.follow_actor(door,.15)
	assert_eq(tent.post.get_shader_parameter("cut"),1.)
	assert_eq(tent.cut,0.)
	scene.place(Vector3(2.32,0,1.3))
	assert_eq(tent.post_cut,0.)
	scene.place(Vector3.ZERO)
	assert_eq(tent.cut,1.)
	assert_eq(tent.post_cut,0.)
