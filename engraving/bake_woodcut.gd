extends SceneTree

func _initialize() -> void:
	call_deferred("bake")

func bake() -> void:
	DirAccess.make_dir_recursive_absolute("user://test_runs")
	load("res://tests/kit.gd").reset()
	DirAccess.make_dir_recursive_absolute("res://engraving/woodcut")
	var print_style:Variant=load("res://intaglio/style.gd")
	var editions:Variant=load("res://engraving/editions.gd")
	var pool:Variant=load("res://field/pool.gd")
	var total:=0
	for key:String in load("res://field/belt.gd").measures:
		var actor:=Node3D.new()
		root.add_child(actor)
		var fig:Variant=load("res://scenes/person_figure.gd").new()
		assert(fig.build_model(actor,key,0,true))
		assert(print_style.hero(fig.model) if key=="noah" else pool.prepare(fig,key,true))
		for part:MeshInstance3D in fig.model.find_children("*","MeshInstance3D",true,false):
			if not part.has_meta(&"etched"):continue
			var result:ArrayMesh=editions.lighting_mesh(part.mesh,1)
			var source:Array=part.mesh.surface_get_arrays(0)
			var packet:=Resource.new()
			packet.set_meta(&"signature",hash(source[Mesh.ARRAY_VERTEX]))
			packet.set_meta(&"smooth",result.surface_get_arrays(0)[Mesh.ARRAY_NORMAL])
			var path:="res://engraving/woodcut/"+key+".res"
			var err:=ResourceSaver.save(packet,path,ResourceSaver.FLAG_COMPRESS)
			assert(err==OK)
			print("BAKED ",key," ",part.mesh.surface_get_array_len(0))
			total+=1
			break
		actor.free()
	print("DONE ",total)
	quit()
