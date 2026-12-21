extends GutTest

const Print=preload("res://intaglio/style.gd")
const Pool=preload("res://field/pool.gd")
const Belt=preload("res://mezzotint/proof.gd").Belt

func test_local_hand_lines_do_not_replace_palette_or_spread_to_other_models() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	TestKit.reset()
	var count:=0
	var art:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://engraving/accents.json"))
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
			var chosen:bool=key in ["noah","agnes_2","sivy","knight"]
			assert_eq(ink!=null,chosen,key)
			assert_eq(art.has(key),chosen,key)
			assert_eq(Print.ACCENTS.has(key),chosen,key)
			if chosen:
				count+=1
				assert_eq(mat.get_shader_parameter("accent_id"),Print.ACCENTS[key],key)
				assert_ne(ink,mat.get_shader_parameter("pigment"),key)
				var pixels:=ink.get_image()
				assert_eq(pixels.get_mipmap_count(),10,key)
				assert_eq(ink.get_size(),Vector2(400.,1024.),key)
				var e:Array=art[key].face
				assert_gt(pixels.get_pixel(int(e[0]),int(e[1])).b,.93,key)
				print("HANDLINES ",key," ",ink.resource_path)
			break
		actor.free()
	assert_eq(count,4)
