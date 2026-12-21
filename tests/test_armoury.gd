extends GutTest

const Forge=preload("res://armoury/forge.gd")

func before_each()->void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()

func test_anchors_and_shared_mesh()->void:
	for item:String in ["knife","baldric","beard","cross","board","yew","reeds"]:
		var mesh:=Forge.make(item)
		assert_same(mesh,Forge.make(item))
		assert_eq(mesh.get_surface_count(),1)
		var mat:ShaderMaterial=mesh.surface_get_material(0)
		assert_true(mat.get_shader_parameter("hand_cut"))
		assert_eq(mat.get_shader_parameter("gear_board"),item=="board")
	assert_almost_eq(Forge.make("knife").get_aabb().end.y,.238,.0001)
	assert_almost_eq(Forge.make("cross").get_aabb().end.y,.859,.0001)
	var board:=Forge.make("board").get_aabb()
	assert_true(board.has_point(Vector3(.092,-.218,.148)))
	for side:int in [-1,1]:
		var tip:=Vector3(0.,.574*side,-.121)
		var verts:PackedVector3Array=Forge.make("yew").surface_get_arrays(0)[0]
		var distance:=1.
		for point:Vector3 in verts:distance=minf(distance,point.distance_to(tip))
		assert_lt(distance,.002)

func test_change_keeps_grip_and_attachments()->void:
	for key:String in ["sivy","knight","goblin_archer","horst"]:
		var root:=Node3D.new()
		add_child_autofree(root)
		var fig:=PersonFigure.new()
		assert_true(fig.build_model(root,key,0,true))
		var gear:=fig.equipment
		var stock:=gear.main
		var part:=stock.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var prior:=part.mesh
		Forge.fit(fig.skeleton,gear,key)
		Forge.fit(fig.skeleton,gear,key)
		assert_same(stock,gear.main)
		if key=="horst":
			assert_same(part.mesh,prior)
		else:
			assert_true(part.mesh.resource_name.begins_with("armoury/"))
		if key=="knight":assert_not_null(gear.offhand)
		if key=="goblin_archer":
			assert_eq(gear.strings.size(),2)
			assert_not_null(gear.arrow)
