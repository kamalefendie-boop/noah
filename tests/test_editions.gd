extends GutTest

const Editions=preload("res://engraving/editions.gd")
const Print=preload("res://intaglio/style.gd")
const Pool=preload("res://field/pool.gd")
const Belt=preload("res://mezzotint/proof.gd").Belt

func test_three_editions_reuse_ink_palette_and_preserve_bodies() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()
	var count:=0
	for key:String in Belt.measures:
		var actor:=Node3D.new()
		add_child(actor)
		var fig:=PersonFigure.new()
		assert_true(fig.build_model(actor,key,0,true),key)
		assert_true(Print.hero(fig.model) if key=="noah" else Pool.prepare(fig,key,true),key)
		for part:MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
			if not part.has_meta(&"etched"):continue
			var mat:=part.get_active_material(0) as ShaderMaterial
			var ink:Texture2D=mat.get_shader_parameter("accents")
			var chosen:bool=true
			var source:=part.mesh
			var original:=mat.get_shader_parameter("pigment") as Texture2D
			var contour:=mat.next_pass as ShaderMaterial
			assert_false(Editions.select(mat,3),key)
			assert_false(Editions.select(mat,-1),key)
			for mode:int in [1,0]:
				assert_eq(Editions.apply_to(part,mode),chosen,key)
				assert_same(mat.get_shader_parameter("pigment"),original,key)
				assert_same(mat.next_pass,contour,key)
				if not chosen or mode==0:
					assert_same(part.mesh,source,key)
				else:
					assert_ne(part.mesh,source,key)
					assert_true(part.mesh.has_meta(&"woodcut_ready"),key)
					var left:Array=source.surface_get_arrays(0)
					var right:Array=part.mesh.surface_get_arrays(0)
					for channel:int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
						assert_true(left[channel]==right[channel],key+" "+str(channel))
				if chosen:
					assert_eq(mat.get_shader_parameter("print_mode"),mode,key)
					assert_eq(contour.get_shader_parameter("print_mode"),mode,key)
					assert_true(mat.get_shader_parameter("accents")==ink,key)
			if chosen:
				count+=1
				print("EDITION ",key," woodcut")
			break
		actor.free()
	assert_eq(count,19)
