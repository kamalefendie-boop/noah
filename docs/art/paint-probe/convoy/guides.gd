extends SceneTree

const GRID = {"squad/land_north":Vector2i(-1920,-2048),"squad/land_east":Vector2i(1536,-2048),
	"squad/land_south":Vector2i(-1920,1024),"horst/land_horst":Vector2i(-4224,-2816),
	"edge/link":Vector2i(-768,-2816),"edge/ridge":Vector2i(384,-2816),
	"edge/woodland":Vector2i(-3072,-3584),"edge/grove":Vector2i(384,-3584)}
const GUIDES = {"dig":Vector2i(-1920,-3170),"fen":Vector2i(-3072,-3296),
	"pit":Vector2i(-768,-2784),"tip":Vector2i(384,-2688),
	"drag":Vector2i(1440,-2130),"track":Vector2i(2432,-1420),
	"turf":Vector2i(-1680,-3584),"tufts":Vector2i(-528,-3584)}
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var land := Image.create_empty(8448,5632,false,Image.FORMAT_RGB8)
	var center := Vector2i(4224,3584)
	for id: String in GRID:
		var file := ProjectSettings.globalize_path("res://assets/paint_probe/"+id+".jpg")
		var tex := Image.load_from_file(file)
		tex.convert(Image.FORMAT_RGB8)
		FileAccess.open(dir.path_join(id.get_file()+".rgb"),FileAccess.WRITE).store_buffer(tex.get_data())
		land.blit_rect(tex,Rect2i(Vector2i.ZERO,tex.get_size()),center+GRID[id])
	# Намечаем канаву по исходной оси частокола, землю сдвигаем внутрь лагеря.
	for x: int in range(-1510,768):
		var h: int = roundi(-2310.+.2606*(x+266)+3.*sin(x*.07)+1.4*sin(x*.21))
		for y: int in range(-32,74):
			var p := center+Vector2i(x,h+y)
			var col := land.get_pixelv(p)
			var excavated := Color("180f09") if y<24 else Color("714c2c")
			var alpha := .76 if y<24 else .38
			if (Vector2i(x,h+y)-Vector2i(738,-2048)).length()<32.:
				excavated = Color("070504")
				alpha = 1.
			land.set_pixelv(p,col.lerp(excavated,alpha))
	for key: String in GUIDES:
		var at: Vector2i = center+GUIDES[key]
		if FileAccess.file_exists(dir.path_join(key+"-ink.png")):
			var existing := Image.load_from_file(dir.path_join(key+"-ink.png"))
			existing.convert(Image.FORMAT_RGB8)
			existing.resize(1536,1024)
			land.blit_rect(existing,Rect2i(0,0,1390 if key=="pit" else 1536,1024),at)
			continue
		var patch := land.get_region(Rect2i(at,Vector2i(1536,1024)))
		patch.save_png(dir.path_join(key+".png"))
	# Обоз. Соседи накладываются только там, где уже готово перекрытие.
	for row: int in range(3,6):
		for col: int in range(-1,4):
			var key := "land_%d_%d"%[col,row]
			var screen := Image.load_from_file(dir.path_join(key+".png"))
			screen.convert(Image.FORMAT_RGB8)
			if row==3:
				screen.blit_rect(land,Rect2i(center+Vector2i(col*1152-768,1792),Vector2i(1536,256)),Vector2i.ZERO)
			for step: Vector2i in [Vector2i.UP,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN]:
				var path := dir.path_join("land_%d_%d-ink.png"%[col+step.x,row+step.y])
				if FileAccess.file_exists(path):
					var near := Image.load_from_file(path)
					near.convert(Image.FORMAT_RGB8)
					near.resize(1536,1024)
					var delta := step*Vector2i(1152,768)
					screen.blit_rect(near,Rect2i((-delta).max(Vector2i.ZERO),near.get_size()-delta.abs()),delta.max(Vector2i.ZERO))
			screen.save_png(dir.path_join("ref"+key+".png"))
	quit()
