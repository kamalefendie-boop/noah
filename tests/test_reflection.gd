extends GutTest

const Plate=preload("res://mezzotint/proof.gd")

func before_all()->void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func before_each()->void:
	TestKit.reset()

func test_raised_plate_and_pressure()->void:
	assert_gt(Plate.FLOOR_OFFSET,.004)
	var floor_y:=2.5
	var planted:=Plate.contact_point(Vector3(12.,2.61,18.),floor_y,.13)
	assert_eq(planted,Vector3(12.,18.,1.))
	assert_almost_eq(Plate.contact_point(Vector3(12.,2.75,18.),floor_y,.13).z,.5,.001)
	assert_eq(Plate.contact_point(Vector3(12.,3.,18.),floor_y,.13).z,0.)

func test_sword_on_floor_and_one_end_raised()->void:
	var blade:=AABB(Vector3(-.5,-.05,-.03),Vector3(1.,.1,.06))
	var flat:=Plate.item_axis(Transform3D(Basis.IDENTITY,Vector3(3.,.055,7.)),blade,0.)
	assert_eq(flat[0],Vector3(2.5,7.,1.))
	assert_eq(flat[1],Vector3(3.5,7.,1.))
	var tilted:=Plate.item_axis(Transform3D(Basis(Vector3.BACK,PI/6.),Vector3(3.,.30,7.)),blade,0.)
	assert_eq(tilted[0].z,1.)
	assert_eq(tilted[1].z,0.)
	var board:=Plate.item_axis(Transform3D.IDENTITY,AABB(Vector3.ZERO,Vector3(.58,.07,.8)),0.)
	assert_gt(board[2].x,flat[2].x)

func test_change_and_hide_item()->void:
	var proof:=Plate.new()
	add_child_autofree(proof)
	proof.mat=ShaderMaterial.new()
	proof.mat.shader=preload("res://mezzotint/sole.gdshader")
	var root_item:=Node3D.new()
	proof.add_child(root_item)
	var blade:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=Vector3(.08,.07,1.)
	blade.mesh=box
	root_item.add_child(blade)
	root_item.position=Vector3(2.,.04,3.)
	assert_true(proof.project_item(root_item,0,0.))
	assert_eq(proof.mat.get_shader_parameter("weapon"),Vector4(2.,2.5,2.,3.5))
	root_item.position.y=1.5
	assert_false(proof.project_item(root_item,0,0.))
	assert_eq(proof.mat.get_shader_parameter("weapon"),Vector4.ZERO)
	root_item.position.y=.04
	assert_true(proof.project_item(root_item,1,0.))
	root_item.hide()
	assert_false(proof.project_item(root_item,1,0.))
	assert_eq(proof.mat.get_shader_parameter("shield"),Vector4.ZERO)
	assert_null(proof.items[1])

func test_low_body_returns_to_standing()->void:
	var actor:=Node3D.new()
	add_child_autofree(actor)
	actor.position=Vector3(10.,2.,-3.)
	var model:=Node3D.new()
	actor.add_child(model)
	var rig:=Skeleton3D.new()
	rig.name="GeneralSkeleton"
	model.add_child(rig)
	for bone:String in ["LeftFoot","LeftToes","RightFoot","RightToes"]+Plate.JOINTS:
		rig.add_bone(bone)
	var proof:=Plate.new()
	proof.setup(model,"noah",null)
	rig.set_bone_pose_position(4,Vector3(.32,.13,.55))
	proof.set_mode(2,true,null)
	assert_true(proof.low_pose)
	assert_true(proof.mat.get_shader_parameter("down"))
	assert_almost_eq(proof.feet.global_position.y,2.014,.0001)
	assert_eq(proof.mat.get_shader_parameter("pelvis"),Vector3(10.32,-2.45,1.))
	rig.set_bone_pose_position(4,Vector3(0.,.85,0.))
	proof.sync()
	assert_false(proof.low_pose)
	assert_false(proof.mat.get_shader_parameter("down"))
	proof.set_mode(2,false,null)
	assert_false(proof.feet.visible)
