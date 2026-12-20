extends GutTest

const Plate=preload("res://mezzotint/proof.gd")
const Gear=preload("res://field/wear.gd")
const Pool=preload("res://field/pool.gd")
const Print=preload("res://intaglio/style.gd")

func before_all() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")

func test_every_model_has_single_medium_layer_and_original_hands() -> void:
	TestKit.reset()
	var sun:=DirectionalLight3D.new()
	add_child_autofree(sun)
	assert_eq(Plate.Belt.measures.size(),19)
	for key:String in Plate.Belt.measures:
		var actor:=Node3D.new()
		add_child(actor)
		var fig:=PersonFigure.new()
		assert_true(fig.build_model(actor,key,0,true),key)
		assert_true(Print.hero(fig.model) if key=="noah" else Pool.prepare(fig,key,true),key)
		Gear.dress(fig.model,key,Gear.dye(key,key))
		var body:MeshInstance3D
		for mesh:MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
			if mesh.has_meta(&"etched"):body=mesh
		assert_not_null(body,key)
		var hands:=body.get_active_material(1)
		assert_true(body.mesh.surface_get_material(1).resource_name.ends_with(" Hands"),key)
		var mat:ShaderMaterial=body.get_active_material(0)
		assert_true(mat.shader.code.contains("mezzotint/plate.gdshaderinc"),key)
		if hands is ShaderMaterial and hands.shader==preload("res://four/figure.gdshader"):
			assert_true(hands.get_shader_parameter("hands"),key)
		Plate.enable(fig.model,key,sun)
		var proof:Plate=fig.model.get_node("FootContact")
		assert_eq(proof.amount,2,key)
		assert_true(proof.applied,key)
		assert_true(proof.parts.has(body),key)
		assert_false(proof.bones.has(-1),key)
		assert_same(hands,body.get_active_material(1),key)
		Plate.enable(fig.model,key,sun)
		assert_same(proof,fig.model.get_node("FootContact"),key)
		assert_eq(fig.model.find_children("FootContact*","",true,false).size(),1,key)
		actor.free()
