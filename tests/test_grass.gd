extends GutTest

const Layout = preload("res://scenes/levels/grass/layout.gd")
const Layer = preload("res://scenes/levels/grass/grass.gd")
const SCENE = preload("res://scenes/levels/grass/grass.tscn")


func test_meadow_respects_water_paths_camp_and_forest() -> void:
	var land := Layout.new()
	for p: Vector2 in [Vector2(70.,86.),Vector2(15.,106.),Vector2(19.,63.),
			Vector2(24.,65.),Vector2(140.,129.),Vector2(140.,131.)]:
		assert_eq(land.habitat(p),Vector2.ZERO,str(p))
	var edge := land.habitat(Vector2(24.,68.))
	assert_gt(edge.y,.5)
	assert_gt(edge.x,.5)
	assert_lt(land.habitat(Vector2(24.,66.)).x,edge.x)
	assert_eq(land.habitat(Vector2(17.,85.)).y,0.)
	# Даже дальний угол разрешённой клетки не приближается к границе на 2 м.
	assert_gt(Layout.GAP-Vector2(.5,.5).length(),2.)


func test_scatter_repeats_independent_of_cell_order() -> void:
	var land := Layout.new()
	var cell := Vector2i(23,69)
	var zone := land.habitat(Vector2(cell)+Vector2.ONE*.5)
	var a := land.scatter(cell,zone)
	land.scatter(Vector2i(18,75),Vector2.ONE)
	assert_gt(a.size(),0)
	assert_eq(a,land.scatter(cell,zone))
	assert_true(land.scatter(cell,Vector2.ZERO).is_empty())
	var types: Dictionary = {}
	var dense := 0
	var sparse := 0
	for x: int in 60:
		var here := Vector2i(x,72)
		var values := land.scatter(here,Vector2.ONE)
		dense += values.size()
		sparse += land.scatter(here,Vector2(1.,0.)).size()
		for j: int in range(0,values.size(),6):
			var p := Vector2(values[j],values[j+1])
			if Vector2i(p)!=here or values[j+2]<.05 or values[j+2]>.40001:
				fail_test(str(here,p,values[j+2]))
				return
			types[int(values[j+4])] = true
	assert_eq(types.size(),9)
	assert_gt(dense,sparse)


func test_shrubs_boost_only_allowed_cells() -> void:
	var land := Layout.new()
	var cell := Vector2i(23,76)
	var zone := Vector2(1.,0.)
	var plain := land.scatter(cell,zone)
	Layout.index_cover(land.shrubs,Vector2(cell)+Vector2.ONE*.5)
	var thick := land.scatter(cell,zone)
	assert_gt(thick.size(),plain.size())
	assert_true(land.scatter(cell,Vector2.ZERO).is_empty())


func test_multimesh_layers_and_clearance() -> void:
	var layer: Layer = SCENE.instantiate()
	add_child_autofree(layer)
	assert_gt(layer.total,10000)
	var sum := 0
	for node: MultiMeshInstance3D in layer.get_children():
		sum += node.multimesh.instance_count
	assert_eq(sum,layer.total)
	var marker := Node3D.new()
	add_child_autofree(marker)
	marker.add_to_group("grass_clear")
	layer.wind = false
	layer.press = false
	layer._process(.05)
	assert_false(layer.material.get_shader_parameter("wind"))
	assert_false(layer.material.get_shader_parameter("press"))
	assert_eq(layer.material.get_shader_parameter("protected_count"),1)
	layer.wind = true
	layer._process(.05)
	assert_true(layer.material.get_shader_parameter("wind"))
	assert_false(layer.material.get_shader_parameter("press"))


func test_sixteen_figures_and_recovery() -> void:
	var layer := Layer.new()
	autofree(layer)
	var actors: Array[Node3D] = []
	for i: int in 17:
		var actor := Node3D.new()
		add_child_autofree(actor)
		actor.position = Vector3(i,0.,12.)
		actors.append(actor)
	layer.update_feet(actors,.1)
	assert_eq(layer.tracks.size(),16)
	assert_eq(layer.feet[15],Vector2(15.,12.))
	actors[0].position.x = .18
	layer.update_feet(actors,.1)
	assert_eq(layer.history[1].x,0.)
	assert_almost_eq(layer.history[0].x,.18,.001)
	layer.update_feet([],1.)
	assert_eq(layer.tracks.size(),16)
	layer.update_feet([],.51)
	assert_true(layer.tracks.is_empty())
	assert_eq(layer.material.get_shader_parameter("count"),0)
