extends GutTest

const Layer = preload("res://scenes/levels/forest/forest.gd")
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const SCENE = preload("res://scenes/levels/forest/forest.tscn")


func test_layout_uses_forest_and_keeps_clearing_open() -> void:
	var layout: Array = JSON.parse_string(FileAccess.get_file_as_string(Layer.LAYOUT))
	var ground: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/art/ground/ground_layout.json"))
	var zones: Dictionary[String,PackedVector2Array] = {}
	for region: Dictionary in ground.regions:
		var polygon := PackedVector2Array()
		for xy: Array in region.polygon:
			polygon.append(Vector2(xy[0],xy[1]))
		zones[region.id] = polygon
	var used: Dictionary = {}
	var kinds: Dictionary = {}
	var planted: Dictionary = {}
	var fringe := 0
	for row: Dictionary in layout:
		var p := Vector2(row.cell[0],row.cell[1])
		var kind := Atlas.KINDS.find(row.type)
		var id: int = Atlas.mesh_id(row.type,int(row.variant))
		var valid: Array = [0.,1.,2.,3.] if kind==0 else [0.,1.]
		if p!=p.floor() or used.has(p) or kind<0 or row.variant not in valid:
			fail_test(str(row))
			return
		used[p] = true
		kinds[id] = true
		var point := p+Vector2.ONE*.5
		var inside := false
		for zone: String in zones:
			if Geometry2D.is_point_in_polygon(point,zones[zone]):
				if not zone.begins_with("forest"):
					fail_test(str(row,zone))
					return
				planted[zone] = true
				inside = true
		if not inside:
			fringe += 1
			if row.type not in ["bush","fern"]:
				fail_test(str(row))
				return
		if kind==0:
			var diameter: float = Atlas.RADII[id]*2.*row.scale
			if diameter<.5 or diameter>.7 or typeof(row.mirror)!=TYPE_BOOL:
				fail_test(str(row))
				return
		if kind<4:
			var height: float = Atlas.HEIGHTS[id]*row.scale
			if height<[16.,8.,3.,1.][kind] or height>[22.,12.,6.,2.][kind]:
				fail_test(str(row))
				return
	assert_eq(kinds.size(),18)
	assert_eq(planted.size(),3)
	assert_gt(fringe,0)


func test_shared_geometry_and_wind_masks() -> void:
	var layer: Layer = SCENE.instantiate()
	add_child_autofree(layer)
	var total := 0
	var meshes: Dictionary = {}
	for node: MultiMeshInstance3D in layer.get_children():
		total += node.multimesh.instance_count
		meshes[node.multimesh.mesh] = true
	assert_eq(meshes.size(),18)
	assert_gt(total,layer.get_child_count())
	for id: int in [0,1,2,3,4,5,16,17]:
		var arrays := layer.meshes[id].surface_get_arrays(0)
		var weights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		assert_eq(weights[-1],Vector2.ZERO)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		assert_lte(vertices[-1].y,2.5)
		assert_gt(weights[0].x,.5)
		assert_eq(weights[0].y,1.)


func test_leaning_crown_follows_mirrored_tip() -> void:
	var view := Basis.from_euler(Atlas.VIEW*PI/180.)
	var behind := Vector3(-1.,0.,-1.).normalized()*14.
	for sign_x: float in [-1.,1.]:
		var point := behind+view.x*sign_x*3.
		assert_true(Layer.obscures(point,view,Vector3.ZERO,19.,3.4,1.55,sign_x*3.))
		assert_false(Layer.obscures(point,view,Vector3.ZERO,19.,3.4,1.55,-sign_x*3.))


func test_two_figures_fade_and_restore_independent_crowns() -> void:
	var layer: Layer = SCENE.instantiate()
	layer.populate = false
	add_child_autofree(layer)
	layer.plant([{"cell":[6,6],"type":"spruce","variant":0,"rotation":0.,"scale":1.},
			{"cell":[16,6],"type":"spruce","variant":0,"rotation":0.,"scale":1.}])
	var view := Basis.from_euler(Atlas.VIEW*PI/180.)
	var first := Vector3(3.,0.,3.)
	var second := Vector3(13.,0.,3.)
	layer.follow([first,second],view,.15)
	assert_eq(layer.fading.size(),2)
	for branch: Layer.Branch in layer.fading:
		assert_almost_eq(branch.data.b,.5,.001)
	layer.follow([second],view,.3)
	assert_eq(layer.fading.size(),1)
	assert_eq(layer.lift,.5)
	if layer.fading.size()==1:
		assert_eq(layer.fading[0].foot.x,16.5)
		assert_eq(layer.fading[0].data.b,1.)
	layer.follow([Vector3(20.,0.,10.)],view,.3)
	assert_true(layer.fading.is_empty())
	assert_eq(layer.lift,0.)
