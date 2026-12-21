extends GutTest

const Plate=preload("res://mezzotint/proof.gd")
const Pool=preload("res://field/pool.gd")

func test_fill_fades_between_midnight_and_day() -> void:
	assert_eq(Plate.shade_at(0),1.)
	assert_eq(Plate.shade_at(1380),1.)
	assert_eq(Plate.shade_at(720),0.)
	assert_eq(Plate.shade_at(1110),0.)
	var a:=Plate.shade_at(360)
	var b:=Plate.shade_at(1230)
	assert_between(a,.01,.99)
	assert_between(b,.01,.99)

func test_print_keeps_existing_knight_gait() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()
	var actor:=Node3D.new()
	add_child_autofree(actor)
	var fig:=PersonFigure.new()
	assert_true(fig.build_model(actor,"knight",0,true))
	assert_true(Pool.prepare(fig,"knight",true))
	var sk:=fig.skeleton
	var light:=DirectionalLight3D.new()
	add_child_autofree(light)
	Plate.enable(fig.model,"knight",light)
	# Ширину шага уже задаёт CastStyle, повторно сужать стойку нельзя.
	assert_false(sk.has_node("KnightStep"))
	var mat:ShaderMaterial=fig.model.get_node("FootContact").body_ink
	assert_eq(mat.get_shader_parameter("print_mode"),1)
	var anim:AnimationPlayer=fig._anim
	var left:=sk.find_bone("LeftFoot")
	var right:=sk.find_bone("RightFoot")
	for clip:String in ["idle","walk","run"]:
		anim.play(clip,0.)
		anim.speed_scale=0.
		var low:=INF
		var high:=0.
		for i:int in 60:
			anim.seek(anim.current_animation_length*i/60.,true)
			var a:=sk.get_bone_global_pose(left)
			var b:=sk.get_bone_global_pose(right)
			var dist:=absf(a.origin.x-b.origin.x)
			low=minf(low,dist)
			high=maxf(high,dist)
		assert_gt(low,.15,clip)
		assert_lt(high,.37,clip)
