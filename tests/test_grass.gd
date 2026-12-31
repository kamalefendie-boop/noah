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
	# В сухой части встречаются все варианты, кроме прибрежной осоки.
	assert_eq(types.size(),17)
	assert_false(types.has(15))
	assert_gt(dense,sparse)


func test_short_grass_fills_gaps_without_moving_tall_grass() -> void:
	var land := Layout.new()
	var cell := Vector2i(23,69)
	var original := land.scatter(cell,Vector2.ONE)
	var low := land.undergrowth(cell,Vector2.ONE)
	assert_true(land.undergrowth(cell,Vector2.ZERO).is_empty())
	assert_eq(land.scatter(cell,Vector2.ONE),original)
	assert_eq(land.undergrowth(cell,Vector2.ONE),low)
	assert_gt(low.size()/6,8)
	for i: int in range(0,low.size(),6):
		assert_between(low[i+2],.09,.214)
		assert_eq(Vector2i(low[i],low[i+1]),cell)
	var arrays := Layer._grass_mesh(true,true).surface_get_arrays(0)
	var rows := {}
	for id: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
		assert_eq(id.y,1.)
		rows[int(id.x)] = true
	assert_eq(rows.size(),8)


func test_meadow_has_clearings_and_dense_clumps() -> void:
	var land := Layout.new()
	var meadow := 0
	var sparse := 0
	var dense := 0
	for y: int in land.size.y:
		for x: int in land.size.x:
			var zone := land.habitat(Vector2(x+.5,y+.5))
			if zone.x<.9:
				continue
			meadow += 1
			var count := land.scatter(Vector2i(x,y),zone).size()/6
			sparse += int(count<=2)
			dense += int(count>=15)
	assert_gt(meadow,0)
	assert_between(float(sparse)/meadow,.30,.40)
	assert_gt(float(dense)/meadow,.10)


func test_fringe_is_sparse_and_keeps_paths_water_and_camp_open() -> void:
	var land := Layout.new()
	assert_gt(land.fringe(Vector2(24.,62.)),0.)
	assert_eq(land.fringe(Vector2(24.,60.)),0.)
	assert_gt(land.fringe(Vector2(140.,131.)),0.)
	for p: Vector2 in [Vector2(140.,129.),Vector2(24.,106.),Vector2(71.,86.),Vector2(24.,101.)]:
		assert_eq(land.fringe(p),0.)
	var samples := 0
	for x: int in 24:
		var stems := land.border(Vector2i(x,62))
		for j: int in range(0,stems.size(),6):
			samples += 1
			assert_lt(stems[j+2],.26)
			assert_true(int(stems[j+4]) in [1,2,5,9,10,17])
	assert_gt(samples,0)


func test_camp_verges_group_short_stems_without_spilling_onto_paths() -> void:
	var land := Layout.new()
	for start: Vector2i in [Vector2i(40,91),Vector2i(99,93)]:
		var count := 0
		var neighbours := 0
		var invalid := 0
		for y: int in range(start.y,start.y+6):
			for x: int in range(start.x,start.x+6):
				var cell := Vector2i(x,y)
				var stems := land.border(cell)
				for j: int in range(0,stems.size(),6):
					var p := Vector2(stems[j],stems[j+1])
					count += 1
					if Vector2i(p)!=cell or land.fringe(p)<=0. or stems[j+2]>.25:
						invalid += 1
					for k: int in range(0,stems.size(),6):
						if k!=j and p.distance_to(Vector2(stems[k],stems[k+1]))<.18:
							neighbours += 1
							break
		assert_eq(invalid,0,str(start))
		assert_gt(count,12,str(start))
		assert_gt(neighbours*2,count,str(start))


func test_verge_stays_short_and_muted_on_the_sparse_side() -> void:
	var land := Layout.new()
	var sparse := 0
	var invalid := 0
	for y: int in range(81,99):
		for x: int in range(96,107):
			var values := land.border(Vector2i(x,y))
			for j: int in range(0,values.size(),6):
				if land.fringe(Vector2(values[j],values[j+1]))<=.33:
					sparse += 1
					if values[j+2]>.182 or values[j+5]>.72:
						invalid += 1
	assert_gt(sparse,0)
	assert_eq(invalid,0)


func test_mix_heights_and_waterside_sedge() -> void:
	var land := Layout.new()
	var counts: Array[int] = [0,0,0,0,0]
	var total := 0
	var sedge := 0
	var shortest := 1.
	var tallest := 0.
	for y: int in [76,77,78,79,97]:
		for x: int in 80:
			var stems := land.scatter(Vector2i(x,y),Vector2.ONE)
			for j: int in range(0,stems.size(),6):
				var id := int(stems[j+4])
				if id==11:
					shortest = minf(shortest,stems[j+2])
					tallest = maxf(tallest,stems[j+2])
				if id==15:
					sedge += 1
					if y!=97:
						fail_test("Осока далеко от воды")
						return
				if id in [12,13] and not (stems[j+2]>=.30 and stems[j+2]<=.40001):
					fail_test("Высота колосков")
					return
				var kind := 0 if id<6 or id==7 else (1 if id in [9,10] else (2 if id==11 else (3 if id in [12,13] else 4)))
				counts[kind] += 1
				total += 1
	assert_gt(sedge,0)
	assert_between(shortest,.17,.19)
	assert_between(tallest,.38,.4)
	for i: int in counts.size():
		assert_almost_eq(float(counts[i])/total,[.4,.325,.075,.10,.10][i],.04)


func test_shrubs_boost_only_allowed_cells() -> void:
	var land := Layout.new()
	var cell := Vector2i(23,76)
	var zone := Vector2(1.,0.)
	var plain := land.scatter(cell,zone)
	Layout.index_cover(land.shrubs,Vector2(cell)+Vector2.ONE*.5)
	var thick := land.scatter(cell,zone)
	assert_gt(thick.size(),plain.size())
	assert_true(land.scatter(cell,Vector2.ZERO).is_empty())


func test_eight_planes_share_a_root_and_cover_half_a_turn() -> void:
	for low: bool in [false,true]:
		var arrays := Layer._grass_mesh(true,low).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert_eq(vertices.size(),32)
		assert_eq(arrays[Mesh.ARRAY_INDEX].size(),48)
		for plane: int in 8:
			var axis := Vector3.RIGHT.rotated(Vector3.UP,plane*PI/8.)
			for level: int in 2:
				var i := plane*4+level*2
				assert_eq(ids[i],Vector2(plane,float(low)))
				assert_true((vertices[i+1]-vertices[i]).is_equal_approx(axis))
				var center := Vector3.UP*float(level)
				assert_true(vertices[i].lerp(vertices[i+1],.5).is_equal_approx(center))


func test_zoom_reuses_meshes_and_keeps_shared_planes() -> void:
	var layer: Layer = SCENE.instantiate()
	add_child_autofree(layer)
	var batch: MultiMesh = layer._green.keys()[0]
	var original := batch.mesh
	var count := layer.total
	for size: float in [7.,8.5,10.,11.5,13.,7.,10.]:
		layer.update_lod(size)
		var expected := 16 if size==7. else (4 if size==13. else 8)
		assert_eq(layer.active_planes,expected)
		assert_eq(batch.mesh.surface_get_array_len(0),expected*4)
		assert_eq(layer.total,count)
		if expected==8:
			assert_eq(batch.mesh,original)
		var arrays := batch.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i: int in expected:
			var slot := int(ids[i*4].x)
			var angle := (slot%8)*PI/8.+(PI/16. if slot>=8 else 0.)
			assert_true((vertices[i*4+1]-vertices[i*4]).is_equal_approx(Vector3.RIGHT.rotated(Vector3.UP,angle)))


func test_dry_grass_keeps_single_drawing() -> void:
	var dry := Layer._grass_mesh(false).surface_get_arrays(0)
	for id: Vector2 in dry[Mesh.ARRAY_TEX_UV2]:
		assert_eq(id,Vector2.ZERO)


func test_multimesh_layers_and_clearance() -> void:
	var layer: Layer = SCENE.instantiate()
	add_child_autofree(layer)
	assert_gt(layer.total,10000)
	var sum := 0
	for node: MultiMeshInstance3D in layer.get_children():
		if node.multimesh!=layer.footprints:
			sum += node.multimesh.instance_count
	assert_eq(sum,layer.total)
	layer.update_feet([layer],.1)
	assert_eq(layer.footprints.visible_instance_count,1)
	layer.update_feet([],1.51)
	assert_eq(layer.footprints.visible_instance_count,0)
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
