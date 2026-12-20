extends SceneTree

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var land := Image.create_empty(6144,1792,false,Image.FORMAT_RGB8)
	for id: String in ["ford","road"]:
		var tex := Image.load_from_file(ProjectSettings.globalize_path("res://assets/paint_probe/convoy/"+id+".jpg"))
		tex.convert(Image.FORMAT_RGB8)
		FileAccess.open(dir.path_join(id+".rgb"),FileAccess.WRITE).store_buffer(tex.get_data())
		land.blit_rect(tex,Rect2i(Vector2i.ZERO,tex.get_size()),Vector2i.ZERO if id=="ford" else Vector2i(2304,0))
	land.get_region(Rect2i(1880,278,1536,1024)).save_png(dir.path_join("bank.png"))
	for col: int in range(-1,4):
		var id := "land_%d_5"%col
		var cell := Image.load_from_file(dir.path_join(id+".png"))
		cell.convert(Image.FORMAT_RGB8)
		cell.blit_rect(land,Rect2i((col+1)*1152,1536,1536,256),Vector2i.ZERO)
		# Земляная яма под дощатой перемычкой в точке 101.7 / 99.
		for i: int in range(-182,183):
			for j: int in range(-52,53):
				var u := 2523-col*1152+768+roundi(.7071*(i-j))
				var v := 3822-3328+roundi(.541675*(i+j))
				if u>=0 and u<1536:
					cell.set_pixel(u,v,Color("190f09"))
		for step: int in [-1,1]:
			var path := dir.path_join("land_%d_5-ink.png"%(col+step))
			if FileAccess.file_exists(path):
				var near := Image.load_from_file(path)
				near.convert(Image.FORMAT_RGB8)
				near.resize(1536,1024)
				cell.blit_rect(near,Rect2i(1152 if step<0 else 0,0,384,1024),Vector2i(0 if step<0 else 1152,0))
		cell.save_png(dir.path_join("ref"+id+".png"))
	quit()
