extends SceneTree
# Экраны обеих дорожек и примыкания к северной полосе.
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var land := Image.create_empty(6144,4096,false,Image.FORMAT_RGB8)
	var center := Vector2i(1920,2048)
	for id: String in ["plaza","squad/land_east","squad/land_north","squad/land_south","horst/land_horst"]:
		var path := ProjectSettings.globalize_path("res://assets/paint_probe/"+id+".jpg")
		var tex := Image.load_from_file(path)
		tex.convert(Image.FORMAT_RGB8)
		FileAccess.open(dir.path_join(id.get_file()+".rgb"),FileAccess.WRITE).store_buffer(tex.get_data())
		var offset: Vector2i = [Vector2i(0,768),Vector2i(3456,0),Vector2i.ZERO,Vector2i(0,3072),Vector2i(-2304,-768)][["plaza","squad/land_east","squad/land_north","squad/land_south","horst/land_horst"].find(id)]
		land.blit_rect(tex,Rect2i(Vector2i.ZERO,tex.get_size()),offset)
	land.get_region(Rect2i(center+Vector2i(-1380,-1580),Vector2i(1536,1024))).save_png(dir.path_join("entrance.png"))
	land.get_region(Rect2i(center+Vector2i(-1220,-54),Vector2i(1536,1024))).save_png(dir.path_join("short.png"))
	var neighbor := Image.load_from_file(dir.path_join("../horst/land_0_-3-ink.png"))
	neighbor.convert(Image.FORMAT_RGB8)
	for i: int in range(1,4):
		var key := "land_%d_-3"%i
		var cell := Image.load_from_file(dir.path_join(key+".png"))
		cell.convert(Image.FORMAT_RGB8)
		if neighbor!=null:
			neighbor.convert(Image.FORMAT_RGB8)
			cell.blit_rect(neighbor,Rect2i(1152,0,384,1024),Vector2i.ZERO)
		if i==2 and FileAccess.file_exists(dir.path_join("land_3_-3-ink.png")):
			var right := Image.load_from_file(dir.path_join("land_3_-3-ink.png"))
			right.convert(Image.FORMAT_RGB8)
			cell.blit_rect(right,Rect2i(0,0,384,1024),Vector2i(1152,0))
		cell.blit_rect(land,Rect2i(1152*(i+1),0,1536,256),Vector2i(0,768))
		cell.save_png(dir.path_join("guide"+key+".png"))
		var p := dir.path_join(key+"-ink.png")
		neighbor = Image.load_from_file(p) if FileAccess.file_exists(p) else null
	if FileAccess.file_exists(dir.path_join("wall0-ink.png")):
		var first := Image.load_from_file(dir.path_join("wall0-ink.png"))
		var last := Image.load_from_file(dir.path_join("wall1.png"))
		first.convert(Image.FORMAT_RGB8)
		last.convert(Image.FORMAT_RGB8)
		last.blit_rect(first,Rect2i(1152,128,384,896),Vector2i.ZERO)
		last.save_png(dir.path_join("wallguide.png"))
	for i: int in range(-2,2):
		var key := "land_%d_-4"%i
		var cell := Image.load_from_file(dir.path_join(key+".png"))
		cell.convert(Image.FORMAT_RGB8)
		for adj: Vector2i in [Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]:
			var folder := "../horst/" if adj.y==1 and i<=0 else ""
			var path := dir.path_join(folder+"land_%d_%d-ink.png"%[i+adj.x,adj.y-4])
			if not FileAccess.file_exists(path):
				continue
			var sample := Image.load_from_file(path)
			sample.convert(Image.FORMAT_RGB8)
			var delta := Vector2i(1152,768)*adj
			cell.blit_rect(sample,Rect2i((-delta).max(Vector2i.ZERO),cell.get_size()-delta.abs()),delta.max(Vector2i.ZERO))
		cell.save_png(dir.path_join("guide"+key+".png"))
	quit()
